unit uModels;

{ 数据模型与全局共享状态
  - 发送任务项（TSendItem）
  - 接收会话（TRecvSession）
  - 应用设置（TAppSettings，INI 持久化）
  - 线程安全快照容器，供主线程 TTimer 轮询刷新 UI（避免跨线程操作控件）
}

interface

uses
  SysUtils, Classes, Contnrs, SyncObjs, IniFiles,
  uD7Compat, uProtocol;

const
  { 版本与协议常量 }
  APP_NAME       = '网驿 . 局域网高速加密传输工具';
  APP_VERSION    = 'V0.18';
  PROTO_VERSION  = '1.0';
  DEF_TCP_PORT   = 7878;   // 原生 TCP 协议端口
  DEF_WEB_PORT   = 8090;   // 网页桥接端口（HTTP）
  DEF_SHARE_PORT = 7879;   // 共享会话端口（方案 B）

  // 方案 B 共享会话权限位（GSettings.SharePerms）
  SHARE_PERM_DOWNLOAD  = 1;    // 浏览与下载（只读，基础权限）
  SHARE_PERM_UPLOAD    = 2;    // 上传新文件
  SHARE_PERM_OVERWRITE = 4;    // 覆盖已有文件（需同时具备上传权限）
  SHARE_PERM_MKDIR     = 8;    // 新建文件夹
  SHARE_PERM_DELETE    = 16;   // 删除文件/目录（含非空目录递归删除）
  SHARE_PERM_RENAME    = 32;   // 重命名文件/目录
  DEF_CHUNK_SIZE = 1024 * 1024; // 1MB 分块：吞吐 / 内存折中
  DEF_RETRY      = 2;      // 单文件失败自动重试次数
  SPEED_WINDOW   = 8;      // 速度滑动窗口采样数
  MAX_HOST_HISTORY = 12;   // 发送端地址历史条数上限

type
  TItemState = (
    istPending,    // 排队等待
    istSending,    // 传输中
    istPaused,     // 已暂停
    istDone,       // 成功
    istFailed,     // 失败（可重试）
    istSkipped,    // 已跳过
    istVerifying,  // 已收完，正在做 SHA-256 终验（V0.4）
    istInterrupted // 传输中断，等待续传（区别于失败/校验中）
  );

  TSendItem = class
  public
    SourcePath: string;       // 客户端（发送端）完整路径
    RelPath: string;          // 相对路径（保留文件夹结构）
    DisplayName: string;      // 文件/文件夹显示名
    IsDir: Boolean;           // True=目录条目（只建目录，不传数据）
    Size: Int64;              // 字节数（目录恒为 0）
    Sha256: string;           // 小写十六进制（发送前计算）
    State: TItemState;
    BytesDone: Int64;         // 已发送字节数
    Verifying: Boolean;       // 已发完，正等待对端 SHA-256 终验（V0.4）
    Hashing: Boolean;         // 续传前在本地计算已有数据 SHA-256（V0.4）
    VerifyDone: Int64;        // 对端已校验字节数（来自 VERIFY 帧）
    VerifyPct: Integer;       // 对端校验百分比 0..100（来自 VERIFY 帧）
    SpeedBps: Double;         // 最近速度 B/s
    ErrorMsg: string;         // 失败原因
    Retried: Integer;         // 已重试次数
    StartTime: TDateTime;
    EndTime: TDateTime;
    SessionId: string;        // 所属会话
    RunSeq: Int64;            // 所属发送批次序号（进度只统计当前批次，避免旧任务干扰）
    Encrypted: Boolean;       // 本次是否加密
    SpeedSamples: array[0..SPEED_WINDOW-1] of Double; // 滑动窗口
    SamplePos: Integer;
    SampleCount: Integer;
    LastSampleTicks: Cardinal;
    LastSampleBytes: Int64;
    constructor Create(const AFullPath, ARelPath: string; AIsDir: Boolean = False);
    procedure AddSpeedSample;                  // 由发送线程按块调用
    function ProgressPct: Double;
    function SpeedText: string;
  end;

  TRecvSession = class
  public
    SessionId: string;
    Peer: string;              // 对端 IP:port
    CurrentFile: string;       // 当前接收文件相对路径
    TotalBytes: Int64;
    DoneBytes: Int64;
    Encrypted: Boolean;
    Active: Boolean;
    LastUpdate: TDateTime;
    LastError: string;
    { V1.2：接收列表增强 -- 速度、累计进度、条目计数 }
    SpeedBps: Double;         // 最近速度 B/s（接收线程按 300ms 采样）
    GrandTotal: Int64;        // 本会话全部文件字节合计（含续传偏移）
    GrandDone: Int64;         // 本会话已接收字节合计
    StartedAt: TDateTime;
    FinishedAt: TDateTime;
    ItemCount: Integer;       // 收到的条目数（含目录）
    DoneCount: Integer;       // 成功条目数
    FailedCount: Integer;     // 失败条目数
    HasPlan: Boolean;         // 已收到 PLAN 全量清单（不再重复累加 GrandTotal）
    Verifying: Boolean;       // 正在做整文件 SHA-256 终验（UI 显示"校验中"）
    VerifyDone: Int64;        // 已校验字节数
    VerifyPct: Integer;       // 已校验百分比 0..100
    LastVerifyLogPct: Integer; // V0.17：上一次写入校验进度日志的百分比（每 5% 一条）
    TaskId: string;           // 批次任务 ID（发送端每次发送任务生成，用于识别重连）
    SupportsVerify: Boolean;  // 对端 HELLO 带 task，支持 VERIFY 进度帧（V0.4）
    Interrupted: Boolean;     // 连接被新连接接管或中途断开，记录保留、可续传
    PlanDone: Int64;          // PLAN 清单中已完成字节（含历史已完成文件）
  end;

  { 接收条目：接收端"目录结构树"的数据源，一条 = 一个文件或目录 }
  TRecvEntry = class
  public
    SessionId: string;
    RelPath: string;
    DisplayName: string;
    IsDir: Boolean;
    Size: Int64;
    BytesDone: Int64;
    State: TItemState;
    constructor Create;
  end;

  { 接收条目快照（跨线程安全的只读拷贝，UI 用） }
  TRecvEntryInfo = record
    Key: string;
    RelPath: string;
    DisplayName: string;
    IsDir: Boolean;
    Size: Int64;
    BytesDone: Int64;
    State: TItemState;
  end;

  TRecvEntryInfoArray = array of TRecvEntryInfo;

  TSendItemArray = array of TSendItem;

  TSendItemList = class(TObjectList)
  public
    function GetItem(Index: Integer): TSendItem;
    procedure SetItem(Index: Integer; const Value: TSendItem);
    property Items[Index: Integer]: TSendItem read GetItem write SetItem; default;
  end;

  TSendItemRefList = class(TList)
  public
    function GetItem(Index: Integer): TSendItem;
    procedure SetItem(Index: Integer; const Value: TSendItem);
    property Items[Index: Integer]: TSendItem read GetItem write SetItem; default;
  end;

  TItemStateList = class(TList)
  public
    function Add(const AValue: TItemState): Integer;
    function GetItem(Index: Integer): TItemState;
    procedure SetItem(Index: Integer; const Value: TItemState);
    property Items[Index: Integer]: TItemState read GetItem write SetItem; default;
  end;

  TRecvSessionList = class(TObjectList)
  public
    function GetItem(Index: Integer): TRecvSession;
    procedure SetItem(Index: Integer; const Value: TRecvSession);
    property Items[Index: Integer]: TRecvSession read GetItem write SetItem; default;
  end;

  TRecvEntryList = class(TObjectList)
  public
    function GetItem(Index: Integer): TRecvEntry;
    procedure SetItem(Index: Integer; const Value: TRecvEntry);
    property Items[Index: Integer]: TRecvEntry read GetItem write SetItem; default;
  end;


  TAppSettings = record
    TcpPort: Integer;
    WebPort: Integer;
    ChunkSize: Integer;
    RetryCount: Integer;
    SaveDir: string;          // 接收保存目录（同时是网页下载共享目录）
    Password: string;         // 传输密码（同时用于 AES 密钥派生）
    EnableCrypto: Boolean;    // 默认是否加密
    EnableWeb: Boolean;       // 是否启用网页桥接（V0.17：默认关闭）
    RecvEnabled: Boolean;     // 是否启用内置 TCP 接收服务（V0.17：默认关闭）
    LastTargetHost: string;   // 发送页最近填写的目标地址（V0.17：退出时保存）
    LastTargetPort: Integer;  // 发送页最近填写的目标端口（V0.17：退出时保存）
    LogDir: string;
    HostHistory: string;      // 历史接收端地址（'|' 分隔，最近在前）
    SendLimitKB: Integer;     // 发送限速 KB/s，0 = 不限速
    RecvLimitKB: Integer;     // 接收限速 KB/s，0 = 不限速
    TaskbarProgress: Boolean; // 任务栏图标显示传输进度
    DonePromptMode: Integer;  // 完成任务提示：0=Toast 常驻轻提示，1=弹窗(MessageBox)
    ShareEnabled: Boolean;    // 方案 B：启用只读共享会话服务
    SharePort: Integer;       // 共享会话监听端口
    ShareRoot: string;        // 共享白名单根目录（兼容旧版：第一个根目录）
    ShareRoots: string;       // 共享目录列表（'|' 分隔，支持同时共享多个目录）
    SharePassword: string;    // 共享访问口令
    SharePerms: Integer;      // 共享会话权限位（SHARE_PERM_*）
  end;

