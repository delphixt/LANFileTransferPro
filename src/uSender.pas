unit uSender;

{ 发送端核心逻辑：独立工作线程 + Indy TIdTCPClient（阻塞式）
  - 每批次一个连接、一个会话；单文件失败按设置自动重试（断点续传）；
  - 发送过程只更新共享数据模型（GSendItems），由主窗体 TTimer 轮询刷新 UI；
  - 加密：HELLO_ACK 携带随机盐，与密码派生 AES-256-GCM 会话密钥；
    V0.16：每个文件的 nonce 基址改为会话内单调递增序号（由 FFileSeq 生成，随 META 下发），
    取代 4 字节随机数——随机 4 字节在同一会话密钥下约 2^16 个文件即有较高碰撞概率，
    一旦 nonce 复用于不同明文会破坏 AES-GCM 机密性与认证性。
  V0.17：断点续传本地已有前缀哈希按每 10% 写 VERIFY 本地校验日志，不再静默。
}

interface

uses
  Windows, SysUtils, Classes, uD7Compat,
  uModels, uProtocol, uCrypto, uLog;

{ 启动一次发送任务（异步）。仅传输状态为 istPending 的条目。
  返回 False 表示无可发送项或已在运行。 }
function StartSendTask(const AHost: string; APort: Integer;
  const APassword: string; AEncrypted: Boolean): Boolean;

function SendTaskRunning: Boolean;
procedure StopSendTask; // 协作式停止：置中止标志，线程在下一个块边界退出

implementation

uses
  Math, uD7Json, IdTCPClient, SyncObjs, uD7IO;

var
  FRunLock: TCriticalSection = nil;
  FRunning: Boolean = False;
  FAbortFlag: Boolean = False;

function RunLock: TCriticalSection;
begin
  if FRunLock = nil then FRunLock := TCriticalSection.Create;
  Result := FRunLock;
end;

function SendTaskRunning: Boolean;
begin
  RunLock.Enter;
  try
    Result := FRunning;
  finally
    RunLock.Leave;
  end;
end;

procedure ItemLog(const It: TSendItem; AEvent, AResult, AProgress, ASrvPath,
  ADetail: string; ALevel: TLogLevel = llInfo);
var
  R: TLogRec;
begin
  FillChar(R, SizeOf(R), 0);
  R.Time := Now;
  R.Level := ALevel;
  R.Protocol := 'LANTCP';
  R.Event := AEvent;
  R.Result := AResult;
  R.FileName := It.DisplayName;
  R.Size := It.Size;
  R.Sha256 := It.Sha256;
  R.Encrypted := BoolToCn(It.Encrypted);
  R.SessionId := It.SessionId;
  R.Progress := AProgress;
  R.ServerPath := ASrvPath;
  R.ClientPath := It.SourcePath;
  R.Speed := It.SpeedText;
  R.Detail := ADetail;
  LogWrite(R);
end;

type
  TSendThread = class(TThread)
  private
    FHost: string;
    FPort: Integer;
    FPassword: string;
    FEncrypted: Boolean;
    FSessionId: string;
    FTaskId: string;              // V0.4：本次发送任务唯一 ID（跨重连不变，用于接收端识别同一批）
    FClient: TIdTCPClient;
    FIO: TD7IO;
    FServerDir: string;
    FSessionSalt: TBytes;
    FFileSeq: Integer;
    FPlanSent: Boolean;      // PLAN 清单每个连接只发一次
    FThrottleTicks: Cardinal; // 限速用：上次节流时刻
    FThrottleBytes: Int64;    // 限速用：自上次节流以来发送字节
    function Aborted: Boolean;
    function ConnectClient: Boolean;
    procedure DoHandshake; // HELLO / HELLO_ACK，成功后可发送
    function TransferItem(It: TSendItem): Boolean; // 单文件（含续传）
    procedure DisconnectClient;
    procedure SendPlan(const AItems: TSendItemArray);
    procedure Throttle(const ABytes: Int64);
  protected
    procedure Execute; override;
  public
    constructor Create(const AHost: string; APort: Integer;
      const APassword: string; AEncrypted: Boolean);
    procedure RequestStop; // UI 线程调用：置标志并断开 socket，打断阻塞的 Read/Write
  end;

var
  FSendWorker: TSendThread = nil; // 当前工作线程，供停止按钮打断阻塞 socket

procedure StopSendTask;
var
  W: TSendThread;
begin
  RunLock.Enter;
  try
    FAbortFlag := True;
    W := FSendWorker;
  finally
    RunLock.Leave;
  end;
  if W <> nil then
    W.RequestStop;
end;

constructor TSendThread.Create(const AHost: string; APort: Integer;
  const APassword: string; AEncrypted: Boolean);
