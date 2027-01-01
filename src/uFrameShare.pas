unit uFrameShare;

{ 共享会话设置框架（V1.0：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameShare.dfm 中创建；共享目录增删与权限联动迁入本 Frame。
  「保存并生效」通过 OnSaveSettings 回调交给主窗体统一执行校验与持久化。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, InlineEdit_vcl, FileCtrl, uD7Compat, uModels, uInlinePwd;

type
  TFrameShare = class(TFrame)
    grpShareSession: TGroupBox;
    lblSharePort: TLabel;
    lblShareRoot: TLabel;
    lblSharePass: TLabel;
    chkShareEnabled: TW11CheckBox;
    edtSharePort: TInlineEdit;
    lstShareRoots: TListBox;
    btnAddShareRoot: TW11Button;
    btnRemoveShareRoot: TW11Button;
    edtSharePass: TInlineEdit;
    grpSharePerms: TGroupBox;
    chkSharePermDownload: TW11CheckBox;
    chkSharePermUpload: TW11CheckBox;
    chkSharePermOverwrite: TW11CheckBox;
    chkSharePermMkdir: TW11CheckBox;
    chkSharePermRename: TW11CheckBox;
    chkSharePermDelete: TW11CheckBox;
    lblShareHint: TLabel;
    lblShareStatus: TLabel;
    btnSaveShareSettings: TW11Button;
    procedure edtSharePassCommit(Sender: TObject; const NewText: string);
    procedure btnAddShareRootClick(Sender: TObject);
    procedure btnRemoveShareRootClick(Sender: TObject);
    procedure chkSharePermUploadClick(Sender: TObject);
    procedure btnSaveShareSettingsClick(Sender: TObject);
  private
    FOnSaveSettings: TNotifyEvent;
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
    procedure FillShareRootsList;
    procedure SetShareStatus(const AText: string);
    property OnSaveSettings: TNotifyEvent read FOnSaveSettings write FOnSaveSettings;
  end;

implementation

{$R *.dfm}

procedure TFrameShare.edtSharePassCommit(Sender: TObject; const NewText: string);
begin
  InitInlinePassword(edtSharePass, edtSharePassCommit);
  SetInlinePassword(edtSharePass, NewText);
end;

procedure TFrameShare.FillShareRootsList;
var
  Roots: TStringArray;
  I: Integer;
begin
  lstShareRoots.Items.BeginUpdate;
  try
    lstShareRoots.Items.Clear;
    Roots := ShareRootsArray;
    for I := 0 to High(Roots) do
      lstShareRoots.Items.Add(Roots[I]);
  finally
    lstShareRoots.Items.EndUpdate;
  end;
end;

procedure TFrameShare.SetShareStatus(const AText: string);
begin
  lblShareStatus.Caption := AText;
end;

procedure TFrameShare.LoadFromSettings;
var
  P: Integer;
begin
  P := ShareEffectivePerms;
  chkShareEnabled.Checked := GSettings.ShareEnabled;
  edtSharePort.Text := IntToStr(GSettings.SharePort);
  if GSettings.SharePort < 1 then
    edtSharePort.Text := IntToStr(DEF_SHARE_PORT);
  FillShareRootsList;
  SetInlinePassword(edtSharePass, GSettings.SharePassword);
  chkSharePermDownload.Checked := True;
  chkSharePermUpload.Checked := (P and SHARE_PERM_UPLOAD) <> 0;
  chkSharePermOverwrite.Checked := (P and SHARE_PERM_OVERWRITE) <> 0;
  chkSharePermMkdir.Checked := (P and SHARE_PERM_MKDIR) <> 0;
  chkSharePermRename.Checked := (P and SHARE_PERM_RENAME) <> 0;
  chkSharePermDelete.Checked := (P and SHARE_PERM_DELETE) <> 0;
end;

procedure TFrameShare.SaveToSettings;
var
  RootVals: TStringArray;
  I: Integer;
begin
  GSettings.ShareEnabled := chkShareEnabled.Checked;
  GSettings.SharePort := StrToIntDef(Trim(edtSharePort.Text), DEF_SHARE_PORT);
  SetLength(RootVals, lstShareRoots.Items.Count);
  for I := 0 to lstShareRoots.Items.Count - 1 do
  begin
    RootVals[I] := Trim(lstShareRoots.Items[I]);
    if RootVals[I] <> '' then
      RootVals[I] := ExcludeTrailingPathDelimiter(ExpandFileName(RootVals[I]));
  end;
  SetShareRootsArray(RootVals);
  GSettings.SharePassword := GetInlinePassword(edtSharePass);
  GSettings.SharePerms := SHARE_PERM_DOWNLOAD;
  if chkSharePermUpload.Checked then
    GSettings.SharePerms := GSettings.SharePerms or SHARE_PERM_UPLOAD;
  if chkSharePermOverwrite.Checked then
    GSettings.SharePerms := GSettings.SharePerms or SHARE_PERM_OVERWRITE;
  if chkSharePermMkdir.Checked then
    GSettings.SharePerms := GSettings.SharePerms or SHARE_PERM_MKDIR;
  if chkSharePermRename.Checked then
    GSettings.SharePerms := GSettings.SharePerms or SHARE_PERM_RENAME;
  if chkSharePermDelete.Checked then
    GSettings.SharePerms := GSettings.SharePerms or SHARE_PERM_DELETE;
end;

procedure TFrameShare.btnAddShareRootClick(Sender: TObject);
var
  Dir, Norm: string;
  I: Integer;
  Found: Boolean;
begin
  Dir := '';
  if not SelectDirectory('选择允许共享的目录（可多次添加）', '', Dir) then Exit;
  Dir := Trim(Dir);
  if Dir = '' then Exit;
  Norm := ExcludeTrailingPathDelimiter(ExpandFileName(Dir));
  if not DirectoryExists(Norm) then
  begin
    MessageDlg('所选目录不存在：' + Dir, mtWarning, [mbOK], 0);
    Exit;
  end;
  Found := False;
  for I := 0 to lstShareRoots.Items.Count - 1 do
    if SameText(ExcludeTrailingPathDelimiter(ExpandFileName(lstShareRoots.Items[I])), Norm) then
    begin
      Found := True;
      Break;
    end;
  if Found then
  begin
    MessageDlg('该目录已在共享目录列表中。', mtInformation, [mbOK], 0);
    Exit;
  end;
  lstShareRoots.Items.Add(Norm);
end;

procedure TFrameShare.btnRemoveShareRootClick(Sender: TObject);
begin
  if lstShareRoots.ItemIndex < 0 then
  begin
    MessageDlg('请先在列表中选择要移除的共享目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  lstShareRoots.Items.Delete(lstShareRoots.ItemIndex);
end;

procedure TFrameShare.chkSharePermUploadClick(Sender: TObject);
begin
  // 取消「允许上传新文件」时同时取消「允许覆盖已有文件」，避免保存时报校验错误
  if not chkSharePermUpload.Checked then
    chkSharePermOverwrite.Checked := False;
end;

procedure TFrameShare.btnSaveShareSettingsClick(Sender: TObject);
begin
  if Assigned(FOnSaveSettings) then
    FOnSaveSettings(Self);
end;

end.
