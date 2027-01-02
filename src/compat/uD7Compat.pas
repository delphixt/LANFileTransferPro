unit uD7Compat;

{ Delphi 7 compatibility layer.
  Replaces high-version RTL units (System.IOUtils, System.Generics.Collections,
  System.Hash, System.ZLib, System.NetEncoding) with:
  - CnPack D7 units (CnSHA2, CnBase64, CnCRC32) for hashing / Base64 / CRC32
  - Compact open-addressing hash maps (lower memory than TDictionary)
  - Thin TPath / TFile / TDirectory helpers over Delphi 7 RTL + Win32 API
}

interface

uses
  Windows, SysUtils, Classes, Contnrs, ComCtrls, StrUtils, Dialogs,
  CnSHA2, CnBase64, CnCRC32, IdGlobal;

type
  TBytes = IdGlobal.TIdBytes;
  TIdBytes = TBytes;
  TStringArray = array of string;
  TIntArray = array of Integer;
  TInt64Array = array of Int64;
  TObjectArray = array of TObject;
  TStrDynArray = array of string;
  TCardinalDynArray = array of Cardinal;
  TBoolDynArray = array of Boolean;
  TObjDynArray = array of TObject;

  { V0.18：启动自检（KAT）通过才启用 CNG BCrypt，失败自动回退 CnSHA2；
    增量 SHA-256 优先使用 Windows CNG BCrypt（C 实现 + 系统加速），
    bcrypt.dll 不可用（如极老系统）或开机已知答案自检（KAT）失败时，自动回退 CnPack CnSHA2 纯 Pascal 实现。
    旧实现纯 Pascal 实测仅约 40MB/s，2GB 文件校验约 50 秒；CNG 后实测约 200MB/s。
    测试/排障可用环境变量 LFT_SHA_FORCE_CNPACK=1 强制走 CnSHA2 回退路径（结果与 CNG 完全一致）。 }
  TSha256Hash = class
  private
    FCtx: TCnSHA256Context;
    FFinalized: Boolean;
    FHex: string;
    FUseBCrypt: Boolean;
    FHash: THandle;
    FObjBase: Pointer;
    FObjBuf: Pointer;
    FObjLen: ULONG;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Update(const AData: TBytes; ACount: Integer = -1);
    function HashAsString: string;
  end;

  THashProgressProc = procedure(ADoneBytes: Int64);

{ 中文提示窗：D7 原生 MessageDlg 的标题/按钮固定为英文（Warning/OK/Yes/No），
  改用 Win32 MessageBox，标题与按钮随中文系统显示（确定/是/否/取消），
  且不在代码中创建任何 VCL 可视化组件。 }
function CnMessageDlg(const AMsg: string; AType: TMsgDlgType;
  AButtons: TMsgDlgButtons; AHelpCtx: Integer = 0): Integer;
{ Indy / 底层套接字英文异常转中文，避免向用户弹出英文提示 }
function LocalizeNetError(const AErr: string): string;

{ ---- String / UTF-8 / Base64 / CRC32 / SHA-256 ---- }
function Utf8Bytes(const S: string): TBytes;
function Utf8FromBytes(const B: TBytes): string;
function BytesToStr(const B: TBytes): string;
function StrToBytes(const S: string): TBytes;
function BytesToHexLower(const B: TBytes): string;
function Base64FromBytes(const B: TBytes): string;
function BytesFromBase64(const S: string): TBytes;
function Crc32Hex(const B: TBytes): string;
function Sha256HexOfBytes(const B: TBytes): string;
function Sha256HexOfString(const S: string): string;
function Sha256HexOfFile(const AFileName: string): string;
function Sha256HexOfFileProgress(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc): string;
function SaveUtf8Text(const AFileName, AText: string): Boolean;
function SaveStringsUtf8(SL: TStrings; const AFileName: string): Boolean;
function LoadUtf8Text(const AFileName: string): string;
function JoinStrings(SL: TStrings; const ASep: string): string;
function JoinStringsArray(const AParts: TStringArray; const ASep: string): string;
function SplitString(const S, ASep: string): TStringArray;
function StringListToArray(SL: TStrings): TStringArray;
procedure FastRemoveDir(const APath: string);

{ ---- TPath / TFile / TDirectory compatible helpers ---- }
type
  TPath = class
  public
    class function Combine(const APath1, APath2: string): string;
    class function GetDirectoryName(const APath: string): string;
    class function GetFileName(const APath: string): string;
    class function GetFileNameWithoutExtension(const APath: string): string;
    class function GetExtension(const APath: string): string;
    class function GetFullPath(const APath: string): string;
    class function GetTempPath: string;
  end;

  TFile = class
  public
    class function Exists(const AFileName: string): Boolean;
    class function GetSize(const AFileName: string): Int64;
    class function GetLastWriteTime(const AFileName: string): TDateTime;
    class procedure Delete(const AFileName: string);
    class procedure Move(const ASource, ADest: string);
    class procedure Copy(const ASource, ADest: string);
  end;

  TDirectory = class
  public
    class function Exists(const APath: string): Boolean;
    class procedure CreateDirectory(const APath: string);
    class procedure Delete(const APath: string; ARecursive: Boolean);
    class function GetFiles(const APath: string): TStringArray;
    class function GetDirectories(const APath: string): TStringArray;
  end;

{ ---- Typed list wrappers (drop-in for TList<T>) ---- }
  TIntList = class(TList)
  public
    function Add(const AValue: Integer): Integer;
    function GetItem(Index: Integer): Integer;
    procedure SetItem(Index: Integer; const Value: Integer);
    property Items[Index: Integer]: Integer read GetItem write SetItem; default;
  end;

  TInt64List = class(TList)
  public
    function Add(const AValue: Int64): Integer;
    procedure Insert(Index: Integer; const AValue: Int64);
    function GetItem(Index: Integer): Int64;
    procedure SetItem(Index: Integer; const Value: Int64);
    property Items[Index: Integer]: Int64 read GetItem write SetItem; default;
  end;

  TStringObjList = class(TObjectList)
  public
    function GetItem(Index: Integer): TObject;
    procedure SetItem(Index: Integer; const Value: TObject);
    property Items[Index: Integer]: TObject read GetItem write SetItem; default;
  end;

