unit uFrameUi;

{ 界面与完成提示设置框架（V0.10：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameUi.dfm 中创建。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, uModels;

type
  TFrameUi = class(TFrame)
    grpDonePrompt: TGroupBox;
    rbPromptToast: TW11RadioButton;
    rbPromptDialog: TW11RadioButton;
    chkTaskbarProgress: TW11CheckBox;
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
  end;

implementation

{$R *.dfm}

procedure TFrameUi.LoadFromSettings;
begin
  chkTaskbarProgress.Checked := GSettings.TaskbarProgress;
  rbPromptToast.Checked := GSettings.DonePromptMode = 0;
  rbPromptDialog.Checked := GSettings.DonePromptMode = 1;
end;

procedure TFrameUi.SaveToSettings;
begin
  GSettings.TaskbarProgress := chkTaskbarProgress.Checked;
  if rbPromptDialog.Checked then
    GSettings.DonePromptMode := 1
  else
    GSettings.DonePromptMode := 0;
end;

end.
