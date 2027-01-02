unit uLog;

{ ******************************************************************************
  日志模块（V0.13）
  - 15 字段结构化日志记录（时间/级别/事件/文件/大小/SHA-256/加密/协议/会话/
    进度/结果/服务端路径/客户端路径/速度/详情）
  - 双通道输出：内存环形缓冲（供主窗体"运行日志"页签实时拉取，无锁竞争开销）
    + 按天分文件 CSV 落盘（logs\transfer_YYYYMMDD.csv，UTF-8 BOM，Excel 可直接打开）
  - 线程安全：LogWrite 可被任意工作线程（发送线程/Indy 服务线程）调用；
    内存环与 CSV 文件分锁，文件写入不阻塞界面读取。
  - V0.13：CSV 文件句柄按天复用（不再每条日志反复 open/seek/close），提升实时性。
  ****************************************************************************** }

interface

uses
  SysUtils, Classes, SyncObjs, uModels;

type
  TLogLevel = (llInfo, llWarn, llError);

  TLogRec = record
    Time: TDateTime;      // 时间
    Level: TLogLevel;     // 级别
    Seq: Int64;           // 单调递增序号（供界面增量刷新判定）
    Protocol: string;    // 协议：LANTCP / WEB-HTTP
    Event: string;       // 事件：HELLO/META/DATA/DONE/上传/下载…
    Result: string;      // 结果：成功/失败/跳过/…
    FileName: string;    // 文件/文件夹名
    Size: Int64;          // 大小（字节）
    Sha256: string;      // 整文件 SHA-256
    Encrypted: string;   // 加密传输状态：是/否
    SessionId: string;   // 会话 ID
    Progress: string;    // 进度：xx% (已传/总量)
    ServerPath: string;  // 服务端路径
    ClientPath: string;  // 客户端路径
    Speed: string;       // 速度文本
    Detail: string;      // 详情（错误信息等）
  end;

  TLogRecArray = array of TLogRec;

function LogLevelText(ALevel: TLogLevel): string;
procedure LogWrite(const R: TLogRec);
procedure LogSimple(const AEvent, AResult, ADetail: string;
  ALevel: TLogLevel = llInfo);
function LogCsvLine(const R: TLogRec): string;
function LogSnapshot(ACount: Integer): TLogRecArray;
function LogSeq: Int64;   // 当前日志序号：数值变化即代表有新日志

implementation

uses
  uD7Compat;

const
  LOG_RING = 400; // 内存环形缓冲条数

var
  Lock: TCriticalSection = nil;          // 保护内存环与序号（持有时间极短）
  FileLock: TCriticalSection = nil;      // 保护 CSV 文件写入（独立于内存环）
  FRing: array[0..LOG_RING - 1] of TLogRec;
  FRingHead: Integer = 0;   // 下一个写入位置
  FRingCount: Integer = 0;  // 有效条数
  FSeq: Int64 = 0;          // 日志自增序号
  FCsvStream: TFileStream = nil;
  FCsvDate: string = '';
  FCsvPath: string = '';

function LogLevelText(ALevel: TLogLevel): string;
begin
  case ALevel of
    llInfo: Result := '信息';
    llWarn: Result := '警告';
  else
    Result := '错误';
  end;
end;

function CsvCell(const S: string): string;
begin
  Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

