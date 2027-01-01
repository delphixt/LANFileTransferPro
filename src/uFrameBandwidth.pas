unit uFrameBandwidth;

{ 带宽限制设置框架（V1.0：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameBandwidth.dfm 中创建；限速联动逻辑迁入本 Frame。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, InlineEdit_vcl, uModels;

type
  TFrameBandwidth = class(TFrame)
    grpBandwidth: TGroupBox;
    lblSendLimit: TLabel;
    lblRecvLimit: TLabel;
    lblBandwidthHint: TLabel;
    chkLimitSend: TW11CheckBox;
    edtSendLimit: TInlineEdit;
    chkLimitRecv: TW11CheckBox;
    edtRecvLimit: TInlineEdit;
    procedure chkLimitClick(Sender: TObject);
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
    procedure ApplyEnabled;
  end;

implementation

{$R *.dfm}

{ 带宽限制：未勾选"限制"时输入框灰显，避免误以为 0 之外的数字生效 }
procedure TFrameBandwidth.ApplyEnabled;
begin
  edtSendLimit.Enabled := chkLimitSend.Checked;
  edtRecvLimit.Enabled := chkLimitRecv.Checked;
end;

procedure TFrameBandwidth.chkLimitClick(Sender: TObject);
begin
  ApplyEnabled;
end;

procedure TFrameBandwidth.LoadFromSettings;
begin
  chkLimitSend.Checked := GSettings.SendLimitKB > 0;
  edtSendLimit.Text := IntToStr(GSettings.SendLimitKB);
  chkLimitRecv.Checked := GSettings.RecvLimitKB > 0;
  edtRecvLimit.Text := IntToStr(GSettings.RecvLimitKB);
  ApplyEnabled;
end;

procedure TFrameBandwidth.SaveToSettings;
begin
  GSettings.SendLimitKB := 0;
  if chkLimitSend.Checked then
    GSettings.SendLimitKB := StrToIntDef(Trim(edtSendLimit.Text), 0);
  GSettings.RecvLimitKB := 0;
  if chkLimitRecv.Checked then
    GSettings.RecvLimitKB := StrToIntDef(Trim(edtRecvLimit.Text), 0);
end;

end.
