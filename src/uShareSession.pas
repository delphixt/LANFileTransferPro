unit uShareSession;

{ 方案 B：FTP 式共享会话 —— 服务端（发送端共享方）
  接收端主动连接本端的 TCP 监听端口（默认 DEF_SHARE_PORT），流程：
    1. 服务端下发 AUTH_CHALLENGE [salt]，客户端回 AUTH_REQ [digest]
       digest = SHA256(密码 + ':' + salt)，密码不明文传输；
    2. AUTH_OK 后进入命令循环：LIST / RETR / QUIT，以及按授权开启的
       STOR（上传）/ MKDIR（新建目录）/ DELE（删除，支持递归删除非空目录）/
       REN（重命名）；
    3. 所有路径严格限制在共享目录白名单内（支持同时共享多个目录：每个目录以
       其文件夹名作为虚拟根下的顶层文件夹，单目录时保持直接列出目录内容），
       拒绝 '..'、绝对路径、盘符与 reparse point（junction/符号链接）逃逸；
    4. 权限由 GSettings.SharePerms 位掩码控制（默认仅浏览与下载=只读），
       写命令逐条校验权限，未授权一律返回 READ_ONLY；
    5. 文件数据沿用 LANTCP v1.0 的 DATA 帧 + AES-256-GCM 分块加密，
       nonce = nonceBase(4) + 块偏移(8)，接收端做 SHA-256 整文件终验。
  V0.18：
     - 新增共享上传速率统计：STOR 接收循环按 500ms 采样调用 SetShareUploadSpeedBps（线程槽位），
       供实时速度曲线“共享上传”曲线使用；SHA-256 文案统一为 SHA-256。
  V0.17：
     - 新增 HASHP 校验进度帧：RETR/STOR 请求带 prog=true 时，服务端整文件哈希
       （探测/上传落盘校验）按 500ms 推送 cmd/stage/done/total/pct；
     - RETRP/STORP 进度日志节流降为 1s；LIST/路径解析过滤上传临时文件 *.~sharetmp.*。
  V0.16：
     - RETR 数据帧 nonce 由随机 4 字节改为会话内单调递增序号（AUTH 后从 0 起）；
     - 共享口令不再拼接本机传输密码（ShareKeyPassword 仅返回共享访问口令）。
  V0.15：
    - 共享服务端在建立会话前识别非本协议的文本探测（HTTP 代理 CONNECT/GET 等），
      直接断开且日志 60 秒节流汇总，根治 127.0.0.1 连接风暴与日志爆炸；
    - 认证失败/异常路径同样避免每条探测都写 CONNECT/ERROR/DISCONNECT 三条日志。
  V0.14：
    - RETR 支持 probe 探测（只回元数据与摘要，不发数据块），客户端据此跳过
      同内容重复文件的整文件传输；摘要按 路径+大小+修改时间 缓存，避免重复哈希；
    - 认证失败按连续次数递增等待（250ms 起，封顶 3s），成功即清零；
    - 并发共享会话上限 MAX_SHARE_SESSIONS，防连接耗尽；
    - STOR 临时文件名按线程唯一，避免并发上传同名目标互相覆盖；
    - 会话级 AES 密钥在 AUTH_OK 时派生一次并复用，probe/每次传输不再重复 PBKDF2。
}

interface

uses
  Windows, SysUtils, Classes, IdGlobal, IdIOHandler, IdContext, IdTCPConnection,
  uD7Compat, uD7Json, uD7IO, uProtocol, uCrypto, uModels, uLog, IdExceptionCore, IdException;

const
  DEF_SHARE_PORT    = 7879;
  MAX_SHARE_ENTRIES = 10000;
  MAX_SHARE_DEPTH   = 64;
  SHARE_CHUNK_SIZE  = 1024 * 1024;

  CMD_AUTH_CHALLENGE = 'AUTH_CHALLENGE';
  CMD_AUTH_REQ       = 'AUTH_REQ';
  CMD_AUTH_OK        = 'AUTH_OK';
  CMD_AUTH_FAIL      = 'AUTH_FAIL';
  CMD_LIST           = 'LIST';
  CMD_LIST_DATA      = 'LIST_DATA';
  CMD_RETR           = 'RETR';
  CMD_RETR_OK        = 'RETR_OK';
  CMD_CHUNK          = 'CHUNK';
  CMD_RETR_END       = 'RETR_END';
  CMD_STOR           = 'STOR';
  CMD_STOR_READY     = 'STOR_READY';
  CMD_STOR_END       = 'STOR_END';
  CMD_STOR_OK        = 'STOR_OK';
  CMD_MKDIR          = 'MKDIR';
  CMD_MKDIR_OK       = 'MKDIR_OK';
  CMD_DELE           = 'DELE';
  CMD_DELE_OK        = 'DELE_OK';
  CMD_REN            = 'REN';
  CMD_REN_OK         = 'REN_OK';
  CMD_QUIT           = 'QUIT';
  CMD_SHARE_ERROR    = 'SHARE_ERROR';
  { V0.17：服务端整文件 SHA-256 计算/校验期间推送的进度帧（仅当客户端请求 prog=true） }
  CMD_HASH_PROG      = 'HASHP';
  ERR_READ_ONLY      = 'READ_ONLY';
  ERR_UNAUTHORIZED   = 'UNAUTHORIZED';
  ERR_PATH_DENIED    = 'PATH_DENIED';
  ERR_NOT_FOUND      = 'NOT_FOUND';
  ERR_EXISTS         = 'EXISTS';
  ERR_BAD_REQUEST    = 'BAD_REQUEST';

type
  TShareEntry = record
    Name: string;
    RelPath: string;
    IsDir: Boolean;
    Size: Int64;
    MTime: string;
  end;
  TShareEntryArray = array of TShareEntry;

{ 将 ARel（以 '/' 或 '\' 分隔的相对路径）解析到白名单根目录内。
  返回 False 表示越界、非法或含 reparse point。ARel = '' 代表根目录本身。 }
function NormalizeSharePath(const ARoot, ARel: string; out AFull: string): Boolean;
{ 计算挑战应答摘要 }
function ShareAuthDigest(const APassword, ASaltHex: string): string;
{ 供 TIdTCPServer.OnExecute 调用 }
procedure HandleShareSession(AContext: TIdContext);
{ 写一条共享会话日志（Protocol='SHARE'），同时进入界面日志环与按天 CSV }
procedure ShareLog(const AEvent, AResult, AFile: string; ASize: Int64;
  const ASha, ADetail: string; ALevel: TLogLevel = llInfo);
{ 权限位转可读文本，如 "浏览+下载+上传" }
function SharePermsText(APerms: Integer): string;

implementation

uses
  IdTCPServer, SyncObjs;

const
  INVALID_FILE_ATTRIBUTES = DWORD(-1);
  FILE_ATTRIBUTE_REPARSE_POINT = $00000400;

function ShareAuthDigest(const APassword, ASaltHex: string): string;
begin
  Result := Sha256HexOfString(APassword + ':' + ASaltHex);
end;

procedure ShareLog(const AEvent, AResult, AFile: string; ASize: Int64;
  const ASha, ADetail: string; ALevel: TLogLevel);
var
  R: TLogRec;
begin
  FillChar(R, SizeOf(R), 0);
  R.Time := Now;
  R.Level := ALevel;
  R.Protocol := 'SHARE';
  R.Event := AEvent;
  R.Result := AResult;
  R.FileName := AFile;
  R.Size := ASize;
  R.Sha256 := ASha;
  if (AEvent = 'RETR') or (AEvent = 'STOR') then
    R.Encrypted := '是'
  else
    R.Encrypted := '';
  R.Progress := '100.0%';
  R.ServerPath := '';
  R.ClientPath := '';
  R.Speed := '';
  R.Detail := ADetail;
  LogWrite(R);
end;

function SharePermsText(APerms: Integer): string;
begin
  Result := '浏览';
  if (APerms and SHARE_PERM_DOWNLOAD) <> 0 then Result := Result + '+下载';
  if (APerms and SHARE_PERM_UPLOAD) <> 0 then Result := Result + '+上传';
  if (APerms and SHARE_PERM_OVERWRITE) <> 0 then Result := Result + '+覆盖';
  if (APerms and SHARE_PERM_MKDIR) <> 0 then Result := Result + '+新建目录';
  if (APerms and SHARE_PERM_DELETE) <> 0 then Result := Result + '+删除';
  if (APerms and SHARE_PERM_RENAME) <> 0 then Result := Result + '+重命名';
end;

function YesNo(ABool: Boolean): string;
begin
  if ABool then Result := '是' else Result := '否';
end;

function IsReparsePoint(const APath: string): Boolean;
var
  Attr: DWORD;
begin
  Attr := GetFileAttributes(PChar(APath));
  Result := (Attr <> INVALID_FILE_ATTRIBUTES) and
    ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0);
end;

function PermAllowed(APerm: Integer): Boolean;
begin
  Result := (ShareEffectivePerms and APerm) <> 0;
end;

function PermCaps: string;
begin
  Result := 'list';
  if PermAllowed(SHARE_PERM_DOWNLOAD) then Result := Result + ',retr';
  if PermAllowed(SHARE_PERM_UPLOAD) then Result := Result + ',stor';
  if PermAllowed(SHARE_PERM_OVERWRITE) then Result := Result + ',overwrite';
  if PermAllowed(SHARE_PERM_MKDIR) then Result := Result + ',mkdir';
  if PermAllowed(SHARE_PERM_DELETE) then Result := Result + ',dele';
  if PermAllowed(SHARE_PERM_RENAME) then Result := Result + ',ren';