function ValidateSettings(out AErr: string): Boolean;

var
  GSettings: TAppSettings;

{ ---- 线程安全共享状态（发送任务列表 / 接收会话列表） ---- }
function GSendLock: TCriticalSection;
function GSendItems: TSendItemList;
function GRecvLock: TCriticalSection;
function GRecvSessions: TRecvSessionList;
{ 远端共享下载速率（供速度曲线与界面显示，独立于普通收发通道） }
procedure SetShareSpeedBps(AValue: Double);
function GetShareSpeedBps: Double;
{ V0.18：共享上传速率（远端共享页上传 + 共享服务端接收上传），按 AKey 槽位累计求和 } 
procedure SetShareUploadSpeedBps(AKey: Integer; AValue: Double);
procedure ClearShareUploadSpeedBps(AKey: Integer);
function GetShareUploadSpeedBps: Double;
{ 远端共享任务进度（供主窗体状态栏与任务栏图标显示，线程安全） }
procedure SetShareProgress(const AFile: string; ADone, ATotal: Int64; AActive: Boolean);
function GetShareProgress(out AFile: string; out ADone, ATotal: Int64;
  out AActive: Boolean): Boolean;
{ 接收重名文件处理结果提示（供接收页保存目录下方常驻显示，线程安全） }
procedure SetRecvDupNotice(const AText: string);
function GetRecvDupNotice: string;
{ V0.12：接收与远端共享下载共用的重名落盘策略（不覆盖用户已有文件） }
function ResolveRecvDuplicate(const ADesired, AShaMeta: string;
  ASize: Int64; out AExistingSame: Boolean): string;
{ 共享认证/密钥口令：安全设置启用加密时叠加「传输密码」，使共享通道同样遵守安全设置 }
function ShareKeyPassword(const ASharePass: string = ''): string;
{ 批次序号：每次启动发送任务递增，条目在开始发送时打上当前序号 }
function GSendRunSeq: Int64;
procedure NextSendRun;

{ 接收条目（接收端目录树的数据源） }
function RecvEntryKey(const ASess, ARel: string): string;
function RecvEntryBegin(const ASess, ARel: string; AIsDir: Boolean;
  ASize: Int64): TRecvEntry;