var TmpGuid: TGUID;
begin
  FHost := AHost;
  FPort := APort;
  FPassword := APassword;
  FEncrypted := AEncrypted;
  FSessionId := NewSessionId;
  CreateGUID(TmpGuid);
  FTaskId := GUIDToString(TmpGuid);
  FIO := nil;
  FClient := TIdTCPClient.Create(nil);
  // V0.14：关闭 Nagle，避免小控制帧/应答被延迟确认拖慢
  FClient.UseNagle := False;
  FFileSeq := 0;
  FreeOnTerminate := True;
  inherited Create(False);
end;

function TSendThread.Aborted: Boolean;
begin
  RunLock.Enter;
  try
    Result := FAbortFlag;
  finally
    RunLock.Leave;
  end;
end;

procedure TSendThread.RequestStop;
begin
  RunLock.Enter;
  try
    FAbortFlag := True;
  finally
    RunLock.Leave;
  end;
  // 只置标志只能等当前 1MB 块/限速 Sleep 结束；正在 DONE 等待 DONE_ACK 时
  // 会一直阻塞到 20 分钟超时。这里主动断开 socket，让阻塞读写立即抛异常退出。
  try
    if FClient <> nil then FClient.Disconnect;
  except
    // 线程可能已经自行断开/释放，忽略即可
  end;
end;

function TSendThread.ConnectClient: Boolean;
begin
  Result := False;
  try
    if FClient.Connected then
      FClient.Disconnect;
    FClient.Host := FHost;
    FClient.Port := FPort;
    FClient.ReadTimeout := 300000;
    FClient.ConnectTimeout := 8000;
    FClient.Connect;
    FIO := TD7IO.Create(FClient.IOHandler);
    Result := FClient.Connected;
  except
    on E: Exception do
      LogSimple('CONNECT', '失败', Format('连接 %s:%d 失败: %s',
        [FHost, FPort, LocalizeNetError(E.Message)]));
  end;
end;

procedure TSendThread.DisconnectClient;
var
  Hdr: TJSONObject;
begin
  try
    if FClient.Connected then
    begin
      Hdr := JsonNew;
      JsonPutStr(Hdr, 'cmd', CMD_BYE);
      WriteCtrlFrame(FIO, Hdr);
      Hdr.Free;
    end;
    FClient.Disconnect;
  except
  end;
  FreeAndNil(FIO);
end;

{ 批次全量清单：接收端据此先建好整棵目录树（未收到的文件显示为"等待"），
  避免"只显示已收到 / 进度一直 100%"的问题。每个连接只发一次。 }
procedure TSendThread.SendPlan(const AItems: TSendItemArray);
var
  Hdr, Elem: TJSONObject;
  Arr: TJSONArray;
  I: Integer;
  Ack: TRecvFrame;
begin
  if Length(AItems) = 0 then Exit;
  Hdr := JsonNew;
  JsonPutStr(Hdr, 'cmd', CMD_PLAN);
  JsonPutStr(Hdr, 'id', FSessionId);
  Arr := TJSONArray.Create;
  Hdr.AddPair('items', Arr);
  for I := 0 to High(AItems) do
  begin
    Elem := TJSONObject.Create;
    Elem.AddPair('relpath', TJSONString.Create(AItems[I].RelPath));
    Elem.AddPair('size', TJSONNumber.Create(AItems[I].Size));
    Elem.AddPair('dir', TJSONBool.Create(AItems[I].IsDir));
    Arr.Add(Elem);
  end;
  WriteCtrlFrame(FIO, Hdr);
  Hdr.Free;
  FPlanSent := True;
  // 等 PLAN_ACK：让"已连接 -> 已登记清单"在日志里可见，而不是长时间无输出（V0.3）
  try
    Ack := ReadFrame(FIO, 60000);
    try
      if FrameCmd(Ack) = CMD_PLAN_ACK then
        LogSimple('PLAN', '成功', Format('会话=%s 接收端已登记 %d 个条目，开始逐文件传输',
          [FSessionId, JsonInt(Ack.Header, 'count', 0)]))
      else
        LogSimple('PLAN', '警告', '未收到 PLAN_ACK，收到 ' + FrameCmd(Ack));
    finally
      Ack.Header.Free;
    end;
  except
    on E: Exception do
      LogSimple('PLAN', '警告', '等待 PLAN_ACK 超时/失败（继续传输）：' + E.Message);
  end;
end;

{ 简单令牌桶限速：GSettings.SendLimitKB=0 表示不限速。
  以 200ms 为窗口统计，超出预算即 Sleep，避免长时间阻塞导致读取方超时。 }
procedure TSendThread.Throttle(const ABytes: Int64);
const
  WINDOW_MS = 200;
var
  LimitBps, Allowed: Double;
  WaitMs: Integer;
