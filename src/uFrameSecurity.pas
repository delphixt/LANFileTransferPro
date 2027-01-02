unit uFrameSecurity;

{ 安全设置框架（V0.11：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameSecurity.dfm 中创建；加密开关与密码显示联动迁入本 Frame。
  口令框统一 W11 风格：TW11PasswordBox 掩码态 + 设计期 TW11TextBox 明文态，
  点右侧按钮切换两者可见性，不在代码中创建任何组件。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, uModels;

type
  TFrameSecurity = class(TFrame)
    grpSecurity: TGroupBox;
    lblPasswordDefault: TLabel;
    btnSetShowPwd: TW11Button;
    chkCryptoDefault: TW11CheckBox;
    edtPasswordDefault: TW11PasswordBox;
    edtPasswordPlain: TW11TextBox;
    lblPasswordUsage: TLabel;
    procedure chkCryptoDefaultClick(Sender: TObject);
    procedure btnSetShowPwdClick(Sender: TObject);
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
    procedure ApplyEnabled;
  end;

implementation

{$R *.dfm}


{ 加密设置只在设置页维护；勾选态同时联动密码输入框与"显示密码"按钮。
  取消勾选时若密码正处于明文显示，恢复掩码并复位按钮，避免密码裸露。 }
procedure TFrameSecurity.ApplyEnabled;
begin
  edtPasswordDefault.Enabled := chkCryptoDefault.Checked;
  edtPasswordPlain.Enabled := chkCryptoDefault.Checked;
  btnSetShowPwd.Enabled := chkCryptoDefault.Checked;
  if not chkCryptoDefault.Checked then
  begin
    edtPasswordDefault.Visible := True;
    edtPasswordPlain.Visible := False;
    btnSetShowPwd.Caption := '显示';
    btnSetShowPwd.Hint := '点击显示密码（按钮位于密码框右侧）';
  end;
end;

procedure TFrameSecurity.chkCryptoDefaultClick(Sender: TObject);
begin
  ApplyEnabled;
end;

procedure TFrameSecurity.btnSetShowPwdClick(Sender: TObject);
begin
  if edtPasswordPlain.Visible then
  begin
    edtPasswordDefault.Password := edtPasswordPlain.Text;
    edtPasswordPlain.Visible := False;
    edtPasswordDefault.Visible := True;
    btnSetShowPwd.Caption := '显示';
    btnSetShowPwd.Hint := '点击显示密码（按钮位于密码框右侧）';
  end
  else
  begin
    edtPasswordPlain.Text := edtPasswordDefault.Password;
    edtPasswordDefault.Visible := False;
    edtPasswordPlain.Visible := True;
    btnSetShowPwd.Caption := '隐藏';
    btnSetShowPwd.Hint := '点击隐藏密码';
  end;
end;

procedure TFrameSecurity.LoadFromSettings;
begin
  edtPasswordDefault.Password := GSettings.Password;
  edtPasswordPlain.Text := GSettings.Password;
  chkCryptoDefault.Checked := GSettings.EnableCrypto;
  ApplyEnabled;
end;

procedure TFrameSecurity.SaveToSettings;
begin
  if edtPasswordPlain.Visible then
    GSettings.Password := edtPasswordPlain.Text
  else
    GSettings.Password := edtPasswordDefault.Password;
  GSettings.EnableCrypto := chkCryptoDefault.Checked;
end;

end.
