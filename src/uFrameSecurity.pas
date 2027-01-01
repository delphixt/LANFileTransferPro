unit uFrameSecurity;

{ 安全设置框架（V1.0：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameSecurity.dfm 中创建；加密开关与密码显示联动迁入本 Frame。
  口令框使用 TInlineEdit + uInlinePwd 掩码辅助，标签态默认显示星号。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, InlineEdit_vcl, uModels, uInlinePwd;

type
  TFrameSecurity = class(TFrame)
    grpSecurity: TGroupBox;
    lblPasswordDefault: TLabel;
    btnSetShowPwd: TW11Button;
    chkCryptoDefault: TW11CheckBox;
    edtPasswordDefault: TInlineEdit;
    procedure edtPasswordCommit(Sender: TObject; const NewText: string);
    procedure chkCryptoDefaultClick(Sender: TObject);
    procedure btnSetShowPwdClick(Sender: TObject);
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
    procedure ApplyEnabled;
  end;

implementation

{$R *.dfm}

procedure TFrameSecurity.edtPasswordCommit(Sender: TObject; const NewText: string);
begin
  InitInlinePassword(edtPasswordDefault, edtPasswordCommit);
  SetInlinePassword(edtPasswordDefault, NewText);
end;

{ 加密设置只在设置页维护；勾选态同时联动密码输入框与"显示密码"按钮。
  取消勾选时若密码正处于明文显示，恢复掩码并复位按钮，避免密码裸露。 }
procedure TFrameSecurity.ApplyEnabled;
begin
  edtPasswordDefault.Enabled := chkCryptoDefault.Checked;
  btnSetShowPwd.Enabled := chkCryptoDefault.Checked;
  if (not chkCryptoDefault.Checked) and IsInlinePasswordShown(edtPasswordDefault) then
  begin
    SetInlinePasswordShown(edtPasswordDefault, False);
    btnSetShowPwd.Caption := 'V';
    btnSetShowPwd.Hint := '点击显示密码（按钮位于密码框右侧）';
  end;
end;

procedure TFrameSecurity.chkCryptoDefaultClick(Sender: TObject);
begin
  ApplyEnabled;
end;

procedure TFrameSecurity.btnSetShowPwdClick(Sender: TObject);
begin
  if IsInlinePasswordShown(edtPasswordDefault) then
  begin
    SetInlinePasswordShown(edtPasswordDefault, False);
    btnSetShowPwd.Caption := 'V';
    btnSetShowPwd.Hint := '点击显示密码（按钮位于密码框右侧）';
  end
  else
  begin
    SetInlinePasswordShown(edtPasswordDefault, True);
    btnSetShowPwd.Caption := 'H';
    btnSetShowPwd.Hint := '点击隐藏密码';
  end;
end;

procedure TFrameSecurity.LoadFromSettings;
begin
  SetInlinePassword(edtPasswordDefault, GSettings.Password);
  chkCryptoDefault.Checked := GSettings.EnableCrypto;
  ApplyEnabled;
end;

procedure TFrameSecurity.SaveToSettings;
begin
  GSettings.Password := GetInlinePassword(edtPasswordDefault);
  GSettings.EnableCrypto := chkCryptoDefault.Checked;
end;

end.