begin
  if GSettings.SendLimitKB <= 0 then
  begin
    FThrottleTicks := 0;
    FThrottleBytes := 0;
    Exit;
  end;
  if FThrottleTicks = 0 then
  begin
    FThrottleTicks := GetTickCount;
    FThrottleBytes := 0;
  end;
  Inc(FThrottleBytes, ABytes);
  LimitBps := GSettings.SendLimitKB * 1024.0;
  Allowed := LimitBps * WINDOW_MS / 1000.0;
  if FThrottleBytes >= Allowed then
  begin
    WaitMs := Round(FThrottleBytes * 1000.0 / LimitBps);
    if WaitMs < 1 then WaitMs := 1;
    // 限速等待也按 100ms 切片检查停止标志，避免低速时点"停止"要等几十秒。
    while WaitMs > 0 do
    begin
      if Aborted then Exit;
      if WaitMs > 100 then
      begin
        Sleep(100);
        Dec(WaitMs, 100);
      end
      else
      begin
        Sleep(WaitMs);
        WaitMs := 0;
      end;
    end;
    FThrottleTicks := GetTickCount;
    FThrottleBytes := 0;
  end;
end;

procedure TSendThread.DoHandshake;
var
  Hdr: TJSONObject;
  Frame: TRecvFrame;
  ErrMsg: string;
begin
  { V0.8.1：每次建立连接都用新会话号。连接失败/握手被拒/传输失败重连时，
    旧会话号若复用，接收端会为同一 session 反复建会话，界面出现一堆重名
    "会话1"。TaskId 保持不变，断点续传仍按 TaskId 聚合，不受影响。 }
  FSessionId := NewSessionId;
  Hdr := JsonNew;
  JsonPutStr(Hdr, 'cmd', CMD_HELLO);
  JsonPutStr(Hdr, 'ver', PROTO_VERSION);
  JsonPutStr(Hdr, 'name', LocalHostName);
  JsonPutStr(Hdr, 'session', FSessionId);
  JsonPutStr(Hdr, 'task', FTaskId);
  JsonPutBool(Hdr, 'verify', True); // V0.4：仅显式声明支持 VERIFY 的接收端才回进度帧
  JsonPutBool(Hdr, 'enc', FEncrypted);
  { V0.16：仅在启用加密传输时才附带密码摘要。旧实现无条件发送，一端残留旧传输密码、
    另一端明文且密码为空时，接收端报“密码校验失败”，表现为未启用加密也校验失败。 }
  if FEncrypted and (FPassword <> '') then
    JsonPutStr(Hdr, 'pwdhash', Sha256HexOfPassword(FPassword));
  WriteCtrlFrame(FIO, Hdr);
  Hdr.Free;

  Frame := ReadFrame(FIO, 30000);
  try
    if FrameCmd(Frame) = CMD_ERROR then
    begin
      ErrMsg := JsonStr(Frame.Header, 'msg', '接收端拒绝');
      { V0.8.5：配置类拒绝（加密策略/密码不一致）重试多少次都不会成功，
        抛 EConfigReject 让上层立即终止整批，避免逐文件重试风暴。 }
      if SameText(JsonStr(Frame.Header, 'code'), REJECT_CONFIG) or
         (Pos('拒绝加密连接', ErrMsg) > 0) or (Pos('拒绝明文连接', ErrMsg) > 0) or
         (Pos('密码校验失败', ErrMsg) > 0) or (Pos('未设置传输密码', ErrMsg) > 0) then
        raise EConfigReject.Create(ErrMsg);
      raise EProtocolError.Create('接收端拒绝: ' + ErrMsg);
    end;
    if FrameCmd(Frame) <> CMD_HELLO_ACK then
      raise EProtocolError.CreateFmt('期望 HELLO_ACK，收到 %s', [FrameCmd(Frame)]);
    if not JsonBool(Frame.Header, 'ok', False) then
      raise EProtocolError.Create('接收端握手失败');
    FServerDir := JsonStr(Frame.Header, 'savedir', '');
    FSessionSalt := BytesFromBase64(JsonStr(Frame.Header, 'salt', ''));
    LogSimple('HELLO', '成功', Format('会话=%s 已连接 %s:%d（服务端=%s）加密=%s',
      [FSessionId, FHost, FPort, JsonStr(Frame.Header, 'server', '?'),
      BoolToCn(FEncrypted)]));
  finally
    Frame.Header.Free;
  end;
end;

function TSendThread.TransferItem(It: TSendItem): Boolean;
var
  Hdr: TJSONObject;
  Frame: TRecvFrame;
  FS: TFileStream;
  Offset, ThisChunk: Int64;
  Buf, PlainChunk, Cipher: TBytes;
  Key: TAesGcmKey;
  NonceBase: TBytes;
  LastPctLog, Pct: Double;
  LastVerifyLog, VerifyPct: Integer;
  VerifyDone: Int64;
  FId, PartServerPath, ItemSha: string;
  Hasher: TSha256Hash;
  HashDone: Int64;
  LastDataLogTick, NowTick: Cardinal;
  HashPct, LastHashLogPct: Integer;
