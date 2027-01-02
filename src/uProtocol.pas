unit uProtocol;

{ 自定义 LAN 传输协议（LANTCP v1.0）——基于原生 TCP 的长度前缀帧协议
  帧格式：
    控制帧: [4字节大端总长][1字节 'J'][UTF8 JSON]
    数据帧: [4字节大端总长][1字节 'D'][4字节大端头长][JSON头][二进制载荷]

  命令(JSON cmd 字段)：
    HELLO / HELLO_ACK / META / META_ACK / DATA / DONE / VERIFY / DONE_ACK / BYE / ERROR

  完整流程见 docs\方案设计.md「传输流程」一章。

  说明：
  - Indy 的 TBytes 与 RTL 的 TBytes 是不同的动态数组类型（RAD Studio 13），
    不能直接互相赋值/传参，因此所有 IO 交互统一用 TBytes，
    再用 IdBytesOf / BytesOf 做一次内存拷贝转换（1MB 块级开销可忽略）。
  - SHA-256 / CRC32 使用 RTL（System.Hash / System.ZLib）实现，
    不依赖 Indy 的 OpenSSL 绑定，程序无需携带任何额外 DLL。
}

interface

uses
  SysUtils, Classes, uD7Json, uD7Compat, Windows, uD7IO, IdGlobal;

const
  FRAME_CTRL = Ord('J');
  FRAME_DATA = Ord('D');
  MAX_FRAME_LEN = 64 * 1024 * 1024; // 帧上限（含 32MB 分块 + 头开销）
  CMD_HELLO = 'HELLO';
  CMD_HELLO_ACK = 'HELLO_ACK';
  CMD_META = 'META';
  CMD_META_ACK = 'META_ACK';
  CMD_PLAN = 'PLAN';          // 批次全量清单（接收端据此显示完整目录树）
  CMD_PLAN_ACK = 'PLAN_ACK';
  CMD_DATA = 'DATA';
  CMD_DONE = 'DONE';
  CMD_DONE_ACK = 'DONE_ACK';
  CMD_VERIFY = 'VERIFY';      // V0.4：接收端 SHA-256 终验进度（DONE 与 DONE_ACK 之间）
  CMD_BYE = 'BYE';
  CMD_ERROR = 'ERROR';
  REJECT_CONFIG = 'CONFIG_REJECT'; // V0.8.5：配置类拒绝（加密/密码不一致，重试无意义）

type
  TFrameKind = (fkControl, fkData);

  TRecvFrame = record
    Kind: TFrameKind;
    Header: TJSONObject;   // 数据帧与控制帧都有 JSON 头（调用方负责释放）
    Payload: TBytes;       // 仅数据帧
    
  end;

  { 异常 }
  EProtocolError = class(Exception);
  { V0.8.5：两端配置不一致导致的拒绝，发送端应立即终止整批而非逐文件重试 }
  EConfigReject = class(EProtocolError);

  { V0.4：大文件 SHA-256 进度回调（已读取字节数） }
  THashProgressProc = procedure(ADoneBytes: Int64; AData: Pointer);
procedure SetHashProgress(AProc: THashProgressProc; AData: Pointer);

{ ---- 帧读写（阻塞式，配合 Indy IOHandler） ---- }
procedure WriteCtrlFrame(AIO: TD7IO; AJson: TJSONObject);
procedure WriteDataFrame(AIO: TD7IO; AJson: TJSONObject; const APayload: TBytes);
function ReadFrame(AIO: TD7IO; ATimeoutMS: Integer = 120000): TRecvFrame;
function FrameCmd(const AFrame: TRecvFrame): string;

{ ---- JSON 快捷构造 ---- }
function JsonNew: TJSONObject;
function JsonStr(AJson: TJSONObject; const AName: string; const ADefault: string = ''): string;
function JsonInt(AJson: TJSONObject; const AName: string; ADefault: Int64 = 0): Int64;
function JsonBool(AJson: TJSONObject; const AName: string; ADefault: Boolean = False): Boolean;
procedure JsonPutStr(AJson: TJSONObject; const AName, AValue: string);
procedure JsonPutInt(AJson: TJSONObject; const AName: string; const AValue: Int64);
procedure JsonPutBool(AJson: TJSONObject; const AName: string; AValue: Boolean);

{ ---- 哈希 ---- }
function HashSha256Hex(const AData: TBytes): string; overload;
function HashSha256HexStream(AStream: TStream): string;
function HashSha256HexFile(const AFileName: string): string;
{ V0.4：分块读文件并计算 SHA-256，按时间节流回调进度（用于大文件终验不"卡死"） }
function HashSha256HexFileProgress(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc): string;
{ V0.17：显式传入回调上下文，避免多线程共用全局 GHashProgressData 产生串扰 }
function HashSha256HexFileProgressData(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc; AData: Pointer): string;
function Crc32Hex(const AData: TBytes): string;

{ ---- 杂项 ---- }
function Base64FromBytes(const AData: TBytes): string;
function BytesFromBase64(const AStr: string): TBytes;

implementation

var
  GHashProgressData: Pointer = nil;

