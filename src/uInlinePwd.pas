unit uInlinePwd;

{ TInlineEdit 口令掩码辅助：不新增可视化组件，不修改第三方控件库。
  标签态显示星号，进入编辑态时内部 TEdit 显示真实口令并以 PasswordChar 掩码，
  提交后由调用方通过 SetInlinePassword 回写星号文本与真实口令。 }

interface

uses
  Classes, StdCtrls, InlineEdit_vcl;

procedure InitInlinePassword(ACtrl: TInlineEdit; AOnCommit: TInlineEditCommitEvent);
procedure SetInlinePassword(ACtrl: TInlineEdit; const AReal: string);
function GetInlinePassword(ACtrl: TInlineEdit): string;
procedure SetInlinePasswordShown(ACtrl: TInlineEdit; AShown: Boolean);
function IsInlinePasswordShown(ACtrl: TInlineEdit): Boolean;

implementation

type
  TPwdEntry = record
    Ctrl: TInlineEdit;
    Real: string;
    Shown: Boolean;
  end;

  TPwdHook = class
    procedure InnerEditEnter(Sender: TObject);
  end;

var
  GEntries: array of TPwdEntry;
  GHook: TPwdHook;

function FindEntry(ACtrl: TInlineEdit): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(GEntries) do
    if GEntries[I].Ctrl = ACtrl then
    begin
      Result := I;
      Exit;
    end;
end;

function PasswordMask(const S: string): string;
begin
  Result := StringOfChar('*', Length(S));
end;

procedure TPwdHook.InnerEditEnter(Sender: TObject);
var
  E: TEdit;
  Idx: Integer;
  C: TInlineEdit;
begin
  if not (Sender is TEdit) then Exit;
  E := TEdit(Sender);
  Idx := E.Tag - 1;
  if (Idx < 0) or (Idx > High(GEntries)) then Exit;
  C := GEntries[Idx].Ctrl;
  if C = nil then Exit;
  if (not GEntries[Idx].Shown) and (E.Text <> GEntries[Idx].Real) then
  begin
    E.Text := GEntries[Idx].Real;
    E.SelectAll;
  end;
end;

procedure InitInlinePassword(ACtrl: TInlineEdit; AOnCommit: TInlineEditCommitEvent);
var
  Idx, I: Integer;
  Inner: TEdit;
begin
  if ACtrl = nil then Exit;
  Idx := FindEntry(ACtrl);
  if Idx < 0 then
  begin
    Idx := Length(GEntries);
    SetLength(GEntries, Idx + 1);
    GEntries[Idx].Ctrl := ACtrl;
    // TInlineEdit 首次创建会自动用组件名填充 Text，口令初值必须为空
    GEntries[Idx].Real := '';
    GEntries[Idx].Shown := False;
  end;
  ACtrl.OnCommit := AOnCommit;
  // 触发 TInlineEdit 内部编辑框的一次性初始化，仅配置掩码，不创建业务组件
  ACtrl.BeginEdit;
  try
    for I := 0 to ACtrl.ControlCount - 1 do
      if ACtrl.Controls[I] is TEdit then
      begin
        Inner := TEdit(ACtrl.Controls[I]);
        Inner.PasswordChar := '*';
        GEntries[Idx].Shown := False;
        Inner.Tag := Idx + 1;
        Inner.OnEnter := GHook.InnerEditEnter;
        Break;
      end;
  finally
    ACtrl.CancelEdit;
  end;
  ACtrl.Text := PasswordMask(GEntries[Idx].Real);
end;

procedure SetInlinePassword(ACtrl: TInlineEdit; const AReal: string);
var
  Idx: Integer;
begin
  if ACtrl = nil then Exit;
  Idx := FindEntry(ACtrl);
  if Idx < 0 then
  begin
    InitInlinePassword(ACtrl, nil);
    Idx := FindEntry(ACtrl);
    if Idx < 0 then Exit;
  end;
  GEntries[Idx].Real := AReal;
  if GEntries[Idx].Shown then
    ACtrl.Text := AReal
  else
    ACtrl.Text := PasswordMask(AReal);
end;

function GetInlinePassword(ACtrl: TInlineEdit): string;
var
  Idx: Integer;
begin
  Result := '';
  if ACtrl = nil then Exit;
  Idx := FindEntry(ACtrl);
  if Idx >= 0 then
    Result := GEntries[Idx].Real
  else
    Result := ACtrl.Text;
end;

procedure SetInlinePasswordShown(ACtrl: TInlineEdit; AShown: Boolean);
var
  Idx, I: Integer;
  Inner: TEdit;
begin
  if ACtrl = nil then Exit;
  Idx := FindEntry(ACtrl);
  if Idx < 0 then
  begin
    InitInlinePassword(ACtrl, nil);
    Idx := FindEntry(ACtrl);
    if Idx < 0 then Exit;
  end;
  GEntries[Idx].Shown := AShown;
  if AShown then
    ACtrl.Text := GEntries[Idx].Real
  else
    ACtrl.Text := PasswordMask(GEntries[Idx].Real);
  for I := 0 to ACtrl.ControlCount - 1 do
    if ACtrl.Controls[I] is TEdit then
    begin
      Inner := TEdit(ACtrl.Controls[I]);
      if AShown then Inner.PasswordChar := #0 else Inner.PasswordChar := '*';
      Break;
    end;
end;

function IsInlinePasswordShown(ACtrl: TInlineEdit): Boolean;
var
  Idx: Integer;
begin
  Result := False;
  if ACtrl = nil then Exit;
  Idx := FindEntry(ACtrl);
  if Idx >= 0 then Result := GEntries[Idx].Shown;
end;

initialization
  GHook := TPwdHook.Create;

finalization
  GHook.Free;
  GEntries := nil;
end.