begin
  Result := False;
  Key := nil;
  FS := nil;
  Inc(FFileSeq);
  FId := Format('%s-%d', [FSessionId, FFileSeq]);
  // V0.16：4 字节大端会话内递增序号，保证同一会话密钥下每个文件的 nonce 唯一
  SetLength(NonceBase, 4);
  NonceBase[0] := Byte((FFileSeq shr 24) and $FF);
  NonceBase[1] := Byte((FFileSeq shr 16) and $FF);
  NonceBase[2] := Byte((FFileSeq shr 8) and $FF);
  NonceBase[3] := Byte(FFileSeq and $FF);
  PartServerPath := '';
  Offset := 0;

  // V0.4 修正：不再在发送前把整文件读一遍算 SHA-256。8GB 文件会在这里
  // 静默几分钟，界面只能显示"等待 0.0%"，用户无法判断是否卡死。
  // 现在改为在发送数据块时同步累积哈希，META 先发空 sha，DONE 再带最终值；
  // 接收端以 DONE 帧里的 sha256 为准做终验。
  ItemSha := '';

  GSendLock.Enter;
  try
    It.SessionId := FSessionId;
    It.Encrypted := FEncrypted;
    It.RunSeq := GSendRunSeq;
    It.StartTime := Now;
    It.State := istSending;
    // V0.8.4：重试时不清零已发送字节，META_ACK 会按真实续传偏移校准；
    // 避免等待 META_ACK 期间进度短暂回退跳变。
    It.Hashing := False;
    It.Verifying := False;
    It.Sha256 := ItemSha;
    It.ErrorMsg := '';
  finally
    GSendLock.Leave;
  end;

  if FServerDir <> '' then
    PartServerPath := TPath.Combine(FServerDir, It.RelPath);

  ItemLog(It, 'META', '开始发送', '0.0%', '',
    Format('会话=%s 目标=%s:%d 分块=%d',
    [FSessionId, FHost, FPort, GSettings.ChunkSize]));

  try
    try
      // ---------- 目录条目：只下发"建目录"指令 ----------
      // 目录不传数据（Size=0），接收端收到 dir=true 的 META 后直接
      // ForceDirectories 建同名目录并回 META_ACK，从而保证两端结构一致，
      // 包括"空文件夹"这种没有任何文件的目录。
      if It.IsDir then
      begin
        Hdr := JsonNew;
        JsonPutStr(Hdr, 'cmd', CMD_META);
        JsonPutStr(Hdr, 'id', FId);
        JsonPutStr(Hdr, 'relpath', It.RelPath);
        JsonPutInt(Hdr, 'size', 0);
        JsonPutBool(Hdr, 'dir', True);
        JsonPutBool(Hdr, 'enc', FEncrypted);
        JsonPutStr(Hdr, 'nonce', Base64FromBytes(NonceBase));
        JsonPutStr(Hdr, 'src', It.SourcePath);
        WriteCtrlFrame(FIO, Hdr);
        Hdr.Free;

        Frame := ReadFrame(FIO, 60000);
        try
          if FrameCmd(Frame) = CMD_ERROR then
            raise EProtocolError.Create('接收端建目录失败: ' +
              JsonStr(Frame.Header, 'msg'));
          if FrameCmd(Frame) <> CMD_META_ACK then
            raise EProtocolError.CreateFmt('期望 META_ACK，收到 %s', [FrameCmd(Frame)]);
          if not JsonBool(Frame.Header, 'ok', True) then
            raise EProtocolError.Create('接收端建目录失败: ' +
              JsonStr(Frame.Header, 'err', JsonStr(Frame.Header, 'msg')));
        finally
          Frame.Header.Free;
        end;
        GSendLock.Enter;
        try
          It.BytesDone := 0;
          It.State := istDone;
          It.EndTime := Now;
        finally
          GSendLock.Leave;
        end;
        ItemLog(It, 'MKDIR', '成功', '-', PartServerPath, '接收端已创建同名目录');
        Result := True;
        Exit;
      end;

      if FEncrypted then
      begin
        if Length(FSessionSalt) < CNG_SALT_LEN then
          raise EProtocolError.Create('会话盐缺失，无法派生密钥');
        Key := TAesGcmKey.CreateFromPassword(FPassword, FSessionSalt);
      end;

      // ---------- META ----------
      Hdr := JsonNew;
      JsonPutStr(Hdr, 'cmd', CMD_META);
      JsonPutStr(Hdr, 'id', FId);
      JsonPutStr(Hdr, 'relpath', It.RelPath);
      JsonPutInt(Hdr, 'size', It.Size);
      JsonPutStr(Hdr, 'sha256', ItemSha);
      JsonPutInt(Hdr, 'chunk', GSettings.ChunkSize);
      JsonPutBool(Hdr, 'enc', FEncrypted);
      JsonPutStr(Hdr, 'nonce', Base64FromBytes(NonceBase));
      JsonPutStr(Hdr, 'src', It.SourcePath);
      WriteCtrlFrame(FIO, Hdr);
      Hdr.Free;

      // ---------- META_ACK（续传偏移） ----------
      Frame := ReadFrame(FIO, 60000);
      try
        if FrameCmd(Frame) = CMD_ERROR then
          raise EProtocolError.Create('接收端 META 拒绝: ' + JsonStr(Frame.Header, 'msg'));
        if FrameCmd(Frame) <> CMD_META_ACK then
          raise EProtocolError.CreateFmt('期望 META_ACK，收到 %s', [FrameCmd(Frame)]);
        if not JsonBool(Frame.Header, 'ok', True) then
          raise EProtocolError.Create('接收端拒绝写入: ' +
            JsonStr(Frame.Header, 'err', JsonStr(Frame.Header, 'msg')));
        Offset := JsonInt(Frame.Header, 'offset', 0);
        if (Offset < 0) or (Offset > It.Size) then
          raise EProtocolError.CreateFmt('续传偏移非法: %d', [Offset]);
      finally
        Frame.Header.Free;
      end;

      if Offset >= It.Size then
      begin
        // 接收端已收到同长度数据（可能是上次中断留下的 .part）。
        // 注意：不能直接判"完成"--必须让接收端做整文件 SHA-256 终验后再 ACK，
        // 否则内容损坏也会被误报成功（V0.3 修正）。
        ItemLog(It, 'DONE', '等待终验', '100.0%', PartServerPath,
          '对端已有同长度数据，跳过数据重传，进入 SHA-256 终验');
      end;

      ItemLog(It, 'META_ACK', '续传协商', Format('%.1f%%',
        [Offset * 100.0 / MaxI64(1, It.Size)]), PartServerPath,
        Format('续传偏移=%d', [Offset]));

      // ---------- 数据发送 ----------
      FS := TFileStream.Create(It.SourcePath, fmOpenRead or fmShareDenyWrite);
      SetLength(Buf, GSettings.ChunkSize);
      Hasher := TSha256Hash.Create;

      // 续传时 .part 已经包含 Offset 字节，必须先把这段读入哈希，
      // 否则 DONE 只带后半段哈希，接收端终验必然失败。第一遍从 0 发送
      // （Offset=0）不进入这个分支，避免任何发送前静默读盘。
      if Offset > 0 then
      begin
        GSendLock.Enter;
        try
          It.Hashing := True;
          It.VerifyDone := 0;
          It.VerifyPct := 0;
        finally
          GSendLock.Leave;
        end;
        ItemLog(It, 'VERIFY', '本地校验', '0%', PartServerPath,
          Format('续传偏移=%d，正在校验已有数据', [Offset]));
        FS.Seek(0, soBeginning);
        HashDone := 0;
        LastHashLogPct := -1;
        while HashDone < Offset do
        begin
          if Aborted then
            raise EProtocolError.Create('用户中止');
          ThisChunk := Offset - HashDone;
          if ThisChunk > GSettings.ChunkSize then
            ThisChunk := GSettings.ChunkSize;
          ThisChunk := FS.Read(Buf[0], Integer(ThisChunk));
          if ThisChunk <= 0 then
            raise EProtocolError.Create('续传前缀读取失败');
          Hasher.Update(Buf, ThisChunk);
          Inc(HashDone, ThisChunk);
          HashPct := Integer(HashDone * 100 div MaxI64(1, Offset));
          GSendLock.Enter;
          try
            It.VerifyDone := HashDone;
            It.VerifyPct := HashPct;
          finally
            GSendLock.Leave;
          end;
          // V0.17：续传本地校验期间每 10% 或完成时写一条日志，大文件校验不再“静默”
          if (LastHashLogPct < 0) or (HashPct >= LastHashLogPct + 10) or
             (HashDone >= Offset) then
          begin
            LastHashLogPct := HashPct;
            ItemLog(It, 'VERIFY', '本地校验', Format('%d%%', [HashPct]), PartServerPath,
              Format('续传偏移=%d，正在校验已有数据：%s / %s（%d%%）',
                [Offset, FormatBytes(HashDone), FormatBytes(Offset), HashPct]));
          end;
        end;
        GSendLock.Enter;
        try
          It.Hashing := False;
          It.VerifyPct := 100;
        finally
          GSendLock.Leave;
        end;
      end;
      FS.Seek(Offset, soBeginning);
      LastPctLog := -1;
      LastDataLogTick := GetTickCount;

      while Offset < It.Size do
      begin
        if Aborted then
          raise EProtocolError.Create('用户中止');

        ThisChunk := It.Size - Offset;
        if ThisChunk > GSettings.ChunkSize then
          ThisChunk := GSettings.ChunkSize;

        if ThisChunk > 0 then
          ThisChunk := FS.Read(Buf[0], Integer(ThisChunk));
        if ThisChunk <= 0 then
          raise EProtocolError.Create('源文件读取失败（读取到 0 字节）');

        PlainChunk := Copy(Buf, 0, Integer(ThisChunk));
        Hasher.Update(PlainChunk);
        if FEncrypted then
          Cipher := Key.EncryptChunk(PlainChunk, Int64(Offset), NonceBase)
        else
          Cipher := PlainChunk;

        Hdr := JsonNew;
        JsonPutStr(Hdr, 'cmd', CMD_DATA);
        JsonPutInt(Hdr, 'start', Offset);
        JsonPutInt(Hdr, 'plain', ThisChunk);
        JsonPutInt(Hdr, 'enc', Length(Cipher));
        JsonPutStr(Hdr, 'crc', Crc32Hex(PlainChunk));
        WriteDataFrame(FIO, Hdr, Cipher);
        Hdr.Free;
        Throttle(ThisChunk);

        Inc(Offset, ThisChunk);
        GSendLock.Enter;
        try
          It.BytesDone := Offset;
          It.AddSpeedSample;
        finally
          GSendLock.Leave;
        end;

        Pct := Offset * 100.0 / MaxI64(1, It.Size);
        NowTick := GetTickCount;
        // V0.13：每 10% 或每秒至少一条实时详细日志（含速度/分块/加密/限速）
        if ((Pct - LastPctLog) >= 10.0) or (NowTick - LastDataLogTick >= 1000) then
        begin
          LastPctLog := Pct;
          LastDataLogTick := NowTick;
          ItemLog(It, 'DATA', '进行中', Format('%.1f%%', [Pct]), PartServerPath,
            Format('已发送=%s/%s 块=%dKB 加密=%s 速度=%s 限速=%dKB/s',
              [FormatBytes(Offset), FormatBytes(It.Size),
               GSettings.ChunkSize div 1024, BoolToCn(FEncrypted),
               FormatSpeed(It.SpeedBps), GSettings.SendLimitKB]));
        end;
      end;

      ItemSha := LowerCase(Hasher.HashAsString);

      // ---------- DONE ----------
      // 先切到"等待对端校验"，再写 DONE；这样即使接收端校验只需几毫秒，
      // 树节点也会立刻显示状态变化，而不是停在"传输中 100%"。
      GSendLock.Enter;
      try
        It.Verifying := True;
        It.VerifyPct := 0;
        It.VerifyDone := 0;
      finally
        GSendLock.Leave;
      end;
      Hdr := JsonNew;
      JsonPutStr(Hdr, 'cmd', CMD_DONE);
      JsonPutStr(Hdr, 'id', FId);
      JsonPutStr(Hdr, 'sha256', ItemSha);
      JsonPutStr(Hdr, 'src', It.SourcePath);
      JsonPutStr(Hdr, 'speed', It.SpeedText);
      WriteCtrlFrame(FIO, Hdr);
      Hdr.Free;

      // 大文件终验（SHA-256 读整文件）可能耗时数十秒到数分钟：
      // 读超时放宽到 20 分钟，并明确记录"等待校验"，避免被判超时失败（V0.3）。
      // V0.4：等待期间接收端会持续发 VERIFY 进度帧，这里逐帧更新节点文字，
      // 让用户看到"等待对端校验 xx%"，而不是速度 0、进度不动的假死状态。
      LastVerifyLog := -1;
      ItemLog(It, 'DONE', '等待校验', '100.0%', PartServerPath,
        '已发送完毕，等待接收端 SHA-256 终验（后续会显示实时校验百分比）');
      // 等待 DONE_ACK：大文件接收端需要重新读盘做完整 SHA-256（几十秒到几分钟，
      // 慢盘/超大文件可能更久）。这里给 60 分钟，避免接收端还在校验时发送端
      // 误判超时、重连并产生重复会话。用户点“停止”会主动断开 socket。
      while True do
      begin
        Frame := ReadFrame(FIO, 3600000);
        try
          if FrameCmd(Frame) = CMD_VERIFY then
          begin
            VerifyDone := JsonInt(Frame.Header, 'done', 0);
            VerifyPct := JsonInt(Frame.Header, 'pct', 0);
            if VerifyPct < 0 then VerifyPct := 0;
            if VerifyPct > 100 then VerifyPct := 100;
            GSendLock.Enter;
            try
              It.Verifying := True;
              It.VerifyDone := VerifyDone;
              It.VerifyPct := VerifyPct;
            finally
              GSendLock.Leave;
            end;
            if VerifyPct <> LastVerifyLog then
            begin
              LastVerifyLog := VerifyPct;
              ItemLog(It, 'VERIFY', '校验中', Format('%d%%', [VerifyPct]),
                PartServerPath, Format('接收端 SHA-256 已校验 %s / %s（%d%%）',
                [FormatBytes(VerifyDone), FormatBytes(It.Size), VerifyPct]));
            end;
            Continue;
          end;
          if FrameCmd(Frame) = CMD_BYE then
            raise EProtocolError.Create('接收端在终验前关闭了连接');
          if FrameCmd(Frame) = CMD_ERROR then
            raise EProtocolError.Create('接收端返回错误: ' + JsonStr(Frame.Header, 'msg'));
          if FrameCmd(Frame) <> CMD_DONE_ACK then
            Continue; // 忽略未知/未来控制帧，避免旧新版本混用时因多一帧就整批失败重连
          if not JsonBool(Frame.Header, 'ok', False) then
            raise EProtocolError.Create('接收端终验失败: ' + JsonStr(Frame.Header, 'err'));
          GSendLock.Enter;
          try
            It.BytesDone := It.Size;
            It.State := istDone;
            It.Verifying := False;
            It.Hashing := False;
            It.VerifyPct := 100;
            It.VerifyDone := It.Size;
            It.EndTime := Now;
          finally
            GSendLock.Leave;
          end;
          ItemLog(It, 'DONE', '成功', '100.0%', PartServerPath,
            Format('SHA-256 终验通过，用时=%s',
            [FormatDateTime('nn:ss', Now - It.StartTime)]));
          Result := True;
          Break;
        finally
          Frame.Header.Free;
        end;
      end;
    finally
      FS.Free;
      Key.Free;
    end;
  except
    on E: Exception do
    begin
      GSendLock.Enter;
      try
        It.State := istFailed;
        It.Verifying := False;
        It.Hashing := False;
        It.ErrorMsg := E.ClassName + ': ' + E.Message;
        It.EndTime := Now;
      finally
        GSendLock.Leave;
      end;
      ItemLog(It, 'ERROR', '失败', Format('%.1f%%',
        [It.BytesDone * 100.0 / MaxI64(1, It.Size)]), PartServerPath,
        It.ErrorMsg, llError);
      try
        FClient.Disconnect; // 强制断开，重试时重建连接
      except
      end;
    end;
  end;