procedure SetHashProgress(AProc: THashProgressProc; AData: Pointer);
begin
  GHashProgressData := AData;
end;

{ ---------- 字节数组类型转换（TBytes <-> TBytes） ---------- }

function IdBytesOf(const AData: TBytes): TBytes;
begin
  SetLength(Result, Length(AData));
  if Length(AData) > 0 then
    Move(AData[0], Result[0], Length(AData));
end;

function BytesOf(const AData: TBytes): TBytes;
begin
  SetLength(Result, Length(AData));
  if Length(AData) > 0 then
    Move(AData[0], Result[0], Length(AData));
end;

function FrameCmd(const AFrame: TRecvFrame): string;
begin
  if AFrame.Header <> nil then
    Result := JsonStr(AFrame.Header, 'cmd')
  else
    Result := '';
end;

{ ---- 帧读写 ---- }

procedure PutBE32(var ABuf: TBytes; AOffset: Integer; AValue: Cardinal);
begin
  ABuf[AOffset]   := Byte((AValue shr 24) and $FF);
  ABuf[AOffset+1] := Byte((AValue shr 16) and $FF);
  ABuf[AOffset+2] := Byte((AValue shr 8) and $FF);
  ABuf[AOffset+3] := Byte(AValue and $FF);
end;

procedure WriteBE32(AIO: TD7IO; AValue: Cardinal);
var
  B: TBytes;
begin
  SetLength(B, 4);
  PutBE32(B, 0, AValue);
  AIO.Write(B, 4);
end;

procedure WriteOne(AIO: TD7IO; AByte: Byte);
var
  B: TBytes;
begin
  SetLength(B, 1);
  B[0] := AByte;
  AIO.Write(B, 1);
end;

function ReadBE32(AIO: TD7IO): Cardinal;
var
  B: TBytes;
begin
  Result := 0;
  SetLength(B, 4);
  AIO.ReadBytes(B, 4, False);
  Result := (Cardinal(B[0]) shl 24) or (Cardinal(B[1]) shl 16) or
    (Cardinal(B[2]) shl 8) or Cardinal(B[3]);
end;

procedure WriteCtrlFrame(AIO: TD7IO; AJson: TJSONObject);
var
  J, Buf: TBytes;
  Total: Cardinal;
begin
  // V0.13：帧头(长度+类型+JSON)合并为一次 Write，减少系统调用次数
  J := IdBytesOf(Utf8Bytes(AJson.ToJSON));
  Total := 1 + Cardinal(Length(J));
  SetLength(Buf, 5 + Length(J));
  PutBE32(Buf, 0, Total);
  Buf[4] := Byte(FRAME_CTRL);
  if Length(J) > 0 then
    Move(J[0], Buf[5], Length(J));
  AIO.Write(Buf, Length(Buf));
end;

procedure WriteDataFrame(AIO: TD7IO; AJson: TJSONObject; const APayload: TBytes);
var
  J, P, HdrBuf: TBytes;
  Total, HdrLen: Cardinal;
begin
  // V0.13：帧前缀 + 帧类型 + 头长度 + JSON 头合并为一次 Write，载荷单独一次 Write
  J := IdBytesOf(Utf8Bytes(AJson.ToJSON));
  P := IdBytesOf(APayload);
  HdrLen := Cardinal(Length(J));
  Total := 1 + 4 + HdrLen + Cardinal(Length(P));
  SetLength(HdrBuf, 9 + Length(J));
  PutBE32(HdrBuf, 0, Total);
  HdrBuf[4] := Byte(FRAME_DATA);
  PutBE32(HdrBuf, 5, HdrLen);
  if HdrLen > 0 then
    Move(J[0], HdrBuf[9], HdrLen);
  AIO.Write(HdrBuf, Length(HdrBuf));
  if Length(P) > 0 then
    AIO.Write(P, Length(P));
end;

function ReadFrame(AIO: TD7IO; ATimeoutMS: Integer): TRecvFrame;
var
  Total: Cardinal;
  TypeByte: Byte;
  HdrLen: Cardinal;
  One: TBytes;
  J: TBytes;
  Raw: TBytes;
  RawJson: AnsiString;
  PayloadLen: Integer;
  JVal: TJSONValue;
