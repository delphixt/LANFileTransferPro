unit uFrameNet;

{ 网络与传输设置框架（V1.0：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameNet.dfm 中创建；加载/保存逻辑随控件迁入本 Frame。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  W11Buttons, W11Edits, InlineEdit_vcl, uModels;

type
  TFrameNet = class(TFrame)
    grpNet: TGroupBox;
    lblTcpPort: TLabel;
    lblWebPort: TLabel;
    edtTcpPort: TInlineEdit;
    edtWebPort: TInlineEdit;
    grpTransfer: TGroupBox;
    lblChunkSize: TLabel;
    lblRetryCount: TLabel;
    lblChunkHint: TLabel;
    edtChunkSize: TInlineEdit;
    edtRetryCount: TInlineEdit;
  public
    procedure LoadFromSettings;
    procedure SaveToSettings;
  end;

implementation

{$R *.dfm}

procedure TFrameNet.LoadFromSettings;
begin
  edtTcpPort.Text := IntToStr(GSettings.TcpPort);
  edtWebPort.Text := IntToStr(GSettings.WebPort);
  edtChunkSize.Text := IntToStr(GSettings.ChunkSize div 1024); // KB
  edtRetryCount.Text := IntToStr(GSettings.RetryCount);
end;

procedure TFrameNet.SaveToSettings;
begin
  GSettings.TcpPort := StrToIntDef(edtTcpPort.Text, DEF_TCP_PORT);
  GSettings.WebPort := StrToIntDef(edtWebPort.Text, DEF_WEB_PORT);
  GSettings.ChunkSize := StrToIntDef(edtChunkSize.Text, DEF_CHUNK_SIZE div 1024) * 1024;
  GSettings.RetryCount := StrToIntDef(edtRetryCount.Text, DEF_RETRY);
end;

end.