end;

{ 逐级检查 ARoot 之下每一级路径分量，防止中间目录是 junction/符号链接 }
function PathComponentsSafe(const ARoot, AFull: string): Boolean;
var
  Rel, Cur, Seg: string;
  P: Integer;
begin
  Result := False;
  if not SameText(Copy(AFull, 1, Length(ARoot)), ARoot) then Exit;
  if Length(AFull) <= Length(ARoot) then
  begin
    Result := True;
    Exit;
  end;
  if AFull[Length(ARoot) + 1] <> '\' then Exit;
  Rel := Copy(AFull, Length(ARoot) + 2, MaxInt);
  Cur := ARoot;
  while Rel <> '' do
  begin
    P := Pos('\', Rel);
    if P > 0 then
    begin
      Seg := Copy(Rel, 1, P - 1);
      Rel := Copy(Rel, P + 1, MaxInt);
    end
    else
    begin
      Seg := Rel;
      Rel := '';
    end;
    if Seg = '' then Continue;
    Cur := Cur + '\' + Seg;
    if IsReparsePoint(Cur) then Exit;
  end;
  Result := True;
end;

function NormalizeSharePath(const ARoot, ARel: string; out AFull: string): Boolean;
var
  Root, Clean, Expanded, Seg, Rest: string;
  P, Depth: Integer;
begin
  Result := False;
  AFull := '';
  if Trim(ARoot) = '' then Exit;
  if IsReparsePoint(ARoot) then Exit;
  Root := ExcludeTrailingPathDelimiter(ExpandFileName(ARoot));
  if (Length(Root) < 3) or (Root[Length(Root)] = '\') then Exit;

  Clean := StringReplace(ARel, '/', '\', [rfReplaceAll]);
  if (Clean <> '') and ((Clean[1] = '\') or (Pos(':', Clean) > 0)) then Exit;

  Depth := 0;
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
    if Seg = '..' then Exit;
    if Pos('.~sharetmp.', LowerCase(Seg)) > 0 then Exit;
    if (Seg = '') or (Seg = '.') then
    begin
      if (Seg = '') and (Rest <> '') then Exit;
      Continue;
    end;
    if (Seg = 'CON') or (Seg = 'PRN') or (Seg = 'AUX') or (Seg = 'NUL') then Exit;
    Inc(Depth);
    if Depth > MAX_SHARE_DEPTH then Exit;
  end;

  if Clean = '' then
    Expanded := Root
  else
    Expanded := ExpandFileName(Root + '\' + ExcludeTrailingPathDelimiter(Clean));
  if (Expanded <> Root) and
     (not SameText(Copy(Expanded, 1, Length(Root) + 1), Root + '\')) then Exit;
  if IsReparsePoint(Expanded) then Exit;
  if not PathComponentsSafe(Root, Expanded) then Exit;
  AFull := Expanded;
  Result := True;
end;

{ ---- 多共享目录：别名 -> 物理根目录映射 ---- }
type
  TShareRoot = record
    Alias: string;   // 虚拟根下的顶层文件夹名（默认取目录名）
    Path: string;    // 真实物理根目录
  end;
  TShareRoots = array of TShareRoot;

function SafeAlias(const AName: string): string;
var
  I: Integer;
  C: Char;
  S: string;
begin
  S := '';
  for I := 1 to Length(AName) do
  begin
    C := AName[I];
    if (C <> '\') and (C <> '/') and (C <> ':') and (C <> '*') and
       (C <> '?') and (C <> '"') and (C <> '<') and (C <> '>') and (C <> '|') then
      S := S + C;
  end;
  S := Trim(S);
  while (S <> '') and ((S[Length(S)] = '.') or (S[Length(S)] = ' ')) do
    SetLength(S, Length(S) - 1);
  if (S = '') or (S = '.') or (S = '..') then S := 'root';
  Result := S;
end;

{ 每次会话开始时按当前设置生成虚拟根列表（跳过已不存在的目录） }
function LoadShareRoots: TShareRoots;
var
  Dirs: TStringArray;
  I, J, N: Integer;
  Base, Alias: string;
  Dup: Boolean;
begin
  SetLength(Result, 0);
  Dirs := ShareRootsArray;
  N := 0;
  for I := 0 to High(Dirs) do
  begin
    if (not DirectoryExists(Dirs[I])) or IsReparsePoint(Dirs[I]) then Continue;
    Base := ExtractFileName(ExcludeTrailingPathDelimiter(Dirs[I]));
    Alias := SafeAlias(Base);
    // 同名目录（不同盘/路径）自动追加序号，保证虚拟根下唯一
    Dup := True;
    while Dup do
    begin
      Dup := False;
      for J := 0 to N - 1 do
        if SameText(Result[J].Alias, Alias) then
        begin
          Dup := True;
          Alias := SafeAlias(Base) + '_' + IntToStr(N + 1);
          Break;
        end;
    end;
    SetLength(Result, N + 1);
    Result[N].Alias := Alias;
    Result[N].Path := ExcludeTrailingPathDelimiter(ExpandFileName(Dirs[I]));
    Inc(N);
  end;
end;

function RootsCaption(const ARoots: TShareRoots): string;
var
  I: Integer;
begin
  if Length(ARoots) = 1 then
    Result := ARoots[0].Alias
  else
  begin
    Result := '';
    for I := 0 to High(ARoots) do
    begin
      if Result <> '' then Result := Result + ' / ';
      Result := Result + ARoots[I].Alias;
    end;
  end;
end;

{ 把相对路径解析到某个共享根内：
  多目录时首段为虚拟别名（case-insensitive），其余部分在该根内按
  NormalizeSharePath 校验；单目录时与旧版完全兼容（无别名前缀）。 }
function ResolveInRoots(const ARoots: TShareRoots; const ARel: string;
  out AFull: string; out ARootIdx: Integer; out ASubRel: string): Boolean;
var
  Clean, Alias, Rest: string;
  P, I: Integer;
begin
  Result := False;
  AFull := '';
  ARootIdx := -1;
  ASubRel := '';
  if Length(ARoots) = 0 then Exit;
  Clean := StringReplace(Trim(ARel), '/', '\', [rfReplaceAll]);
  if (Clean <> '') and ((Clean[1] = '\') or (Pos(':', Clean) > 0)) then Exit;
  if Length(ARoots) = 1 then
  begin
    ARootIdx := 0;
    ASubRel := Clean;
    Result := NormalizeSharePath(ARoots[0].Path, Clean, AFull);
    Exit;
  end;
  // 多目录：空路径表示虚拟根（由调用方单独处理列出别名），其余必须带别名
  if Clean = '' then Exit;
  P := Pos('\', Clean);
  if P > 0 then
  begin
    Alias := Copy(Clean, 1, P - 1);
    Rest := Copy(Clean, P + 1, MaxInt);
  end
  else
  begin
    Alias := Clean;
    Rest := '';
  end;
  for I := 0 to High(ARoots) do
    if SameText(ARoots[I].Alias, Alias) then
    begin
      ARootIdx := I;
      ASubRel := Rest;
      Result := NormalizeSharePath(ARoots[I].Path, Rest, AFull);
      Exit;
    end;
end;

function ValidEntryName(const AName: string): Boolean;
var
  Base: string;
  P, I: Integer;
begin
  Result := False;
  if (AName = '') or (Length(AName) > 255) then Exit;
  if (AName = '.') or (AName = '..') then Exit;
  for I := 1 to Length(AName) do
    if AName[I] in ['\', '/', ':', '*', '?', '"', '<', '>', '|'] then Exit;
  // Windows 不允许结尾为点或空格；也不接受开头空格
  if (AName[Length(AName)] = '.') or (AName[Length(AName)] = ' ') or
     (AName[1] = ' ') then Exit;
  Base := UpperCase(Copy(AName, 1, Pos('.', AName) - 1 + Ord(Pos('.', AName) = 0) * Length(AName)));
  if (Base = 'CON') or (Base = 'PRN') or (Base = 'AUX') or (Base = 'NUL') then Exit;
  if (Length(Base) = 4) and ((Copy(Base, 1, 3) = 'COM') or (Copy(Base, 1, 3) = 'LPT')) and
     (Base[4] in ['1'..'9']) then Exit;
  // 去掉首尾空格后仍需非空
  P := Length(AName);
  while (P > 0) and (AName[P] = ' ') do Dec(P);
  Result := P > 0;
end;

{ 常量时间字符串比较（避免按字节提前返回泄露口令摘要信息） }
function SafeSameText(const A, B: string): Boolean;
var
  I: Integer;
  Diff: Integer;
begin
  Result := False;
  if Length(A) <> Length(B) then Exit;
  Diff := 0;
  for I := 1 to Length(A) do
    Diff := Diff or (Ord(A[I]) xor Ord(B[I]));
  Result := Diff = 0;
end;

procedure SendShareError(IO: TD7IO; const ACode, AMsg: string);
var
  J: TJSONObject;
begin
  J := JsonNew;
  try
    JsonPutStr(J, 'cmd', CMD_SHARE_ERROR);
    JsonPutStr(J, 'code', ACode);
    JsonPutStr(J, 'msg', AMsg);
    WriteCtrlFrame(IO, J);
  finally
    J.Free;
  end;
end;

const
  MAX_SHARE_SESSIONS = 32;
  AUTH_FAIL_BASE_MS = 250;
  AUTH_FAIL_MAX_MS  = 3000;
  SHARE_HASH_CACHE_MAX = 32;

type
  TShareHashCacheItem = record
    Path: string;
    Size: Int64;
    Age: Integer;
    Tick: DWORD;
    Sha: string;
  end;

var
  ShareGuardLock: TCriticalSection = nil;
  ShareSessActive: Integer = 0;
  ShareAuthFailCount: Integer = 0;
  ShareAuthLastFailTick: DWORD = 0;
  ShareHashCache: array of TShareHashCacheItem;

{ 进入共享会话：超过并发上限返回 False（防止连接耗尽线程） }
function ShareSessEnter: Boolean;
begin
  Result := False;
  if ShareGuardLock = nil then Exit;
  ShareGuardLock.Enter;
  try
    if ShareSessActive >= MAX_SHARE_SESSIONS then Exit;
    Inc(ShareSessActive);
    Result := True;
  finally
    ShareGuardLock.Leave;
  end;
end;

procedure ShareSessLeave;
begin
  if ShareGuardLock = nil then Exit;
  ShareGuardLock.Enter;
  try
    if ShareSessActive > 0 then Dec(ShareSessActive);
  finally
    ShareGuardLock.Leave;
  end;
end;

{ 登记一次认证失败并返回本次应等待的毫秒数：连续失败越多等待越久 }
function RegisterAuthFailureMS: DWORD;
var
  Fails: Integer;
begin
  Result := AUTH_FAIL_BASE_MS;
  if ShareGuardLock = nil then Exit;
  ShareGuardLock.Enter;
  try
    if (ShareAuthLastFailTick <> 0) and (GetTickCount - ShareAuthLastFailTick > 60000) then
      ShareAuthFailCount := 0;
    Inc(ShareAuthFailCount);
    ShareAuthLastFailTick := GetTickCount;
    Fails := ShareAuthFailCount;
  finally
    ShareGuardLock.Leave;
  end;
  Result := AUTH_FAIL_BASE_MS * DWORD(Fails);
  if Result > AUTH_FAIL_MAX_MS then Result := AUTH_FAIL_MAX_MS;
end;

procedure ResetAuthFailureCount;
begin
  if ShareGuardLock = nil then Exit;
  ShareGuardLock.Enter;
  try
    ShareAuthFailCount := 0;
    ShareAuthLastFailTick := 0;
  finally
    ShareGuardLock.Leave;
  end;
end;

{ 文件 SHA-256 缓存：按 路径 + 大小 + 修改时间 命中，避免 probe/续传时重复整文件哈希 }
type
  PServerHashProgCtx = ^TServerHashProgCtx;
  TServerHashProgCtx = record
    IO: TD7IO;
    RelPath: string;
    Stage: string;
    Total: Int64;
    LastSent: DWORD;
  end;

procedure ServerHashProgress(ADone: Int64; AData: Pointer);
var
  Ctx: PServerHashProgCtx;
  Hdr: TJSONObject;
  Pct: Integer;
  NowTick: DWORD;
begin
  Ctx := PServerHashProgCtx(AData);
  if (Ctx = nil) or (Ctx^.IO = nil) then Exit;
  NowTick := GetTickCount;
  // 底层哈希每约 700ms 才回调一次；这里保持同频推送，避免刷屏
  if (ADone > 0) and (ADone < Ctx^.Total) and (NowTick - Ctx^.LastSent < 500) then Exit;
  Ctx^.LastSent := NowTick;
  if Ctx^.Total > 0 then
    Pct := Integer(ADone * 100 div Ctx^.Total)
  else
    Pct := 100;
  if Pct < 0 then Pct := 0;
  if Pct > 100 then Pct := 100;
  Hdr := JsonNew;
  try
    JsonPutStr(Hdr, 'cmd', CMD_HASH_PROG);
    JsonPutStr(Hdr, 'path', Ctx^.RelPath);
    JsonPutStr(Hdr, 'stage', Ctx^.Stage);
    JsonPutInt(Hdr, 'done', ADone);
    JsonPutInt(Hdr, 'total', Ctx^.Total);
    JsonPutInt(Hdr, 'pct', Pct);
    WriteCtrlFrame(Ctx^.IO, Hdr);
  finally
    Hdr.Free;
  end;
end;

function CachedSha256ForFile(const APath: string; ASize: Int64;
  AIO: TD7IO = nil; const ARelPath: string = '';
  const AStage: string = ''): string;
var
  Age: Integer;
  I, Slot, Count, OldestIdx: Integer;
  OldestTick: DWORD;
  Found: Boolean;
  Ctx: TServerHashProgCtx;
begin
  Age := FileAge(APath);
  Result := '';
  Found := False;
  if ShareGuardLock <> nil then
  begin
    ShareGuardLock.Enter;
    try
      for I := 0 to High(ShareHashCache) do
        if SameText(ShareHashCache[I].Path, APath) and
           (ShareHashCache[I].Size = ASize) and (ShareHashCache[I].Age = Age) then
        begin
          Result := ShareHashCache[I].Sha;
          ShareHashCache[I].Tick := GetTickCount;
          Found := True;
          Break;
        end;
    finally
      ShareGuardLock.Leave;
    end;
  end;
  if Found then Exit;

  // V0.17：计算大文件摘要期间向客户端推送 HASHP 进度帧（客户端界面/日志显示服务端校验实况），
  // 同时避免客户端 120 秒等不到应答而误判超时失败。
  if (AIO <> nil) and (ASize >= 64 * 1024 * 1024) then
  begin
    Ctx.IO := AIO;
    Ctx.RelPath := ARelPath;
    Ctx.Stage := AStage;
    Ctx.Total := ASize;
    Ctx.LastSent := 0;
    Result := HashSha256HexFileProgressData(APath, ASize, @ServerHashProgress, @Ctx);
  end
  else
    Result := HashSha256HexFile(APath);
  if (Result = '') or (Age = -1) or (ShareGuardLock = nil) then Exit;
  ShareGuardLock.Enter;
  try
    Slot := -1;
    Count := Length(ShareHashCache);
    for I := 0 to Count - 1 do
      if SameText(ShareHashCache[I].Path, APath) then
      begin
        Slot := I;
        Break;
      end;
    if (Slot < 0) and (Count < SHARE_HASH_CACHE_MAX) then
    begin
      SetLength(ShareHashCache, Count + 1);
      Slot := Count;
    end;
    if Slot < 0 then
    begin
      OldestIdx := 0;
      OldestTick := ShareHashCache[0].Tick;
      for I := 1 to Count - 1 do
        if ShareHashCache[I].Tick < OldestTick then
        begin
          OldestTick := ShareHashCache[I].Tick;
          OldestIdx := I;
        end;
      Slot := OldestIdx;
    end;
    ShareHashCache[Slot].Path := APath;
    ShareHashCache[Slot].Size := ASize;
    ShareHashCache[Slot].Age := Age;
    ShareHashCache[Slot].Sha := Result;
    ShareHashCache[Slot].Tick := GetTickCount;
  finally
    ShareGuardLock.Leave;
  end;
end;

procedure HandleList(IO: TD7IO; const ARoots: TShareRoots; APeer: string; AReq: TJSONObject);
var
  Rel, Full, Mask, Name, Ext, RelChild, FullChild, SubRel: string;
  J, E: TJSONObject;
  Arr: TJSONArray;
  SR: TSearchRec;
  R, Count, DirCount, FileCount, RootIdx, I: Integer;
  TotalSize: Int64;
  Truncated: Boolean;
  DT: TDateTime;
  Attr: DWORD;
begin
  Rel := JsonStr(AReq, 'path');
  // 多目录共享且请求根路径：返回虚拟根下的各共享目录（别名文件夹）
  if (Rel = '') and (Length(ARoots) > 1) then
  begin
    J := JsonNew;
    Arr := TJSONArray.Create;
    try
      JsonPutStr(J, 'cmd', CMD_LIST_DATA);
      JsonPutStr(J, 'path', '');
      for I := 0 to High(ARoots) do
      begin
        E := JsonNew;
        try
          JsonPutStr(E, 'name', ARoots[I].Alias);
          JsonPutStr(E, 'path', ARoots[I].Alias);
          JsonPutBool(E, 'dir', True);
          JsonPutInt(E, 'size', 0);
          JsonPutStr(E, 'mtime', '');
          Arr.Add(E);
        except
          E.Free;
          raise;
        end;
      end;
      JsonPutBool(J, 'truncated', False);
      JsonPutInt(J, 'count', Length(ARoots));
      J.AddPair('entries', Arr);
      WriteCtrlFrame(IO, J);
      ShareLog('LIST', '成功', '', 0, '',
        Format('客户端=%s 列出虚拟根（多目录共享）共 %d 个共享目录：%s',
          [APeer, Length(ARoots), RootsCaption(ARoots)]));
    finally
      J.Free;
    end;
    Exit;
  end;

  if not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel) then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
    ShareLog('LIST', '拒绝', Rel, 0, '',
      Format('客户端=%s 列目录请求越界或非法："%s"（仅允许共享根内路径）',
        [APeer, Rel]), llWarn);
    Exit;
  end;
  if (not DirectoryExists(Full)) or IsReparsePoint(Full) then
  begin
    SendShareError(IO, ERR_NOT_FOUND, 'Directory not found');
    ShareLog('LIST', '失败', Rel, 0, '',
      Format('客户端=%s 列目录失败，目录不存在：相对路径="%s" 物理路径=%s',
        [APeer, Rel, Full]), llWarn);
    Exit;
  end;

  J := JsonNew;
  Arr := TJSONArray.Create;
  try
    JsonPutStr(J, 'cmd', CMD_LIST_DATA);
    JsonPutStr(J, 'path', Rel);
    Count := 0;
    DirCount := 0;
    FileCount := 0;
    TotalSize := 0;
    Truncated := False;
    Mask := IncludeTrailingPathDelimiter(Full) + '*.*';
    R := FindFirst(Mask, faAnyFile, SR);
    if R = 0 then
    try
      while R = 0 do
      begin
        Name := SR.Name;
        if (Name <> '.') and (Name <> '..') and
           (Pos('.~sharetmp.', LowerCase(Name)) = 0) then
        begin
          if Count >= MAX_SHARE_ENTRIES then
          begin
            Truncated := True;
            Break;
          end;
          FullChild := IncludeTrailingPathDelimiter(Full) + Name;
          Attr := GetFileAttributes(PChar(FullChild));
          if (Attr <> INVALID_FILE_ATTRIBUTES) and
             ((Attr and FILE_ATTRIBUTE_REPARSE_POINT) = 0) then
          begin
            if Rel = '' then RelChild := Name
            else RelChild := Rel + '/' + Name;
            Ext := '';
            if SR.Time > 0 then
            begin
              DT := FileDateToDateTime(SR.Time);
              Ext := FormatDateTime('yyyy-mm-dd hh:nn', DT);
            end;
            E := JsonNew;
            try
              JsonPutStr(E, 'name', Name);
              JsonPutStr(E, 'path', RelChild);
              JsonPutBool(E, 'dir', (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0);
              JsonPutInt(E, 'size', SR.Size);
              JsonPutStr(E, 'mtime', Ext);
              Arr.Add(E);
            except
              E.Free;
              raise;
            end;
            if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
              Inc(DirCount)
            else
            begin
              Inc(FileCount);
              Inc(TotalSize, SR.Size);
            end;
            Inc(Count);
          end;
        end;
        R := FindNext(SR);
      end;
    finally
      FindClose(SR);
    end;
    JsonPutBool(J, 'truncated', Truncated);
    JsonPutInt(J, 'count', Count);
    J.AddPair('entries', Arr);
    WriteCtrlFrame(IO, J);
    ShareLog('LIST', '成功', Rel, TotalSize, '',
      Format('客户端=%s 列目录 相对路径="%s" 物理路径=%s 条目=%d（目录 %d / 文件 %d）文件合计=%s 截断=%s',
        [APeer, Rel, Full, Count, DirCount, FileCount, FormatBytes(TotalSize),
         YesNo(Truncated)]));
  finally
    J.Free;
  end;
end;

procedure HandleRetr(IO: TD7IO; const ARoots: TShareRoots; AKey: TAesGcmKey;
  const APeer: string; AReq: TJSONObject; var ANonceSeq: Cardinal);
var
  Rel, Full, Sha, NonceB64: string;
  Offset, ToRead, PlainLen: Integer;
  Off64: Int64;
  Probe: Boolean;
  FileSize, Sent: Int64;
  NonceBase, Plain, Cipher: TBytes;
  FS: TFileStream;
  Hdr: TJSONObject;
  ChunkSize, Chunks: Integer;
  T0, LastLogTick: DWORD;
  RootIdx: Integer;
  SubRel: string;
  ProgReq: Boolean;
begin
  Rel := JsonStr(AReq, 'path');
  Probe := JsonBool(AReq, 'probe');
  ProgReq := JsonBool(AReq, 'prog', False);
  Off64 := JsonInt(AReq, 'offset', 0);
  Offset := 0;
  Full := '';
  FileSize := 0;
  Sha := '';
  if not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel) then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
    ShareLog('RETR', '拒绝', Rel, 0, '',
      Format('客户端=%s 下载请求越界或非法："%s"', [APeer, Rel]), llWarn);
    Exit;
  end;
  if (not FileExists(Full)) or IsReparsePoint(Full) then
  begin
    SendShareError(IO, ERR_NOT_FOUND, 'File not found');
    ShareLog('RETR', '失败', Rel, 0, '',
      Format('客户端=%s 下载失败，文件不存在：相对路径="%s" 物理路径=%s',
        [APeer, Rel, Full]), llWarn);
    Exit;
  end;
  if (Off64 < 0) or (Off64 > High(Integer)) then
  begin
    SendShareError(IO, ERR_BAD_REQUEST, 'Invalid resume offset');
    ShareLog('RETR', '失败', Rel, 0, '',
      Format('客户端=%s 下载失败，续传偏移非法：offset=%d', [APeer, Off64]), llWarn);
    Exit;
  end;
  Offset := Integer(Off64);

  FS := nil;
  Chunks := 0;
  Sent := 0;
  T0 := GetTickCount;
  LastLogTick := T0;
  try
    // V0.14：复用会话级密钥（AUTH_OK 时派生一次），probe 与每次传输不再重复 PBKDF2
    FS := TFileStream.Create(Full, fmOpenRead or fmShareDenyWrite);
    FileSize := FS.Size;
    if Offset > FileSize then Offset := Integer(FileSize);
    if ProgReq then
      Sha := CachedSha256ForFile(Full, FileSize, IO, Rel,
        '服务端计算文件 SHA-256（下载探测）')
    else
      Sha := CachedSha256ForFile(Full, FileSize);
    { V0.16：nonce 前缀改为会话内单调递增序号（4 字节大端），同一会话密钥下
      每个文件前缀唯一；旧实现每文件随机 4 字节，约 2^16 个文件即出现生日碰撞，
      相同密钥下 nonce 复用会破坏 AES-GCM 机密性与认证性。 }
    Inc(ANonceSeq);
    SetLength(NonceBase, 4);
    NonceBase[0] := Byte((ANonceSeq shr 24) and $FF);
    NonceBase[1] := Byte((ANonceSeq shr 16) and $FF);
    NonceBase[2] := Byte((ANonceSeq shr 8) and $FF);
    NonceBase[3] := Byte(ANonceSeq and $FF);
    NonceB64 := Base64FromBytes(NonceBase);
    ChunkSize := GSettings.ChunkSize;
    if (ChunkSize < 16384) or (ChunkSize > 4 * 1024 * 1024) then
      ChunkSize := SHARE_CHUNK_SIZE;

    if not Probe then
      ShareLog('RETR', '开始', Rel, FileSize, Sha,
        Format('客户端=%s 请求下载 相对路径="%s" 物理路径=%s 大小=%s 起始偏移=%d 分块=%d 字节 加密=AES-256-GCM',
          [APeer, Rel, Full, FormatBytes(FileSize), Offset, ChunkSize]));

    Hdr := JsonNew;
    try
      JsonPutStr(Hdr, 'cmd', CMD_RETR_OK);
      JsonPutStr(Hdr, 'path', Rel);
      JsonPutInt(Hdr, 'size', FileSize);
      JsonPutInt(Hdr, 'offset', Offset);
      JsonPutInt(Hdr, 'chunkSize', ChunkSize);
      JsonPutStr(Hdr, 'sha256', Sha);
      JsonPutStr(Hdr, 'nonce', NonceB64);
      WriteCtrlFrame(IO, Hdr);
    finally
      Hdr.Free;
    end;

    // V0.14：probe 只回元数据与摘要（下方立即发送 RETR_END），不进入数据块循环
    if not Probe then
    begin
      if Offset > 0 then FS.Seek(Offset, soFromBeginning);
      Sent := Offset;
      while FS.Position < FileSize do
      begin
        ChunkSize := GSettings.ChunkSize;
        if (ChunkSize < 16384) or (ChunkSize > 4 * 1024 * 1024) then
          ChunkSize := SHARE_CHUNK_SIZE;
        ToRead := ChunkSize;
        if FS.Position + ToRead > FileSize then
          ToRead := Integer(FileSize - FS.Position);
        SetLength(Plain, ToRead);
        PlainLen := FS.Read(Plain[0], ToRead);
        if PlainLen <= 0 then Break;
        SetLength(Plain, PlainLen);
        Cipher := AKey.EncryptChunk(Plain, FS.Position - PlainLen, NonceBase);
        Hdr := JsonNew;
        try
          JsonPutStr(Hdr, 'cmd', CMD_CHUNK);
          JsonPutStr(Hdr, 'path', Rel);
          JsonPutInt(Hdr, 'offset', FS.Position - PlainLen);
          JsonPutInt(Hdr, 'plainLen', PlainLen);
          WriteDataFrame(IO, Hdr, Cipher);
        finally
          Hdr.Free;
        end;
        Inc(Sent, PlainLen);
        Inc(Chunks);
        { V0.17：服务端进度日志降频为 1 秒一条（原 250ms，避免大文件日志暴涨） }
        if (GetTickCount - LastLogTick >= 1000) or (Sent >= FileSize) then
        begin
          LastLogTick := GetTickCount;
          ShareLog('RETRP', '发送中', Rel, Sent, Sha,
            Format('客户端=%s 块=%d 偏移=%d 本块=%d 已发/总量=%s/%s 进度=%.1f%% 加密=AES-256-GCM',
              [APeer, Chunks, FS.Position - PlainLen, PlainLen,
               FormatBytes(Sent), FormatBytes(FileSize),
               Sent * 100.0 / MaxI64(1, FileSize)]));
        end;
      end;
    end;

    Hdr := JsonNew;
    try
      JsonPutStr(Hdr, 'cmd', CMD_RETR_END);
      JsonPutStr(Hdr, 'path', Rel);
      JsonPutStr(Hdr, 'sha256', Sha);
      WriteCtrlFrame(IO, Hdr);
    finally
      Hdr.Free;
    end;
    if Probe then
      ShareLog('RETR', '探测', Rel, FileSize, Sha,
        Format('客户端=%s 探测元数据（不传输数据） 相对路径="%s" 物理路径=%s 大小=%s 分块=%d 字节',
          [APeer, Rel, Full, FormatBytes(FileSize), ChunkSize]))
    else
      ShareLog('RETR', '成功', Rel, FileSize, Sha,
        Format('客户端=%s 下载完成 相对路径="%s" 物理路径=%s 发送=%s/%s 块数=%d 耗时=%d ms 平均速率=%s',
          [APeer, Rel, Full, FormatBytes(Sent), FormatBytes(FileSize), Chunks,
           GetTickCount - T0, FormatSpeed(Sent * 1000.0 / (GetTickCount - T0 + 1))]));
  except
    on E: Exception do
    begin
      ShareLog('RETR', '失败', Rel, FileSize, '',
        Format('客户端=%s 下载中断 相对路径="%s" 物理路径=%s 已发送=%s 错误=%s: %s',
          [APeer, Rel, Full, FormatBytes(Sent), E.ClassName, E.Message]), llError);
      try
        SendShareError(IO, ERR_BAD_REQUEST, 'Transfer failed');
      except
      end;
    end;
  end;
  if FS <> nil then FS.Free;
end;

{ ---- STOR：客户端上传（AES-256-GCM 分块加密，先写临时文件再原子改名） ---- }
procedure HandleStor(IO: TD7IO; const ARoots: TShareRoots; AKey: TAesGcmKey;
  const APeer: string; AReq: TJSONObject);
var
  Rel, Full, Sha, NonceB64, TmpPath, Parent, Cmd, GotSha: string;
  Size, Done, Offset, PlainLen: Int64;
  NonceBase, Plain: TBytes;
  FS: TFileStream;
  Hdr, J: TJSONObject;
  Frame: TRecvFrame;
  ChunkSize, Chunks: Integer;
  T0, LastLogTick, SpeedTick: DWORD;
  SpeedBytes: Int64;
  Overwritten: Boolean;
  RootIdx: Integer;
  ProgReq: Boolean;
  ProgCtx: TServerHashProgCtx;
  SubRel: string;
begin
  FS := nil;
  TmpPath := '';
  Rel := '';
  Full := '';
  Size := 0;
  Sha := '';
  Done := 0;
  Chunks := 0;
  Overwritten := False;
  T0 := GetTickCount;
  LastLogTick := T0;
  SpeedTick := T0;
  SpeedBytes := 0;
  try
    try
      Rel := JsonStr(AReq, 'path');
      Size := JsonInt(AReq, 'size', 0);
      Sha := LowerCase(JsonStr(AReq, 'sha256'));
      NonceB64 := JsonStr(AReq, 'nonce');
      ProgReq := JsonBool(AReq, 'prog', False);

      if not PermAllowed(SHARE_PERM_UPLOAD) then
      begin
        SendShareError(IO, ERR_READ_ONLY, 'Upload not permitted');
        ShareLog('STOR', '拒绝', Rel, Size, Sha,
          Format('客户端=%s 上传被拒：共享方未授予上传权限（当前权限：%s）',
            [APeer, SharePermsText(ShareEffectivePerms)]), llWarn);
        Exit;
      end;
      if (Rel = '') or (not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel)) or
         (SubRel = '') then
      begin
        SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
        ShareLog('STOR', '拒绝', Rel, Size, Sha,
          Format('客户端=%s 上传被拒：路径越界或非法（仅允许共享根内路径）',
            [APeer]), llWarn);
        Exit;
      end;
      if DirectoryExists(Full) then
      begin
        SendShareError(IO, ERR_BAD_REQUEST, 'Target is a directory');
        ShareLog('STOR', '失败', Rel, Size, Sha,
          Format('客户端=%s 上传失败：目标是已存在的目录 物理路径=%s',
            [APeer, Full]), llWarn);
        Exit;
      end;
      Parent := ExtractFileDir(Full);
      if (not DirectoryExists(Parent)) or IsReparsePoint(Parent) then
      begin
        SendShareError(IO, ERR_NOT_FOUND, 'Parent directory not found');
        ShareLog('STOR', '失败', Rel, Size, Sha,
          Format('客户端=%s 上传失败：父目录不存在 物理路径=%s',
            [APeer, Full]), llWarn);
        Exit;
      end;
      if FileExists(Full) then
      begin
        if not PermAllowed(SHARE_PERM_OVERWRITE) then
        begin
          SendShareError(IO, ERR_READ_ONLY, 'Overwrite not permitted');
          ShareLog('STOR', '拒绝', Rel, Size, Sha,
            Format('客户端=%s 上传被拒：目标文件已存在且共享方未授予覆盖权限（当前权限：%s）物理路径=%s',
              [APeer, SharePermsText(ShareEffectivePerms), Full]), llWarn);
          Exit;
        end;
        if IsReparsePoint(Full) then
        begin
          SendShareError(IO, ERR_PATH_DENIED, 'Invalid target');
          ShareLog('STOR', '拒绝', Rel, Size, Sha,
            Format('客户端=%s 上传被拒：目标为 reparse point/符号链接', [APeer]), llWarn);
          Exit;
        end;
        Overwritten := True;
      end;
      if Size < 0 then
      begin
        SendShareError(IO, ERR_BAD_REQUEST, 'Invalid size');
        ShareLog('STOR', '失败', Rel, Size, Sha,
          Format('客户端=%s 上传失败：文件大小非法 size=%d', [APeer, Size]), llWarn);
        Exit;
      end;
      NonceBase := BytesFromBase64(NonceB64);
      if Length(NonceBase) < 4 then
      begin
        SendShareError(IO, ERR_BAD_REQUEST, 'Invalid nonce');
        ShareLog('STOR', '失败', Rel, Size, Sha,
          Format('客户端=%s 上传失败：加密 nonce 非法', [APeer]), llWarn);
        Exit;
      end;

      // V0.14：复用会话级密钥（AUTH_OK 时派生一次）
      // V0.14：临时文件按线程唯一，避免两个并发上传同一目标时互相覆盖
      TmpPath := Full + '.~sharetmp.' + IntToHex(GetCurrentThreadId, 8);
      if FileExists(TmpPath) then DeleteFile(TmpPath);
      FS := TFileStream.Create(TmpPath, fmCreate);
      ChunkSize := GSettings.ChunkSize;
      if (ChunkSize < 16384) or (ChunkSize > 4 * 1024 * 1024) then
        ChunkSize := SHARE_CHUNK_SIZE;

      ShareLog('STOR', '开始', Rel, Size, Sha,
        Format('客户端=%s 请求上传 相对路径="%s" 物理路径=%s 大小=%s 覆盖已有=%s 加密=AES-256-GCM',
          [APeer, Rel, Full, FormatBytes(Size), YesNo(Overwritten)]));

      Hdr := JsonNew;
      try
        JsonPutStr(Hdr, 'cmd', CMD_STOR_READY);
        JsonPutStr(Hdr, 'path', Rel);
        JsonPutInt(Hdr, 'chunkSize', ChunkSize);
        WriteCtrlFrame(IO, Hdr);
      finally
        Hdr.Free;
      end;

      Done := 0;
      while True do
      begin
        Frame := ReadFrame(IO, 300000);
        J := Frame.Header;
        try
          Cmd := FrameCmd(Frame);
          if (Cmd = CMD_CHUNK) and (Frame.Kind = fkData) then
          begin
            Offset := JsonInt(J, 'offset', -1);
            PlainLen := JsonInt(J, 'plainLen', -1);
            if (Offset <> Done) or (PlainLen < 0) or (PlainLen > 4 * 1024 * 1024) then
              raise Exception.Create('Bad chunk offset');
            if not AKey.DecryptChunk(Frame.Payload, Offset, NonceBase, Plain) then
              raise Exception.Create('Chunk auth failed');
            if Int64(Length(Plain)) <> PlainLen then
              raise Exception.Create('Chunk length mismatch');
            if PlainLen > 0 then FS.WriteBuffer(Plain[0], Integer(PlainLen));
            Inc(Done, PlainLen);
            Inc(Chunks);
            { V0.18：共享服务端接收上传速率（500ms 采样，按线程槽位发布到速度曲线） }
            if GetTickCount - SpeedTick >= 500 then
            begin
              SetShareUploadSpeedBps(GetCurrentThreadId,
                (Done - SpeedBytes) * 1000.0 / (GetTickCount - SpeedTick + 1));
              SpeedTick := GetTickCount;
              SpeedBytes := Done;
            end;
            { V0.17：服务端上传进度日志降频为 1 秒一条 }
            if (GetTickCount - LastLogTick >= 1000) or (Done >= Size) then
            begin
              LastLogTick := GetTickCount;
              ShareLog('STORP', '接收中', Rel, Done, Sha,
                Format('客户端=%s 块=%d 偏移=%d 本块=%d 已收/总量=%s/%s 进度=%.1f%% 加密=AES-256-GCM 逐块认证=通过',
                  [APeer, Chunks, Offset, PlainLen, FormatBytes(Done),
                   FormatBytes(Size), Done * 100.0 / MaxI64(1, Size)]));
            end;
            SetLength(Plain, 0);
            if Done > Size then raise Exception.Create('Size exceeded');
          end
          else if Cmd = CMD_STOR_END then
          begin
            GotSha := LowerCase(JsonStr(J, 'sha256'));
            if (JsonInt(J, 'size', -1) <> Size) or (Done <> Size) then
              raise Exception.Create('Size mismatch');
            if (GotSha = '') or (Sha = '') or (GotSha <> Sha) then
              raise Exception.Create('Digest mismatch');
            Break;
          end
          else
            raise Exception.Create('Unexpected frame: ' + Cmd);
        finally
          SetLength(Frame.Payload, 0);
          J.Free;
        end;
      end;

      FS.Free;
      FS := nil;
      // V0.17：上传落盘后服务端整文件校验同样推送进度帧（客户端不再“上传 100% 后假死”）
      if ProgReq and (Size >= 64 * 1024 * 1024) then
      begin
        ProgCtx.IO := IO;
        ProgCtx.RelPath := Rel;
        ProgCtx.Stage := '服务端校验上传文件 SHA-256';
        ProgCtx.Total := Size;
        ProgCtx.LastSent := 0;
        GotSha := LowerCase(HashSha256HexFileProgressData(TmpPath, Size,
          @ServerHashProgress, @ProgCtx));
      end
      else
        GotSha := LowerCase(HashSha256HexFile(TmpPath));
      if GotSha <> Sha then
        raise Exception.Create('SHA-256 verify failed');
      if FileExists(Full) then
      begin
        if not PermAllowed(SHARE_PERM_OVERWRITE) then
          raise Exception.Create('Overwrite not permitted');
        if not DeleteFile(Full) then
          raise Exception.Create('Cannot replace target');
      end;
      if not RenameFile(TmpPath, Full) then
        raise Exception.Create('Cannot finalize upload');
      TmpPath := '';

      Hdr := JsonNew;
      try
        JsonPutStr(Hdr, 'cmd', CMD_STOR_OK);
        JsonPutStr(Hdr, 'path', Rel);
        JsonPutInt(Hdr, 'size', Size);
        JsonPutStr(Hdr, 'sha256', Sha);
        WriteCtrlFrame(IO, Hdr);
      finally
        Hdr.Free;
      end;
      ShareLog('STOR', '成功', Rel, Size, Sha,
        Format('客户端=%s 上传完成 相对路径="%s" 物理路径=%s 接收=%s 块数=%d 覆盖已有=%s 耗时=%d ms 平均速率=%s SHA-256 终验通过',
          [APeer, Rel, Full, FormatBytes(Size), Chunks, YesNo(Overwritten),
           GetTickCount - T0, FormatSpeed(Size * 1000.0 / (GetTickCount - T0 + 1))]));
    except
      on E: Exception do
      begin
        if FS <> nil then
        begin
          FS.Free;
          FS := nil;
        end;
        if TmpPath <> '' then
        begin
          try
            DeleteFile(TmpPath);
          except
          end;
          TmpPath := '';
        end;
        ShareLog('STOR', '失败', Rel, Size, '',
          Format('客户端=%s 上传中断 相对路径="%s" 物理路径=%s 已接收=%s/%s 块数=%d 错误=%s: %s',
            [APeer, Rel, Full, FormatBytes(Done), FormatBytes(Size), Chunks,
             E.ClassName, E.Message]), llError);
        try
          SendShareError(IO, ERR_BAD_REQUEST, 'Upload failed: ' + E.Message);
        except
        end;
      end;
    end;
  finally
    ClearShareUploadSpeedBps(GetCurrentThreadId);
    if FS <> nil then FS.Free;
    if TmpPath <> '' then
    begin
      try
        DeleteFile(TmpPath);
      except
      end;
    end;
  end;
end;

{ ---- MKDIR：新建单级目录（父目录必须已存在且在根内） ---- }
procedure HandleMkdir(IO: TD7IO; const ARoots: TShareRoots; APeer: string; AReq: TJSONObject);
var
  Rel, Full, Parent: string;
  Hdr: TJSONObject;
  RootIdx: Integer;
  SubRel: string;
begin
  if not PermAllowed(SHARE_PERM_MKDIR) then
  begin
    SendShareError(IO, ERR_READ_ONLY, 'Create directory not permitted');
    ShareLog('MKDIR', '拒绝', JsonStr(AReq, 'path'), 0, '',
      Format('客户端=%s 新建目录被拒：共享方未授予新建文件夹权限（当前权限：%s）',
        [APeer, SharePermsText(ShareEffectivePerms)]), llWarn);
    Exit;
  end;
  Rel := JsonStr(AReq, 'path');
  if (Rel = '') or (not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel)) or
     (SubRel = '') then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
    ShareLog('MKDIR', '拒绝', Rel, 0, '',
      Format('客户端=%s 新建目录被拒：路径越界或非法', [APeer]), llWarn);
    Exit;
  end;
  if DirectoryExists(Full) or FileExists(Full) then
  begin
    SendShareError(IO, ERR_BAD_REQUEST, 'Already exists');
    ShareLog('MKDIR', '失败', Rel, 0, '',
      Format('客户端=%s 新建目录失败：目标已存在 物理路径=%s', [APeer, Full]), llWarn);
    Exit;
  end;
  Parent := ExtractFileDir(Full);
  if (not DirectoryExists(Parent)) or IsReparsePoint(Parent) then
  begin
    SendShareError(IO, ERR_NOT_FOUND, 'Parent directory not found');
    ShareLog('MKDIR', '失败', Rel, 0, '',
      Format('客户端=%s 新建目录失败：父目录不存在 物理路径=%s', [APeer, Full]), llWarn);
    Exit;
  end;
  if not CreateDir(Full) then
  begin
    SendShareError(IO, ERR_BAD_REQUEST, 'Cannot create directory');
    ShareLog('MKDIR', '失败', Rel, 0, '',
      Format('客户端=%s 新建目录失败：系统拒绝创建 物理路径=%s', [APeer, Full]), llError);
    Exit;
  end;
  Hdr := JsonNew;
  try
    JsonPutStr(Hdr, 'cmd', CMD_MKDIR_OK);
    JsonPutStr(Hdr, 'path', Rel);
    WriteCtrlFrame(IO, Hdr);
  finally
    Hdr.Free;
  end;
  ShareLog('MKDIR', '成功', Rel, 0, '',
    Format('客户端=%s 新建目录成功 相对路径="%s" 物理路径=%s', [APeer, Rel, Full]));
end;

{ ---- DELE：删除文件，或删除空目录（禁止删除共享根与 reparse point） ---- }
{ 递归删除目录树：先删文件与子目录，最后删空目录；不跟随 reparse point（直接拒绝） }
function DeleteTree(const ADir: string; ADepth: Integer;
  var AFiles, ADirs: Integer; out AErr: string): Boolean;
var
  Mask, Name, Full: string;
  SR: TSearchRec;
  R: Integer;
  Attr: DWORD;
begin
  Result := False;
  if ADepth > MAX_SHARE_DEPTH then
  begin
    AErr := '目录层级过深，已拒绝递归删除';
    Exit;
  end;
  Mask := IncludeTrailingPathDelimiter(ADir) + '*.*';
  R := FindFirst(Mask, faAnyFile, SR);
  if R <> 0 then
  begin
    AErr := '无法枚举目录：' + ADir;
    Exit;
  end;
  try
    repeat
      Name := SR.Name;
      if (Name = '.') or (Name = '..') then Continue;
      Full := IncludeTrailingPathDelimiter(ADir) + Name;
      Attr := GetFileAttributes(PChar(Full));
      if Attr = INVALID_FILE_ATTRIBUTES then
      begin
        AErr := '无法读取属性：' + Full;
        Exit;
      end;
      if (Attr and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
      begin
        AErr := '目录内含符号链接/联接点，已拒绝递归删除：' + Full;
        Exit;
      end;
      if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
      begin
        if not DeleteTree(Full, ADepth + 1, AFiles, ADirs, AErr) then Exit;
      end
      else
      begin
        if (Attr and FILE_ATTRIBUTE_READONLY) <> 0 then
          SetFileAttributes(PChar(Full), FILE_ATTRIBUTE_NORMAL);
        if not DeleteFile(Full) then
        begin
          AErr := '删除文件失败：' + Full;
          Exit;
        end;
        Inc(AFiles);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  if not RemoveDir(ADir) then
  begin
    AErr := '删除目录失败（可能被占用或只读）：' + ADir;
    Exit;
  end;
  Inc(ADirs);
  Result := True;
end;

{ ---- DELE：删除文件或目录（目录可非空，递归删除；禁止删除共享根与 reparse point） ---- }
procedure HandleDele(IO: TD7IO; const ARoots: TShareRoots; APeer: string; AReq: TJSONObject);
var
  Rel, Full, Kind, Err, SubRel: string;
  Hdr: TJSONObject;
  RootIdx, Files, Dirs: Integer;
begin
  if not PermAllowed(SHARE_PERM_DELETE) then
  begin
    SendShareError(IO, ERR_READ_ONLY, 'Delete not permitted');
    ShareLog('DELE', '拒绝', JsonStr(AReq, 'path'), 0, '',
      Format('客户端=%s 删除被拒：共享方未授予删除权限（当前权限：%s）',
        [APeer, SharePermsText(ShareEffectivePerms)]), llWarn);
    Exit;
  end;
  Rel := JsonStr(AReq, 'path');
  if (Rel = '') or (not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel)) or
     (SubRel = '') then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
    ShareLog('DELE', '拒绝', Rel, 0, '',
      Format('客户端=%s 删除被拒：路径越界或非法（含共享根目录保护）', [APeer]), llWarn);
    Exit;
  end;
  if IsReparsePoint(Full) then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Invalid target');
    ShareLog('DELE', '拒绝', Rel, 0, '',
      Format('客户端=%s 删除被拒：目标为 reparse point/符号链接 物理路径=%s',
        [APeer, Full]), llWarn);
    Exit;
  end;

  Files := 0;
  Dirs := 0;
  if FileExists(Full) then
  begin
    Kind := '文件';
    if not DeleteFile(Full) then
    begin
      SendShareError(IO, ERR_BAD_REQUEST, 'Delete failed');
      ShareLog('DELE', '失败', Rel, 0, '',
        Format('客户端=%s 删除文件失败：系统拒绝删除 物理路径=%s', [APeer, Full]), llError);
      Exit;
    end;
    Inc(Files);
  end
  else if DirectoryExists(Full) then
  begin
    Kind := '目录（含全部内容）';
    Err := '';
    if not DeleteTree(Full, 0, Files, Dirs, Err) then
    begin
      SendShareError(IO, ERR_BAD_REQUEST, Err);
      ShareLog('DELE', '失败', Rel, 0, '',
        Format('客户端=%s 删除目录失败：%s 计划删除文件=%d 目录=%d 物理路径=%s',
          [APeer, Err, Files, Dirs, Full]), llError);
      Exit;
    end;
  end
  else
  begin
    SendShareError(IO, ERR_NOT_FOUND, 'Not found');
    ShareLog('DELE', '失败', Rel, 0, '',
      Format('客户端=%s 删除失败：目标不存在 物理路径=%s', [APeer, Full]), llWarn);
    Exit;
  end;

  Hdr := JsonNew;
  try
    JsonPutStr(Hdr, 'cmd', CMD_DELE_OK);
    JsonPutStr(Hdr, 'path', Rel);
    JsonPutInt(Hdr, 'files', Files);
    JsonPutInt(Hdr, 'dirs', Dirs);
    WriteCtrlFrame(IO, Hdr);
  finally
    Hdr.Free;
  end;
  ShareLog('DELE', '成功', Rel, 0, '',
    Format('客户端=%s 删除%s成功 相对路径="%s" 物理路径=%s 删除文件=%d 删除目录=%d',
      [APeer, Kind, Rel, Full, Files, Dirs]));
end;

{ ---- REN：同目录内重命名（文件或目录），新名字禁止包含路径分隔符与非法字符 ---- }
procedure HandleRen(IO: TD7IO; const ARoots: TShareRoots; APeer: string; AReq: TJSONObject);
var
  Rel, Full, NewName, NewFull, NewRel, SubRel, ErrId: string;
  Hdr: TJSONObject;
  RootIdx, P: Integer;
begin
  if not PermAllowed(SHARE_PERM_RENAME) then
  begin
    SendShareError(IO, ERR_READ_ONLY, 'Rename not permitted');
    ShareLog('REN', '拒绝', JsonStr(AReq, 'path'), 0, '',
      Format('客户端=%s 重命名被拒：共享方未授予重命名权限（当前权限：%s）',
        [APeer, SharePermsText(ShareEffectivePerms)]), llWarn);
    Exit;
  end;
  Rel := JsonStr(AReq, 'path');
  NewName := Trim(JsonStr(AReq, 'name'));
  if (Rel = '') or (not ResolveInRoots(ARoots, Rel, Full, RootIdx, SubRel)) or
     (SubRel = '') then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
    ShareLog('REN', '拒绝', Rel, 0, '',
      Format('客户端=%s 重命名被拒：路径越界或非法（共享根不可重命名）', [APeer]), llWarn);
    Exit;
  end;
  if not ValidEntryName(NewName) then
  begin
    SendShareError(IO, ERR_BAD_REQUEST, 'Illegal name');
    ShareLog('REN', '拒绝', Rel, 0, '',
      Format('客户端=%s 重命名被拒：新名称非法（"%s"）', [APeer, NewName]), llWarn);
    Exit;
  end;
  if (not FileExists(Full)) and (not DirectoryExists(Full)) then
  begin
    SendShareError(IO, ERR_NOT_FOUND, 'Not found');
    ShareLog('REN', '失败', Rel, 0, '',
      Format('客户端=%s 重命名失败：源不存在 物理路径=%s', [APeer, Full]), llWarn);
    Exit;
  end;
  if IsReparsePoint(Full) then
  begin
    SendShareError(IO, ERR_PATH_DENIED, 'Invalid target');
    ShareLog('REN', '拒绝', Rel, 0, '',
      Format('客户端=%s 重命名被拒：目标是符号链接/联接点 物理路径=%s', [APeer, Full]), llWarn);
    Exit;
  end;
  NewFull := ExtractFileDir(Full) + '\' + NewName;
  if NewFull = Full then
  begin
    // 名称未变：直接返回成功（幂等）
    NewRel := Rel;
  end
  else
  begin
    if (FileExists(NewFull)) or (DirectoryExists(NewFull)) then
    begin
      SendShareError(IO, ERR_EXISTS, 'Target already exists');
      ShareLog('REN', '失败', Rel, 0, '',
        Format('客户端=%s 重命名失败：目标名称已存在 新名称="%s" 物理路径=%s',
          [APeer, NewName, NewFull]), llWarn);
      Exit;
    end;
    if not PathComponentsSafe(ExcludeTrailingPathDelimiter(ExpandFileName(ARoots[RootIdx].Path)), NewFull) then
    begin
      SendShareError(IO, ERR_PATH_DENIED, 'Path outside shared root');
      ShareLog('REN', '拒绝', Rel, 0, '',
        Format('客户端=%s 重命名被拒：目标路径越界或含链接 物理路径=%s', [APeer, NewFull]), llWarn);
      Exit;
    end;
    if not RenameFile(Full, NewFull) then
    begin
      SendShareError(IO, ERR_BAD_REQUEST, 'Rename failed');
      ShareLog('REN', '失败', Rel, 0, '',
        Format('客户端=%s 重命名失败：系统拒绝改名（可能被占用） 物理路径=%s -> %s',
          [APeer, Full, NewFull]), llError);
      Exit;
    end;
    // 计算新的相对路径（保留所在目录前缀）
    P := LastDelimiter('\/', Rel);
    if P > 0 then
      NewRel := Copy(Rel, 1, P) + NewName
    else
      NewRel := NewName;
  end;
  Hdr := JsonNew;
  try
    JsonPutStr(Hdr, 'cmd', CMD_REN_OK);
    JsonPutStr(Hdr, 'path', Rel);
    JsonPutStr(Hdr, 'newpath', NewRel);
    JsonPutStr(Hdr, 'name', NewName);
    WriteCtrlFrame(IO, Hdr);
  finally
    Hdr.Free;
  end;
  ShareLog('REN', '成功', Rel, 0, '',
    Format('客户端=%s 重命名成功 相对路径="%s" -> "%s" 物理路径=%s -> %s',
      [APeer, Rel, NewRel, Full, NewFull]));
end;

var
  GLastProbeLogTick: DWORD = 0;
  GProbeSuppressed: Integer = 0;

{ V0.15：判断收到的数据是否明文文本协议（HTTP 代理 CONNECT/GET、端口扫描等）。 }
function IsTextProbeError(const AMsg: string): Boolean;
var
  P: Integer;
  V: Int64;
  First: Byte;
begin
  Result := False;
  P := Pos('帧长度非法: ', AMsg);
  if P < 1 then Exit;
  V := StrToInt64Def(Trim(Copy(AMsg, P + Length('帧长度非法: '), MaxInt)), -1);
  if (V < 0) or (V > High(Cardinal)) then Exit;
  First := Byte(Cardinal(V) shr 24);
  Result := ((First >= $20) and (First <= $7E)) or (First = $0D) or (First = $0A);
end;

procedure ShareLogProbe(const APeer, ASample: string);
var
  Tick: DWORD;
  DoLog: Boolean;
  Sup: Integer;
begin
  Tick := GetTickCount;
  DoLog := False;
  Sup := 0;
  if ShareGuardLock <> nil then
  begin
    ShareGuardLock.Enter;
    try
      if (GLastProbeLogTick = 0) or (Tick - GLastProbeLogTick >= 60000) then
      begin
        DoLog := True;
        Sup := GProbeSuppressed;
        GProbeSuppressed := 0;
        GLastProbeLogTick := Tick;
      end
      else
        Inc(GProbeSuppressed);
    finally
      ShareGuardLock.Leave;
    end;
  end;
  if DoLog then
    ShareLog('PROBE', '忽略', '', 0, '',
      Format('检测到非共享协议文本探测（疑似 HTTP 代理/端口扫描）来源=%s 样本="%s"，已静默断开；此前 60 秒内共忽略 %d 次',
        [APeer, ASample, Sup]), llWarn);
end;

procedure HandleShareSession(AContext: TIdContext);
var
  IO: TD7IO;
  Salt: TBytes;
  SaltHex, Cmd, Digest, Peer, EndReason: string;
  Frame: TRecvFrame;
  J, Resp: TJSONObject;
  SessionKey: TAesGcmKey;
  Authed: Boolean;
  Roots: TShareRoots;
  T0: DWORD;
  CmdCount: Integer;
  SessionLogged: Boolean;
  SuppressLog: Boolean;
  NonceSeq: Cardinal;
begin
  Peer := AContext.Binding.PeerIP + ':' + IntToStr(AContext.Binding.PeerPort);
  NonceSeq := 0;
  // V0.15：不再在握手前阻塞探测；改为“延迟记账”——只有收到合法协议帧才记录 CONNECT/AUTH，
  // 未收到任何协议帧就断开/文本帧长度非法的连接一律按探测静默丢弃并节流汇总，
  // 从根上消除代理/扫描导致的 CONNECT/DISCONNECT 日志风暴。
  SuppressLog := False;
  SessionLogged := False;
  Roots := LoadShareRoots;
  if (Length(Roots) = 0) or (ShareKeyPassword = '') then
  begin
    ShareLog('CONNECT', '拒绝', '', 0, '',
      Format('客户端=%s 尝试接入，但共享会话配置不完整（共享目录数=%d 口令长度=%d），已断开',
        [Peer, Length(Roots), Length(ShareKeyPassword)]), llWarn);
    AContext.Connection.Disconnect;
    Exit;
  end;

  if not ShareSessEnter then
  begin
    ShareLog('CONNECT', '拒绝', '', 0, '',
      Format('客户端=%s 尝试接入，但并发共享会话已达上限（%d），已断开',
        [Peer, MAX_SHARE_SESSIONS]), llWarn);
    try
      AContext.Connection.Disconnect;
    except
    end;
    Exit;
  end;

  try
  T0 := GetTickCount;
  CmdCount := 0;
  EndReason := '';

  IO := TD7IO.Create(AContext.Connection.IOHandler);
  SessionKey := nil;
  Salt := CryptoRandomBytes(CNG_SALT_LEN);
  SaltHex := Base64FromBytes(Salt);
  Authed := False;
  try
    Resp := JsonNew;
    try
      JsonPutStr(Resp, 'cmd', CMD_AUTH_CHALLENGE);
      JsonPutStr(Resp, 'salt', SaltHex);
      JsonPutStr(Resp, 'caps', 'auth');
      JsonPutInt(Resp, 'chunkSize', GSettings.ChunkSize);
      WriteCtrlFrame(IO, Resp);
    finally
      Resp.Free;
    end;
    while True do
    begin
      Frame := ReadFrame(IO, 120000);
      J := Frame.Header;
      if J = nil then
      begin
        EndReason := '客户端关闭连接（未再发送控制帧）';
        Break;
      end;
      if not SessionLogged then
      begin
        SessionLogged := True;
        ShareLog('CONNECT', '接入', '', 0, '',
          Format('客户端=%s 建立共享会话连接（共享目录 %d 个：%s，权限=%s）',
            [Peer, Length(Roots), RootsCaption(Roots), SharePermsText(ShareEffectivePerms)]));
        ShareLog('AUTH', '挑战', '', 0, '',
          Format('已向客户端=%s 下发认证挑战（salt=%d 字节，SHA-256 挑战应答，口令不以明文传输）',
            [Peer, Length(Salt)]));
      end;
      try
        Cmd := FrameCmd(Frame);
        Inc(CmdCount);
        if not Authed then
        begin
          if Cmd <> CMD_AUTH_REQ then
          begin
            SendShareError(IO, ERR_UNAUTHORIZED, 'Authentication required');
            ShareLog('AUTH', '拒绝', '', 0, '',
              Format('客户端=%s 未认证即发送命令 "%s"，已断开', [Peer, Cmd]), llWarn);
            EndReason := '未认证即发送命令，被服务端断开';
            Break;
          end;
          Digest := JsonStr(J, 'digest');
          if not SafeSameText(Digest, ShareAuthDigest(ShareKeyPassword, SaltHex)) then
          begin
            // V0.14：认证失败按连续次数递增等待（250ms 起，封顶 3s），减缓暴力猜测口令
            Sleep(RegisterAuthFailureMS);
            Resp := JsonNew;
            try
              JsonPutStr(Resp, 'cmd', CMD_AUTH_FAIL);
              JsonPutStr(Resp, 'msg', 'Invalid share password');
              WriteCtrlFrame(IO, Resp);
            finally
              Resp.Free;
            end;
            ShareLog('AUTH', '拒绝', '', 0, '',
              Format('客户端=%s 口令认证失败（摘要不匹配），已断开', [Peer]), llWarn);
            EndReason := '口令认证失败，被服务端断开';
            Break;
          end;
          Authed := True;
          ResetAuthFailureCount;
          // V0.14：认证通过后派生一次会话级 AES 密钥，供本次连接所有 RETR/STOR 复用
          SessionKey := TAesGcmKey.CreateFromPassword(ShareKeyPassword, Salt);
          Resp := JsonNew;
          try
            JsonPutStr(Resp, 'cmd', CMD_AUTH_OK);
            JsonPutStr(Resp, 'root', RootsCaption(Roots));
            JsonPutInt(Resp, 'rootCount', Length(Roots));
            if ShareEffectivePerms = SHARE_PERM_DOWNLOAD then
              JsonPutStr(Resp, 'mode', 'read-only')
            else
              JsonPutStr(Resp, 'mode', 'custom');
            JsonPutInt(Resp, 'perms', ShareEffectivePerms);
            JsonPutStr(Resp, 'caps', PermCaps);
            WriteCtrlFrame(IO, Resp);
          finally
            Resp.Free;
          end;
          ShareLog('AUTH', '成功', '', 0, '',
            Format('客户端=%s 认证通过 权限位=%d 权限=%s 能力=%s 共享目录(%d)=%s',
              [Peer, ShareEffectivePerms, SharePermsText(ShareEffectivePerms),
               PermCaps, Length(Roots), RootsCaption(Roots)]));
          Continue;
        end;

        if Cmd = CMD_QUIT then
        begin
          EndReason := '客户端主动退出（QUIT）';
          Break;
        end;
        if Cmd = CMD_LIST then
          HandleList(IO, Roots, Peer, J)
        else if Cmd = CMD_RETR then
        begin
          if not PermAllowed(SHARE_PERM_DOWNLOAD) then
          begin
            SendShareError(IO, ERR_READ_ONLY, 'Download not permitted');
            ShareLog('RETR', '拒绝', JsonStr(J, 'path'), 0, '',
              Format('客户端=%s 下载被拒：共享方未授予下载权限（当前权限：%s）',
                [Peer, SharePermsText(ShareEffectivePerms)]), llWarn);
          end
          else
            HandleRetr(IO, Roots, SessionKey, Peer, J, NonceSeq);
        end
        else if Cmd = CMD_STOR then
          HandleStor(IO, Roots, SessionKey, Peer, J)
        else if Cmd = CMD_MKDIR then
          HandleMkdir(IO, Roots, Peer, J)
        else if Cmd = CMD_DELE then
          HandleDele(IO, Roots, Peer, J)
        else if Cmd = CMD_REN then
          HandleRen(IO, Roots, Peer, J)
        else
        begin
          SendShareError(IO, ERR_BAD_REQUEST, 'Unknown command: ' + Cmd);
          ShareLog('CMD', '拒绝', '', 0, '',
            Format('客户端=%s 发送未知命令 "%s"，已拒绝', [Peer, Cmd]), llWarn);
        end;
      finally
        if Frame.Payload <> nil then SetLength(Frame.Payload, 0);
        J.Free;
      end;
    end;
  except
    on E: EIdConnClosedGracefully do
    begin
      if not SessionLogged then
      begin
        // 未完成任何协议帧即断开（端口探活/代理预检/连接后立即关闭）：按探测静默处理
        SuppressLog := True;
        ShareLogProbe(Peer, '<连接后立即断开>');
      end
      else
        EndReason := '客户端正常关闭连接（EOF）';
    end;
    on E: EIdReadTimeout do
    begin
      if not SessionLogged then
      begin
        SuppressLog := True;
        ShareLogProbe(Peer, '<连接后空闲超时未发送协议帧>');
      end
      else
        EndReason := '读取超时（120 秒无新请求）';
    end;
    on E: Exception do
    begin
      if not SessionLogged then
      begin
        // 握手阶段收到文本/非共享协议数据：视为探测，只做节流汇总，不写 ERROR/DISCONNECT
        SuppressLog := True;
        if IsTextProbeError(E.Message) then
          ShareLogProbe(Peer, '疑似 HTTP 文本探测（' + Copy(Trim(E.Message), 1, 60) + '）')
        else
          ShareLogProbe(Peer, Copy(Trim(E.Message), 1, 80));
      end
      else
      begin
        EndReason := '连接异常: ' + E.ClassName + ': ' + E.Message;
        ShareLog('ERROR', '异常', '', 0, '', 
          Format('客户端=%s 共享会话异常（已认证=%s）：%s: %s',
            [Peer, YesNo(Authed), E.ClassName, E.Message]), llError);
        try
          if Authed then SendShareError(IO, ERR_BAD_REQUEST, 'Protocol error');
        except
        end;
      end;
    end;
  end;
  if (not SessionLogged) and (not SuppressLog) then
  begin
    SuppressLog := True;
    ShareLogProbe(Peer, '<未完成握手即断开>');
  end;
  try
    AContext.Connection.Disconnect;
  except
  end;
  IO.Free;
  SessionKey.Free;
  if not SuppressLog then
    ShareLog('DISCONNECT', '会话结束', '', 0, '',
      Format('客户端=%s 原因=%s 已认证=%s 命令数=%d 会话时长=%d ms',
        [Peer, EndReason, YesNo(Authed), CmdCount, GetTickCount - T0]));
  finally
    ShareSessLeave;
  end;
end;

initialization
  ShareGuardLock := TCriticalSection.Create;

finalization
  ShareGuardLock.Free;

end.
