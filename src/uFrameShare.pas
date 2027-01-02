unit uFrameShare;

{ 共享会话设置框架（V0.15：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameShare.dfm 中创建；共享目录增删与权限联动迁入本 Frame。
  统一由主窗体底部「保存设置并生效」执行校验与持久化，无重复保存按钮。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, FileCtrl, uD7Compat, uModels;

type
  TFrameShare = class(TFrame)
    grpShareSession: TGroupBox;
    lblSharePort: TLabel;
    lblShareRoot: TLabel;
    lblSharePass: TLabel;
    chkShareEnabled: TCheckBox;
    edtSharePort: TW11TextBox;
    lstShareRoots: TListBox;
    btnAddShareRoot: TW11Button;
    btnRemoveShareRoot: TW11Button;
    edtSharePass: TEdit;
    btnShowSharePass: TW11Button;
    grpSharePerms: TGroupBox;
    chkSharePermDownload: TCheckBox;
    chkSharePermUpload: TCheckBox;
    chkSharePermOverwrite: TCheckBox;
    chkSharePermMkdir: TCheckBox;
    chkSharePermRename: TCheckBox;
    chkSharePermDelete: TCheckBox;
    lblShareHint: TLabel;
    lblShareStatus: TLabel;
    procedure btnAddShareRootClick(Sender: TObject);
    procedure btnRemoveShareRootClick(Sender: TObject);
    procedure chkSharePermUploadClick(Sender: TObject);
    procedure btnShowSharePassClick(Sender: TObject);
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
    procedure FillShareRootsList;
    procedure SetShareStatus(const AText: string);
  end;

implementation

{$R *.dfm}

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
  edtSharePass.Text := GSettings.SharePassword;
  edtSharePass.PasswordChar := '*';
  btnShowSharePass.Caption := '显示';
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
  GSettings.SharePassword := edtSharePass.Text;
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
    CnMessageDlg('所选目录不存在：' + Dir, mtWarning, [mbOK], 0);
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
    CnMessageDlg('该目录已在共享目录列表中。', mtInformation, [mbOK], 0);
    Exit;
  end;
  lstShareRoots.Items.Add(Norm);
end;

procedure TFrameShare.btnRemoveShareRootClick(Sender: TObject);
begin
  if lstShareRoots.ItemIndex < 0 then
  begin
    CnMessageDlg('请先在列表中选择要移除的共享目录。', mtInformation, [mbOK], 0);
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

procedure TFrameShare.btnShowSharePassClick(Sender: TObject);
begin
  if edtSharePass.PasswordChar = #0 then
  begin
    edtSharePass.PasswordChar := '*';
    btnShowSharePass.Caption := '显示';
  end
  else
  begin
    edtSharePass.PasswordChar := #0;
    btnShowSharePass.Caption := '隐藏';
  end;
end;

end.