procedure RecvEntrySetState(const ASess, ARel: string; AState: TItemState;
  ABytesDone: Int64 = -1);
function RecvSnapshot(const ASess: string): TRecvEntryInfoArray;
procedure RecvRemoveSession(const ASess: string);
procedure RecvClearEntries;

procedure LoadSettings;
procedure SaveSettings;

{ 工具函数 }
function FormatBytes(const ASize: Int64): string;
function FormatSpeed(const ABps: Double): string;
function CommonDirPath(ATag: Integer): string;
function ItemStateText(const AState: TItemState): string;
function NewSessionId: string;
function SafeFileName(const AName: string): string; // 防目录穿越清洗
function LocalHostName: string;
function BoolToCn(const B: Boolean): string;
procedure AddHostHistory(const AHost: string);   // 记录历史接收端地址（最多 12 条）
{ 共享会话实际生效权限：兼容旧配置（SharePerms=0 视为只读下载） }
function ShareEffectivePerms: Integer;
{ 共享目录列表（支持多目录）：解析/写回 GSettings.ShareRoots }
function ShareRootsArray: TStringArray;
procedure SetShareRootsArray(const ARoots: array of string);
function MaxI64(const A, B: Int64): Int64;
{ 线程安全的目录枚举：串行化，规避 System.Masks 掩码缓存的并发竞态。
  不带掩码参数，用无掩码重载列出全部条目。 }
function SafeGetFiles(const ADir: string; ARecursive: Boolean): TStringArray;
function SafeGetDirs(const ADir: string): TStringArray;

implementation

uses
  Windows;

function TSendItemList.GetItem(Index: Integer): TSendItem;
begin
  Result := TSendItem(inherited Items[Index]);
end;

procedure TSendItemList.SetItem(Index: Integer; const Value: TSendItem);
begin
  inherited Items[Index] := Value;
end;

function TSendItemRefList.GetItem(Index: Integer): TSendItem;
begin
  Result := TSendItem(inherited Items[Index]);
end;

procedure TSendItemRefList.SetItem(Index: Integer; const Value: TSendItem);
begin
  inherited Items[Index] := Value;
end;

function TItemStateList.Add(const AValue: TItemState): Integer;
begin
  Result := inherited Add(Pointer(Ord(AValue)));
end;

function TItemStateList.GetItem(Index: Integer): TItemState;
begin
  Result := TItemState(inherited Items[Index]);
end;

procedure TItemStateList.SetItem(Index: Integer; const Value: TItemState);
begin
  inherited Items[Index] := Pointer(Value);
end;

function TRecvSessionList.GetItem(Index: Integer): TRecvSession;
begin
  Result := TRecvSession(inherited Items[Index]);
end;

procedure TRecvSessionList.SetItem(Index: Integer; const Value: TRecvSession);
begin
  inherited Items[Index] := Value;
end;

function TRecvEntryList.GetItem(Index: Integer): TRecvEntry;
begin
  Result := TRecvEntry(inherited Items[Index]);
end;

procedure TRecvEntryList.SetItem(Index: Integer; const Value: TRecvEntry);
begin
  inherited Items[Index] := Value;
end;

var
  FSendLock: TCriticalSection = nil;
  FSendItems: TSendItemList = nil;
  FSendRunSeq: Int64 = 0;
  FRecvLock: TCriticalSection = nil;
  FRecvSessions: TRecvSessionList = nil;
  GRecvEntryList: TRecvEntryList = nil;
  GRecvEntryMap: TStrObjMap = nil;
  GSessionSeq: Integer = 0;
  GSessionLock: TCriticalSection = nil;
  GDirEnumLock: TCriticalSection = nil; { 目录枚举串行锁：规避 System.Masks 并发竞态 }
  FShareSpeedLock: TCriticalSection = nil;
  FShareSpeedBps: Double = 0;

function GSendLock: TCriticalSection;
begin
  if FSendLock = nil then FSendLock := TCriticalSection.Create;
  Result := FSendLock;
end;

function GSendItems: TSendItemList;
begin
  if FSendItems = nil then
    FSendItems := TSendItemList.Create(True);
  Result := FSendItems;
end;

function GSendRunSeq: Int64;
begin
  Result := FSendRunSeq;
end;

procedure NextSendRun;
begin
  Inc(FSendRunSeq);
end;

function GRecvLock: TCriticalSection;
begin
  if FRecvLock = nil then FRecvLock := TCriticalSection.Create;
  Result := FRecvLock;
end;

function GRecvSessions: TRecvSessionList;
begin
  if FRecvSessions = nil then
    FRecvSessions := TRecvSessionList.Create(True);
  Result := FRecvSessions;
end;


function GShareSpeedLock: TCriticalSection;
begin
  if FShareSpeedLock = nil then FShareSpeedLock := TCriticalSection.Create;
  Result := FShareSpeedLock;
end;

procedure SetShareSpeedBps(AValue: Double);
begin
  if AValue < 0 then AValue := 0;
  GShareSpeedLock.Enter;
  try
    FShareSpeedBps := AValue;
  finally
    GShareSpeedLock.Leave;
  end;
end;

function GetShareSpeedBps: Double;
begin
  GShareSpeedLock.Enter;
  try
    Result := FShareSpeedBps;
  finally
    GShareSpeedLock.Leave;
  end;
end;

{ V0.18：共享上传速率槽位（最多 16 路并发：远端共享页上传 + 共享服务端 STOR 接收） }
const
  MAX_SHARE_UP_SLOTS = 16;
var
  FShareUpUsed: array[0..MAX_SHARE_UP_SLOTS - 1] of Boolean;
  FShareUpKeys: array[0..MAX_SHARE_UP_SLOTS - 1] of Integer;
  FShareUpSpeeds: array[0..MAX_SHARE_UP_SLOTS - 1] of Double;