function LogCsvLine(const R: TLogRec): string;
begin
  Result :=
    CsvCell(FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', R.Time)) + ',' +
    CsvCell(LogLevelText(R.Level)) + ',' +
    CsvCell(R.Event) + ',' +
    CsvCell(R.FileName) + ',' +
    IntToStr(R.Size) + ',' +
    CsvCell(R.Sha256) + ',' +
    CsvCell(R.Encrypted) + ',' +
    CsvCell(R.Protocol) + ',' +
    CsvCell(R.SessionId) + ',' +
    CsvCell(R.Progress) + ',' +
    CsvCell(R.Result) + ',' +
    CsvCell(R.ServerPath) + ',' +
    CsvCell(R.ClientPath) + ',' +
    CsvCell(R.Speed) + ',' +
    CsvCell(R.Detail);
end;

procedure LogSimple(const AEvent, AResult, ADetail: string;
  ALevel: TLogLevel);
var
  R: TLogRec;
begin
  FillChar(R, SizeOf(R), 0);
  R.Time := Now;
  R.Level := ALevel;
  R.Protocol := 'LOCAL';
  R.Event := AEvent;
  R.Result := AResult;
  R.Detail := ADetail;
  LogWrite(R);
end;

procedure WriteUtf8(AFs: TStream; const S: string);
var
  U: UTF8String;
begin
  U := UTF8Encode(WideString(S));
  if Length(U) > 0 then AFs.WriteBuffer(U[1], Length(U));
end;

procedure WriteCsvHeader(AFs: TStream);
const
  BOM: array[0..2] of Byte = ($EF, $BB, $BF);
begin
  // V0.13：CSV 统一 UTF-8（带 BOM），中文用 Excel/WPS 直接打开不乱码
  AFs.WriteBuffer(BOM, 3);
  WriteUtf8(AFs, '"时间","级别","事件","文件/文件夹名","大小(字节)","SHA-256",' +
    '"加密传输","协议","会话","进度","结果","服务端路径","客户端路径","速度","详情"' + #13#10);
end;

procedure WriteCsvRecord(AFs: TStream; const R: TLogRec);
begin
  WriteUtf8(AFs, LogCsvLine(R) + #13#10);
end;

procedure LogWrite(const R: TLogRec);
var
  Rec: TLogRec;
  DayStr, Path: string;
begin
  // 1) 内存环 + 序号：持锁时间极短，界面线程 LogSnapshot 不会被磁盘 I/O 阻塞
  Lock.Enter;
  try
    Inc(FSeq);
    Rec := R;
    Rec.Seq := FSeq;
    FRing[FRingHead] := Rec;
    FRingHead := (FRingHead + 1) mod LOG_RING;
    if FRingCount < LOG_RING then Inc(FRingCount);
  finally
    Lock.Leave;
  end;

  // 2) 按天 CSV 落盘：复用已打开的流，避免每条日志反复 open/close
  try
    FileLock.Enter;
    try
      try
        DayStr := FormatDateTime('yyyymmdd', Rec.Time);
        Path := TPath.Combine(GSettings.LogDir, 'transfer_' + DayStr + '.csv');
        if (FCsvStream = nil) or (FCsvDate <> DayStr) or (FCsvPath <> Path) then
        begin
          FreeAndNil(FCsvStream);
          FCsvDate := DayStr;
          FCsvPath := Path;
          ForceDirectories(GSettings.LogDir);
          if TFile.Exists(Path) then
            FCsvStream := TFileStream.Create(Path, fmOpenReadWrite or fmShareDenyNone)
          else
            FCsvStream := TFileStream.Create(Path, fmCreate);
          FCsvStream.Seek(0, soFromEnd);
          if FCsvStream.Size = 0 then
            WriteCsvHeader(FCsvStream);
        end;
        WriteCsvRecord(FCsvStream, Rec);
      except
        // 落盘失败不影响传输主流程（内存环仍保留记录）；关闭句柄以便下次重试
        FreeAndNil(FCsvStream);
        FCsvDate := '';
        FCsvPath := '';
      end;
    finally
      FileLock.Leave;
    end;
  except
  end;
end;

function LogSnapshot(ACount: Integer): TLogRecArray;
var
  N, I, Back: Integer;
begin
  Lock.Enter;
  try
    if ACount > FRingCount then ACount := FRingCount;
    SetLength(Result, ACount);
    N := 0;
    for I := 0 to ACount - 1 do
    begin
      Back := I; // I=0 为最新
      Result[N] := FRing[(FRingHead - 1 - Back + LOG_RING * 2) mod LOG_RING];
      Inc(N);
    end;
    SetLength(Result, N);
  finally
    Lock.Leave;
  end;
end;

function LogSeq: Int64;
begin
  Lock.Enter;
  try
    Result := FSeq;
  finally
    Lock.Leave;
  end;
end;

initialization
  Lock := TCriticalSection.Create;
  FileLock := TCriticalSection.Create;

finalization
  FreeAndNil(FCsvStream);
  FileLock.Free;
  Lock.Free;

end.
