unit uShareClient;

{ 方案 B：FTP 式共享会话 —— 客户端（接收端主动连接共享方）
  仅依赖 Indy 10 TIdTCPClient + 现有协议/加密单元，不含任何 VCL 调用，
  可在后台线程中直接运行。
  写操作（Upload / MkDir / DeletePath / Rename）是否可用由共享方授权（Perms），
  未授权时服务端返回 READ_ONLY 错误。共享方支持同时共享多个目录：单目录时
  V0.17：SetVerifyHandler 回调 + ReadCtrl 消费 HASHP 帧，探测/正式下载均带 prog=true；
         所有整文件 SHA-256（下载终验/同名跳过/上传前哈希）改为带进度回调的
  HashSha256HexFileProgressData，回调进 UI 显示「校验中 xx%」并节流写 VERIFY 日志；
  下载终验摘要复用，不再在 Download 出口对同一大文件重复整文件哈希。
  V0.16：Download 任一次重试失败先 DisconnectCore 断开旧连接并清理残留数据帧，
  下次重试强制重建会话（修复重试时“期望控制帧，收到数据帧”与 GCM 标签校验失败）；
  上传 nonce 改会话内单调递增 4 字节序号，避免随机 nonce 生日碰撞。
  V0.14：下载先发 probe 探测元数据，本地已有同名同内容文件时跳过整文件传输。
  List('') 直接列出目录内容，多目录时 List('') 返回各共享目录（顶层虚拟文件夹）。
}

interface

uses
  Windows, SysUtils, Classes, IdTCPClient, IdGlobal,
  uD7Compat, uD7Json, uD7IO, uProtocol, uCrypto, uModels, uShareSession, uLog;

type
  TBrowseProgressProc = procedure(const ARelPath: string;
    ADone, ATotal: Int64; AData: Pointer);
  TShareCancelProc = function(AData: Pointer): Boolean;

  EShareClientError = class(Exception);
  EShareCancelled = class(EShareClientError);

  TShareClient = class
  private
    FHost: string;
    FPort: Integer;
    FPassword: string;
    FClient: TIdTCPClient;
    FIO: TD7IO;
    FKey: TAesGcmKey;
    FSalt: TBytes;
    FRootName: string;
    FPerms: Integer;
    FLastError: string;
    FCancelProc: TShareCancelProc;
    FCancelData: Pointer;
    FNonceSeq: Cardinal;      // V0.16：会话内上传文件 nonce 前缀单调递增，杜绝随机碰撞
    FVerifyProc: TBrowseProgressProc;   // V0.17：大文件哈希/校验进度回调（UI 显示校验中）
    FVerifyData: Pointer;
    FLastVerifiedSha: string;           // V0.17：缓存 DownloadCore 终验摘要，出口复用
    FHashLogTag: string;                // V0.17：服务端校验进度日志去重标记（阶段|路径）
    FHashLogPct: Integer;
    procedure CheckCancelled;
    function HashLocalWithProgress(const AFileName, ARelPath, APhase: string;
      ATotal: Int64): string;
    procedure DisconnectCore;
    procedure SendCtrl(AJson: TJSONObject);
    function ReadCtrl(ATimeoutMS: Integer; out ACmd: string): TJSONObject;
    function SafeLocalPath(const ALocalDir, ARelPath: string): string;
    procedure Log(const AEvent, AResult, AFile: string; ASize: Int64;
      const ASha, ADetail: string; ALevel: TLogLevel = llInfo;
      const AProgress: string = ''; const ASpeed: string = '');
    procedure ConnectCore;
    function ListCore(const ARelPath: string; out ATruncated: Boolean): TShareEntryArray;
    function DownloadCore(const ARelPath, ALocalDir: string;
      AProgress: TBrowseProgressProc; AData: Pointer): string;
    function UploadCore(const ARelPath, ALocalFile, ASha: string;
      AProgress: TBrowseProgressProc; AData: Pointer): string;
    procedure MkDirCore(const ARelPath: string);
    procedure DeletePathCore(const ARelPath: string);
    function RenameCore(const ARelPath, ANewName: string): string;
  public
    constructor Create(const AHost: string; APort: Integer; const APassword: string);
    destructor Destroy; override;
    procedure SetCancelHandler(AProc: TShareCancelProc; AData: Pointer);
    procedure SetVerifyHandler(AProc: TBrowseProgressProc; AData: Pointer);
    procedure Connect;
    procedure Quit;
    function List(const ARelPath: string; out ATruncated: Boolean): TShareEntryArray;
    function Download(const ARelPath, ALocalDir: string;
      AProgress: TBrowseProgressProc; AData: Pointer): string;
    function Upload(const ARelPath, ALocalFile: string;
      AProgress: TBrowseProgressProc; AData: Pointer): string;
    procedure MkDir(const ARelPath: string);
    procedure DeletePath(const ARelPath: string);
    function Rename(const ARelPath, ANewName: string): string;
    property RootName: string read FRootName;
    property Perms: Integer read FPerms;
    property LastError: string read FLastError;
  end;

implementation

type
  PShareHashCtx = ^TShareHashCtx;
  TShareHashCtx = record
    Client: TShareClient;
    RelPath: string;
    Phase: string;
    Total: Int64;
    LastLogTick: DWORD;
    LastPct: Integer;
    LastPctLog: Integer;
    EmitUi: Boolean;
  end;

procedure ShareHashProgress(ADoneBytes: Int64; AData: Pointer);
var
  Ctx: PShareHashCtx;
  Pct: Integer;
  NowTick: DWORD;