begin
  Result.Kind := fkControl;
  Result.Header := nil;
  SetLength(Result.Payload, 0);
  SetLength(J, 0);

  if not AIO.Connected then
    raise EProtocolError.Create('连接已断开');

  AIO.ReadTimeout := ATimeoutMS;
  Total := ReadBE32(AIO);
  if (Total < 1) or (Total > Cardinal(MAX_FRAME_LEN)) then
    raise EProtocolError.CreateFmt('帧长度非法: %d', [Total]);

  SetLength(One, 1);
  AIO.ReadBytes(One, 1, False);
  TypeByte := One[0];
  Dec(Total);

  if TypeByte = FRAME_DATA then
  begin
    Result.Kind := fkData;
    if Total < 4 then
      raise EProtocolError.Create('数据帧长度非法（缺少头长度字段）');
    Dec(Total, 4);
    HdrLen := ReadBE32(AIO);
    if HdrLen > Total then
      raise EProtocolError.Create('数据帧头长度非法');
    SetLength(J, HdrLen);
    if HdrLen > 0 then
      AIO.ReadBytes(J, HdrLen, False);
    PayloadLen := Integer(Total - HdrLen);
    if PayloadLen > 0 then
    begin
      SetLength(Raw, PayloadLen);
      AIO.ReadBytes(Raw, PayloadLen, False);
      Result.Payload := Raw;
    end;
  end
  else
  begin
    SetLength(J, Total);
    if Total > 0 then
      AIO.ReadBytes(J, Integer(Total), False);
  end;

  if Length(J) > 0 then
  begin
    // CnJSON 按 UTF-8 解析 JSON 文本，且字符串值会解码为当前 ANSI 代码页；
    // 不能先把 UTF-8 转成 ANSI（GBK）再解析，否则含中文等非 ASCII 字符的
    // 帧头（如中文文件名清单）会解析失败并报 "JSON 头解析失败"。
    SetString(RawJson, PAnsiChar(@J[0]), Length(J));
    JVal := TJSONObject.ParseJSONValue(RawJson);
    try
      if JVal is TJSONObject then
        Result.Header := TJSONObject(JVal)
      else
        Result.Header := nil;
    finally
      if (JVal <> nil) and not (JVal is TJSONObject) then
        JVal.Free;
    end;
  end;
  if Result.Header = nil then
    raise EProtocolError.Create('JSON 头解析失败');
end;

{ ---- JSON 快捷构造（委托 uD7Json / CnPack） ---- }

function JsonNew: TJSONObject;
begin
  Result := uD7Json.JsonNew;
end;

function JsonStr(AJson: TJSONObject; const AName: string; const ADefault: string): string;
begin
  Result := uD7Json.JsonStr(AJson, AName, ADefault);
end;

function JsonInt(AJson: TJSONObject; const AName: string; ADefault: Int64): Int64;
begin
  Result := uD7Json.JsonInt(AJson, AName, ADefault);
end;

function JsonBool(AJson: TJSONObject; const AName: string; ADefault: Boolean): Boolean;
begin
  Result := uD7Json.JsonBool(AJson, AName, ADefault);
end;

procedure JsonPutStr(AJson: TJSONObject; const AName, AValue: string);
begin
  uD7Json.JsonPutStr(AJson, AName, AValue);
end;

procedure JsonPutInt(AJson: TJSONObject; const AName: string; const AValue: Int64);
begin
  uD7Json.JsonPutInt(AJson, AName, AValue);
end;

procedure JsonPutBool(AJson: TJSONObject; const AName: string; AValue: Boolean);
begin
  uD7Json.JsonPutBool(AJson, AName, AValue);
end;

{ ---- 哈希（RTL 实现，无 OpenSSL / DLL 依赖） ---- }

function HashSha256Hex(const AData: TBytes): string;
begin
  Result := Sha256HexOfBytes(AData);
end;

function HashSha256HexStream(AStream: TStream): string;
var
  H: TSha256Hash;
  Buf: TBytes;
  N: Integer;
begin
  AStream.Position := 0;
  H := TSha256Hash.Create;
  try
    SetLength(Buf, 1024 * 1024);
    while True do
    begin
      N := AStream.Read(Buf[0], Length(Buf));
      if N <= 0 then Break;
      H.Update(Buf, N);
    end;
    Result := H.HashAsString;
  finally
    H.Free;
  end;
end;

function HashSha256HexFile(const AFileName: string): string;
begin
  Result := Sha256HexOfFile(AFileName);
end;

function HashSha256HexFileProgressData(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc; AData: Pointer): string;
const
  BUF_SIZE = 4 * 1024 * 1024;   // 4 MB 一块，兼顾内存与进度粒度
  REPORT_MS = 700;              // 最多约 0.7 秒回调一次，避免日志/网络刷屏
var
  FS: TFileStream;
  H: TSha256Hash;
  Buf: TBytes;
  N: Integer;
  Done: Int64;
  LastTick: Cardinal;
begin
  Result := '';
  if not TFile.Exists(AFileName) then Exit;
  FS := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    if ATotalSize <= 0 then ATotalSize := FS.Size;
    H := TSha256Hash.Create;
    try
      SetLength(Buf, BUF_SIZE);
      Done := 0;
      LastTick := GetTickCount;
      if Assigned(AProgress) then AProgress(0, AData);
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
          AProgress(Done, AData);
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

function HashSha256HexFileProgress(const AFileName: string; ATotalSize: Int64;
  AProgress: THashProgressProc): string;
begin
  Result := HashSha256HexFileProgressData(AFileName, ATotalSize, AProgress,
    GHashProgressData);
end;

function Crc32Hex(const AData: TBytes): string;
begin
  Result := uD7Compat.Crc32Hex(AData);
end;

function Base64FromBytes(const AData: TBytes): string;
begin
  Result := uD7Compat.Base64FromBytes(AData);
end;

function BytesFromBase64(const AStr: string): TBytes;
begin
  Result := uD7Compat.BytesFromBase64(AStr);
end;

end.