{ ---- Compact open-addressing hash tables (drop-in for TDictionary<K,V>) ---- }
  TStrHashBase = class
  private
    FKeys: TStrDynArray;
    FHashes: TCardinalDynArray;
    FUsed: TBoolDynArray;
    FCount: Integer;
    FCapacity: Integer;
    function FindSlot(const AKey: string; AHash: Cardinal; out AIndex: Integer): Boolean;
    procedure InsertSlot(const AKey: string; AHash: Cardinal; out AIndex: Integer);
    procedure Grow;
  protected
    procedure InitTable(AInitialCap: Integer);
    procedure AllocValues(ACap: Integer); virtual;
    class function HashStr(const S: string): Cardinal;
  public
    constructor Create(AInitialCap: Integer = 32);
    function Count: Integer;
    function ContainsKey(const AKey: string): Boolean;
    function Remove(const AKey: string): Boolean;
    procedure Clear;
    function Keys: TStringArray;
  end;

  TStrIntMap = class(TStrHashBase)
  private
    FValues: array of Integer;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(const AKey: string; out AValue: Integer): Boolean;
    procedure Add(const AKey: string; const AValue: Integer);
    procedure AddOrSetValue(const AKey: string; const AValue: Integer);
    function GetItem(const AKey: string): Integer;
    procedure SetItem(const AKey: string; const AValue: Integer);
    property Items[const AKey: string]: Integer read GetItem write SetItem; default;
  end;

  TStrI64Map = class(TStrHashBase)
  private
    FValues: array of Int64;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(const AKey: string; out AValue: Int64): Boolean;
    procedure Add(const AKey: string; const AValue: Int64);
    procedure AddOrSetValue(const AKey: string; const AValue: Int64);
    function GetItem(const AKey: string): Int64;
    procedure SetItem(const AKey: string; const AValue: Int64);
    property Items[const AKey: string]: Int64 read GetItem write SetItem; default;
  end;

  TStrDblMap = class(TStrHashBase)
  private
    FValues: array of Double;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(const AKey: string; out AValue: Double): Boolean;
    procedure Add(const AKey: string; const AValue: Double);
    procedure AddOrSetValue(const AKey: string; const AValue: Double);
    function GetItem(const AKey: string): Double;
    procedure SetItem(const AKey: string; const AValue: Double);
    property Items[const AKey: string]: Double read GetItem write SetItem; default;
  end;

  TStrStrMap = class(TStrHashBase)
  private
    FValues: array of string;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(const AKey: string; out AValue: string): Boolean;
    procedure Add(const AKey: string; const AValue: string);
    procedure AddOrSetValue(const AKey: string; const AValue: string);
    function GetItem(const AKey: string): string;
    procedure SetItem(const AKey: string; const AValue: string);
    property Items[const AKey: string]: string read GetItem write SetItem; default;
  end;

  TStrObjMap = class(TStrHashBase)
  private
    FValues: array of TObject;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(const AKey: string; out AValue: TObject): Boolean;
    procedure Add(const AKey: string; const AValue: TObject);
    procedure AddOrSetValue(const AKey: string; const AValue: TObject);
    function GetItem(const AKey: string): TObject;
    procedure SetItem(const AKey: string; const AValue: TObject);
    property Items[const AKey: string]: TObject read GetItem write SetItem; default;
  end;

  TObjHashBase = class
  private
    FKeys: TObjDynArray;
    FHashes: TCardinalDynArray;
    FUsed: TBoolDynArray;
    FCount: Integer;
    FCapacity: Integer;
    function FindSlot(AKey: TObject; AHash: Cardinal; out AIndex: Integer): Boolean;
    procedure InsertSlot(AKey: TObject; AHash: Cardinal; out AIndex: Integer);
    procedure Grow;
  protected
    procedure AllocValues(ACap: Integer); virtual;
    class function HashPtr(P: Pointer): Cardinal;
  public
    constructor Create(AInitialCap: Integer = 32);
    function Count: Integer;
    function ContainsKey(AKey: TObject): Boolean;
    function Remove(AKey: TObject): Boolean;
    procedure Clear;
    function Keys: TObjectArray;
  end;

  TObjStrMap = class(TObjHashBase)
  private
    FValues: array of string;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(AKey: TObject; out AValue: string): Boolean;
    procedure Add(AKey: TObject; const AValue: string);
    procedure AddOrSetValue(AKey: TObject; const AValue: string);
    function GetItem(AKey: TObject): string;
    procedure SetItem(AKey: TObject; const AValue: string);
    property Items[AKey: TObject]: string read GetItem write SetItem; default;
  end;

  TObjBoolMap = class(TObjHashBase)
  private
    FValues: array of Boolean;
  protected
    procedure AllocValues(ACap: Integer); override;
  public
    function TryGetValue(AKey: TObject; out AValue: Boolean): Boolean;
    procedure Add(AKey: TObject; const AValue: Boolean);
    procedure AddOrSetValue(AKey: TObject; const AValue: Boolean);
    function GetItem(AKey: TObject): Boolean;
    procedure SetItem(AKey: TObject; const AValue: Boolean);
    property Items[AKey: TObject]: Boolean read GetItem write SetItem; default;
  end;

{ ---- Typed TreeNode list ---- }
  TTreeNodeList = class(TList)
  public
    function GetItem(Index: Integer): TTreeNode;
    procedure SetItem(Index: Integer; const Value: TTreeNode);
    property Items[Index: Integer]: TTreeNode read GetItem write SetItem; default;
  end;

implementation

{ ==================== String / Hash helpers ==================== }

function Utf8Bytes(const S: string): TBytes;
var
  U: UTF8String;
begin
  U := UTF8Encode(S);
  SetLength(Result, Length(U));
  if Length(U) > 0 then
    Move(PAnsiChar(U)^, Result[0], Length(U));
end;

function Utf8FromBytes(const B: TBytes): string;
var
  Raw: AnsiString;
begin
  Result := '';
  if Length(B) = 0 then Exit;
  SetString(Raw, PAnsiChar(@B[0]), Length(B));
  Result := UTF8Decode(Raw);
end;

function BytesToStr(const B: TBytes): string;
begin
  SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

function StrToBytes(const S: string): TBytes;
begin
  SetLength(Result, Length(S));
  if Length(S) > 0 then
    Move(PChar(S)^, Result[0], Length(S));
end;

function BytesToHexLower(const B: TBytes): string;
const
  HexDigits: array[0..15] of Char = '0123456789abcdef';
var
  I, V: Integer;
begin
  SetLength(Result, Length(B) * 2);
  for I := 0 to Length(B) - 1 do
  begin
    V := B[I];
    Result[I * 2 + 1] := HexDigits[V shr 4];
    Result[I * 2 + 2] := HexDigits[V and $0F];
  end;
end;

function Base64FromBytes(const B: TBytes): string;
var
  Raw: AnsiString;
begin
  Result := '';
  if Length(B) = 0 then Exit;
  SetString(Raw, PChar(@B[0]), Length(B));
  Base64Encode(Raw, Result);
end;

function BytesFromBase64(const S: string): TBytes;
var
  Raw: AnsiString;
begin
  SetLength(Result, 0);
  if S = '' then Exit;
  Base64Decode(S, Raw);
  Result := StrToBytes(Raw);