end;

procedure TSendThread.Execute;
var
  __fi1, __fi2, __fi3: Integer;
  Items: TSendItemArray;
  It: TSendItem;
  Connected, Ok: Boolean;
  RetryLeft, ConnectTries: Integer;
  FatalErr: string;
begin
  try
    // 快照待发送项（引用快照；运行期间 UI 禁用清空/移除，见主窗体）
    GSendLock.Enter;
    try
      SetLength(Items, 0);
      for __fi1 := 0 to GSendItems.Count - 1 do
      begin
        It := GSendItems[__fi1];
          if It.State = istPending then
          begin
            SetLength(Items, Length(Items) + 1);
            Items[High(Items)] := It;
          end;
      end;
    finally
      GSendLock.Leave;
    end;

    if Length(Items) = 0 then
    begin
      LogSimple('SEND', '无任务', '没有待发送的文件');
      Exit;
    end;

    Connected := False;
    FPlanSent := False;

    for __fi2 := 0 to Length(Items) - 1 do
    begin
      It := Items[__fi2];
      begin
        if Aborted then Break;
        RetryLeft := GSettings.RetryCount;

        while True do
        begin
          if Aborted then Break;

          // 连接（含握手）：失败按重试次数退避重试，而不是立即判失败
          try
            ConnectTries := 0;
            while (not Connected) and (ConnectTries <= GSettings.RetryCount) do
            begin
              if Aborted then Break;
              Inc(ConnectTries);
              if ConnectClient then
              begin
                try
                  DoHandshake;
                  Connected := True;
                  // 每个新连接都必须重发完整 PLAN：重连后接收端是新会话，
                  // 否则它只能从 META 逐条补树，既没有完整分母也无法正确聚合进度。
                  FPlanSent := False;
                  SendPlan(Items);
                  FThrottleTicks := 0;
                  FThrottleBytes := 0;
                except
                  on E: EConfigReject do
                  begin
                    LogSimple('HELLO', '配置拒绝', E.Message, llError);
                    try
                      FClient.Disconnect;
                    except
                    end;
                    raise;
                  end;
                  on E: Exception do
                  begin
                    LogSimple('HELLO', '失败', '握手失败: ' + E.Message);
                    try
                      FClient.Disconnect;
                    except
                    end;
                  end;
                end;
              end;
              if (not Connected) and (ConnectTries <= GSettings.RetryCount) then
                Sleep(2000);
            end;
        except
          on E: EConfigReject do
          begin
            FatalErr := E.Message;
            Break; // V0.8.5：配置不匹配，终止整批，不再逐文件重连
          end;
        end;

        if Aborted then Break;

        if not Connected then
        begin
          GSendLock.Enter;
          try
            It.State := istFailed;
            It.ErrorMsg := Format('无法连接接收端 %s:%d', [FHost, FPort]);
            It.EndTime := Now;
          finally
            GSendLock.Leave;
          end;
          ItemLog(It, 'CONNECT', '失败', '0.0%', '', It.ErrorMsg, llError);
          Break;
        end;

        Ok := TransferItem(It);
        if Ok then Break;

        if RetryLeft > 0 then
        begin
          Dec(RetryLeft);
          GSendLock.Enter;
          try
            It.Retried := GSettings.RetryCount - RetryLeft;
            It.State := istPending;
            It.Verifying := False;
            It.Hashing := False;
            It.VerifyPct := 0;
            It.VerifyDone := 0;
          finally
            GSendLock.Leave;
          end;
          ItemLog(It, 'RETRY', '重试', Format('%.1f%%',
            [It.BytesDone * 100.0 / MaxI64(1, It.Size)]), '',
            Format('失败后自动重试（剩余 %d 次，断点续传）', [RetryLeft]));
          Connected := False; // 强制重连
          FPlanSent := False;
          Continue;
        end
        else
          Break; // 保持 istFailed
      end;
      // V0.16：配置类拒绝（加密/密码不一致）必须立即终止整批；
      // 旧实现只 Break 内层 while，外层 for 继续为每个文件重新握手，
      // 实测 350ms 内发出 20 次 HELLO、日志刷屏、CPU 飙升。
      if FatalErr <> '' then Break;
    end;
    end;

    { V0.8.5：配置类拒绝时把剩余待发送项统一置为失败并附明确原因，
      避免任务卡在"等待发送"或产生逐文件握手风暴。 }
    if FatalErr <> '' then
    begin
      GSendLock.Enter;
      try
        for __fi3 := 0 to Length(Items) - 1 do
        begin
          It := Items[__fi3];
            if It.State = istPending then
            begin
              It.State := istFailed;
              It.ErrorMsg := FatalErr;
              It.EndTime := Now;
            end;
        end;
      finally
        GSendLock.Leave;
      end;
      LogSimple('SEND', '配置拒绝',
        '已终止整批（请两端统一加密与密码设置）: ' + FatalErr, llError);
    end;

    if Connected and not Aborted then
      DisconnectClient
    else
    begin
      try
        FClient.Disconnect;
      except
      end;
      FreeAndNil(FIO);
    end;
    LogSimple('SEND', '批次结束', Format('会话=%s 目标=%s:%d 结束',
      [FSessionId, FHost, FPort]));
  finally
    RunLock.Enter;
    try
      // 先把全局指针摘掉，再释放 FClient，避免 UI 线程的停止请求命中悬空对象。
      FSendWorker := nil;
      FRunning := False;
    finally
      RunLock.Leave;
    end;
    FClient.Free;
  end;
