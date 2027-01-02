unit uFrameAbout;

{ 关于与版本信息框架（V0.11：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameAbout.dfm 中创建；帮助文档打开逻辑迁入本 Frame。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  ShellAPI, W11Buttons, uD7Compat;

type
  TFrameAbout = class(TFrame)
    grpAbout: TGroupBox;
    lblAboutName: TLabel;
    lblAboutLine1: TLabel;
    lblAboutLine2: TLabel;
    lblAboutAuthor: TLabel;
    lblAboutSource: TLabel;
    btnHelpDoc2: TW11Button;
    procedure btnHelpDocClick(Sender: TObject);
  public
    procedure SetAppTitle(const AText: string);
    procedure OpenHelpDoc;
  end;

implementation

{$R *.dfm}

procedure TFrameAbout.SetAppTitle(const AText: string);
begin
  lblAboutName.Caption := AText;
end;

procedure TFrameAbout.btnHelpDocClick(Sender: TObject);
begin
  OpenHelpDoc;
end;

procedure TFrameAbout.OpenHelpDoc;
var
  P: string;
begin
  P := TPath.Combine(TPath.Combine(ExtractFilePath(ParamStr(0)), 'Help'),
    '帮助文档.html');
  if not TFile.Exists(P) then
  begin
    CnMessageDlg('未找到帮助文档：' + P, mtWarning, [mbOK], 0);
    Exit;
  end;
  ShellExecute(Handle, 'open', PChar(P), nil, nil, SW_SHOWNORMAL);
end;

end.