procedure SetShareUploadSpeedBps(AKey: Integer; AValue: Double);
var
  I, FreeIdx: Integer;
begin
  if AValue < 0 then AValue := 0;
  GShareSpeedLock.Enter;
  try
    FreeIdx := -1;
    for I := 0 to MAX_SHARE_UP_SLOTS - 1 do
    begin
      if FShareUpUsed[I] and (FShareUpKeys[I] = AKey) then
      begin
        FShareUpSpeeds[I] := AValue;
        Exit;
      end;
      if (not FShareUpUsed[I]) and (FreeIdx < 0) then FreeIdx := I;
    end;
    if FreeIdx >= 0 then
    begin
      FShareUpUsed[FreeIdx] := True;
      FShareUpKeys[FreeIdx] := AKey;
      FShareUpSpeeds[FreeIdx] := AValue;
    end;
  finally
    GShareSpeedLock.Leave;
  end;
end;

procedure ClearShareUploadSpeedBps(AKey: Integer);
var
  I: Integer;
begin
  GShareSpeedLock.Enter;
  try
    for I := 0 to MAX_SHARE_UP_SLOTS - 1 do
      if FShareUpUsed[I] and (FShareUpKeys[I] = AKey) then
      begin
        FShareUpUsed[I] := False;
        FShareUpSpeeds[I] := 0;
      end;
  finally
    GShareSpeedLock.Leave;
  end;
end;

function GetShareUploadSpeedBps: Double;
var
  I: Integer;
begin
  Result := 0;
  GShareSpeedLock.Enter;
  try
    for I := 0 to MAX_SHARE_UP_SLOTS - 1 do
      if FShareUpUsed[I] then Result := Result + FShareUpSpeeds[I];
  finally
    GShareSpeedLock.Leave;
  end;
end;

var
  FShareProgLock: TCriticalSection = nil;
  FShareProgFile: string = '';
  FShareProgDone: Int64 = 0;
  FShareProgTotal: Int64 = 0;
  FShareProgActive: Boolean = False;

function GShareProgLock: TCriticalSection;
begin
  if FShareProgLock = nil then FShareProgLock := TCriticalSection.Create;
  Result := FShareProgLock;
end;

procedure SetShareProgress(const AFile: string; ADone, ATotal: Int64; AActive: Boolean);
begin
  GShareProgLock.Enter;
  try
    FShareProgFile := AFile;
    FShareProgDone := ADone;
    FShareProgTotal := ATotal;
    FShareProgActive := AActive;
  finally
    GShareProgLock.Leave;
  end;
end;

function GetShareProgress(out AFile: string; out ADone, ATotal: Int64;
  out AActive: Boolean): Boolean;
begin
  GShareProgLock.Enter;
  try
    AFile := FShareProgFile;
    ADone := FShareProgDone;
    ATotal := FShareProgTotal;
    AActive := FShareProgActive;
    Result := AActive;
  finally
    GShareProgLock.Leave;
  end;
end;

var
  FDupNoticeLock: TCriticalSection = nil;
  FDupNotice: string = '';

function GDupNoticeLock: TCriticalSection;
begin
  if FDupNoticeLock = nil then FDupNoticeLock := TCriticalSection.Create;
  Result := FDupNoticeLock;
end;

procedure SetRecvDupNotice(const AText: string);
begin
  GDupNoticeLock.Enter;
  try
    FDupNotice := AText;
  finally
    GDupNoticeLock.Leave;
  end;
end;

function ResolveRecvDuplicate(const ADesired, AShaMeta: string;
  ASize: Int64; out AExistingSame: Boolean): string;
var
  Dir, Name, Ext, Cand: string;
  N: Integer;
begin
  Result := ADesired;
  AExistingSame := False;
  if not TFile.Exists(ADesired) then Exit;
  if (TFile.GetSize(ADesired) = ASize) and (ASize <= 64 * 1024 * 1024) and
     (AShaMeta <> '') and SameText(HashSha256HexFile(ADesired), AShaMeta) then
  begin
    AExistingSame := True;
    Exit;
  end;
  Dir := TPath.GetDirectoryName(ADesired);
  Name := TPath.GetFileNameWithoutExtension(ADesired);
  Ext := TPath.GetExtension(ADesired);
  N := 1;
  while N < 10000 do
  begin
    Cand := TPath.Combine(Dir, Format('%s (%d)%s', [Name, N, Ext]));
    if not TFile.Exists(Cand) and not TDirectory.Exists(Cand) then
    begin
      Result := Cand;
      Exit;
    end;
    Inc(N);
  end;
  raise Exception.Create('无法为重名文件分配保存路径（编号已达上限）');
end;

function GetRecvDupNotice: string;
begin
  GDupNoticeLock.Enter;
  try
    Result := FDupNotice;
  finally
    GDupNoticeLock.Leave;
  end;
end;

function ShareKeyPassword(const ASharePass: string): string;
var
  P: string;
begin
  { V0.16：共享会话口令只取「共享访问口令」，不再混入本机「传输密码」。
    旧实现把本机 Security.Password 拼进共享口令，两端只有同时勾选“启用加密传输”
    且传输密码完全一致才能建立共享会话，否则报“共享口令错误/认证失败”。 }
  P := ASharePass;
  if P = '' then P := GSettings.SharePassword;
  Result := P;
end;

{ ---------- TSendItem ---------- }

constructor TSendItem.Create(const AFullPath, ARelPath: string; AIsDir: Boolean);
begin
  inherited Create;
  SourcePath := AFullPath;
  RelPath := ARelPath;
  IsDir := AIsDir;
  DisplayName := TPath.GetFileName(AFullPath);
  if DisplayName = '' then DisplayName := AFullPath;
  if AIsDir then
    Size := 0
  else
    Size := TFile.GetSize(AFullPath);
  State := istPending;
  RunSeq := 0;
  Verifying := False;
  Hashing := False;
  VerifyDone := 0;
  VerifyPct := 0;
end;