end;

function Crc32Hex(const B: TBytes): string;
begin
  if Length(B) > 0 then
    Result := IntToHex(Int64(CRC32Calc(0, B[0], Length(B))), 8)
  else
    Result := '00000000';
end;

{ TSha256Hash }

type
  TBCryptOpenAlgorithmProvider = function(var phAlgorithm: THandle;
    pszAlgId: PWideChar; pszImplementation: PWideChar; dwFlags: ULONG): LongInt; stdcall;
  TBCryptCreateHash = function(hAlgorithm: THandle; var phHash: THandle;
    pbHashObject: PByte; cbHashObject: ULONG; pbSecret: PByte; cbSecret: ULONG;
    dwFlags: ULONG): LongInt; stdcall;
  TBCryptHashData = function(hHash: THandle; pbInput: PByte; cbInput: ULONG;
    dwFlags: ULONG): LongInt; stdcall;
  TBCryptFinishHash = function(hHash: THandle; pbOutput: PByte; cbOutput: ULONG;
    dwFlags: ULONG): LongInt; stdcall;
  TBCryptDestroyHash = function(hHash: THandle): LongInt; stdcall;
  TBCryptCloseAlgorithmProvider = function(hAlgorithm: THandle;
    dwFlags: ULONG): LongInt; stdcall;
  TBCryptGetProperty = function(hObject: THandle; pszProperty: PWideChar;
    pbOutput: PByte; cbOutput: ULONG; var pcbResult: ULONG; dwFlags: ULONG): LongInt; stdcall;

var
  GBCryptInitLock: TRTLCriticalSection;
  GBCryptState: Integer = 0;   // 0=未探测 1=可用 2=不可用
  GBCryptAlg: THandle = 0;
  GBCryptAlgObjLen: ULONG = 0;
  GBCryptOpenAlg: TBCryptOpenAlgorithmProvider = nil;
  GBCryptCreateHashFn: TBCryptCreateHash = nil;
  GBCryptHashDataFn: TBCryptHashData = nil;
  GBCryptFinishHashFn: TBCryptFinishHash = nil;
  GBCryptDestroyHashFn: TBCryptDestroyHash = nil;
  GBCryptCloseAlg: TBCryptCloseAlgorithmProvider = nil;
  GBCryptGetProp: TBCryptGetProperty = nil;

{ V0.18：CNG 已知答案自检（NIST SHA-256("abc") = ba7816bf...15ad）。
  开机首次使用前执行一次；返回 False 则视为 CNG 不可靠，整体回退 CnSHA2。 }
function BCryptSelfTest: Boolean;
const
  EXPECT: array[0..31] of Byte = (
    $ba, $78, $16, $bf, $8f, $01, $cf, $ea, $41, $41, $40, $de, $5d, $ae, $22, $23,
    $b0, $03, $61, $a3, $96, $17, $7a, $9c, $b4, $10, $ff, $61, $f2, $00, $15, $ad);
var
  H: THandle;
  ObjBase, ObjBuf: Pointer;
  ObjLen: ULONG;
  OutB: array[0..31] of Byte;
  Data: array[0..2] of AnsiChar;
begin
  Result := False;
  ObjLen := GBCryptAlgObjLen;
  if ObjLen = 0 then Exit;
  GetMem(ObjBase, ObjLen + 64);
  try
    ObjBuf := Pointer((Integer(ObjBase) + 63) and not 63);
    H := 0;
    if GBCryptCreateHashFn(GBCryptAlg, H, PByte(ObjBuf), ObjLen, nil, 0, 0) <> 0 then Exit;
    try
      Data[0] := 'a'; Data[1] := 'b'; Data[2] := 'c';
      if GBCryptHashDataFn(H, PByte(@Data[0]), 3, 0) <> 0 then Exit;
      FillChar(OutB, SizeOf(OutB), 0);
      if GBCryptFinishHashFn(H, PByte(@OutB[0]), 32, 0) <> 0 then Exit;
      Result := CompareMem(@OutB[0], @EXPECT[0], 32);
    finally
      GBCryptDestroyHashFn(H);
    end;
  finally
    FreeMem(ObjBase);
  end;
end;

function EnsureBCrypt: Boolean;
var
  Lib: THandle;
  ObjLen: ULONG;
  Tmp: ULONG;
  AlgId, ObjProp: WideString;
  ForceCn: Boolean;
  EnvBuf: array[0..15] of Char;
  EnvLen: DWORD;
begin
  if GBCryptState = 1 then
  begin
    Result := True;
    Exit;
  end;
  if GBCryptState = 2 then
  begin
    Result := False;
    Exit;
  end;
  Result := False;
  EnterCriticalSection(GBCryptInitLock);
  try
    if GBCryptState = 0 then
    begin
      FillChar(EnvBuf, SizeOf(EnvBuf), 0);
      EnvLen := Windows.GetEnvironmentVariable(PChar('LFT_SHA_FORCE_CNPACK'), EnvBuf, SizeOf(EnvBuf));
      ForceCn := (EnvLen > 0) and (EnvBuf[0] = '1');
      if not ForceCn then
      Lib := LoadLibrary('bcrypt.dll');
      if Lib <> 0 then
      begin
        @GBCryptOpenAlg := GetProcAddress(Lib, 'BCryptOpenAlgorithmProvider');
        @GBCryptCreateHashFn := GetProcAddress(Lib, 'BCryptCreateHash');
        @GBCryptHashDataFn := GetProcAddress(Lib, 'BCryptHashData');
        @GBCryptFinishHashFn := GetProcAddress(Lib, 'BCryptFinishHash');
        @GBCryptDestroyHashFn := GetProcAddress(Lib, 'BCryptDestroyHash');
        @GBCryptCloseAlg := GetProcAddress(Lib, 'BCryptCloseAlgorithmProvider');
        @GBCryptGetProp := GetProcAddress(Lib, 'BCryptGetProperty');
        if Assigned(GBCryptOpenAlg) and Assigned(GBCryptCreateHashFn) and
           Assigned(GBCryptHashDataFn) and Assigned(GBCryptFinishHashFn) and
           Assigned(GBCryptDestroyHashFn) and Assigned(GBCryptCloseAlg) and
           Assigned(GBCryptGetProp) then
        begin
          AlgId := 'SHA256';
          ObjProp := 'ObjectLength';
          if (not ForceCn) and (GBCryptOpenAlg(GBCryptAlg, PWideChar(AlgId), nil, 0) = 0) then
          begin
            ObjLen := 0;
            Tmp := 0;
            if (GBCryptGetProp(GBCryptAlg, PWideChar(ObjProp), PByte(@ObjLen),
                 SizeOf(ObjLen), Tmp, 0) = 0) and (ObjLen > 0) then
            begin
              GBCryptAlgObjLen := ObjLen;
              if BCryptSelfTest then
              begin
                GBCryptState := 1;
                Result := True;
              end;
            end;
            if not Result then
            begin
              GBCryptCloseAlg(GBCryptAlg, 0);
              GBCryptAlg := 0;
              GBCryptAlgObjLen := 0;
            end;
          end;
        end;
      end;
      if not Result then
        GBCryptState := 2;
    end
    else
      Result := GBCryptState = 1;
  finally
    LeaveCriticalSection(GBCryptInitLock);
  end;