begin
  Ctx := PShareHashCtx(AData);
  if Ctx = nil then Exit;
  if Ctx.Total > 0 then
    Pct := Integer(ADoneBytes * 100 div Ctx.Total)
  else
    Pct := 100;
  if Pct < 0 then Pct := 0;
  if Pct > 100 then Pct := 100;
  NowTick := GetTickCount;
  // V0.17：大文件本地哈希期间驱动界面显示「SHA-256 校验中 xx%」，每变化 1% 刷新一次
  if Ctx.EmitUi and Assigned(Ctx.Client) and Assigned(Ctx.Client.FVerifyProc) then
  begin
    if (Pct <> Ctx.LastPct) or (ADoneBytes >= Ctx.Total) then
    begin
      Ctx.LastPct := Pct;
      Ctx.Client.FVerifyProc(Ctx.RelPath, ADoneBytes, Ctx.Total,
        Ctx.Client.FVerifyData);
    end;
  end;
  // V0.17：日志反馈校验实况（大文件才写，约每秒一条，小文件不刷屏）
  if (Ctx.Client <> nil) and (Ctx.Total >= 64 * 1024 * 1024) then
  begin
    if (ADoneBytes = 0) or (ADoneBytes >= Ctx.Total) or
       ((NowTick - Ctx.LastLogTick >= 900) and (Pct <> Ctx.LastPctLog)) then
    begin
      Ctx.LastLogTick := NowTick;
      Ctx.LastPctLog := Pct;
      Ctx.Client.Log('VERIFY', '校验中', Ctx.RelPath, ADoneBytes, '',
        Format('%s：已计算 %s / %s（%d%%）', [Ctx.Phase, FormatBytes(ADoneBytes),
          FormatBytes(Ctx.Total), Pct]), llInfo, Format('%d.0%%', [Pct]), '');
    end;
  end;
end;

constructor TShareClient.Create(const AHost: string; APort: Integer;
  const APassword: string);
begin
  inherited Create;
  FHost := AHost;
  FPort := APort;
  FPassword := APassword;
  FLastError := '';
  FRootName := '';
  FPerms := SHARE_PERM_DOWNLOAD;
  FIO := nil;
  FKey := nil;
  FNonceSeq := 0;
  FVerifyProc := nil;
  FVerifyData := nil;
  FLastVerifiedSha := '';
  FHashLogTag := '';
  FHashLogPct := -1;
  FClient := TIdTCPClient.Create(nil);
  // V0.14：关闭 Nagle，降低控制命令与探测应答的往返延迟
  FClient.UseNagle := False;
end;

destructor TShareClient.Destroy;
begin
  try
    if FClient <> nil then
    begin
      try FClient.Disconnect; except end;
      FClient.Free;
    end;
  except
  end;
  FIO.Free;
  FKey.Free;
  inherited;
end;

procedure TShareClient.SetCancelHandler(AProc: TShareCancelProc; AData: Pointer);
begin
  FCancelProc := AProc;
  FCancelData := AData;
end;

procedure TShareClient.SetVerifyHandler(AProc: TBrowseProgressProc; AData: Pointer);
begin
  FVerifyProc := AProc;
  FVerifyData := AData;
end;

function TShareClient.HashLocalWithProgress(const AFileName, ARelPath,
  APhase: string; ATotal: Int64): string;
var
  Ctx: TShareHashCtx;
begin
  Ctx.Client := Self;
  Ctx.RelPath := ARelPath;
  Ctx.Phase := APhase;
  Ctx.Total := ATotal;
  Ctx.LastLogTick := 0;
  Ctx.LastPct := -1;
  Ctx.LastPctLog := -1;
  Ctx.EmitUi := Assigned(FVerifyProc);
  Result := HashSha256HexFileProgressData(AFileName, ATotal, @ShareHashProgress, @Ctx);
end;

procedure TShareClient.CheckCancelled;
begin
  if Assigned(FCancelProc) and FCancelProc(FCancelData) then
    raise EShareCancelled.Create('用户已停止');
end;

procedure TShareClient.SendCtrl(AJson: TJSONObject);
begin
  WriteCtrlFrame(FIO, AJson);
end;

function TShareClient.ReadCtrl(ATimeoutMS: Integer; out ACmd: string): TJSONObject;
var
  Frame: TRecvFrame;
  DoneB, TotB: Int64;
  Stage, Rel, Tag: string;
  Pct: Integer;
begin
  while True do
  begin
    Result := nil;
    ACmd := '';
    Frame := ReadFrame(FIO, ATimeoutMS);
    if Frame.Kind <> fkControl then
    begin
      if Frame.Header <> nil then Frame.Header.Free;
      SetLength(Frame.Payload, 0);
      raise EShareClientError.Create('期望控制帧，收到数据帧');
    end;
    // V0.17：服务端整文件 SHA-256（下载探测 / 上传落盘校验）会持续推送 HASHP 进度帧，
    // 这里消费并转成 UI 校验进度 + VERIFY 日志，避免 100% 后长时间无反馈或等待超时。
    if FrameCmd(Frame) = CMD_HASH_PROG then
    begin
      DoneB := JsonInt(Frame.Header, 'done', 0);
      TotB := JsonInt(Frame.Header, 'total', 0);
      Stage := JsonStr(Frame.Header, 'stage', '服务端 SHA-256 校验');
      Rel := JsonStr(Frame.Header, 'path', '');
      if TotB > 0 then
        Pct := Integer(DoneB * 100 div TotB)
      else
        Pct := 100;
      if Pct < 0 then Pct := 0;
      if Pct > 100 then Pct := 100;
      Tag := Stage + '|' + Rel;
      if FHashLogTag <> Tag then
      begin
        FHashLogTag := Tag;
        FHashLogPct := -1;
      end;
      if Assigned(FVerifyProc) then
        FVerifyProc(Rel, DoneB, TotB, FVerifyData);
      if (TotB >= 64 * 1024 * 1024) and
         ((FHashLogPct < 0) or (Pct >= FHashLogPct + 2) or (Pct = 100)) then
      begin
        if (FHashLogPct < 0) or (Pct >= FHashLogPct + 2) or
           ((Pct = 100) and (FHashLogPct < 100)) then
        begin
          FHashLogPct := Pct;
          Log('VERIFY', '校验中', Rel, DoneB, '',
            Format('%s：已计算 %s / %s（%d%%）', [Stage, FormatBytes(DoneB),
              FormatBytes(TotB), Pct]), llInfo, Format('%d.0%%', [Pct]), '');
        end;
      end;
      Frame.Header.Free;
      SetLength(Frame.Payload, 0);
      Continue;
    end;
    Result := Frame.Header;
    if Result <> nil then ACmd := FrameCmd(Frame);
    SetLength(Frame.Payload, 0);
    Exit;
  end;
