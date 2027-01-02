program LanFileTransfer;

{ 网驿 . 局域网高速加密传输工具（V0.18 . Delphi 7 版）
  Delphi 7 + Indy 10.6.3 + CnPack / W11Components / StControls
  发送端 + 接收端 + 断点续传 + AES-GCM 加密 + 网页端(Web Bridge)
  方案 B：接收端主动连接的 FTP 式共享会话（口令认证 + 白名单目录 + 权限控制）。
  核心传输协议 LANTCP v1.0 与 Delphi 13.2 版完全一致。

  编译：用 Delphi 7 打开本 .dpr 直接 Build / F9 运行；
        或命令行 dcc32 -B LanFileTransfer.dpr
  编译方式：单文件静态链接（不使用运行时包），RTL/VCL、Indy 10、CnPack、
            W11 组件与 StControls 全部编入 EXE，不依赖任何外部 BPL。
}

uses
  Forms,
  SysUtils,
  MainForm in 'src\MainForm.pas' {FrmMain: TMainForm},
  uModels in 'src\uModels.pas',
  uLog in 'src\uLog.pas',
  uCrypto in 'src\uCrypto.pas',
  uProtocol in 'src\uProtocol.pas',
  uReceiver in 'src\uReceiver.pas',
  uSender in 'src\uSender.pas',
  uWebBridge in 'src\uWebBridge.pas',
  uTaskbarProgress in 'src\uTaskbarProgress.pas',
  uAddTask in 'src\uAddTask.pas',
  uMachineInfo in 'src\uMachineInfo.pas',
  uD7Compat in 'src\compat\uD7Compat.pas',
  uD7Json in 'src\compat\uD7Json.pas',
  uD7IO in 'src\compat\uD7IO.pas',
  uShareSession in 'src\uShareSession.pas',
  uShareClient in 'src\uShareClient.pas',
  uFrameShareBrowse in 'src\uFrameShareBrowse.pas' {FrameShareBrowse: TFrame},
  uFrameNet in 'src\uFrameNet.pas' {FrameNet: TFrame},
  uFrameBandwidth in 'src\uFrameBandwidth.pas' {FrameBandwidth: TFrame},
  uFrameSecurity in 'src\uFrameSecurity.pas' {FrameSecurity: TFrame},
  uFrameShare in 'src\uFrameShare.pas' {FrameShare: TFrame},
  uFrameUi in 'src\uFrameUi.pas' {FrameUi: TFrame},
  uFrameInfo in 'src\uFrameInfo.pas' {FrameInfo: TFrame},
  uFrameAbout in 'src\uFrameAbout.pas' {FrameAbout: TFrame};

{ V0.18：资源文件 LanFileTransfer.res 由同目录 LanFileTransfer.rc 经 brcc32 生成
  （brcc32 -c936 -l0804 -fo LanFileTransfer.res LanFileTransfer.rc），
  不再使用 Delphi 7 IDE 旧“版本信息”生成物，避免 Duplicate resource(s) / Internal error: LA30。 }
{$R *.res}

begin
  Application.Initialize;
  { V0.15：主窗体拥有任务栏按钮，任务栏缩略图/预览显示主窗体本身，
    任务栏进度与 Jump List 也绑定到主窗体（修复悬停预览成弹窗、共享进度不显示）。 }
  Forms.MainFormOnTaskbar := True;
  { Delphi 7 IDE 校验：窗体单元的实例/类注释必须对应 Application.CreateForm；
    Frame 单元统一标记为 TFrame，不进入 CreateForm 自动生成列表。 }
  Application.CreateForm(TMainForm, FrmMain);
  Application.Run;
end.
