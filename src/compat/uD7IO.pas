unit uD7IO;

{ Indy 10 IO adapter: thin wrapper over TIdIOHandler providing the
  ReadBytes / Write / ReadTimeout surface used by the LAN protocol. }

interface

uses
  SysUtils, Classes, IdGlobal, IdIOHandler, IdExceptionCore, uD7Compat;

type
  TD7IO = class
  private
    FIO: TIdIOHandler;
    function GetReadTimeout: Integer;
    procedure SetReadTimeout(AValue: Integer);
  public
    constructor Create(AIOHandler: TIdIOHandler);
    destructor Destroy; override;
    function Connected: Boolean;
    property ReadTimeout: Integer read GetReadTimeout write SetReadTimeout;
    procedure ReadBytes(var ABuf: TIdBytes; ACount: Integer; AAppend: Boolean = False);
    procedure Write(const ABuf: TIdBytes; ACount: Integer);
  end;

implementation

constructor TD7IO.Create(AIOHandler: TIdIOHandler);
begin
  inherited Create;
  FIO := AIOHandler;
end;

destructor TD7IO.Destroy;
begin
  inherited;
end;

function TD7IO.Connected: Boolean;
begin
  Result := (FIO <> nil) and FIO.Connected;
end;

function TD7IO.GetReadTimeout: Integer;
begin
  if FIO = nil then Result := 0 else Result := FIO.ReadTimeout;
end;

procedure TD7IO.SetReadTimeout(AValue: Integer);
begin
  if FIO <> nil then FIO.ReadTimeout := AValue;
end;

procedure TD7IO.ReadBytes(var ABuf: TIdBytes; ACount: Integer; AAppend: Boolean);
begin
  if FIO = nil then
    raise EIdNotConnected.Create('IOHandler unavailable');
  FIO.ReadBytes(ABuf, ACount, AAppend);
end;

procedure TD7IO.Write(const ABuf: TIdBytes; ACount: Integer);
begin
  if ACount <= 0 then Exit;
  if FIO = nil then
    raise EIdNotConnected.Create('IOHandler unavailable');
  FIO.Write(ABuf, ACount);
end;

end.