end;

procedure TShareClient.DisconnectCore;
begin
  // V0.16：彻底丢弃当前共享会话（含半截数据流/旧会话密钥），重连时重新认证派生新密钥
  try
    if FClient <> nil then FClient.Disconnect;
  except
  end;
  if FIO <> nil then
  begin
    FIO.Free;
    FIO := nil;
  end;
  if FKey <> nil then
  begin
    FKey.Free;
    FKey := nil;
  end;
  SetLength(FSalt, 0);
  FRootName := '';
  FPerms := SHARE_PERM_DOWNLOAD;
  FNonceSeq := 0;
end;

procedure TShareClient.ConnectCore;
var
  J, Resp: TJSONObject;
  Cmd, SaltHex: string;
begin
  FClient.Host := FHost;
  FClient.Port := FPort;
  FClient.ReadTimeout := 300000;
  FClient.ConnectTimeout := 8000;
  FClient.Connect;
  FIO := TD7IO.Create(FClient.IOHandler);

  Resp := ReadCtrl(30000, Cmd);
  if Resp = nil then raise EShareClientError.Create('未收到认证挑战');
  try
    if Cmd <> CMD_AUTH_CHALLENGE then
      raise EShareClientError.Create('协议不匹配：未收到 AUTH_CHALLENGE');
    SaltHex := JsonStr(Resp, 'salt');
    if Length(SaltHex) < 16 then
      raise EShareClientError.Create('认证盐无效');
    FSalt := BytesFromBase64(SaltHex);
    if Length(FSalt) < 8 then
      raise EShareClientError.Create('认证盐解码失败');
  finally
    Resp.Free;
  end;

  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_AUTH_REQ);
    JsonPutStr(J, 'digest', ShareAuthDigest(FPassword, SaltHex));
    SendCtrl(J);
  finally
    J.Free;
  end;

  Resp := ReadCtrl(30000, Cmd);
  if Resp = nil then raise EShareClientError.Create('未收到认证结果');
  try
    if Cmd = CMD_AUTH_FAIL then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享口令错误');
      Log('AUTH', '拒绝', '', 0, '',
        Format('共享方 %s:%d 拒绝了访问口令：%s', [FHost, FPort, FLastError]), llWarn);
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_AUTH_OK then
    begin
      FLastError := '认证失败: ' + Cmd;
      raise EShareClientError.Create(FLastError);
    end;
    FRootName := JsonStr(Resp, 'root');
    FPerms := Integer(JsonInt(Resp, 'perms', SHARE_PERM_DOWNLOAD));
    if FPerms <= 0 then FPerms := SHARE_PERM_DOWNLOAD;
    FKey := TAesGcmKey.CreateFromPassword(FPassword, FSalt);
  finally
    Resp.Free;
  end;
end;

procedure TShareClient.Quit;
var
  J: TJSONObject;
begin
  if (FIO = nil) or (not FIO.Connected) then Exit;
  Log('QUIT', '结束', '', 0, '',
    Format('请求结束与共享方 %s:%d 的共享会话', [FHost, FPort]));
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_QUIT);
    SendCtrl(J);
  finally
    J.Free;
  end;
end;

function TShareClient.ListCore(const ARelPath: string;
  out ATruncated: Boolean): TShareEntryArray;
var
  J, Resp, Elem: TJSONObject;
  Arr: TJSONArray;
  Cmd, ErrCode, ErrMsg: string;
  I, N: Integer;