end;

constructor TSha256Hash.Create;
begin
  inherited Create;
  FFinalized := False;
  FUseBCrypt := False;
  FHash := 0;
  FObjBase := nil;
  FObjBuf := nil;
  FObjLen := 0;
  if EnsureBCrypt then
  begin
    FObjLen := GBCryptAlgObjLen;
    // CNG 哈希对象缓冲区按 64 字节对齐分配
    GetMem(FObjBase, FObjLen + 64);
    FObjBuf := Pointer((Integer(FObjBase) + 63) and not 63);
    if GBCryptCreateHashFn(GBCryptAlg, FHash, PByte(FObjBuf), FObjLen,
         nil, 0, 0) = 0 then
      FUseBCrypt := True
    else
    begin
      FreeMem(FObjBase);
      FObjBase := nil;
      FObjBuf := nil;
      FHash := 0;
      FObjLen := 0;
    end;
  end;
  if not FUseBCrypt then
    SHA256Init(FCtx);
end;

destructor TSha256Hash.Destroy;
begin
  if FUseBCrypt and (FHash <> 0) and Assigned(GBCryptDestroyHashFn) then
    GBCryptDestroyHashFn(FHash);
  FHash := 0;
  if FObjBase <> nil then
    FreeMem(FObjBase);
  FObjBase := nil;
  FObjBuf := nil;
  inherited Destroy;
end;

procedure TSha256Hash.Update(const AData: TBytes; ACount: Integer);
var
  N, Ofst: Integer;
begin
  if FFinalized then Exit;
  if ACount < 0 then ACount := Length(AData);
  if ACount > Length(AData) then ACount := Length(AData);
  if ACount <= 0 then Exit;
  if FUseBCrypt then
  begin
    if GBCryptHashDataFn(FHash, PByte(@AData[0]), ULONG(ACount), 0) <> 0 then
    begin
      // 异常时 fail-closed：返回空摘要，绝不返回错误摘要冒充满分校验通过
      FHex := '';
      FFinalized := True;
    end;
    Exit;
  end;
  Ofst := 0;
  while Ofst < ACount do
  begin
    N := ACount - Ofst;
    if N > 65536 then N := 65536;  // keep stack/working set small
    SHA256Update(FCtx, PAnsiChar(Pointer(@AData[Ofst])), N);
    Inc(Ofst, N);
  end;
end;

function TSha256Hash.HashAsString: string;
var
  Digest: TCnSHA256Digest;
  B: TBytes;
begin
  if not FFinalized then
  begin
    if FUseBCrypt then
    begin
      SetLength(B, 32);
      if GBCryptFinishHashFn(FHash, PByte(@B[0]), 32, 0) = 0 then
        FHex := BytesToHexLower(B)
      else
        FHex := '';
    end
    else
    begin
      SHA256Final(FCtx, Digest);
      SetLength(B, SizeOf(Digest));
      Move(Digest, B[0], SizeOf(Digest));
      FHex := BytesToHexLower(B);
    end;
    FFinalized := True;
  end;
  Result := FHex;
end;

function Sha256HexOfBytes(const B: TBytes): string;
var
  H: TSha256Hash;
begin
  H := TSha256Hash.Create;
  try
    H.Update(B);
    Result := H.HashAsString;
  finally
    H.Free;
  end;
end;

function Sha256HexOfString(const S: string): string;
begin
  Result := Sha256HexOfBytes(Utf8Bytes(S));
end;

function Sha256HexOfFile(const AFileName: string): string;
begin
  Result := Sha256HexOfFileProgress(AFileName, -1, nil);
end;

function Sha256HexOfFileProgress(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc): string;
const
  BUF_SIZE = 1024 * 1024;
  REPORT_MS = 700;
var
  FS: TFileStream;
  H: TSha256Hash;
  Buf: TBytes;
  N: Integer;
  Done: Int64;
  LastTick: Cardinal;
begin
  Result := '';
  if not FileExists(AFileName) then Exit;
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    if ATotalSize <= 0 then ATotalSize := FS.Size;
    H := TSha256Hash.Create;
    try
      SetLength(Buf, BUF_SIZE);
      Done := 0;
      LastTick := GetTickCount;
      if Assigned(AProgress) then AProgress(0);
      while FS.Position < FS.Size do
      begin
        N := FS.Read(Buf[0], BUF_SIZE);
        if N <= 0 then Break;
        H.Update(Buf, N);
        Inc(Done, N);
        if Assigned(AProgress) and
           ((GetTickCount - LastTick >= REPORT_MS) or (Done >= ATotalSize)) then
        begin
          LastTick := GetTickCount;
          AProgress(Done);
        end;
      end;
      Result := H.HashAsString;
    finally
      H.Free;
    end;
  finally
    FS.Free;
  end;
end;

function SaveUtf8Text(const AFileName, AText: string): Boolean;
var
  B: TBytes;
  FS: TFileStream;
begin
  Result := False;
  B := Utf8Bytes(AText);
  try
    ForceDirectories(ExtractFilePath(AFileName));
    FS := TFileStream.Create(AFileName, fmCreate);
    try
      if Length(B) > 0 then FS.WriteBuffer(B[0], Length(B));
    finally
      FS.Free;
    end;
    Result := True;
  except
    Result := False;
  end;
end;

function SaveStringsUtf8(SL: TStrings; const AFileName: string): Boolean;
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to SL.Count - 1 do
    S := S + SL[I] + #13#10;
  Result := SaveUtf8Text(AFileName, S);
end;

function LoadUtf8Text(const AFileName: string): string;
var
  FS: TFileStream;
  B: TBytes;
begin
  Result := '';
  if not FileExists(AFileName) then Exit;
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyRead);
  try
    SetLength(B, FS.Size);
    if Length(B) > 0 then FS.ReadBuffer(B[0], Length(B));
    Result := Utf8FromBytes(B);
  finally
    FS.Free;
  end;
end;

function JoinStrings(SL: TStrings; const ASep: string): string;
var
  I: Integer;
begin
  Result := '';
  if SL = nil then Exit;
  for I := 0 to SL.Count - 1 do
  begin
    if I > 0 then Result := Result + ASep;
    Result := Result + SL[I];
  end;