procedure TSendItem.AddSpeedSample;
var
  NT: Cardinal;
  Elapsed: Double;
  DiffBytes: Int64;
  I: Integer;
begin
  NT := GetTickCount;
  if LastSampleTicks = 0 then
  begin
    LastSampleTicks := NT;
    LastSampleBytes := BytesDone;
    Exit;
  end;
  if NT - LastSampleTicks < 100 then Exit; // 至少 100ms 采样一次
  Elapsed := (NT - LastSampleTicks) / 1000.0;
  DiffBytes := BytesDone - LastSampleBytes;
  if Elapsed > 0 then
  begin
    SpeedSamples[SamplePos] := DiffBytes / Elapsed;
    SamplePos := (SamplePos + 1) mod SPEED_WINDOW;
    if SampleCount < SPEED_WINDOW then Inc(SampleCount);
    SpeedBps := 0;
    for I := 0 to SampleCount - 1 do
      SpeedBps := SpeedBps + SpeedSamples[I];
    SpeedBps := SpeedBps / SampleCount;
  end;
  LastSampleTicks := NT;
  LastSampleBytes := BytesDone;
end;

function TSendItem.ProgressPct: Double;
begin
  if Size <= 0 then
    Result := 100.0
  else
    Result := BytesDone * 100.0 / Size;
  if Result > 100.0 then Result := 100.0;
end;

function TSendItem.SpeedText: string;
begin
  if State <> istSending then
    Result := '-'
  else
    Result := FormatSpeed(SpeedBps);
end;

{ ---------- 接收条目（目录结构树） ---------- }

constructor TRecvEntry.Create;
begin
  inherited Create;
  State := istPending;
end;

function RecvEntryKey(const ASess, ARel: string): string;
begin
  Result := ASess + #1 + ARel;
end;

function RecvEntriesInit: TRecvEntryList;
begin
  if GRecvEntryList = nil then
  begin
    GRecvEntryList := TRecvEntryList.Create(True);
    GRecvEntryMap := TStrObjMap.Create;
  end;
  Result := GRecvEntryList;
end;

function RecvEntryBegin(const ASess, ARel: string; AIsDir: Boolean;
  ASize: Int64): TRecvEntry;
var
  K: string;
  Obj: TObject;
begin
  RecvEntriesInit;
  Result := nil;
  K := RecvEntryKey(ASess, ARel);
  GRecvLock.Enter;
  try
    if GRecvEntryMap.TryGetValue(K, Obj) then
    begin
      Result := TRecvEntry(Obj);
      Result.Size := ASize;
      Result.IsDir := AIsDir;
      Exit;
    end;
    Result := TRecvEntry.Create;
    Result.SessionId := ASess;
    Result.RelPath := ARel;
    Result.DisplayName := TPath.GetFileName(ARel);
    if Result.DisplayName = '' then Result.DisplayName := ARel;
    Result.IsDir := AIsDir;
    Result.Size := ASize;
    Result.BytesDone := 0;
    Result.State := istPending;
    GRecvEntryList.Add(Result);
    GRecvEntryMap.Add(K, Result);
  finally
    GRecvLock.Leave;
  end;
end;

procedure RecvEntrySetState(const ASess, ARel: string; AState: TItemState;
  ABytesDone: Int64);
var
  E: TRecvEntry;
  Obj: TObject;
begin
  if GRecvEntryMap = nil then Exit;
  GRecvLock.Enter;
  try
    if GRecvEntryMap.TryGetValue(RecvEntryKey(ASess, ARel), Obj) then
    begin
      E := TRecvEntry(Obj);
      E.State := AState;
      if ABytesDone >= 0 then E.BytesDone := ABytesDone;
    end;
  finally
    GRecvLock.Leave;
  end;
end;

function RecvSnapshot(const ASess: string): TRecvEntryInfoArray;
var
  I, N: Integer;
  E: TRecvEntry;
begin
  SetLength(Result, 0);
  if GRecvEntryList = nil then Exit;
  N := 0;
  GRecvLock.Enter;
  try
    SetLength(Result, GRecvEntryList.Count);
    for I := 0 to GRecvEntryList.Count - 1 do
    begin
      E := GRecvEntryList[I];
      if E.SessionId <> ASess then Continue;
      Result[N].Key := RecvEntryKey(E.SessionId, E.RelPath);
      Result[N].RelPath := E.RelPath;
      Result[N].DisplayName := E.DisplayName;
      Result[N].IsDir := E.IsDir;
      Result[N].Size := E.Size;
      Result[N].BytesDone := E.BytesDone;
      Result[N].State := E.State;
      Inc(N);
    end;
  finally
    GRecvLock.Leave;
  end;
  SetLength(Result, N);
end;

procedure RecvRemoveSession(const ASess: string);
var
  I: Integer;
begin
  if GRecvEntryList = nil then Exit;
  GRecvLock.Enter;
  try
    for I := GRecvEntryList.Count - 1 downto 0 do
      if SameText(GRecvEntryList[I].SessionId, ASess) then
      begin
        GRecvEntryMap.Remove(RecvEntryKey(GRecvEntryList[I].SessionId,
          GRecvEntryList[I].RelPath));
        GRecvEntryList.Delete(I);
      end;
  finally
    GRecvLock.Leave;
  end;
end;

procedure RecvClearEntries;
begin
  if GRecvEntryList = nil then Exit;
  GRecvLock.Enter;
  try
    GRecvEntryMap.Clear;
    GRecvEntryList.Clear;
  finally
    GRecvLock.Leave;
  end;
end;

{ ---------- 设置 ---------- }

function ValidateSettings(out AErr: string): Boolean;
var
  Roots: TStringArray;
  I: Integer;