begin
  SetLength(Result, 0);
  ATruncated := False;
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_LIST);
    JsonPutStr(J, 'path', ARelPath);
    SendCtrl(J);
  finally
    J.Free;
  end;

  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('目录清单响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      ErrCode := JsonStr(Resp, 'code');
      ErrMsg := JsonStr(Resp, 'msg');
      FLastError := ErrCode + ': ' + ErrMsg;
      raise EShareClientError.Create(ErrMsg);
    end;
    if Cmd <> CMD_LIST_DATA then
      raise EShareClientError.Create('目录清单命令异常: ' + Cmd);
    ATruncated := JsonBool(Resp, 'truncated');
    Arr := nil;
    // 由 uD7Json 的 GetValue 获取数组
    if Resp.GetValue('entries') is TJSONArray then
      Arr := TJSONArray(Resp.GetValue('entries'));
    if Arr = nil then Exit;
    N := Arr.Count;
    SetLength(Result, N);
    for I := 0 to N - 1 do
    begin
      if not (Arr.Items[I] is TJSONObject) then Continue;
      Elem := TJSONObject(Arr.Items[I]);
      Result[I].Name := JsonStr(Elem, 'name');
      Result[I].RelPath := JsonStr(Elem, 'path');
      Result[I].IsDir := JsonBool(Elem, 'dir');
      Result[I].Size := JsonInt(Elem, 'size');
      Result[I].MTime := JsonStr(Elem, 'mtime');
    end;
  finally
    Resp.Free;
  end;
end;

function TShareClient.SafeLocalPath(const ALocalDir, ARelPath: string): string;
var
  Base, Clean, Full, Seg, Rest: string;
  P: Integer;
begin
  Result := '';
  Base := ExcludeTrailingPathDelimiter(ExpandFileName(ALocalDir));
  Clean := StringReplace(ARelPath, '/', '\', [rfReplaceAll]);
  if (Clean = '') or (Clean[1] = '\') or (Pos(':', Clean) > 0) then Exit;
  Rest := Clean;
  while Rest <> '' do
  begin
    P := Pos('\', Rest);
    if P > 0 then
    begin
      Seg := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, MaxInt);
    end
    else
    begin
      Seg := Rest;
      Rest := '';
    end;
    if (Seg = '') or (Seg = '.') or (Seg = '..') then Exit;
  end;
  Full := ExpandFileName(Base + '\' + Clean);
  if not SameText(Copy(Full, 1, Length(Base) + 1), Base + '\') then Exit;
  Result := Full;
end;

function TShareClient.DownloadCore(const ARelPath, ALocalDir: string;
  AProgress: TBrowseProgressProc; AData: Pointer): string;
var
  J, Resp, Hdr: TJSONObject;
  Cmd, ErrMsg, Sha, NonceB64, LocalPath, DupTarget: string;
  NonceBase, Plain: TBytes;
  Frame: TRecvFrame;
  FileSize, Done, ThrottleBytes: Int64;
  ThrottleTicks, WaitMS, LogTick, SpeedTicks: DWORD;
  SpeedBytes: Int64;
  SpeedBps: Double;
  Ok, Created, ExistingSame: Boolean;
  FS: TFileStream;
  LocalSha: string;
begin
  Result := '';
  LocalSha := '';
  FLastVerifiedSha := '';
  FHashLogTag := '';
  FHashLogPct := -1;
  FileSize := 0;
  ThrottleBytes := 0;
  ThrottleTicks := 0;
  LogTick := 0;
  SpeedTicks := GetTickCount;
  SpeedBytes := 0;
  SpeedBps := 0;
  LocalPath := SafeLocalPath(ALocalDir, ARelPath);
  if LocalPath = '' then
    raise EShareClientError.Create('非法本地保存路径');

  { V0.14：先只探测文件元数据（大小/摘要/随机数），不传输任何数据块。
    本地已有同名同内容文件时可直接跳过整文件传输，不再“先下载再丢弃”。 }
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_RETR);
    JsonPutStr(J, 'path', ARelPath);
    JsonPutInt(J, 'offset', 0);
    JsonPutBool(J, 'probe', True);
    JsonPutBool(J, 'prog', True);   // V0.17：请求服务端计算摘要时推送 HASHP 进度帧
    SendCtrl(J);
  finally
    J.Free;
  end;

  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('文件探测响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      ErrMsg := JsonStr(Resp, 'msg');
      FLastError := ErrMsg;
      raise EShareClientError.Create(ErrMsg);
    end;
    if Cmd <> CMD_RETR_OK then
      raise EShareClientError.Create('文件探测响应异常: ' + Cmd);
    FileSize := JsonInt(Resp, 'size');
    Sha := JsonStr(Resp, 'sha256');
    NonceB64 := JsonStr(Resp, 'nonce');
  finally
    Resp.Free;
  end;

  { 探测响应之后服务端会立即补发一个 RETR_END（不含数据块），必须先消费掉 }
  Frame := ReadFrame(FIO, 120000);
  Hdr := Frame.Header;
  try
    if Hdr = nil then
      raise EShareClientError.Create('文件探测未正常结束: ' + ARelPath);
    Cmd := FrameCmd(Frame);
    if Cmd <> CMD_RETR_END then
      raise EShareClientError.Create('文件探测响应异常: ' + Cmd);
    if not SameText(JsonStr(Hdr, 'sha256'), Sha) then
      raise EShareClientError.Create('服务端探测摘要不一致');
  finally
    SetLength(Frame.Payload, 0);
    Hdr.Free;
  end;

  { 与常规接收端一致的接收重名策略。
    同名同内容：本地摘要校验通过后直接跳过，不再向共享方拉取数据块；
    同名不同内容：自动另存为「名称 (1).扩展名」，绝不覆盖。 }
  DupTarget := ResolveRecvDuplicate(LocalPath, Sha, FileSize, ExistingSame);
  if ExistingSame then
  begin
    // V0.17：同名跳过前的本地摘要校验同样带进度与日志，大文件不再“无反馈卡死”
    LocalSha := HashLocalWithProgress(LocalPath, ARelPath,
      '重名同内容：已有文件本地 SHA-256 校验', FileSize);
    if not SameText(LocalSha, Sha) then
      raise EShareClientError.Create('本地同名文件校验失败: ' + ARelPath);
    FLastVerifiedSha := LocalSha;
    SetRecvDupNotice(Format('最近重名处理：%s 与已有文件同名同内容，已跳过重传并保留原文件。',
      [ARelPath]));
    Log('META', '重名同内容', ARelPath, FileSize, Sha,
      '检测到重名且内容一致，已跳过整文件传输（零数据块），本地文件 SHA-256 校验通过、原文件保留');
    if Assigned(AProgress) then AProgress(ARelPath, FileSize, FileSize, AData);
    Result := LocalPath;
    Exit;
  end;
  if DupTarget <> LocalPath then
  begin
    LocalPath := DupTarget;
    SetRecvDupNotice(Format('最近重名处理：%s 已自动另存为 %s（原文件保留未覆盖）。',
      [ARelPath, ExtractFileName(DupTarget)]));
    Log('META', '重名自动改名', ARelPath, FileSize, Sha,
      Format('目标已存在同名不同内容文件，自动改名为 "%s" 保存，原文件保留未覆盖',
        [ExtractFileName(DupTarget)]), llWarn);
  end;

  { 真正开始下载：重新发起不带 probe 的 RETR 请求 }
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_RETR);
    JsonPutStr(J, 'path', ARelPath);
    JsonPutInt(J, 'offset', 0);
    JsonPutBool(J, 'prog', True);
    SendCtrl(J);
  finally
    J.Free;
  end;
  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('文件响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      ErrMsg := JsonStr(Resp, 'msg');
      FLastError := ErrMsg;
      raise EShareClientError.Create(ErrMsg);
    end;
    if Cmd <> CMD_RETR_OK then
      raise EShareClientError.Create('文件响应异常: ' + Cmd);
    if JsonInt(Resp, 'size') <> FileSize then
      raise EShareClientError.Create('文件在探测后发生变化: ' + ARelPath);
    NonceB64 := JsonStr(Resp, 'nonce');
  finally
    Resp.Free;
  end;
  NonceBase := BytesFromBase64(NonceB64);

  Created := False;
  FS := nil;
  try
    ForceDirectories(ExtractFilePath(LocalPath));
    FS := TFileStream.Create(LocalPath, fmCreate);
    Created := True;
    try
      Done := 0;
      Ok := False;
      while True do
      begin
        CheckCancelled;
        Frame := ReadFrame(FIO, 300000);
        Hdr := Frame.Header;
        if Hdr = nil then
        begin
          SetLength(Frame.Payload, 0);
          Break;
        end;
        try
          Cmd := FrameCmd(Frame);
          if (Cmd = CMD_CHUNK) and (Frame.Kind = fkData) then
          begin
            if not FKey.DecryptChunk(Frame.Payload,
                 JsonInt(Hdr, 'offset'), NonceBase, Plain) then
              raise EShareClientError.Create('AES-GCM 认证标签校验失败: ' + ARelPath);
            CheckCancelled;
            if (FS <> nil) and (Length(Plain) > 0) then
              FS.WriteBuffer(Plain[0], Length(Plain));
            Inc(Done, Length(Plain));
            { 遵守基础设置「带宽限制」：共享接收与常规接收使用同一 RecvLimitKB }
            WaitMS := 0;
            if GSettings.RecvLimitKB > 0 then
            begin
              if ThrottleTicks = 0 then
              begin
                ThrottleTicks := GetTickCount;
                ThrottleBytes := 0;
              end;
              Inc(ThrottleBytes, Length(Plain));
              if ThrottleBytes >= Int64(GSettings.RecvLimitKB) * 1024 div 5 then
              begin
                WaitMS := Round(ThrottleBytes * 1000.0 / (GSettings.RecvLimitKB * 1024.0));
                if WaitMS > 0 then Sleep(WaitMS);
                ThrottleTicks := GetTickCount;
                ThrottleBytes := 0;
              end;
            end;
            { V0.17：实时进度日志降频为最多 1 秒一条（原 250ms 一条，1.9GB 单文件产生 350+ 行日志风暴）；
              含块偏移/大小/进度/速率/限速等待/加密认证 }
            if (GetTickCount - LogTick >= 1000) or (Done >= FileSize) then
            begin
              LogTick := GetTickCount;
              if GetTickCount > SpeedTicks then
              begin
                SpeedBps := (Done - SpeedBytes) * 1000.0 / (GetTickCount - SpeedTicks);
                SpeedBytes := Done;
                SpeedTicks := GetTickCount;
              end;
              Log('RETRP', '传输中', ARelPath, Done, '',
                Format('块偏移=%d 本块=%d 已收/总量=%s/%s 进度=%.1f%% 限速=%dKB/s 限速等待=%dms 加密=AES-256-GCM 逐块认证=通过 重试=%d 分块=%dKB',
                  [JsonInt(Hdr, 'offset'), Length(Plain), FormatBytes(Done),
                   FormatBytes(FileSize), Done * 100.0 / MaxI64(1, FileSize),
                   GSettings.RecvLimitKB, WaitMS, GSettings.RetryCount,
                   GSettings.ChunkSize div 1024]), llInfo,
                Format('%.1f%%', [Done * 100.0 / MaxI64(1, FileSize)]),
                FormatSpeed(SpeedBps));
            end;
            if Assigned(AProgress) then AProgress(ARelPath, Done, FileSize, AData);
          end
          else if Cmd = CMD_RETR_END then
          begin
            if Done <> FileSize then
              raise EShareClientError.Create('文件长度不一致: ' + ARelPath);
            if not SameText(JsonStr(Hdr, 'sha256'), Sha) then
              raise EShareClientError.Create('服务端终验摘要不一致');
            Ok := True;
            Break;
          end
          else if Cmd = CMD_SHARE_ERROR then
            raise EShareClientError.Create(JsonStr(Hdr, 'msg', '服务端错误'));
        finally
          SetLength(Frame.Payload, 0);
          SetLength(Plain, 0);
          Hdr.Free;
        end;
      end;
      if not Ok then
        raise EShareClientError.Create('文件传输提前中断: ' + ARelPath);
    finally
      FS.Free;
    end;
    // V0.17：整文件终验改为带进度回调（每约 0.7s 回调一次，界面/日志显示“校验中 xx%”）
    LocalSha := HashLocalWithProgress(LocalPath, ARelPath,
      '下载完成：本地 SHA-256 终验', FileSize);
    if not SameText(LocalSha, Sha) then
    begin
      { 只删除本次自己创建的目标，绝不删除用户已有同名文件 }
      DeleteFile(PChar(LocalPath));
      Created := False;
      raise EShareClientError.Create('SHA-256 整文件终验失败: ' + ARelPath);
    end;
    Result := LocalPath;
    FLastVerifiedSha := LocalSha;
    Created := False;
  except
    if Created then DeleteFile(PChar(LocalPath));
    raise;
  end;
end;

function TShareClient.UploadCore(const ARelPath, ALocalFile, ASha: string;
  AProgress: TBrowseProgressProc; AData: Pointer): string;
var
  LogTick: DWORD;
  J, Resp, Hdr: TJSONObject;
  Cmd, Sha, NonceB64: string;
  NonceBase, Plain, Cipher: TBytes;
  FS: TFileStream;
  Size, Done, Offset: Int64;
  ToRead, N, ChunkSize: Integer;
  ThrottleBytes: Int64;
  ThrottleTicks, WaitMS: DWORD;
begin
  Result := '';
  FHashLogTag := '';
  FHashLogPct := -1;
  ChunkSize := SHARE_CHUNK_SIZE;
  if FKey = nil then raise EShareClientError.Create('尚未连接共享会话');
  if not FileExists(ALocalFile) then
    raise EShareClientError.Create('本地文件不存在: ' + ALocalFile);

  FS := TFileStream.Create(ALocalFile, fmOpenRead or fmShareDenyWrite);
  try
    Size := FS.Size;
  finally
    FS.Free;
  end;
  // V0.17：摘要由 Upload 入口统一计算（带进度回调）后传入，不再在重试时重复整文件哈希
  Sha := ASha;
  { V0.16：改为会话内单调递增的 4 字节文件序号作为 nonce 前缀（不再用 4 字节随机数），
    同一会话密钥下每个文件 nonce 前缀唯一，避免约 2^16 个文件后随机碰撞导致 GCM 复用。 }
  Inc(FNonceSeq);
  SetLength(NonceBase, 4);
  NonceBase[0] := Byte((FNonceSeq shr 24) and $FF);
  NonceBase[1] := Byte((FNonceSeq shr 16) and $FF);
  NonceBase[2] := Byte((FNonceSeq shr 8) and $FF);
  NonceBase[3] := Byte(FNonceSeq and $FF);
  NonceB64 := Base64FromBytes(NonceBase);

  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_STOR);
    JsonPutStr(J, 'path', ARelPath);
    JsonPutInt(J, 'size', Size);
    JsonPutStr(J, 'sha256', Sha);
    JsonPutStr(J, 'nonce', NonceB64);
    JsonPutBool(J, 'prog', True);   // V0.17：服务端落盘校验时推送 HASHP 进度帧
    SendCtrl(J);
  finally
    J.Free;
  end;

  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('上传响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享方拒绝上传');
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_STOR_READY then
      raise EShareClientError.Create('上传响应异常: ' + Cmd);
    ChunkSize := Integer(JsonInt(Resp, 'chunkSize', SHARE_CHUNK_SIZE));
  finally
    Resp.Free;
  end;
  if (ChunkSize < 16384) or (ChunkSize > 4 * 1024 * 1024) then
    ChunkSize := SHARE_CHUNK_SIZE;

  ThrottleBytes := 0;
  ThrottleTicks := 0;
  LogTick := 0;
  FS := TFileStream.Create(ALocalFile, fmOpenRead or fmShareDenyWrite);
  try
    Done := 0;
    while FS.Position < FS.Size do
    begin
      CheckCancelled;
      ToRead := ChunkSize;
      if FS.Position + ToRead > FS.Size then
        ToRead := Integer(FS.Size - FS.Position);
      SetLength(Plain, ToRead);
      N := FS.Read(Plain[0], ToRead);
      if N <= 0 then Break;
      SetLength(Plain, N);
      Offset := Done;
      Cipher := FKey.EncryptChunk(Plain, Offset, NonceBase);
      Hdr := JsonNew;
      try
        JsonPutStr(Hdr, 'cmd', CMD_CHUNK);
        JsonPutStr(Hdr, 'path', ARelPath);
        JsonPutInt(Hdr, 'offset', Offset);
        JsonPutInt(Hdr, 'plainLen', N);
        WriteDataFrame(FIO, Hdr, Cipher);
      finally
        Hdr.Free;
      end;
      Inc(Done, N);
      { 遵守基础设置「带宽限制」：共享上传同样受 SendLimitKB 约束 }
      WaitMS := 0;
      if GSettings.SendLimitKB > 0 then
      begin
        if ThrottleTicks = 0 then
        begin
          ThrottleTicks := GetTickCount;
          ThrottleBytes := 0;
        end;
        Inc(ThrottleBytes, N);
        if ThrottleBytes >= Int64(GSettings.SendLimitKB) * 1024 div 5 then
        begin
          WaitMS := Round(ThrottleBytes * 1000.0 / (GSettings.SendLimitKB * 1024.0));
          if WaitMS > 0 then Sleep(WaitMS);
          ThrottleTicks := GetTickCount;
          ThrottleBytes := 0;
        end;
      end;
      { V0.17：上传进度日志同样降频为最多 1 秒一条 }
      if (GetTickCount - LogTick >= 1000) or (Done >= Size) then
      begin
        LogTick := GetTickCount;
        Log('STORP', '传输中', ARelPath, Done, '',
          Format('块偏移=%d 本块=%d 已发/总量=%s/%s 进度=%.1f%% 发送限速=%dKB/s 限速等待=%dms 加密=AES-256-GCM 分块=%dKB 重试=%d',
            [Offset, N, FormatBytes(Done), FormatBytes(Size),
             Done * 100.0 / MaxI64(1, Size), GSettings.SendLimitKB, WaitMS,
             ChunkSize div 1024, GSettings.RetryCount]), llInfo,
          Format('%.1f%%', [Done * 100.0 / MaxI64(1, Size)]), '');
      end;
      if Assigned(AProgress) then AProgress(ARelPath, Done, Size, AData);
    end;
  finally
    FS.Free;
  end;

  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_STOR_END);
    JsonPutStr(J, 'path', ARelPath);
    JsonPutInt(J, 'size', Size);
    JsonPutStr(J, 'sha256', Sha);
    SendCtrl(J);
  finally
    J.Free;
  end;

  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('上传完成响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享方拒绝上传');
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_STOR_OK then
      raise EShareClientError.Create('上传完成响应异常: ' + Cmd);
  finally
    Resp.Free;
  end;
  Result := ARelPath;
end;

procedure TShareClient.MkDirCore(const ARelPath: string);
var
  J, Resp: TJSONObject;
  Cmd: string;
begin
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_MKDIR);
    JsonPutStr(J, 'path', ARelPath);
    SendCtrl(J);
  finally
    J.Free;
  end;
  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('新建目录响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享方拒绝新建目录');
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_MKDIR_OK then
      raise EShareClientError.Create('新建目录响应异常: ' + Cmd);
  finally
    Resp.Free;
  end;
end;

procedure TShareClient.DeletePathCore(const ARelPath: string);
var
  J, Resp: TJSONObject;
  Cmd: string;
begin
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_DELE);
    JsonPutStr(J, 'path', ARelPath);
    SendCtrl(J);
  finally
    J.Free;
  end;
  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('删除响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享方拒绝删除');
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_DELE_OK then
      raise EShareClientError.Create('删除响应异常: ' + Cmd);
  finally
    Resp.Free;
  end;
end;


function TShareClient.RenameCore(const ARelPath, ANewName: string): string;
var
  J, Resp: TJSONObject;
  Cmd: string;
begin
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_REN);
    JsonPutStr(J, 'path', ARelPath);
    JsonPutStr(J, 'name', ANewName);
    SendCtrl(J);
  finally
    J.Free;
  end;
  Resp := ReadCtrl(120000, Cmd);
  if Resp = nil then raise EShareClientError.Create('重命名响应为空');
  try
    if Cmd = CMD_SHARE_ERROR then
    begin
      FLastError := JsonStr(Resp, 'msg', '共享方拒绝重命名');
      raise EShareClientError.Create(FLastError);
    end;
    if Cmd <> CMD_REN_OK then
      raise EShareClientError.Create('重命名响应异常: ' + Cmd);
    Result := JsonStr(Resp, 'newpath', ARelPath);
  finally
    Resp.Free;
  end;