end;

function JoinStringsArray(const AParts: TStringArray; const ASep: string): string;
var I: Integer;
begin
  Result := '';
  for I := 0 to High(AParts) do
  begin
    if I > 0 then Result := Result + ASep;
    Result := Result + AParts[I];
  end;
end;

function SplitString(const S, ASep: string): TStringArray;
var P, StartPos, N, SepLen: Integer;
begin
  SetLength(Result, 0);
  N := 0;
  SepLen := Length(ASep);
  if SepLen = 0 then Exit;
  StartPos := 1;
  P := Pos(ASep, S);
  while P > 0 do
  begin
    SetLength(Result, N + 1);
    Result[N] := Copy(S, StartPos, P - StartPos);
    Inc(N);
    StartPos := P + SepLen;
    P := PosEx(ASep, S, StartPos);
  end;
  SetLength(Result, N + 1);
  Result[N] := Copy(S, StartPos, MaxInt);
end;

function StringListToArray(SL: TStrings): TStringArray;
var
  I: Integer;
begin
  SetLength(Result, SL.Count);
  for I := 0 to SL.Count - 1 do
    Result[I] := SL[I];
end;

procedure FastRemoveDir(const APath: string);
var
  SR: TSearchRec;
  P: string;
begin
  if (APath = '') or not DirectoryExists(APath) then Exit;
  if FindFirst(APath + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      P := APath + SR.Name;
      if (SR.Attr and faDirectory) <> 0 then
        FastRemoveDir(P + '\')
      else
      begin
        FileSetAttr(P, 0);
        DeleteFile(P);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  RemoveDir(APath);
end;

{ ==================== TPath / TFile / TDirectory ==================== }

class function TPath.Combine(const APath1, APath2: string): string;
begin
  if APath1 = '' then
    Result := APath2
  else if APath2 = '' then
    Result := APath1
  else if (APath1[Length(APath1)] = '\') or (APath1[Length(APath1)] = '/') then
    Result := APath1 + APath2
  else
    Result := APath1 + '\' + APath2;
end;

class function TPath.GetDirectoryName(const APath: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Length(APath) downto 1 do
    if (APath[I] = '\') or (APath[I] = '/') then
    begin
      Result := Copy(APath, 1, I - 1);
      Exit;
    end;
end;

class function TPath.GetFileName(const APath: string): string;
var
  I: Integer;
begin
  Result := APath;
  for I := Length(APath) downto 1 do
    if (APath[I] = '\') or (APath[I] = '/') then
    begin
      Result := Copy(APath, I + 1, MaxInt);
      Exit;
    end;
end;

class function TPath.GetFileNameWithoutExtension(const APath: string): string;
var
  N: string;
  P: Integer;
begin
  N := GetFileName(APath);
  P := LastDelimiter('.', N);
  if P > 1 then Result := Copy(N, 1, P - 1) else Result := N;
end;

class function TPath.GetExtension(const APath: string): string;
var
  N: string;
  P: Integer;
begin
  N := GetFileName(APath);
  P := LastDelimiter('.', N);
  if P > 0 then Result := Copy(N, P, MaxInt) else Result := '';
end;

class function TPath.GetFullPath(const APath: string): string;
begin
  Result := ExpandFileName(APath);
end;

class function TPath.GetTempPath: string;
var
  Buf: array[0..MAX_PATH] of Char;
  N: DWORD;
begin
  N := Windows.GetTempPathA(SizeOf(Buf), @Buf[0]);
  SetString(Result, Buf, N);
end;

class function TFile.Exists(const AFileName: string): Boolean;
begin
  Result := FileExists(AFileName);
end;

class function TFile.GetSize(const AFileName: string): Int64;
var
  Rec: TSearchRec;
begin
  Result := -1;
  if FindFirst(AFileName, faAnyFile, Rec) = 0 then
  try
    Result := Rec.Size;
  finally
    FindClose(Rec);
  end;
end;

class function TFile.GetLastWriteTime(const AFileName: string): TDateTime;
var
  Rec: TSearchRec;
begin
  Result := 0;
  if FindFirst(AFileName, faAnyFile, Rec) = 0 then
  try
    Result := FileDateToDateTime(Rec.Time);
  finally
    FindClose(Rec);
  end;
end;

class procedure TFile.Delete(const AFileName: string);
begin
  if FileExists(AFileName) then
  begin
    FileSetAttr(AFileName, 0);
    SysUtils.DeleteFile(AFileName);
  end;
end;

class procedure TFile.Move(const ASource, ADest: string);
begin
  if FileExists(ADest) then Delete(ADest);
  if not RenameFile(ASource, ADest) then
    raise EInOutError.CreateFmt('锟睫凤拷锟狡讹拷锟侥硷拷: %s -> %s', [ASource, ADest]);
end;

class procedure TFile.Copy(const ASource, ADest: string);
begin
  if not CopyFile(PChar(ASource), PChar(ADest), False) then
    raise EInOutError.CreateFmt('锟睫凤拷锟斤拷锟斤拷锟侥硷拷: %s -> %s', [ASource, ADest]);
end;

class function TDirectory.Exists(const APath: string): Boolean;
begin
  Result := DirectoryExists(APath);
end;

class procedure TDirectory.CreateDirectory(const APath: string);
begin
  if not ForceDirectories(APath) then
    raise EInOutError.CreateFmt('锟睫凤拷锟斤拷锟斤拷目录: %s', [APath]);
end;

class procedure TDirectory.Delete(const APath: string; ARecursive: Boolean);
begin
  if ARecursive then
    FastRemoveDir(APath)
  else
    RemoveDir(APath);
end;

class function TDirectory.GetFiles(const APath: string): TStringArray;
var
  SR: TSearchRec;
  N: Integer;
begin
  SetLength(Result, 0);
  if not DirectoryExists(APath) then Exit;
  N := 0;
  if FindFirst(TPath.Combine(APath, '*'), faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if (SR.Attr and faDirectory) = 0 then
      begin
        if N >= Length(Result) then SetLength(Result, N + 32);
        Result[N] := TPath.Combine(APath, SR.Name);
        Inc(N);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  SetLength(Result, N);
end;

class function TDirectory.GetDirectories(const APath: string): TStringArray;
var
  SR: TSearchRec;
  N: Integer;
begin
  SetLength(Result, 0);
  if not DirectoryExists(APath) then Exit;
  N := 0;
  if FindFirst(TPath.Combine(APath, '*'), faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if (SR.Attr and faDirectory) <> 0 then
      begin
        if N >= Length(Result) then SetLength(Result, N + 32);
        Result[N] := TPath.Combine(APath, SR.Name);
        Inc(N);
      end;
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  SetLength(Result, N);
end;

{ ==================== Typed lists ==================== }

function TIntList.Add(const AValue: Integer): Integer;
begin
  Result := inherited Add(Pointer(AValue));
end;

function TInt64List.Add(const AValue: Int64): Integer;
begin
  Result := inherited Add(Pointer(Integer(AValue)));
end;

procedure TInt64List.Insert(Index: Integer; const AValue: Int64);
begin
  inherited Insert(Index, Pointer(Integer(AValue)));
end;

function TIntList.GetItem(Index: Integer): Integer;
begin
  Result := Integer(List[Index]);
end;

procedure TIntList.SetItem(Index: Integer; const Value: Integer);
begin
  List[Index] := Pointer(Value);
end;

function TInt64List.GetItem(Index: Integer): Int64;
begin
  Result := PInt64(@List[Index])^;
end;

procedure TInt64List.SetItem(Index: Integer; const Value: Int64);
begin
  PInt64(@List[Index])^ := Value;
end;

function TStringObjList.GetItem(Index: Integer): TObject;
begin
  Result := TObject(List[Index]);
end;

procedure TStringObjList.SetItem(Index: Integer; const Value: TObject);
begin
  List[Index] := Pointer(Value);
end;

function TTreeNodeList.GetItem(Index: Integer): TTreeNode;
begin
  Result := TTreeNode(List[Index]);
end;

procedure TTreeNodeList.SetItem(Index: Integer; const Value: TTreeNode);
begin
  List[Index] := Pointer(Value);
end;

{ ==================== TStrHashBase ==================== }

class function TStrHashBase.HashStr(const S: string): Cardinal;
var
  I: Integer;
begin
  Result := 2166136261;
  for I := 1 to Length(S) do
  begin
    Result := Result xor Ord(S[I]);
    Result := Result * 16777619;
  end;
  if Result = 0 then Result := 1;
end;

constructor TStrHashBase.Create(AInitialCap: Integer);
begin
  inherited Create;
  InitTable(AInitialCap);
end;

procedure TStrHashBase.AllocValues(ACap: Integer);
begin
end;

procedure TStrHashBase.InitTable(AInitialCap: Integer);
var
  Cap, I: Integer;
begin
  Cap := 16;
  while Cap < AInitialCap do Cap := Cap * 2;
  FCapacity := Cap;
  SetLength(FKeys, Cap);
  SetLength(FHashes, Cap);
  SetLength(FUsed, Cap);
  // 必须逐项清零：SetLength 长度不变时不会清空旧元素，否则 Clear 后
  // FCount=0 但 FUsed 仍为 True，Keys 写 Result[0] 会写空指针崩溃。
  for I := 0 to Cap - 1 do
  begin
    FKeys[I] := '';
    FHashes[I] := 0;
    FUsed[I] := False;
  end;
  AllocValues(Cap);
  FCount := 0;
end;

procedure TStrHashBase.Clear;
begin
  InitTable(32);
end;

function TStrHashBase.Count: Integer;
begin
  Result := FCount;
end;

function TStrHashBase.FindSlot(const AKey: string; AHash: Cardinal;
  out AIndex: Integer): Boolean;
var
  Mask, I: Integer;
begin
  Mask := FCapacity - 1;
  I := Integer(AHash) and Mask;
  while FUsed[I] do
  begin
    if (FHashes[I] = AHash) and (FKeys[I] = AKey) then
    begin
      AIndex := I;
      Result := True;
      Exit;
    end;
    I := (I + 1) and Mask;
  end;
  AIndex := I;
  Result := False;
end;

procedure TStrHashBase.Grow;
var
  OldKeys: TStrDynArray;
  OldHashes: TCardinalDynArray;
  OldUsed: TBoolDynArray;
  OldCap, I, NewIdx: Integer;
begin
  OldKeys := FKeys;
  OldHashes := FHashes;
  OldUsed := FUsed;
  OldCap := FCapacity;
  InitTable(OldCap * 2);
  for I := 0 to OldCap - 1 do
    if OldUsed[I] then
    begin
      InsertSlot(OldKeys[I], OldHashes[I], NewIdx);
    end;
end;

procedure TStrHashBase.InsertSlot(const AKey: string; AHash: Cardinal;
  out AIndex: Integer);
var
  Mask, I: Integer;
begin
  if (FCount + 1) * 10 >= FCapacity * 7 then Grow;
  Mask := FCapacity - 1;
  I := Integer(AHash) and Mask;
  while FUsed[I] do
    I := (I + 1) and Mask;
  FUsed[I] := True;
  FKeys[I] := AKey;
  FHashes[I] := AHash;
  AIndex := I;
  Inc(FCount);
end;

function TStrHashBase.ContainsKey(const AKey: string): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
end;

function TStrHashBase.Remove(const AKey: string): Boolean;
var
  Idx, Mask, Next, N, I: Integer;
  MoveKeys: TStrDynArray;
  MoveHashes: TCardinalDynArray;
begin
  if not FindSlot(AKey, HashStr(AKey), Idx) then
  begin
    Result := False;
    Exit;
  end;
  FUsed[Idx] := False;
  FKeys[Idx] := '';
  Dec(FCount);
  // 先把后续冲突链上的条目整体摘下（避免重插触发 Grow 造成下标错乱），再逐个放回
  Mask := FCapacity - 1;
  Next := (Idx + 1) and Mask;
  SetLength(MoveKeys, 0);
  SetLength(MoveHashes, 0);
  N := 0;
  while FUsed[Next] do
  begin
    SetLength(MoveKeys, N + 1);
    SetLength(MoveHashes, N + 1);
    MoveKeys[N] := FKeys[Next];
    MoveHashes[N] := FHashes[Next];
    Inc(N);
    FUsed[Next] := False;
    FKeys[Next] := '';
    Dec(FCount);
    Next := (Next + 1) and Mask;
  end;
  for I := 0 to N - 1 do
    InsertSlot(MoveKeys[I], MoveHashes[I], Idx);
  Result := True;
end;

function TStrHashBase.Keys: TStringArray;
var
  I, N: Integer;
begin
  SetLength(Result, FCount);
  N := 0;
  for I := 0 to FCapacity - 1 do
    if FUsed[I] then
    begin
      Result[N] := FKeys[I];
      Inc(N);
    end;
end;

{ TStrIntMap }

function TStrIntMap.GetItem(const AKey: string): Integer;
var V: Integer;
begin
  if TryGetValue(AKey, V) then Result := V else Result := 0;
end;

procedure TStrIntMap.SetItem(const AKey: string; const AValue: Integer);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TStrIntMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TStrIntMap.TryGetValue(const AKey: string; out AValue: Integer): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TStrIntMap.Add(const AKey: string; const AValue: Integer);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashStr(AKey), Idx);
  FValues[Idx] := AValue;
end;

procedure TStrIntMap.AddOrSetValue(const AKey: string; const AValue: Integer);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashStr(AKey), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ TStrI64Map }

function TStrI64Map.GetItem(const AKey: string): Int64;
var V: Int64;
begin
  if TryGetValue(AKey, V) then Result := V else Result := 0;
end;

procedure TStrI64Map.SetItem(const AKey: string; const AValue: Int64);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TStrI64Map.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TStrI64Map.TryGetValue(const AKey: string; out AValue: Int64): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TStrI64Map.Add(const AKey: string; const AValue: Int64);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashStr(AKey), Idx);
  FValues[Idx] := AValue;
end;

procedure TStrI64Map.AddOrSetValue(const AKey: string; const AValue: Int64);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashStr(AKey), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ TStrDblMap }

function TStrDblMap.GetItem(const AKey: string): Double;
var V: Double;
begin
  if TryGetValue(AKey, V) then Result := V else Result := 0;
end;

procedure TStrDblMap.SetItem(const AKey: string; const AValue: Double);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TStrDblMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TStrDblMap.TryGetValue(const AKey: string; out AValue: Double): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TStrDblMap.Add(const AKey: string; const AValue: Double);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashStr(AKey), Idx);
  FValues[Idx] := AValue;
end;

procedure TStrDblMap.AddOrSetValue(const AKey: string; const AValue: Double);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashStr(AKey), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ TStrStrMap }

function TStrStrMap.GetItem(const AKey: string): string;
var V: string;
begin
  if TryGetValue(AKey, V) then Result := V else Result := '';
end;

procedure TStrStrMap.SetItem(const AKey: string; const AValue: string);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TStrStrMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TStrStrMap.TryGetValue(const AKey: string; out AValue: string): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TStrStrMap.Add(const AKey: string; const AValue: string);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashStr(AKey), Idx);
  FValues[Idx] := AValue;
end;

procedure TStrStrMap.AddOrSetValue(const AKey: string; const AValue: string);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashStr(AKey), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ TStrObjMap }