begin
  Result := False;
  Roots := ShareRootsArray;
  if (GSettings.TcpPort < 1) or (GSettings.TcpPort > 65535) then
  begin
    AErr := 'TCP 端口必须在 1~65535 之间';
    Exit;
  end;
  if (GSettings.WebPort < 1) or (GSettings.WebPort > 65535) then
  begin
    AErr := '网页端口必须在 1~65535 之间';
    Exit;
  end;
  if (GSettings.ChunkSize < 64 * 1024) or (GSettings.ChunkSize > 32 * 1024 * 1024) then
  begin
    AErr := '分块大小必须在 64KB~32MB 之间';
    Exit;
  end;
  if (GSettings.RetryCount < 0) or (GSettings.RetryCount > 10) then
  begin
    AErr := '重试次数必须在 0~10 之间';
    Exit;
  end;
  if (GSettings.SendLimitKB < 0) or (GSettings.SendLimitKB > 10 * 1024 * 1024) then
  begin
    AErr := '发送限速必须在 0~10485760 KB/s 之间（0 表示不限速）';
    Exit;
  end;
  if (GSettings.RecvLimitKB < 0) or (GSettings.RecvLimitKB > 10 * 1024 * 1024) then
  begin
    AErr := '接收限速必须在 0~10485760 KB/s 之间（0 表示不限速）';
    Exit;
  end;
  if GSettings.SaveDir = '' then
  begin
    AErr := '接收保存目录不能为空';
    Exit;
  end;
  if GSettings.EnableCrypto and (GSettings.Password = '') then
  begin
    AErr := '启用加密时必须设置传输密码';
    Exit;
  end;
  if GSettings.ShareEnabled then
  begin
    if (GSettings.SharePort < 1) or (GSettings.SharePort > 65535) then
    begin AErr := '共享会话端口必须在 1~65535 之间'; Exit; end;
    if (GSettings.SharePort = GSettings.TcpPort) or
       (GSettings.SharePort = GSettings.WebPort) then
    begin AErr := '共享会话端口不能与接收端口或网页端口相同'; Exit; end;
    if Length(ShareRootsArray) = 0 then
    begin AErr := '启用共享会话时必须设置至少一个共享目录'; Exit; end;
    for I := 0 to High(Roots) do
    begin
      if not DirectoryExists(Roots[I]) then
      begin
        AErr := '共享目录不存在：' + Roots[I];
        Exit;
      end;
    end;
    if GSettings.SharePassword = '' then
    begin AErr := '启用共享会话时必须设置访问口令'; Exit; end;
    if ((ShareEffectivePerms and SHARE_PERM_OVERWRITE) <> 0) and
       ((ShareEffectivePerms and SHARE_PERM_UPLOAD) = 0) then
    begin AErr := '允许覆盖已有文件时必须同时允许上传新文件'; Exit; end;
  end;
  AErr := '';
  Result := True;
end;

procedure LoadSettings;
var
  Ini: TIniFile;
  Path: string;
begin
  Path := TPath.Combine(ExtractFilePath(ParamStr(0)), 'LanFileTransfer.ini');
  Ini := TIniFile.Create(Path);
  try
    GSettings.TcpPort     := Ini.ReadInteger('Net', 'TcpPort', DEF_TCP_PORT);
    GSettings.WebPort     := Ini.ReadInteger('Net', 'WebPort', DEF_WEB_PORT);
    GSettings.ChunkSize   := Ini.ReadInteger('Transfer', 'ChunkSize', DEF_CHUNK_SIZE);
    GSettings.RetryCount  := Ini.ReadInteger('Transfer', 'RetryCount', DEF_RETRY);
    GSettings.SaveDir     := Ini.ReadString('Transfer', 'SaveDir',
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'Received'));
    GSettings.Password    := Ini.ReadString('Security', 'Password', '');
    GSettings.EnableCrypto := Ini.ReadBool('Security', 'EnableCrypto', False);
    // V0.17：接收服务与网页端默认关闭；只有用户显式开启并保存过才为 True
    GSettings.EnableWeb   := Ini.ReadBool('Web', 'EnableWeb', False);
    GSettings.RecvEnabled := Ini.ReadBool('Recv', 'Enabled', False);
    GSettings.LastTargetHost := Ini.ReadString('Net', 'LastHost', '');
    GSettings.LastTargetPort := Ini.ReadInteger('Net', 'LastPort', DEF_TCP_PORT);
    if (GSettings.LastTargetPort < 1) or (GSettings.LastTargetPort > 65535) then
      GSettings.LastTargetPort := DEF_TCP_PORT;
    GSettings.LogDir      := Ini.ReadString('Log', 'LogDir',
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'logs'));
    GSettings.HostHistory := Ini.ReadString('Net', 'HostHistory', '');
    GSettings.SendLimitKB := Ini.ReadInteger('Transfer', 'SendLimitKB', 0);
    GSettings.RecvLimitKB := Ini.ReadInteger('Transfer', 'RecvLimitKB', 0);
    GSettings.TaskbarProgress := Ini.ReadBool('UI', 'TaskbarProgress', True);
    GSettings.DonePromptMode  := Ini.ReadInteger('UI', 'DonePromptMode', 0);
    if (GSettings.DonePromptMode < 0) or (GSettings.DonePromptMode > 1) then
      GSettings.DonePromptMode := 0;
    GSettings.ShareEnabled  := Ini.ReadBool('Share', 'Enabled', False);
    GSettings.SharePort     := Ini.ReadInteger('Share', 'Port', DEF_SHARE_PORT);
    GSettings.ShareRoot     := Ini.ReadString('Share', 'Root', '');
    GSettings.ShareRoots    := Ini.ReadString('Share', 'Roots', '');
    if Trim(GSettings.ShareRoots) = '' then
      GSettings.ShareRoots := GSettings.ShareRoot;   // 兼容旧配置（单目录）
    GSettings.SharePassword := Ini.ReadString('Share', 'Password', '');
    GSettings.SharePerms    := Ini.ReadInteger('Share', 'Perms', SHARE_PERM_DOWNLOAD);
    if GSettings.SharePerms < 0 then
      GSettings.SharePerms := SHARE_PERM_DOWNLOAD;
  finally
    Ini.Free;
  end;