end;

procedure TShareClient.Log(const AEvent, AResult, AFile: string; ASize: Int64;
  const ASha, ADetail: string; ALevel: TLogLevel;
  const AProgress, ASpeed: string);
var
  R: TLogRec;
begin
  FillChar(R, SizeOf(R), 0);
  R.Time := Now;
  R.Level := ALevel;
  R.Protocol := 'SHAREC';
  R.Event := AEvent;
  R.Result := AResult;
  R.FileName := AFile;
  R.Size := ASize;
  R.Sha256 := ASha;
  if (AEvent = 'RETR') or (AEvent = 'STOR') then
    R.Encrypted := '是'
  else
    R.Encrypted := '';
  if AProgress <> '' then R.Progress := AProgress else R.Progress := '100.0%';
  R.ServerPath := FHost + ':' + IntToStr(FPort);
  R.Speed := ASpeed;
  R.Detail := ADetail;
  LogWrite(R);
end;

function CnYesNo(ABool: Boolean): string;
begin
  if ABool then Result := '是' else Result := '否';
end;

procedure TShareClient.Connect;
begin
  Log('CONNECT', '连接中', '', 0, '',
    Format('正在连接共享方 %s:%d（SHA-256 挑战应答认证 + AES-256-GCM 分块加密）',
      [FHost, FPort]));
  try
    ConnectCore;
    Log('AUTH', '成功', '', 0, '',
      Format('已连接共享方 %s:%d：共享根=%s 权限位=%d（%s）',
        [FHost, FPort, FRootName, FPerms, SharePermsText(FPerms)]));
  except
    on E: Exception do
    begin
      Log('CONNECT', '失败', '', 0, '',
        Format('连接或认证共享方 %s:%d 失败：%s', [FHost, FPort, E.Message]), llError);
      raise;
    end;
  end;