function TStrObjMap.GetItem(const AKey: string): TObject;
var V: TObject;
begin
  if TryGetValue(AKey, V) then Result := V else Result := nil;
end;

procedure TStrObjMap.SetItem(const AKey: string; const AValue: TObject);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TStrObjMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TStrObjMap.TryGetValue(const AKey: string; out AValue: TObject): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashStr(AKey), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TStrObjMap.Add(const AKey: string; const AValue: TObject);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashStr(AKey), Idx);
  FValues[Idx] := AValue;
end;

procedure TStrObjMap.AddOrSetValue(const AKey: string; const AValue: TObject);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashStr(AKey), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ ==================== TObjHashBase ==================== }

class function TObjHashBase.HashPtr(P: Pointer): Cardinal;
begin
  Result := Cardinal(P);
  Result := Result xor (Result shr 16);
  Result := Result * $45D9F3B;
  Result := Result xor (Result shr 16);
  if Result = 0 then Result := 1;
end;

constructor TObjHashBase.Create(AInitialCap: Integer);
var
  Cap: Integer;
begin
  inherited Create;
  Cap := 16;
  while Cap < AInitialCap do Cap := Cap * 2;
  FCapacity := Cap;
  SetLength(FKeys, Cap);
  SetLength(FHashes, Cap);
  SetLength(FUsed, Cap);
  FCount := 0;