end;

procedure SaveSettings;
var
  Ini: TIniFile;
  Path: string;
begin
  Path := TPath.Combine(ExtractFilePath(ParamStr(0)), 'LanFileTransfer.ini');
  Ini := TIniFile.Create(Path);
  try
    Ini.WriteInteger('Net', 'TcpPort', GSettings.TcpPort);
    Ini.WriteInteger('Net', 'WebPort', GSettings.WebPort);
    Ini.WriteInteger('Transfer', 'ChunkSize', GSettings.ChunkSize);
    Ini.WriteInteger('Transfer', 'RetryCount', GSettings.RetryCount);
    Ini.WriteString('Transfer', 'SaveDir', GSettings.SaveDir);
    Ini.WriteString('Security', 'Password', GSettings.Password);
    Ini.WriteBool('Security', 'EnableCrypto', GSettings.EnableCrypto);
    Ini.WriteBool('Web', 'EnableWeb', GSettings.EnableWeb);
    Ini.WriteBool('Recv', 'Enabled', GSettings.RecvEnabled);
    Ini.WriteString('Net', 'LastHost', GSettings.LastTargetHost);
    Ini.WriteInteger('Net', 'LastPort', GSettings.LastTargetPort);
    Ini.WriteString('Log', 'LogDir', GSettings.LogDir);
    Ini.WriteString('Net', 'HostHistory', GSettings.HostHistory);
    Ini.WriteInteger('Transfer', 'SendLimitKB', GSettings.SendLimitKB);
    Ini.WriteInteger('Transfer', 'RecvLimitKB', GSettings.RecvLimitKB);
    Ini.WriteBool('UI', 'TaskbarProgress', GSettings.TaskbarProgress);
    Ini.WriteInteger('UI', 'DonePromptMode', GSettings.DonePromptMode);
    Ini.WriteBool('Share', 'Enabled', GSettings.ShareEnabled);
    Ini.WriteInteger('Share', 'Port', GSettings.SharePort);
    Ini.WriteString('Share', 'Roots', GSettings.ShareRoots);
    Ini.WriteString('Share', 'Root', GSettings.ShareRoot);
    Ini.WriteString('Share', 'Password', GSettings.SharePassword);
    Ini.WriteInteger('Share', 'Perms', GSettings.SharePerms);
  finally
    Ini.Free;
  end;
end;

{ ---------- 工具 ---------- }

function FormatBytes(const ASize: Int64): string;
const
  UNITS: array[0..4] of string = ('B', 'KB', 'MB', 'GB', 'TB');
var
  V: Double;
  I: Integer;
begin
  V := ASize;
  I := 0;
  while (V >= 1024) and (I < High(UNITS)) do
  begin
    V := V / 1024;
    Inc(I);
  end;
  if I = 0 then
    Result := Format('%.0f %s', [V, UNITS[I]])
  else
    Result := Format('%.2f %s', [V, UNITS[I]]);
end;

function FormatSpeed(const ABps: Double): string;
begin
  if ABps <= 0 then
    Result := '-'
  else
    Result := FormatBytes(Round(ABps)) + '/s';
end;

function SHGetFolderPathCompat(hwnd: HWND; csidl: Integer; hToken: THandle;
  dwFlags: DWORD; pszPath: PChar): Longint; stdcall;
  external 'shell32.dll' name 'SHGetFolderPathA';

{ 常用目录：1 桌面 2 我的文档 3 下载 4 程序目录 5 接收保存目录
  6 日志目录 7 共享目录首项（供 InlineEdit 右键菜单与信息页使用） }
function CommonDirPath(ATag: Integer): string;
var
  Buf: array[0..MAX_PATH] of Char;
  Roots: TStringArray;

  function GetFolder(ACsidl: Integer): string;
  begin
    Result := '';
    FillChar(Buf, SizeOf(Buf), 0);
    if SHGetFolderPathCompat(0, ACsidl, 0, 0, @Buf[0]) = 0 then
      Result := Buf;
  end;

begin
  Result := '';
  case ATag of
    1: Result := GetFolder($0010);                    // CSIDL_DESKTOPDIRECTORY
    2: Result := GetFolder($0005);                    // CSIDL_PERSONAL
    3: begin
         Result := GetFolder($0028);                  // CSIDL_PROFILE
         if Result <> '' then
           Result := IncludeTrailingPathDelimiter(Result) + 'Downloads';
       end;
    4: Result := ExcludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)));
    5: Result := GSettings.SaveDir;
    6: Result := GSettings.LogDir;
    7: begin
         Roots := ShareRootsArray;
         if Length(Roots) > 0 then Result := Roots[0];
       end;
  end;
end;

function ItemStateText(const AState: TItemState): string;
begin
  case AState of
    istPending: Result := '等待';
    istSending: Result := '传输中';
    istPaused:  Result := '已暂停';
    istDone:    Result := '完成';
    istFailed:  Result := '失败';
    istSkipped: Result := '跳过';
    istVerifying: Result := '校验中';
    istInterrupted: Result := '已中断';
  else
    Result := '未知';
  end;
end;

function NewSessionId: string;
var
  N: Integer;
begin
  GSessionLock.Enter;
  try
    Inc(GSessionSeq);
    N := GSessionSeq;
  finally
    GSessionLock.Leave;
  end;
  Result := Format('S%.6d', [N]);
end;

{ 清洗相对路径：去掉盘符、..、绝对路径，防止接收端目录穿越 }
function SafeFileName(const AName: string): string;
var
  Parts: TStringArray;
  S: string;
  OutParts: TStringArray;
  N, I: Integer;