end;

function TShareClient.List(const ARelPath: string;
  out ATruncated: Boolean): TShareEntryArray;
var
  I, DirN, FileN: Integer;
  Total: Int64;
begin
  try
    Result := ListCore(ARelPath, ATruncated);
  except
    on E: Exception do
    begin
      Log('LIST', '失败', ARelPath, 0, '',
        Format('列出共享目录 "%s" 失败：%s', [ARelPath, E.Message]), llWarn);
      raise;
    end;
  end;
  DirN := 0;
  FileN := 0;
  Total := 0;
  for I := 0 to High(Result) do
    if Result[I].IsDir then
      Inc(DirN)
    else
    begin
      Inc(FileN);
      Inc(Total, Result[I].Size);
    end;
  Log('LIST', '成功', ARelPath, Total, '',
    Format('列出共享目录 "%s"：条目=%d（目录 %d / 文件 %d）文件合计=%s 截断=%s',
      [ARelPath, Length(Result), DirN, FileN, FormatBytes(Total),
       CnYesNo(ATruncated)]));
end;

function TShareClient.Download(const ARelPath, ALocalDir: string;
  AProgress: TBrowseProgressProc; AData: Pointer): string;
var
  T0: DWORD;
  Sz: Int64;
  Sha: string;
  Attempt: Integer;
