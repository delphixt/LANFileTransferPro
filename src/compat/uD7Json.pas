unit uD7Json;

{ Delphi 7 JSON layer with System.JSON-compatible surface.
  Parsing is delegated to CnPack's CnJSON (TCnJSONObject.FromJSON),
  while the in-memory tree supports AddPair / RemovePair / GetValue.
}

interface

uses
  SysUtils, Classes, CnJSON;

type
  TJSONValue = class
  public
    function ToJSON: string; virtual; abstract;
  end;

  TJSONString = class(TJSONValue)
  private
    FValue: string;
  public
    constructor Create(const AValue: string);
    function ToJSON: string; override;
    property Value: string read FValue write FValue;
  end;

  TJSONNumber = class(TJSONValue)
  private
    FValue: Int64;
  public
    constructor Create(const AValue: Int64);
    function ToJSON: string; override;
    property Value: Int64 read FValue write FValue;
  end;

  TJSONBool = class(TJSONValue)
  private
    FValue: Boolean;
  public
    constructor Create(AValue: Boolean);
    function ToJSON: string; override;
    property Value: Boolean read FValue write FValue;
  end;

  TJSONNull = class(TJSONValue)
  public
    function ToJSON: string; override;
  end;

  TJSONPair = class
  private
    FName: string;
    FValue: TJSONValue;
  public
    constructor Create(const AName: string; AValue: TJSONValue);
    destructor Destroy; override;
    property Name: string read FName;
    property JsonValue: TJSONValue read FValue;
  end;

  TJSONArray = class(TJSONValue)
  private
    FItems: TList;
    function GetCount: Integer;
    function GetItem(Index: Integer): TJSONValue;
  public
    constructor Create;
    destructor Destroy; override;
    function Add(AValue: TJSONValue): Integer;
    function ToJSON: string; override;
    property Count: Integer read GetCount;
    property Items[Index: Integer]: TJSONValue read GetItem; default;
  end;

  TJSONObject = class(TJSONValue)
  private
    FPairs: TList;
    function FindPair(const AName: string): TJSONPair;
  public
    constructor Create;
    destructor Destroy; override;
    function AddPair(const AName, AValue: string): TJSONObject; overload;
    function AddPair(const AName: string; AValue: TJSONValue): TJSONObject; overload;
    function RemovePair(const AName: string): TJSONPair;
    function GetValue(const AName: string): TJSONValue;
    function ToJSON: string; override;
    class function ParseJSONValue(const AJson: string): TJSONValue;
  end;

function JsonEscape(const S: string): string;
function JsonNew: TJSONObject;
function JsonStr(AJson: TJSONObject; const AName: string; const ADefault: string = ''): string;
function JsonInt(AJson: TJSONObject; const AName: string; ADefault: Int64 = 0): Int64;
function JsonBool(AJson: TJSONObject; const AName: string; ADefault: Boolean = False): Boolean;
procedure JsonPutStr(AJson: TJSONObject; const AName, AValue: string);
procedure JsonPutInt(AJson: TJSONObject; const AName: string; const AValue: Int64);
procedure JsonPutBool(AJson: TJSONObject; const AName: string; AValue: Boolean);

implementation