end;

function StartSendTask(const AHost: string; APort: Integer;
  const APassword: string; AEncrypted: Boolean): Boolean;
var
  __fi4, __fi5: Integer;
  N: Integer;
  It: TSendItem;
begin
  Result := False;
  RunLock.Enter;
  try
    if FRunning then Exit;
    FAbortFlag := False;
    N := 0;
    GSendLock.Enter;
    try
      for __fi4 := 0 to GSendItems.Count - 1 do
      begin
        It := GSendItems[__fi4];
          if It.State = istPending then Inc(N);
      end;
    finally
      GSendLock.Leave;
    end;
    if N = 0 then Exit;
    NextSendRun;  // 新批次序号；UI 只统计本批次，旧任务不再影响新任务进度
    // V0.8.4：整批待发送项在启动时统一固定 RunSeq，避免统计集合在传输中途变化
    GSendLock.Enter;
    try
      for __fi5 := 0 to GSendItems.Count - 1 do
      begin
        It := GSendItems[__fi5];
          if It.State = istPending then It.RunSeq := GSendRunSeq;
      end;
    finally
      GSendLock.Leave;
    end;
    FRunning := True;
  finally
    RunLock.Leave;
  end;

  FSendWorker := TSendThread.Create(AHost, APort, APassword, AEncrypted);
  Result := True;
end;

end.