begin
  T0 := GetTickCount;
  FLastVerifiedSha := '';
  Log('RETR', '开始', ARelPath, 0, '',
    Format('开始下载 "%s" 到本地目录 "%s"（AES-256-GCM 分块解密 + SHA-256 终验）',
      [ARelPath, ALocalDir]));
  try
    Attempt := 0;
    while True do
    begin
      Inc(Attempt);
      try
        // V0.16：若上一次失败后连接已被丢弃，先重建共享会话（重新 AUTH + 派生会话密钥）
        if (FIO = nil) or (not FIO.Connected) then
        begin
          DisconnectCore;
          Connect;
        end;
        Result := DownloadCore(ARelPath, ALocalDir, AProgress, AData);
        Break;
      except
        on E: EShareCancelled do raise;
        on E: Exception do
        begin
          { V0.16：失败后必须重建会话。旧实现直接在原连接上重试：GCM 校验失败时
            服务端仍在继续发送该文件剩余数据块，下一次 RETR 读到的是上一文件的残留
            数据帧，必然报“期望控制帧，收到数据帧”，重试永远不可能成功。 }
          DisconnectCore;
          if Attempt > GSettings.RetryCount then
          begin
            Log('RETR', '失败', ARelPath, 0, '',
              Format('按设置重试 %d 次后仍失败：%s', [GSettings.RetryCount, E.Message]), llError);
            raise;
          end;
          Log('RETR', '重试', ARelPath, 0, '',
            Format('第 %d 次尝试失败，重建共享会话后重试（共 %d 次）：%s',
              [Attempt, GSettings.RetryCount, E.Message]), llWarn);
          Sleep(300);
        end;
      end;
    end;
    // V0.17：复用 DownloadCore 内已完成的终验摘要，不再在出口重复整文件哈希
    // （旧实现：DownloadCore 终验一次 + 此处再整文件算一次，2GB 文件白读两遍磁盘且无进度）
    Sz := 0;
    Sha := '';
    if FileExists(Result) then
    begin
      Sz := TFile.GetSize(Result);
      if FLastVerifiedSha <> '' then
        Sha := FLastVerifiedSha
      else
        Sha := HashLocalWithProgress(Result, ARelPath,
          '下载完成：本地 SHA-256 终验', Sz);
    end;
    FLastVerifiedSha := '';
    Log('VERIFY', '一致', ARelPath, Sz, Sha,
      Format('SHA-256 终验一致（本地重算=服务端声明=%s）；AES-GCM 每块认证标签通过；限速=%dKB/s；分块=%dKB；本地保存=%s',
        [Sha, GSettings.RecvLimitKB, GSettings.ChunkSize div 1024, Result]));
    Log('RETR', '成功', ARelPath, Sz, Sha,
      Format('下载完成 本地文件="%s" 大小=%s 耗时=%d ms 平均速率=%s SHA-256 终验一致',
        [Result, FormatBytes(Sz), GetTickCount - T0,
         FormatSpeed(Sz * 1000.0 / (GetTickCount - T0 + 1))]));
  except
    on E: Exception do
    begin
      Log('RETR', '失败', ARelPath, 0, '',
        Format('下载 "%s" 失败（本地目录=%s）：%s', [ARelPath, ALocalDir, E.Message]),
        llError);
      raise;
    end;
  end;