function JsonEscape(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #8:  Result := Result + '\b';
      #9:  Result := Result + '\t';
      #10: Result := Result + '\n';
      #12: Result := Result + '\f';
      #13: Result := Result + '\r';
    else
      if C < #32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
  Result := Result + '"';
end;

{ TJSONString }

constructor TJSONString.Create(const AValue: string);
begin
  inherited Create;
  FValue := AValue;
end;

function TJSONString.ToJSON: string;
begin
  Result := JsonEscape(FValue);
end;

{ TJSONNumber }

constructor TJSONNumber.Create(const AValue: Int64);
begin
  inherited Create;
  FValue := AValue;
end;

function TJSONNumber.ToJSON: string;
begin
  Result := IntToStr(FValue);
end;

{ TJSONBool }

constructor TJSONBool.Create(AValue: Boolean);
begin
  inherited Create;
  FValue := AValue;
end;

function TJSONBool.ToJSON: string;
begin
  if FValue then Result := 'true' else Result := 'false';
end;

{ TJSONNull }

function TJSONNull.ToJSON: string;
begin
  Result := 'null';
end;

{ TJSONPair }

constructor TJSONPair.Create(const AName: string; AValue: TJSONValue);
begin
  inherited Create;
  FName := AName;
  FValue := AValue;
end;

destructor TJSONPair.Destroy;
begin
  FValue.Free;
  inherited;
end;

{ TJSONArray }

constructor TJSONArray.Create;
begin
  inherited Create;
  FItems := TList.Create;
end;

destructor TJSONArray.Destroy;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    TJSONValue(FItems[I]).Free;
  FItems.Free;
  inherited;
end;

function TJSONArray.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TJSONArray.GetItem(Index: Integer): TJSONValue;
begin
  Result := TJSONValue(FItems[Index]);
end;

function TJSONArray.Add(AValue: TJSONValue): Integer;
begin
  Result := FItems.Add(AValue);
end;

function TJSONArray.ToJSON: string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to FItems.Count - 1 do
  begin
    if I > 0 then Result := Result + ',';
    Result := Result + TJSONValue(FItems[I]).ToJSON;
  end;
  Result := Result + ']';
end;

{ TJSONObject }

constructor TJSONObject.Create;
begin
  inherited Create;
  FPairs := TList.Create;
end;

destructor TJSONObject.Destroy;
var
  I: Integer;
begin
  for I := 0 to FPairs.Count - 1 do
    TJSONPair(FPairs[I]).Free;
  FPairs.Free;
  inherited;
end;

function TJSONObject.FindPair(const AName: string): TJSONPair;
var
  I: Integer;
  P: TJSONPair;
begin
  Result := nil;
  for I := 0 to FPairs.Count - 1 do
  begin
    P := TJSONPair(FPairs[I]);
    if P.Name = AName then
    begin
      Result := P;
      Exit;
    end;
  end;
end;

function TJSONObject.AddPair(const AName, AValue: string): TJSONObject;
begin
  Result := AddPair(AName, TJSONString.Create(AValue));
end;

function TJSONObject.AddPair(const AName: string; AValue: TJSONValue): TJSONObject;
var
  Old: TJSONPair;
begin
  Old := FindPair(AName);
  if Old <> nil then
  begin
    Old.FValue.Free;
    Old.FValue := AValue;
  end
  else
    FPairs.Add(TJSONPair.Create(AName, AValue));
  Result := Self;
end;

function TJSONObject.RemovePair(const AName: string): TJSONPair;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to FPairs.Count - 1 do
    if TJSONPair(FPairs[I]).Name = AName then
    begin
      Result := TJSONPair(FPairs[I]);
      FPairs.Delete(I);
      Exit;
    end;
end;

function TJSONObject.GetValue(const AName: string): TJSONValue;
var
  P: TJSONPair;
begin
  P := FindPair(AName);
  if P <> nil then Result := P.JsonValue else Result := nil;
end;

function TJSONObject.ToJSON: string;
var
  I: Integer;
  P: TJSONPair;
begin
  Result := '{';
  for I := 0 to FPairs.Count - 1 do
  begin
    P := TJSONPair(FPairs[I]);
    if I > 0 then Result := Result + ',';
    Result := Result + JsonEscape(P.Name) + ':' + P.JsonValue.ToJSON;
  end;
  Result := Result + '}';
end;

{ Convert CnPack JSON tree to our System.JSON-compatible tree }
function FromCnNode(Node: TCnJSONValue): TJSONValue;
var
  I: Integer;
  Obj: TCnJSONObject;
  Arr: TCnJSONArray;
  JO: TJSONObject;
  JA: TJSONArray;
begin
  Result := nil;
  if Node = nil then Exit;
  if Node.IsObject then
  begin
    Obj := TCnJSONObject(Node);
    JO := TJSONObject.Create;
    for I := 0 to Obj.Count - 1 do
      JO.AddPair(Obj.Names[I].AsString, FromCnNode(Obj.Values[I]));
    Result := JO;
  end
  else if Node.IsArray then
  begin
    Arr := TCnJSONArray(Node);
    JA := TJSONArray.Create;
    for I := 0 to Arr.Count - 1 do
      JA.Add(FromCnNode(Arr.Values[I]));
    Result := JA;
  end
  else if Node.IsString then
    Result := TJSONString.Create(TCnJSONString(Node).AsString)
  else if Node.IsNumber then
    Result := TJSONNumber.Create(StrToInt64Def(Node.ToJSON(False), 0))
  else if Node.IsTrue or Node.IsFalse then
    Result := TJSONBool.Create(Node.IsTrue)
  else
    Result := TJSONNull.Create;
end;

class function TJSONObject.ParseJSONValue(const AJson: string): TJSONValue;
var
  Root: TCnJSONBase;
begin
  Result := nil;
  if Trim(AJson) = '' then Exit;
  try
    Root := TCnJSONObject.FromJSON(AJson);
    try
      Result := FromCnNode(TCnJSONValue(Root));
    finally
      Root.Free;
    end;
  except
    Result := nil;
  end;
end;

{ ---- Shortcut helpers ---- }

function JsonNew: TJSONObject;
begin
  Result := TJSONObject.Create;
end;

function JsonStr(AJson: TJSONObject; const AName: string; const ADefault: string): string;
var
  V: TJSONValue;
begin
  V := AJson.GetValue(AName);
  if V is TJSONString then
    Result := TJSONString(V).Value
  else if V <> nil then
    Result := V.ToJSON
  else
    Result := ADefault;
end;

function JsonInt(AJson: TJSONObject; const AName: string; ADefault: Int64): Int64;
var
  V: TJSONValue;
begin
  V := AJson.GetValue(AName);
  if V is TJSONNumber then
    Result := TJSONNumber(V).Value
  else if (V is TJSONString) and TryStrToInt64(TJSONString(V).Value, Result) then
    // stringified number accepted
  else
    Result := ADefault;
end;

function JsonBool(AJson: TJSONObject; const AName: string; ADefault: Boolean): Boolean;
var
  V: TJSONValue;
begin
  V := AJson.GetValue(AName);
  if V is TJSONBool then
    Result := TJSONBool(V).Value
  else
    Result := ADefault;
end;

procedure JsonPutStr(AJson: TJSONObject; const AName, AValue: string);
begin
  AJson.AddPair(AName, AValue);
end;

procedure JsonPutInt(AJson: TJSONObject; const AName: string; const AValue: Int64);
begin
  AJson.AddPair(AName, TJSONNumber.Create(AValue));
end;

procedure JsonPutBool(AJson: TJSONObject; const AName: string; AValue: Boolean);
begin
  AJson.AddPair(AName, TJSONBool.Create(AValue));
end;

end.