end;

function TObjHashBase.Count: Integer;
begin
  Result := FCount;
end;

procedure TObjHashBase.AllocValues(ACap: Integer);
begin
end;

procedure TObjHashBase.Clear;
var
  Cap, I: Integer;
begin
  Cap := 32;
  SetLength(FKeys, Cap);
  SetLength(FHashes, Cap);
  SetLength(FUsed, Cap);
  for I := 0 to Cap - 1 do FUsed[I] := False;
  AllocValues(Cap);
  FCapacity := Cap;
  FCount := 0;
end;

function TObjHashBase.FindSlot(AKey: TObject; AHash: Cardinal;
  out AIndex: Integer): Boolean;
var
  Mask, I: Integer;
begin
  Mask := FCapacity - 1;
  I := Integer(AHash) and Mask;
  while FUsed[I] do
  begin
    if (FHashes[I] = AHash) and (FKeys[I] = AKey) then
    begin
      AIndex := I;
      Result := True;
      Exit;
    end;
    I := (I + 1) and Mask;
  end;
  AIndex := I;
  Result := False;
end;

procedure TObjHashBase.Grow;
var
  OldKeys: TObjDynArray;
  OldHashes: TCardinalDynArray;
  OldUsed: TBoolDynArray;
  OldCap, NewCap, I, NewIdx: Integer;
begin
  OldKeys := FKeys;
  OldHashes := FHashes;
  OldUsed := FUsed;
  OldCap := FCapacity;
  // 扩容到 2 倍并清零；原实现调用 Clear 会退回 32 桶，导致每次插入都触发
  // 全表重哈希（O(n^2)），大批量目录树/接收条目时明显卡顿。
  NewCap := OldCap * 2;
  FCapacity := NewCap;
  SetLength(FKeys, NewCap);
  SetLength(FHashes, NewCap);
  SetLength(FUsed, NewCap);
  for I := 0 to NewCap - 1 do
  begin
    FKeys[I] := nil;
    FHashes[I] := 0;
    FUsed[I] := False;
  end;
  AllocValues(NewCap);
  FCount := 0;
  for I := 0 to OldCap - 1 do
    if OldUsed[I] then
      InsertSlot(OldKeys[I], OldHashes[I], NewIdx);
end;

procedure TObjHashBase.InsertSlot(AKey: TObject; AHash: Cardinal;
  out AIndex: Integer);
var
  Mask, I: Integer;
begin
  if (FCount + 1) * 10 >= FCapacity * 7 then Grow;
  Mask := FCapacity - 1;
  I := Integer(AHash) and Mask;
  while FUsed[I] do
    I := (I + 1) and Mask;
  FUsed[I] := True;
  FKeys[I] := AKey;
  FHashes[I] := AHash;
  AIndex := I;
  Inc(FCount);
end;

function TObjHashBase.ContainsKey(AKey: TObject): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashPtr(Pointer(AKey)), Idx);
end;

function TObjHashBase.Remove(AKey: TObject): Boolean;
var
  Idx, Mask, Next, N, I: Integer;
  MoveKeys: TObjDynArray;
  MoveHashes: TCardinalDynArray;
