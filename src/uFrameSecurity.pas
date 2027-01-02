unit uFrameSecurity;

{ 安全设置框架（V0.11：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameSecurity.dfm 中创建；加密开关与密码显示联动迁入本 Frame。
  口令框使用设计期原生 TEdit + PasswordChar='*' 掩码，点右侧按钮切换掩码/明文；
  避免第三方掩码控件在 Delphi 7 下出现乱码，不在代码中创建任何组件。 }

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
    edtPasswordDefault: TEdit;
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
  btnSetShowPwd.Enabled := chkCryptoDefault.Checked;
  if not chkCryptoDefault.Checked then
  begin
    edtPasswordDefault.PasswordChar := '*';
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
  if edtPasswordDefault.PasswordChar = #0 then
  begin
    edtPasswordDefault.PasswordChar := '*';
    btnSetShowPwd.Caption := '显示';
    btnSetShowPwd.Hint := '点击显示密码（按钮位于密码框右侧）';
  end
  else
  begin
    edtPasswordDefault.PasswordChar := #0;
    btnSetShowPwd.Caption := '隐藏';
    btnSetShowPwd.Hint := '点击隐藏密码';
  end;
end;

procedure TFrameSecurity.LoadFromSettings;
begin
  edtPasswordDefault.Text := GSettings.Password;
  chkCryptoDefault.Checked := GSettings.EnableCrypto;
  ApplyEnabled;
end;

procedure TFrameSecurity.SaveToSettings;
begin
  GSettings.Password := edtPasswordDefault.Text;
  GSettings.EnableCrypto := chkCryptoDefault.Checked;
end;

end.