end;

function TShareClient.Upload(const ARelPath, ALocalFile: string;
  AProgress: TBrowseProgressProc; AData: Pointer): string;
var
  T0: DWORD;
  Sz: Int64;
  Sha: string;
  Attempt: Integer;
begin
  T0 := GetTickCount;
  Sz := 0;
  Sha := '';
  if FileExists(ALocalFile) then
  begin
    Sz := TFile.GetSize(ALocalFile);
    // V0.17：上传前整文件哈希带进度回调+VERIFY 日志（大文件不再无反馈卡死），重试时复用
    Sha := HashLocalWithProgress(ALocalFile, ARelPath,
      '上传前：本地 SHA-256 计算', Sz);
  end;
  Log('STOR', '开始', ARelPath, Sz, Sha,
    Format('开始上传本地文件 "%s" 到共享路径 "%s"（大小=%s，AES-256-GCM 分块加密）',
      [ALocalFile, ARelPath, FormatBytes(Sz)]));
  try
    Attempt := 0;
    while True do
    begin
      Inc(Attempt);
      try
        Result := UploadCore(ARelPath, ALocalFile, Sha, AProgress, AData);
        Break;
      except
        on E: EShareCancelled do raise;
        on E: Exception do
        begin
          if Attempt > GSettings.RetryCount then
          begin
            Log('STOR', '失败', ARelPath, Sz, Sha,
              Format('按设置重试 %d 次后仍失败：%s', [GSettings.RetryCount, E.Message]), llError);
            raise;
          end;
          Log('STOR', '重试', ARelPath, Sz, Sha,
            Format('第 %d 次尝试失败，按「网络与传输」重试次数(%d)自动重试：%s',
              [Attempt, GSettings.RetryCount, E.Message]), llWarn);
          Sleep(200);
        end;
      end;
    end;
    // V0.14：复用入口处已计算的 Sz/Sha，不再为 VERIFY 日志重复整文件哈希
    Log('VERIFY', '一致', ARelPath, Sz, Sha,
      Format('服务端 SHA-256 终验一致（%s）；AES-GCM 每块认证标签通过；限速=%dKB/s',
        [Sha, GSettings.SendLimitKB]));
    Log('STOR', '成功', ARelPath, Sz, Sha,
      Format('上传完成 本地文件="%s" 远端路径="%s" 大小=%s 耗时=%d ms 平均速率=%s',
        [ALocalFile, ARelPath, FormatBytes(Sz), GetTickCount - T0,
         FormatSpeed(Sz * 1000.0 / (GetTickCount - T0 + 1))]));
  except
    on E: Exception do
    begin
      Log('STOR', '失败', ARelPath, Sz, Sha,
        Format('上传 "%s" 失败：%s', [ALocalFile, E.Message]), llError);
      raise;
    end;
  end;
end;

procedure TShareClient.MkDir(const ARelPath: string);
begin
  try
    MkDirCore(ARelPath);
    Log('MKDIR', '成功', ARelPath, 0, '',
      Format('已在共享方新建目录 "%s"', [ARelPath]));
  except
    on E: Exception do
    begin
      Log('MKDIR', '失败', ARelPath, 0, '',
        Format('在共享方新建目录 "%s" 失败：%s', [ARelPath, E.Message]), llWarn);
      raise;
    end;
  end;
end;

procedure TShareClient.DeletePath(const ARelPath: string);
begin
  try
    DeletePathCore(ARelPath);
    Log('DELE', '成功', ARelPath, 0, '',
      Format('已删除共享方路径 "%s"', [ARelPath]));
  except
    on E: Exception do
    begin
      Log('DELE', '失败', ARelPath, 0, '',
        Format('删除共享方路径 "%s" 失败：%s', [ARelPath, E.Message]), llWarn);
      raise;
    end;
  end;
end;

function TShareClient.Rename(const ARelPath, ANewName: string): string;
begin
  Log('REN', '开始', ARelPath, 0, '',
    Format('请求重命名共享方路径 "%s" -> "%s"', [ARelPath, ANewName]));
  try
    Result := RenameCore(ARelPath, ANewName);
    Log('REN', '成功', ARelPath, 0, '',
      Format('已重命名共享方路径 "%s" -> "%s"', [ARelPath, Result]));
  except
    on E: Exception do
    begin
      Log('REN', '失败', ARelPath, 0, '',
        Format('重命名共享方路径 "%s" 失败：%s', [ARelPath, E.Message]), llWarn);
      raise;
    end;
  end;
end;

end.