begin
  if not FindSlot(AKey, HashPtr(Pointer(AKey)), Idx) then
  begin
    Result := False;
    Exit;
  end;
  FUsed[Idx] := False;
  FKeys[Idx] := nil;
  Dec(FCount);
  Mask := FCapacity - 1;
  Next := (Idx + 1) and Mask;
  SetLength(MoveKeys, 0);
  SetLength(MoveHashes, 0);
  N := 0;
  while FUsed[Next] do
  begin
    SetLength(MoveKeys, N + 1);
    SetLength(MoveHashes, N + 1);
    MoveKeys[N] := FKeys[Next];
    MoveHashes[N] := FHashes[Next];
    Inc(N);
    FUsed[Next] := False;
    FKeys[Next] := nil;
    Dec(FCount);
    Next := (Next + 1) and Mask;
  end;
  for I := 0 to N - 1 do
    InsertSlot(MoveKeys[I], MoveHashes[I], Idx);
  Result := True;
end;

function TObjHashBase.Keys: TObjectArray;
var
  I, N: Integer;
begin
  SetLength(Result, FCount);
  N := 0;
  for I := 0 to FCapacity - 1 do
    if FUsed[I] then
    begin
      Result[N] := FKeys[I];
      Inc(N);
    end;
end;

{ TObjStrMap }

function TObjStrMap.GetItem(AKey: TObject): string;
var V: string;
begin
  if TryGetValue(AKey, V) then Result := V else Result := '';
end;

procedure TObjStrMap.SetItem(AKey: TObject; const AValue: string);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TObjStrMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TObjStrMap.TryGetValue(AKey: TObject; out AValue: string): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashPtr(Pointer(AKey)), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TObjStrMap.Add(AKey: TObject; const AValue: string);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashPtr(Pointer(AKey)), Idx);
  FValues[Idx] := AValue;
end;

procedure TObjStrMap.AddOrSetValue(AKey: TObject; const AValue: string);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashPtr(Pointer(AKey)), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

{ TObjBoolMap }

function TObjBoolMap.GetItem(AKey: TObject): Boolean;
var V: Boolean;
begin
  if TryGetValue(AKey, V) then Result := V else Result := False;
end;

procedure TObjBoolMap.SetItem(AKey: TObject; const AValue: Boolean);
begin
  AddOrSetValue(AKey, AValue);
end;

procedure TObjBoolMap.AllocValues(ACap: Integer);
begin
  SetLength(FValues, ACap);
end;

function TObjBoolMap.TryGetValue(AKey: TObject; out AValue: Boolean): Boolean;
var
  Idx: Integer;
begin
  Result := FindSlot(AKey, HashPtr(Pointer(AKey)), Idx);
  if Result then AValue := FValues[Idx];
end;

procedure TObjBoolMap.Add(AKey: TObject; const AValue: Boolean);
var
  Idx: Integer;
begin
  InsertSlot(AKey, HashPtr(Pointer(AKey)), Idx);
  FValues[Idx] := AValue;
end;

procedure TObjBoolMap.AddOrSetValue(AKey: TObject; const AValue: Boolean);
var
  Idx: Integer;
begin
  if FindSlot(AKey, HashPtr(Pointer(AKey)), Idx) then
    FValues[Idx] := AValue
  else
    Add(AKey, AValue);
end;

function CnMessageDlg(const AMsg: string; AType: TMsgDlgType;
  AButtons: TMsgDlgButtons; AHelpCtx: Integer): Integer;
var
  Flags, Res: Integer;
  Caption: string;
begin
  Flags := MB_APPLMODAL;
  case AType of
    mtWarning:     begin Flags := Flags or MB_ICONWARNING;     Caption := '网驿 - 警告'; end;
    mtError:       begin Flags := Flags or MB_ICONERROR;       Caption := '网驿 - 错误'; end;
    mtInformation: begin Flags := Flags or MB_ICONINFORMATION; Caption := '网驿 - 提示'; end;
    mtConfirmation:begin Flags := Flags or MB_ICONQUESTION;    Caption := '网驿 - 确认'; end;
  else
    Caption := '网驿 - 提示';
  end;
  if mbYes in AButtons then
    Flags := Flags or MB_YESNO
  else if mbOK in AButtons then
    Flags := Flags or MB_OK;
  Res := MessageBox(0, PChar(AMsg), PChar(Caption), Flags);
  { 与 VCL Forms.mrYes(6)/mrNo(7)/mrCancel(2)/mrOK(1) 保持一致，
    避免兼容单元依赖 Forms 引发控制台测试循环引用 }
  case Res of
    IDYES:    Result := 6;
    IDNO:     Result := 7;
    IDCANCEL: Result := 2;
  else
    Result := 1;
  end;
end;

function LocalizeNetError(const AErr: string): string;
var
  L: string;
begin
  L := LowerCase(AErr);
  if (Pos('10061', L) > 0) or (Pos('connection refused', L) > 0) then
    Result := '连接被拒绝（目标主机未开启接收服务、端口不对或被防火墙拦截，错误码 10061）'
  else if (Pos('10060', L) > 0) or (Pos('connection timed out', L) > 0) then
    Result := '连接超时（目标主机不可达或被防火墙拦截，错误码 10060）'
  else if (Pos('10054', L) > 0) or (Pos('connection reset by peer', L) > 0) then
    Result := '连接被对方重置（对方关闭了程序或网络中断，错误码 10054）'
  else if (Pos('10048', L) > 0) or (Pos('address already in use', L) > 0) then
    Result := '端口已被其他程序占用，请更换端口后重试（错误码 10048）'
  else if (Pos('10013', L) > 0) or (Pos('permission denied', L) > 0) then
    Result := '系统拒绝访问该端口，请以管理员身份运行或更换端口（错误码 10013）'
  else if (Pos('connection closed gracefully', L) > 0) then
    Result := '连接已被对方正常关闭'
  else if (Pos('host not found', L) > 0) or (Pos('getaddrinfo', L) > 0) or
          (Pos('name or service not known', L) > 0) then
    Result := '无法解析目标主机地址，请检查 IP 是否填写正确'
  else if (Pos('read timeout', L) > 0) or (Pos('timed out', L) > 0) then
    Result := '等待对方响应超时，请检查网络或对方程序状态'
  else if (Pos('socket error', L) > 0) then
    Result := '网络套接字错误：' + AErr
  else if (AErr <> '') and (Ord(AErr[1]) < 128) then
    Result := '网络或协议异常：' + AErr
  else
    Result := AErr;
end;

initialization
  InitializeCriticalSection(GBCryptInitLock);
finalization
  if (GBCryptState = 1) and (GBCryptAlg <> 0) and Assigned(GBCryptCloseAlg) then
  begin
    GBCryptCloseAlg(GBCryptAlg, 0);
    GBCryptAlg := 0;
  end;
  DeleteCriticalSection(GBCryptInitLock);
end.