begin
  S := StringReplace(AName, '/', '\', [rfReplaceAll]);
  Parts := SplitString(S, '\');
  N := 0;
  SetLength(OutParts, Length(Parts));
  for I := 0 to High(Parts) do
  begin
    S := Parts[I];
    if (S = '') or (S = '.') then Continue;
    if S = '..' then
    begin
      if N > 0 then Dec(N); // 回退一层
      Continue;
    end;
    if (Length(S) >= 2) and (S[2] = ':') then Continue; // 盘符
    OutParts[N] := S;
    Inc(N);
  end;
  SetLength(OutParts, N);
  Result := JoinStringsArray(OutParts, '\');
end;

function LocalHostName: string;
var
  Buf: array[0..MAX_COMPUTERNAME_LENGTH] of Char;
  Sz: Cardinal;
begin
  Sz := Length(Buf);
  if Windows.GetComputerName(Buf, Sz) then
    Result := Buf
  else
    Result := '';
end;

function BoolToCn(const B: Boolean): string;
begin
  if B then Result := '是' else Result := '否';
end;

{ 记录历史接收端地址：去重置顶，最多保留 12 条（需求(10)） }
procedure AddHostHistory(const AHost: string);
var
  SL: TStringList;
  I: Integer;
  H: string;
begin
  H := Trim(AHost);
  if H = '' then Exit;
  SL := TStringList.Create;
  try
    SL.CaseSensitive := False;
    SL.Delimiter := '|';
    if GSettings.HostHistory <> '' then
      SL.DelimitedText := GSettings.HostHistory;
    for I := SL.Count - 1 downto 0 do
      if SameText(SL[I], H) then SL.Delete(I);
    SL.Insert(0, H);
    while SL.Count > MAX_HOST_HISTORY do SL.Delete(SL.Count - 1);
    GSettings.HostHistory := SL.DelimitedText;
  finally
    SL.Free;
  end;
end;

function ShareEffectivePerms: Integer;
begin
  Result := GSettings.SharePerms;
  if Result <= 0 then
    Result := SHARE_PERM_DOWNLOAD;
end;

{ 共享目录列表：解析 '|' 分隔的 ShareRoots（旧配置回退单目录 ShareRoot） }
function ShareRootsArray: TStringArray;
var
  Parts: TStringArray;
  I, N: Integer;
  S: string;
begin
  SetLength(Result, 0);
  Parts := SplitString(GSettings.ShareRoots, '|');
  if Length(Parts) = 0 then
    Parts := SplitString(GSettings.ShareRoot, '|');
  N := 0;
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
  begin
    S := Trim(Parts[I]);
    while (Length(S) > 3) and (S[Length(S)] = '\') do
      SetLength(S, Length(S) - 1);
    if S = '' then Continue;
    Result[N] := S;
    Inc(N);
  end;
  SetLength(Result, N);
end;

{ 设置共享目录列表：同步 ShareRoots 与兼容字段 ShareRoot（第一个目录） }
procedure SetShareRootsArray(const ARoots: array of string);
var
  I: Integer;
  Txt, P: string;
begin
  Txt := '';
  for I := 0 to High(ARoots) do
  begin
    P := Trim(ARoots[I]);
    while (Length(P) > 3) and (P[Length(P)] = '\') do
      SetLength(P, Length(P) - 1);
    if P = '' then Continue;
    if Txt = '' then GSettings.ShareRoot := P;
    if Txt <> '' then Txt := Txt + '|';
    Txt := Txt + P;
  end;
  if Txt = '' then GSettings.ShareRoot := '';
  GSettings.ShareRoots := Txt;
end;

function MaxI64(const A, B: Int64): Int64;

begin
  if A > B then Result := A else Result := B;
end;

{ 目录枚举锁的惰性创建（与 GSendLock 同理，避免初始化顺序问题） }
function DirEnumLock: TCriticalSection;
begin
  if GDirEnumLock = nil then
    GDirEnumLock := TCriticalSection.Create;
  Result := GDirEnumLock;
end;

{ 递归收集（内部辅助：调用方已持有 DirEnumLock） }
procedure CollectFilesRecursive(const D: string; ARecursive: Boolean;
  var AOut: TStringArray);
var
  Subs, Files: TStringArray;
  I: Integer;
begin
  try
    Files := TDirectory.GetFiles(D);  // 无掩码重载：内部不做 MatchesMask
  except
    Files := nil;
  end;
  for I := 0 to High(Files) do
  begin
    SetLength(AOut, Length(AOut) + 1);
    AOut[High(AOut)] := Files[I];
  end;
  if ARecursive then
  begin
    try
      Subs := TDirectory.GetDirectories(D);
    except
      Subs := nil;
    end;
    for I := 0 to High(Subs) do
      CollectFilesRecursive(Subs[I], True, AOut);
  end;
end;

{ 线程安全枚举：不带任何掩码参数（避开 System.Masks.TMask 的共享状态竞态），
  并全程加锁串行化。ARecursive 时递归收集所有子目录的文件。 }
function SafeGetFiles(const ADir: string; ARecursive: Boolean): TStringArray;
begin
  SetLength(Result, 0);
  DirEnumLock.Enter;
  try
    CollectFilesRecursive(ADir, ARecursive, Result);
  finally
    DirEnumLock.Leave;
  end;
end;

function SafeGetDirs(const ADir: string): TStringArray;
begin
  DirEnumLock.Enter;
  try
    try
      Result := TDirectory.GetDirectories(ADir);
    except
      Result := nil;
    end;
  finally
    DirEnumLock.Leave;
  end;
end;

initialization
  GSendLock;
  GRecvLock;
  GSessionLock := TCriticalSection.Create;   // 会话序号锁：必须在任何 NewSessionId 之前创建
  GDirEnumLock := TCriticalSection.Create;   // 目录枚举串行锁：规避 System.Masks 并发竞态
  RecvEntriesInit;                            // 接收条目容器：提前建好，避免首帧 nil 判断

finalization
  FreeAndNil(GDirEnumLock);
  FreeAndNil(GSessionLock);

end.
