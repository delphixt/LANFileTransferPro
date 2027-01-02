unit MainForm;

{ 主窗体：发送 / 接收 / 远端共享 / 运行日志 / 曲线 / 设置 + 菜单 + 状态栏
  设计期组件全部布置在 MainForm.dfm 中，代码不做任何界面控件创建（仅设值与刷新）。
  V0.18：共享页签完成提醒（tsShare 纳入 MarkTabAlert，旧实现被丢弃永不点亮）；实时速度曲线新增
  “共享上传”独立曲线与橙色图例（远端共享上传 + 共享服务端 STOR 接收速度）；状态栏共享上传速度；
  修复 DFM 带引号 #数字字面量（右键菜单/显示按钮运行时显示 #27983...）；统一 SHA-256 文案。
  V0.17：tvSettingsChange 签名与 OnChange 对齐（编译报错修复）；设置关闭时无条件保存、复选框立即落盘；
  接收服务/网页端默认关闭；删 LVS/TVS_EX_DOUBLEBUFFER 修复页签重绘残留；接收端说明文字动态高度；
  大文件校验实时反馈（状态栏/日志/树节点 + 独立校验进度）；哈希引擎改 CNG BCrypt（约 5 倍提速）。
  V0.16：修复“未启用加密仍报密码校验失败”“常规发送 HELLO 风暴”“共享下载重试必败”“接收端页签重绘残留”；
  uModels.ShareKeyPassword 不再混入传输密码；共享客户端失败重连重建会话；AES-GCM nonce 改会话内递增序号；
  页面切换 pgcMainChange 末尾 RedrawWindow 强制重绘；资源改由 LanFileTransfer.rc 经 brcc32 生成（修复 LA30）。
  V0.15：Forms.MainFormOnTaskbar=True 修复任务栏预览成弹窗；共享会话日志延迟记账+探测节流根治风暴；
  状态栏第 7 段共享监听反馈；共享页口令显示/隐藏；保存目录右键常用目录一级；AppException 防 OOM 弹窗。
  V0.14：共享下载改为 probe 探测 + 按需传输（同内容重名零数据块跳过）；状态栏/日志/重名提示沿用 V0.13。
  V0.13：设置页为「左侧树状分支 + 右侧设计期 Frame」（uFrame*.pas，7 个 Frame 直接
  布置在 MainForm.dfm 中，控件全部设计期创建）；仅「接收保存目录」与「共享本地保存目录」
  使用 TInlineEdit，其余编辑框均为原生设计期控件；提示使用 StControls TStToast 设计期组件；
  共享会话支持多目录列表、重命名与递归删除非空目录。
  UI 刷新策略：后台线程只写共享数据模型（uModels），主窗体 TTimer 每 100ms
  轮询刷新列表，避免跨线程操作控件；远端共享进度/速度接入状态栏与任务栏进度。
}

interface

uses
  Windows, Messages, ShellAPI, CommCtrl, SysUtils,
  Classes, uD7Compat, SyncObjs, Graphics,
  Controls, Forms, Dialogs, StdCtrls, ComCtrls,
  ExtCtrls, Menus, Clipbrd, IdTCPServer, IdCustomHTTPServer,
  IdHTTPServer, IdContext, uModels, uLog, uProtocol, IdBaseComponent, IdComponent,
  StToastManager, Buttons, FileCtrl,
  W11Buttons, W11Edits, W11Lists, W11Range, W11StatusBar, W11Window,
  InlineEdit_vcl, uShareSession, uFrameShareBrowse,
  uFrameNet, uFrameBandwidth, uFrameSecurity, uFrameShare, uFrameUi,
  uFrameInfo, uFrameAbout;

type
  TMainForm = class(TForm)
    mmMain: TMainMenu;
    miFile: TMenuItem;
    miExit: TMenuItem;
    miTools: TMenuItem;
    miOpenSaveDir: TMenuItem;
    miShareSettings: TMenuItem;
    miBrowseShare: TMenuItem;
    miOpenLogDir: TMenuItem;
    miHelpMenu: TMenuItem;
    miHelpDoc: TMenuItem;
    pgcMain: TPageControl;
    tsSend: TTabSheet;
    tsRecv: TTabSheet;
    tsLog: TTabSheet;
    tsSettings: TTabSheet;
    pnlSendTop: TPanel;
    lblTarget: TLabel;
    cbxTarget: TComboBox;
    lblTargetPort: TLabel;
    edtTargetPort: TW11TextBox;
    lblCryptoHint: TLabel;              // V0.8.1：加密统一在设置页配置的说明
    btnSend: TW11Button;
    btnStop: TW11Button;
    pnlSendBody: TPanel;
    lblSendCols: TLabel;
    tvSend: TTreeView;
    pnlSendBtns: TPanel;
    btnAddFiles: TW11Button;
    btnAddFolder: TW11Button;
    btnRemoveSelected: TW11Button;
    btnClearAll: TW11Button;
    btnRetryFail: TW11Button;
    btnSkipFail: TW11Button;
    btnExportFailed: TW11Button;
    lblSendHint: TLabel;
    chkEnableRecv: TCheckBox;
    lblSaveDir: TLabel;
    lblDupHint: TLabel;
    btnChooseDir: TW11Button;
    lvRecv: TListView;
    tvRecv: TTreeView;
    pnlRecvTree: TPanel;
    lblRecvTree: TLabel;
    chkEnableWeb: TCheckBox;
    lblWebInfo: TLabel;
    pnlRecvTop: TPanel;
    pnlLogTop: TPanel;
    lvLog: TListView;
    btnOpenLogDir2: TW11Button;
    lblLogHint: TLabel;
    btnSaveSettings: TW11Button;
    pmSend: TPopupMenu;
    miSendOpen: TMenuItem;
    miSendOpenDir: TMenuItem;
    miSendSep: TMenuItem;
    miSendRemove: TMenuItem;
    miSendClear: TMenuItem;
    pmRecv: TPopupMenu;
    miRecvOpen: TMenuItem;
    miRecvOpenDir: TMenuItem;
    miRecvSep: TMenuItem;
    miRecvRemove: TMenuItem;
    miRecvClear: TMenuItem;
    sbMain: TW11StatusBar;
    w11Win: TW11Window;
    { --- V0.3 新增控件（全部设计期创建） --- }
    splRecv: TSplitter;
    pmLog: TPopupMenu;
    miLogCopyRow: TMenuItem;
    miLogCopyAll: TMenuItem;
    tsChart: TTabSheet;
    pnlChartTop: TPanel;
    btnShowChart: TW11Button;
    lblChartHint: TLabel;
    imgChart: TImage;                         // 设计期 DFM 控件：整幅位图直接显示
    tmrChart: TTimer;
    btnExitApp: TW11Button;
    tmrRefresh: TTimer;
    tcpReceiver: TIdTCPServer;
    tcpShare: TIdTCPServer;
    httpWeb: TIdHTTPServer;
    dlgOpenFiles: TOpenDialog;
    dlgSaveCsv: TSaveDialog;
    pmSaveDir: TPopupMenu;
    miSaveDirBrowse: TMenuItem;
    miSaveDirSep: TMenuItem;
    miSaveDirDesktop: TMenuItem;
    miSaveDirDocs: TMenuItem;
    miSaveDirDownloads: TMenuItem;
    miSaveDirApp: TMenuItem;
    miSaveDirSave: TMenuItem;
    miSaveDirLog: TMenuItem;
    miSaveDirShare: TMenuItem;
    pgbSend: TW11ProgressBar;
    lblSendPct: TLabel;
    pgbRecv: TW11ProgressBar;
    lblRecvPct: TLabel;
    { --- 方案 B：远端共享页签 / 设置页共享子页签（全部设计期创建） --- }
    tsShare: TTabSheet;
    pnlSettingsNav: TPanel;
    tvSettings: TTreeView;
    splSettings: TSplitter;
    pnlSettingsHost: TPanel;
    pnlSettingsBottom: TPanel;
    pnlSettingsPage: TPanel;
    inlndtSaveDir: TInlineEdit;
    StToast: TStToast;
    FFrameNet: TFrameNet;
    FFrameBandwidth: TFrameBandwidth;
    FFrameSecurity: TFrameSecurity;
    FFrameShare: TFrameShare;
    FFrameUi: TFrameUi;
    FFrameInfo: TFrameInfo;
    FFrameAbout: TFrameAbout;
    FrameShareBrowse: TFrameShareBrowse;  // 设计期嵌入「远端共享」页签的浏览框架
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure btnAddFilesClick(Sender: TObject);
    procedure btnAddFolderClick(Sender: TObject);
    procedure btnRemoveSelectedClick(Sender: TObject);
    procedure btnClearAllClick(Sender: TObject);
    procedure btnRetryFailClick(Sender: TObject);
    procedure btnSkipFailClick(Sender: TObject);
    procedure btnExportFailedClick(Sender: TObject);
    procedure btnSendClick(Sender: TObject);
    procedure btnStopClick(Sender: TObject);
    procedure chkEnableRecvClick(Sender: TObject);
    procedure chkEnableWebClick(Sender: TObject);
    procedure btnChooseDirClick(Sender: TObject);
    procedure btnSaveSettingsClick(Sender: TObject);
    procedure miExitClick(Sender: TObject);
    procedure miOpenSaveDirClick(Sender: TObject);
    procedure miOpenLogDirClick(Sender: TObject);
    procedure miHelpDocClick(Sender: TObject);
    procedure tcpReceiverExecute(AContext: TIdContext);
    procedure tcpShareExecute(AContext: TIdContext);
    procedure ApplyShareServer;
    procedure miShareSettingsClick(Sender: TObject);
    procedure miBrowseShareClick(Sender: TObject);
    procedure tvSettingsChange(Sender: TObject; Node: TTreeNode);
    procedure httpWebCommandGet(AContext: TIdContext;
      ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
    procedure tmrRefreshTimer(Sender: TObject);
    procedure btnOpenLogDir2Click(Sender: TObject);
    procedure tvSendExpanded(Sender: TObject; Node: TTreeNode);
    procedure tvSendCollapsed(Sender: TObject; Node: TTreeNode);
    procedure tvSendDblClick(Sender: TObject);
    procedure lvRecvSelectItem(Sender: TObject; Item: TListItem;
      Selected: Boolean);
    procedure tvRecvDblClick(Sender: TObject);
    procedure pmSendPopup(Sender: TObject);
    procedure miSendOpenClick(Sender: TObject);
    procedure miSendOpenDirClick(Sender: TObject);
    procedure miSendRemoveClick(Sender: TObject);
    procedure miSendClearClick(Sender: TObject);
    procedure pmRecvPopup(Sender: TObject);
    procedure miRecvOpenClick(Sender: TObject);
    procedure miRecvOpenDirClick(Sender: TObject);
    procedure miRecvRemoveClick(Sender: TObject);
    procedure miRecvClearClick(Sender: TObject);
    { --- V0.3 事件处理器（必须在 published 区，DFM 才能按名字绑定） --- }
    procedure miLogCopyRowClick(Sender: TObject);
    procedure miLogCopyAllClick(Sender: TObject);
    procedure btnShowChartClick(Sender: TObject);
    procedure btnExitAppClick(Sender: TObject);
    procedure pgcMainChange(Sender: TObject);
    procedure tmrChartTimer(Sender: TObject);
    procedure pbChartPaint(Sender: TObject);
    { --- V0.11：InlineEdit 右键菜单（含常用目录） --- }
    procedure inlndtSaveDirLabelContext(Sender: TObject; X, Y: Integer);
    procedure inlndtSaveDirChange(Sender: TObject);
    procedure miSaveDirCommonClick(Sender: TObject);
  private
    FSendCountCache: Integer;
    FWasRunning: Boolean;
    FLastSendRun: Int64;                     // 最近一次发送批次序号（进度只统计该批次）
    FWasReceiving: Boolean;                  // 接收完成跃迁检测（页签提醒）
    FSendTabAlert: Boolean;                  // 发送页有新完成项且用户不在该页
    FRecvTabAlert: Boolean;                  // 接收页有新完成项且用户不在该页
    FSendTabCaption: string;                 // 原始页签名（提醒后恢复）
    FRecvTabCaption: string;
    FShareTabAlert: Boolean;                 // V0.18：共享页有新完成项且用户不在该页
    FShareTabCaption: string;
    FLastPartCleanup: DWORD;                 // .lfpart 清理节流
    FLastBarState: Integer;                  // 任务栏进度状态缓存，避免重复 COM 调用
    FLastBarPct: Integer;
    FLocalIPs: string;
    { --- V0.11：设置页（左侧树状分支 + 右侧 Frame 框架） --- }
    FSettingsFrames: array[0..6] of TFrame;
    FSettingsTreeReady: Boolean;
    FCurrentSettingsFrame: Integer;
    FLastBarHrState: HRESULT;
    FLastBarHrValue: HRESULT;
    { --- 发送树（需求(3)：按文件夹分支显示，可折叠展开） --- }
    FItemNodes: TTreeNodeList;              // 队列下标 -> 叶子节点
    FItemPct: TIntList;                  // 上次渲染的整数百分比
    FItemState: TItemStateList;             // 上次渲染的状态
    FFolderNode: TStrObjMap; // 文件夹相对路径 -> 目录节点
    FFolderPath: TObjStrMap; // 目录节点 -> 文件夹相对路径
    FFolderCount: TStrIntMap;  // 文件夹下条目数
    FFolderSize: TStrI64Map;     // 文件夹下字节合计
    FFolderFileTotal: TStrIntMap; // 文件夹下"文件"数（不含目录自身）
    FFolderFileDone: TStrIntMap;  // 文件已完成数
    FFolderFileFailed: TStrIntMap; // 文件失败数
    FExpandedPaths: TStringList;               // 用户显式展开过的文件夹
    FKnownPaths: TStringList;                  // 已出现过的文件夹（用于判断新建）
    FExpandPending: TObjBoolMap; // 批次结束后统一展开
    FNeedRebuild: Boolean;
    FInRebuild: Boolean;
    FDirtyFolders: TStringList;               // 本批次需要更新文本的目录（去抖）
    { --- 接收目录树（需求(5)：与发送端一致的分支结构） --- }
    FRecvSessionKey: string;
    FRecvRoot: TTreeNode;
    FRecvFolderNode: TStrObjMap;
    FRecvFolderPath: TObjStrMap;
    FRecvFolderCount: TStrIntMap;
    FRecvFolderSize: TStrI64Map;
    FRecvEntryNode: TStrObjMap;
    FRecvNodeKey: TObjStrMap;
    FRecvEntryPct: TStrIntMap;
    FRecvEntryState: TStrIntMap;
    FRecvTreeCount: Integer;
    FRecvNeedRebuild: Boolean;
    FRecvSelected: string;
    FInRecvRebuild: Boolean;
    { --- 接收 / 日志列表（需求(1)：不再无变化重绘） --- }
    FRecvSig: string;
    FLogSeqs: TInt64List;
    FLogSeqCache: Int64;
    { --- V0.7：本机信息按需采集 / 刷新字典复用 --- }
    FMachineInfoLoaded: Boolean;
    FTaskTotals: TStrI64Map;
    FTaskDones: TStrI64Map;
    FTaskDoneFiles: TStrIntMap;
    FTaskItems: TStrIntMap;
    FTaskActive: TStrIntMap;
    FTaskVerifying: TStrIntMap;
    FTaskVerifyPct: TStrIntMap;
    FTaskLatest: TStrDblMap;
    { --- V0.3：接收列表最小化 / 速度曲线 --- }
    FRecvListSaveH: Integer;                  // 双击 splitter 前 lvRecv 的高度
    FRecvTreeMin: Boolean;
    FChartOn: Boolean;
    FChartSend: array[0..119] of Double;      // 采样：发送速度 B/s
    FChartRecv: array[0..119] of Double;      // 采样：接收速度 B/s
    FChartShare: array[0..119] of Double;     // 采样：远端共享下载速度 B/s（独立通道，不与普通接收混用）
    FChartShareUp: array[0..119] of Double;   // V0.18：共享上传速度 B/s（远端共享上传 + 共享服务端接收上传）
    FChartCount: Integer;
    FChartBmp: TBitmap;                       // 曲线离屏缓冲：整幅绘制后一次贴图，消除文字闪烁
    procedure RefreshMachineInfo;
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure InitTreeStructs;
    procedure FreeTreeStructs;
    procedure RefreshSendTree;
    procedure RebuildSendTree;
    procedure AppendNodeForItem(AIndex: Integer; It: TSendItem);
    procedure UpdateSendNodes;
    procedure FlushPendingExpand;
    procedure FlushDirtyFolders;
    function EnsureFolderNode(const AFolderRel: string): TTreeNode;
    function FolderLeafName(const ARel: string): string;
    procedure SetFolderNodeText(Node: TTreeNode; const AFolderRel: string;
      ACount: Integer; ASize: Int64);
    procedure UpdateFolderText(const AFolderRel: string);
    procedure BumpFolderCounts(const AFolderRel: string;
      ADoneDelta, AFailedDelta: Integer);
    function MakeFileNodeText(const It: TSendItem): string;
    procedure QueuePaths(const APaths: TStringArray);
    procedure UpdateQueueCaption;
    procedure RefreshRecvList;
    procedure InitRecvTreeStructs;
    procedure FreeRecvTreeStructs;
    procedure RefreshRecvTree;
    procedure RebuildRecvTree(const ASess: string);
    procedure AppendRecvEntry(const ASess: string; const E: TRecvEntryInfo);
    function RecvEnsureFolder(const ASess, AFolderRel: string): TTreeNode;
    procedure UpdateRecvNodes(const ASess: string);
    function RecvRootCaption(const ASess: string): string;
    procedure SelectRecvSession(const ASess: string);
    function PreferRecvSession: string;
    function RecvTarget(out ASess, ARel: string; out AIsDir: Boolean): Boolean;
    procedure RemoveSendNode(Node: TTreeNode);
    procedure RemoveRecvSession(const ASess: string);
    function FindFirstSendLeaf(Node: TTreeNode): TTreeNode;
    function SendFolderPath(Node: TTreeNode; const AFolderRel: string): string;
    procedure OpenFileOrFolder(const APath: string; AIsFolder: Boolean);
    procedure RefreshLogList;
    procedure FillLogRow(Li: TListItem; const R: TLogRec);
    procedure ApplySendButtonsState;
    procedure ApplyServiceState(AWhich: Integer = 0; ASilent: Boolean = False); // 0=两者 1=仅接收 2=仅网页
    procedure MarkTabAlert(APage: TTabSheet; const AMark: string = '');
    procedure ShowToast(const AMsg: string; AKind: TStToastKind = tkInfo);
    procedure DoDonePrompt(const AMsg: string; AKind: TStToastKind);
    procedure CleanupEmptyPartDirs;
    procedure UpdateTaskbarProgress(AState, APct: Integer);
    procedure LoadToControls;
    procedure InitSettingsUI;
    function AddSettingLeaf(AParent: TTreeNode; const ACaption: string;
      AIndex: Integer): TTreeNode;
    procedure SelectSettingsFrame(AIndex: Integer);
    function ShareRootListText: string;
    procedure FillHostCombo;
    procedure SaveFromControls;
    function ConfirmRunningGuard: Boolean;
  public
    { 供界面自测与外部调用：折叠/恢复接收目录树（双击 splitter 也走这里） }
    procedure ToggleRecvTree;
    { 批次进度基准（新批次启动时由 btnSendClick 更新） }
    procedure SetActiveSendRun(ARun: Int64);
    { 页签完成提醒（转发到内部 MarkTabAlert，便于自动测试） }
    procedure ShowTabAlert(APage: TTabSheet);
    procedure SelectSettingsPage(const AKey: string);
    function ActiveSettingsFrame: TFrame;
    function ToastCount: Integer;
    { 供自动化测试直接触发一次 UI 刷新并读取任务栏进度缓存 }
    procedure ShareDonePrompt(const AMsg: string; AKind: TShareNoticeKind);
    procedure RefreshUiNow;
    function TaskbarProgressState: Integer;
    function TaskbarProgressPct: Integer;
    function TaskbarProgressHrState: HRESULT;
    function TaskbarProgressHrValue: HRESULT;
  private
    FLastStatusSig: string;
    procedure FitStatusPanels;
    procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
    procedure AppException(Sender: TObject; E: Exception);
  end;

var
  FrmMain: TMainForm;
  GAppExceptionBusy: Boolean = False;

implementation

{$R *.dfm}

uses
  uReceiver, uSender, uWebBridge, uAddTask, IdStack,
  uMachineInfo, uTaskbarProgress;

const
  SF_NET       = 0;
  SF_BANDWIDTH = 1;
  SF_SECURITY  = 2;
  SF_UI        = 3;
  SF_SHARE     = 4;
  SF_INFO      = 5;
  SF_ABOUT     = 6;
  SETTINGS_FRAME_KEYS: array[0..6] of string =
    ('net', 'bandwidth', 'security', 'ui', 'share', 'info', 'about');

function MeasureTextWidth(F: TFont; const S: string): Integer;
var Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font := F;
    Result := Bmp.Canvas.TextWidth(S);
  finally Bmp.Free; end;
end;

{ V0.17：按控件宽度测量自动换行后的文本高度，避免说明文字被固定高度裁切 }
function MeasureWrappedHeight(F: TFont; const S: string; AWidth: Integer): Integer;
var
  Bmp: TBitmap;
  R: TRect;
begin
  Result := 0;
  if (S = '') or (AWidth <= 0) then Exit;
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font := F;
    R := Rect(0, 0, AWidth, 0);
    DrawText(Bmp.Canvas.Handle, PChar(S), -1, R,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    Result := R.Bottom - R.Top;
  finally
    Bmp.Free;
  end;
end;

function ComboText(CB: TComboBox): string;
begin
  // V0.13：目标地址改为可编辑 TComboBox；有选中历史项时取该项，否则取用户输入文本
  if CB = nil then
    Result := ''
  else if (CB.ItemIndex >= 0) and (CB.ItemIndex < CB.Items.Count) then
    Result := CB.Items[CB.ItemIndex]
  else
    Result := CB.Text;
end;

procedure SetComboText(CB: TComboBox; const S: string);
var I: Integer;
begin
  if CB = nil then Exit;
  I := CB.Items.IndexOf(S);
  if I >= 0 then
    CB.ItemIndex := I
  else
  begin
    CB.ItemIndex := -1;
    CB.Text := S;
  end;
end;

{ 刷新预算：单次刷新最多挂载的树节点数，把“涌入上千条”分摊到多帧 }
{ V0.17：已删除 SetListViewDoubleBuffer / SetTreeViewDoubleBuffer 及 LVS/TVS_EX_DOUBLEBUFFER
  常量。实测该双缓冲样式与主题化 TPageControl 的 PaintPageAtOnce 叠加会导致切页旧页像素残留，
  页签切换残留的根因即在此，禁止再启用。 }
const
  APPEND_BUDGET = 100;

{ ---------------- 窗体 ---------------- }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  Application.Title := APP_NAME + ' ' + APP_VERSION;
  // V0.15：全局异常兜底。默认 TApplication 会反复弹模态 MessageBox（内存不足时
  // 弹窗本身继续分配内存，形成"内存资源不足，无法处理此命令"无限弹窗），
  // 这里改为只记录日志/非模态 Toast；EOutOfMemory 绝不弹窗。
  Application.OnException := AppException;
  // V0.11：StControls TStToast 组件在 MainForm.dfm 设计期创建并配置，代码不再创建任何界面组件。
  // V0.15：必须先 LoadSettings，再让各 Frame 读取配置（此前先 InitFrame 导致共享保存目录为空）。
  LoadSettings;
  ApplyShareServer;
  // DFM 不再写死端口，启动时按设置初始化 Indy 的默认监听端口；
  // 否则 TIdTCPServer 会沿用设计期 7878 的绑定，界面改了端口也不生效。
  tcpReceiver.DefaultPort := StrToIntDef(FFrameNet.edtTcpPort.Text, DEF_TCP_PORT);
  httpWeb.DefaultPort := StrToIntDef(FFrameNet.edtWebPort.Text, DEF_WEB_PORT);
  ForceDirectories(GSettings.SaveDir);
  ForceDirectories(GSettings.LogDir);
  FFrameInfo.OnToast := ShowToast;
  LoadToControls;
  InitSettingsUI;
  FrameShareBrowse.OnShareDone := ShareDonePrompt;
  FrameShareBrowse.InitFrame;
  DragAcceptFiles(Handle, True);
  { V0.8：恢复原生 TPageControl 渲染，不再 OwnerDraw。
    原生页签无法单独设字体/颜色，提醒改用 Caption 文字标记（见 MarkTabAlert），
    观感与系统其它控件完全一致，也不会出现文字被裁切。 }
  FSendCountCache := -1;
  FWasRunning := False;
  SetActiveSendRun(GSendRunSeq);
  FWasReceiving := False;
  FSendTabAlert := False;
  FRecvTabAlert := False;
  FSendTabCaption := tsSend.Caption;
  FRecvTabCaption := tsRecv.Caption;
  FShareTabAlert := False;
  FShareTabCaption := tsShare.Caption;
  lblChartHint.Caption := '红色=发送速度，蓝色=接收速度，绿色=共享下载速度，橙色=共享上传速度；纵轴 MB/s，采样持续到点击“停止实时曲线”，切换页签也继续记录';
  lblChartHint.Width := lblChartHint.Canvas.TextWidth(lblChartHint.Caption) + 4;
  FLastPartCleanup := GetTickCount;
  FLastBarState := -1;
  FLastBarPct := -1;
  FLastBarHrState := 0;
  FLastBarHrValue := 0;
  FNeedRebuild := False;
  FInRebuild := False;
  InitTreeStructs;
  InitRecvTreeStructs;
  FRecvSig := '';
  FRecvSelected := '';
  FRecvSessionKey := '';
  FInRecvRebuild := False;
  FRecvListSaveH := 216;
  FRecvTreeMin := False;
  FChartOn := False;
  FChartCount := 0;
  FChartBmp := TBitmap.Create;
  FChartBmp.PixelFormat := pf24bit;
  // 曲线页只使用 DFM 设计期控件：TImage 显示整幅离屏位图，
  // 不创建任何自绘控件，也不再依赖 TPaintBox 的 OnPaint。
  tsChart.DoubleBuffered := True;
  FillChar(FChartSend, SizeOf(FChartSend), 0);
  FillChar(FChartRecv, SizeOf(FChartRecv), 0);
  FillChar(FChartShare, SizeOf(FChartShare), 0);
  FillChar(FChartShareUp, SizeOf(FChartShareUp), 0);
  // V0.17：移除 LVS_EX_DOUBLEBUFFER / TVS_EX_DOUBLEBUFFER。
  // 在 Delphi 7（含主题化页签切换补丁）下，ListView/TreeView 的双缓冲扩展样式会在
  // TPageControl 切换时保留旧页面的后台缓冲像素，导致“多个页面显示其他页面残留”。
  // 实测清除该扩展样式后切页残留完全消失（见开发文档 V0.17 验证记录）。
  // 进度条使用 DFM 设计期的 VCL 原生 TProgressBar，只显示填充比例，不叠加百分比文字。
  pgbSend.Max := 1000;
  pgbRecv.Max := 1000;
  // 曲线页也只用 DFM 内置控件：TImage 显示整幅离屏位图，TImage 的图片
  // 替换本身是原子的，不再创建任何 TCustomControl 派生控件。
  imgChart.Visible := True;
  { V0.7：启动时不再枚举网卡。原来这里用 GStack.LocalAddresses，
    设置页 RefreshMachineInfo 又用 GetAdaptersInfo，等于枚举两遍。
    现在合并到首次进入设置页的一次 GetMachineInfo 中，并顺便得到 FLocalIPs。 }
  FLocalIPs := '';
  FMachineInfoLoaded := False;
  LogSimple('APP', '启动', Format('%s %s 启动（本机=%s）',
    [APP_NAME, APP_VERSION, LocalHostName]));
  // 标题与关于模块：用常量动态生成，避免版本升级后 DFM 仍是旧版本号
  Self.Caption := APP_NAME + ' ' + APP_VERSION;
  FFrameAbout.SetAppTitle(APP_NAME + ' ' + APP_VERSION);
  { V0.7：本机信息改为按需采集，首次进入设置页时才 RefreshMachineInfo。 }
end;

{ 把以 #13#10 分隔的多行文本填入只读下拉框：每项占一行，默认选第一项，
  用户下拉即可查看全部网卡 / 全部处理器；csDropDownList 不可输入、不可修改。 }
procedure TMainForm.RefreshMachineInfo;
var
  IP: string;
begin
  FFrameInfo.RefreshMachineInfo(FFrameNet.edtTcpPort.Text,
    FFrameNet.edtWebPort.Text, IP);
  FLocalIPs := IP;
  if FLocalIPs = '' then FLocalIPs := '127.0.0.1';
  FMachineInfoLoaded := True;
end;

procedure TMainForm.FormShow(Sender: TObject);
begin
  Application.OnMessage := AppMessage; // 标准 TSplitter 的双击由消息钩子接管
  // 远端共享已作为设计期 FrameShareBrowse 嵌入 tsShare，不再有独立窗体。
  { V0.11：启动时自动开启接收服务与已配置的网页端，避免"程序无法连接"；
    启动阶段的端口异常只写日志，不弹模态窗阻断主界面。 }
  if not FMachineInfoLoaded then RefreshMachineInfo;
  FillHostCombo;
  // V0.17：接收服务与网页端默认关闭，只有用户在退出前明确开启并保存过的才会随启动恢复。
  if GSettings.RecvEnabled and (GSettings.TcpPort >= 1) and (GSettings.TcpPort <= 65535) then
    ApplyServiceState(1, True);
  if GSettings.EnableWeb then
    ApplyServiceState(2, True);
  FitStatusPanels;   // 按实际文本宽度分配状态栏各段，兼顾不截断与不浪费
end;

procedure TMainForm.FormDestroy(Sender: TObject);
var
  N: Integer;
begin
  if FrameShareBrowse <> nil then FrameShareBrowse.CleanupFrame;
  DragAcceptFiles(Handle, False);
  Application.OnMessage := nil;
  Application.OnException := nil;
  // 先停 UI 定时器，避免窗体销毁过程中计时器回调继续访问已释放的控件/位图。
  if tmrRefresh <> nil then tmrRefresh.Enabled := False;
  if tmrChart <> nil then tmrChart.Enabled := False;
  StopAddTask; // 后台"添加文件"线程协作退出
  N := 0;
  while AddTaskRunning and (N < 30) do
  begin
    Sleep(100);
    Inc(N);
  end;
  StopSendTask;
  N := 0;
  while SendTaskRunning and (N < 20) do
  begin
    Sleep(100);
    Inc(N);
  end;
  tcpReceiver.Active := False;
  httpWeb.Active := False;
  tcpShare.Active := False;
  // V0.17：退出前必须先把界面控件的当前值写回 GSettings 再落盘；
  // 旧实现只调 SaveSettings，未点“保存设置并生效”的所有编辑（端口/密码/限速/共享等）
  // 以及勾选的接收服务/网页端状态全部丢失，重启后回到旧值。
  try
    SaveFromControls;
  except
  end;
  try
    SaveSettings;
  except
  end;
  FreeRecvTreeStructs;
  FreeTreeStructs;
  FChartBmp.Free;
end;

procedure TMainForm.InitTreeStructs;
begin
  FItemNodes := TTreeNodeList.Create;
  FItemPct := TIntList.Create;
  FItemState := TItemStateList.Create;
  FFolderNode := TStrObjMap.Create;
  FFolderPath := TObjStrMap.Create;
  FFolderCount := TStrIntMap.Create;
  FFolderSize := TStrI64Map.Create;
  FFolderFileTotal := TStrIntMap.Create;
  FFolderFileDone := TStrIntMap.Create;
  FFolderFileFailed := TStrIntMap.Create;
  FExpandPending := TObjBoolMap.Create;
  FExpandedPaths := TStringList.Create;
  FExpandedPaths.CaseSensitive := False;
  FKnownPaths := TStringList.Create;
  FKnownPaths.CaseSensitive := False;
  FDirtyFolders := TStringList.Create;
  FDirtyFolders.CaseSensitive := False;
  FDirtyFolders.Duplicates := dupIgnore;
  FLogSeqs := TInt64List.Create;
  { V0.7：8 个聚合字典改为常驻成员，避免定时器每 200ms 创建/释放 }
  FTaskTotals := TStrI64Map.Create;
  FTaskDones := TStrI64Map.Create;
  FTaskDoneFiles := TStrIntMap.Create;
  FTaskItems := TStrIntMap.Create;
  FTaskActive := TStrIntMap.Create;
  FTaskVerifying := TStrIntMap.Create;
  FTaskVerifyPct := TStrIntMap.Create;
  FTaskLatest := TStrDblMap.Create;
end;

procedure TMainForm.InitRecvTreeStructs;
begin
  FRecvFolderNode := TStrObjMap.Create;
  FRecvFolderPath := TObjStrMap.Create;
  FRecvFolderCount := TStrIntMap.Create;
  FRecvFolderSize := TStrI64Map.Create;
  FRecvEntryNode := TStrObjMap.Create;
  FRecvNodeKey := TObjStrMap.Create;
  FRecvEntryPct := TStrIntMap.Create;
  FRecvEntryState := TStrIntMap.Create;
  FRecvRoot := nil;
  FRecvTreeCount := 0;
  FRecvNeedRebuild := False;
end;

procedure TMainForm.FreeRecvTreeStructs;
begin
  FRecvFolderNode.Free;
  FRecvFolderPath.Free;
  FRecvFolderCount.Free;
  FRecvFolderSize.Free;
  FRecvEntryNode.Free;
  FRecvNodeKey.Free;
  FRecvEntryPct.Free;
  FRecvEntryState.Free;
end;

procedure TMainForm.FreeTreeStructs;
begin
  FItemNodes.Free;
  FItemPct.Free;
  FItemState.Free;
  FFolderNode.Free;
  FFolderPath.Free;
  FFolderCount.Free;
  FFolderSize.Free;
  FFolderFileTotal.Free;
  FFolderFileDone.Free;
  FFolderFileFailed.Free;
  FExpandPending.Free;
  FExpandedPaths.Free;
  FKnownPaths.Free;
  FDirtyFolders.Free;
  FLogSeqs.Free;
  FTaskTotals.Free;
  FTaskDones.Free;
  FTaskDoneFiles.Free;
  FTaskItems.Free;
  FTaskActive.Free;
  FTaskVerifying.Free;
  FTaskVerifyPct.Free;
  FTaskLatest.Free;
end;

{ ---------------- V0.11：设置页（左侧树状分支 + 右侧 Frame 框架） ---------------- }

function TMainForm.AddSettingLeaf(AParent: TTreeNode;
  const ACaption: string; AIndex: Integer): TTreeNode;
begin
  Result := tvSettings.Items.AddChild(AParent, ACaption);
  Result.Data := Pointer(AIndex + 1);
end;

function TMainForm.ShareRootListText: string;
var
  Roots: TStringArray;
  I: Integer;
begin
  Result := '';
  Roots := ShareRootsArray;
  for I := 0 to High(Roots) do
  begin
    if Result <> '' then Result := Result + ' | ';
    Result := Result + Roots[I];
  end;
end;

procedure TMainForm.InitSettingsUI;
var
  Root1, Root2: TTreeNode;
begin
  if FSettingsTreeReady then Exit;

  // 各设置分支 Frame 均在 MainForm.dfm 设计期创建，此处只登记索引与构建左侧树
  FSettingsFrames[SF_NET] := FFrameNet;
  FSettingsFrames[SF_BANDWIDTH] := FFrameBandwidth;
  FSettingsFrames[SF_SECURITY] := FFrameSecurity;
  FSettingsFrames[SF_UI] := FFrameUi;
  FSettingsFrames[SF_SHARE] := FFrameShare;
  FSettingsFrames[SF_INFO] := FFrameInfo;
  FSettingsFrames[SF_ABOUT] := FFrameAbout;

  // 构建左侧树状分支
  tvSettings.Items.BeginUpdate;
  try
    tvSettings.Items.Clear;
    Root1 := tvSettings.Items.Add(nil, '传输设置');
    AddSettingLeaf(Root1, '网络与传输', SF_NET);
    AddSettingLeaf(Root1, '带宽限制', SF_BANDWIDTH);
    AddSettingLeaf(Root1, '安全设置', SF_SECURITY);
    AddSettingLeaf(Root1, '界面与提醒', SF_UI);
    Root1.Expand(True);
    Root2 := tvSettings.Items.Add(nil, '共享设置');
    AddSettingLeaf(Root2, '共享会话', SF_SHARE);
    Root2.Expand(True);
    // V0.13：共享、本机信息、关于分属不同类别，各自独立成根节点，不再合并在同一节点下
    AddSettingLeaf(nil, '本机信息', SF_INFO);
    AddSettingLeaf(nil, '关于', SF_ABOUT);
  finally
    tvSettings.Items.EndUpdate;
  end;
  FSettingsTreeReady := True;
  SelectSettingsFrame(SF_NET);
end;

procedure TMainForm.SelectSettingsFrame(AIndex: Integer);
var
  I: Integer;
  Node: TTreeNode;
begin
  if (AIndex < 0) or (AIndex > High(FSettingsFrames)) then Exit;
  if FSettingsFrames[AIndex] = nil then Exit;
  for I := 0 to High(FSettingsFrames) do
    if FSettingsFrames[I] <> nil then
      FSettingsFrames[I].Visible := (I = AIndex);
  FCurrentSettingsFrame := AIndex;
  { 进入「本机信息」分支时确保按需采集已完成（不依赖页签 OnChange 异步消息） }
  if (AIndex = SF_INFO) and (not FMachineInfoLoaded) then
    RefreshMachineInfo;
  // 同步树的选中项（不再触发 OnChange 递归）
  Node := tvSettings.Items.GetFirstNode;
  while Node <> nil do
  begin
    if (Node.Data <> nil) and (Integer(Node.Data) = AIndex + 1) then
    begin
      if tvSettings.Selected <> Node then
      begin
        FSettingsTreeReady := False;
        try
          tvSettings.Selected := Node;
        finally
          FSettingsTreeReady := True;
        end;
      end;
      Break;
    end;
    Node := Node.GetNext;
  end;
end;

procedure TMainForm.tvSettingsChange(Sender: TObject; Node: TTreeNode);
var
  Sel: TTreeNode;
  Idx: Integer;
begin
  if not FSettingsTreeReady then Exit;
  Sel := Node;
  if Sel = nil then Sel := tvSettings.Selected;
  if Sel = nil then Exit;
  if Sel.Data = nil then
  begin
    // 选中分支节点：展开并跳到其第一个子项
    Sel.Expanded := True;
    Sel := Sel.GetFirstChild;
    if Sel <> nil then
    begin
      tvSettings.Selected := Sel;
      if (Sel.Data <> nil) then
      begin
        Idx := Integer(Sel.Data) - 1;
        if (Idx >= 0) and (Idx <= High(FSettingsFrames)) then
          SelectSettingsFrame(Idx);
      end;
    end;
    Exit;
  end;
  Idx := Integer(Sel.Data) - 1;
  SelectSettingsFrame(Idx);
end;

procedure TMainForm.SelectSettingsPage(const AKey: string);
var
  Key: string;
  I: Integer;
begin
  Key := LowerCase(Trim(AKey));
  for I := 0 to High(SETTINGS_FRAME_KEYS) do
    if Key = SETTINGS_FRAME_KEYS[I] then
    begin
      SelectSettingsFrame(I);
      Exit;
    end;
  SelectSettingsFrame(SF_NET);
end;

function TMainForm.ActiveSettingsFrame: TFrame;
begin
  if (FCurrentSettingsFrame >= 0) and
     (FCurrentSettingsFrame <= High(FSettingsFrames)) then
    Result := FSettingsFrames[FCurrentSettingsFrame]
  else
    Result := nil;
end;

function TMainForm.ToastCount: Integer;
begin
  if StToast <> nil then Result := StToast.Count else Result := 0;
end;

procedure TMainForm.RefreshUiNow;
begin
  tmrRefreshTimer(nil);
end;

function TMainForm.TaskbarProgressState: Integer;
begin
  Result := FLastBarState;
end;

function TMainForm.TaskbarProgressPct: Integer;
begin
  Result := FLastBarPct;
end;

function TMainForm.TaskbarProgressHrState: HRESULT;
begin
  Result := FLastBarHrState;
end;

function TMainForm.TaskbarProgressHrValue: HRESULT;
begin
  Result := FLastBarHrValue;
end;

procedure TMainForm.LoadToControls;
begin
  FFrameNet.LoadFromSettings;
  FFrameSecurity.LoadFromSettings;
  FFrameBandwidth.LoadFromSettings;
  FFrameUi.LoadFromSettings;
  FFrameShare.LoadFromSettings;
  inlndtSaveDir.Text := GSettings.SaveDir;
  // V0.17：目标主机与端口从设置恢复（不再每次启动回到默认 7878/历史第一项）
  edtTargetPort.Text := IntToStr(GSettings.LastTargetPort);
  { V0.7：CheckBox.Checked 赋值会触发 OnClick，启动时不要因此启动服务。
    临时摘掉事件，恢复后再按配置决定是否启动。 }
  chkEnableRecv.OnClick := nil;
  try
    chkEnableRecv.Checked := GSettings.RecvEnabled;
  finally
    chkEnableRecv.OnClick := chkEnableRecvClick;
  end;
  chkEnableWeb.OnClick := nil;
  try
    chkEnableWeb.Checked := GSettings.EnableWeb;
  finally
    chkEnableWeb.OnClick := chkEnableWebClick;
  end;
  FillHostCombo;
  if Trim(GSettings.LastTargetHost) <> '' then
    SetComboText(cbxTarget, Trim(GSettings.LastTargetHost));
end;

procedure TMainForm.FillHostCombo;
var
  SL: TStringList;
  I: Integer;
begin
  SL := TStringList.Create;
  try
    SL.Delimiter := '|';
    if GSettings.HostHistory <> '' then
      SL.DelimitedText := GSettings.HostHistory;
    cbxTarget.Items.BeginUpdate;
    try
      cbxTarget.Items.Clear;
      for I := 0 to SL.Count - 1 do
        if Trim(SL[I]) <> '' then
          cbxTarget.Items.Add(Trim(SL[I]));
    finally
      cbxTarget.Items.EndUpdate;
    end;
    // V0.15：保留历史真实发送过的地址，并自动填入上次使用的地址（历史第一项）；
    // 不再塞入 127.0.0.1 / 本机 IP 作为默认目标，首次使用仍为空白。
    if cbxTarget.Items.Count > 0 then
      SetComboText(cbxTarget, cbxTarget.Items[0]);
  finally
    SL.Free;
  end;
end;

{ 带宽限制：未勾选"限制"时输入框灰显，避免误以为 0 之外的数字生效 }
procedure TMainForm.SaveFromControls;
var
  P: Integer;
begin
  FFrameNet.SaveToSettings;
  FFrameSecurity.SaveToSettings;
  FFrameBandwidth.SaveToSettings;
  FFrameUi.SaveToSettings;
  FFrameShare.SaveToSettings;
  if Trim(inlndtSaveDir.Text) <> '' then
    GSettings.SaveDir := Trim(inlndtSaveDir.Text);
  GSettings.RecvEnabled := chkEnableRecv.Checked;
  GSettings.EnableWeb := chkEnableWeb.Checked;
  GSettings.LastTargetHost := Trim(ComboText(cbxTarget));
  P := StrToIntDef(Trim(edtTargetPort.Text), GSettings.LastTargetPort);
  if (P >= 1) and (P <= 65535) then
    GSettings.LastTargetPort := P;
end;

function TMainForm.ConfirmRunningGuard: Boolean;
begin
  Result := not SendTaskRunning;
  if not Result then
    CnMessageDlg('发送任务进行中，不能修改发送列表。请先停止或等待完成。',
      mtWarning, [mbOK], 0);
end;

{ ---------------- 拖拽与添加 ---------------- }

procedure TMainForm.WMDropFiles(var Msg: TWMDropFiles);
var
  Count, I, N: Integer;
  Buf: array[0..MAX_PATH] of Char;
  S: string;
  Paths: TStringArray;
begin
  inherited;
  if not ConfirmRunningGuard then
  begin
    DragFinish(Msg.Drop);
    Exit;
  end;
  try
    Count := DragQueryFile(THandle(Msg.Drop), $FFFFFFFF, nil, 0);
    SetLength(Paths, Count);
    N := 0;
    for I := 0 to Count - 1 do
    begin
      Buf[0] := #0;
      DragQueryFile(THandle(Msg.Drop), Cardinal(I), Buf, MAX_PATH);
      S := Buf;
      if S = '' then Continue;
      Paths[N] := S;
      Inc(N);
    end;
    SetLength(Paths, N);
  finally
    DragFinish(Msg.Drop);
  end;
  QueuePaths(Paths); // 交给后台线程枚举，界面不阻塞
end;

{ 把路径交给后台线程枚举并入队（需求(2)：多线程，文件多时不再卡住界面） }
procedure TMainForm.QueuePaths(const APaths: TStringArray);
var
  __fi1: Integer;
  P: string;
begin
  if Length(APaths) = 0 then Exit;
  if not ConfirmRunningGuard then Exit;
  if AddTaskRunning then Exit;
  try
    if not StartAddPaths(APaths) then Exit;
  except
    on E: Exception do
    begin
      CnMessageDlg('添加失败：' + E.Message, mtError, [mbOK], 0);
      Exit;
    end;
  end;
  for __fi1 := 0 to High(APaths) do
  begin
    P := APaths[__fi1];
      LogSimple('QUEUE', '加入任务', '路径=' + P);
  end;
  ApplySendButtonsState;
end;

procedure TMainForm.btnAddFilesClick(Sender: TObject);
begin
  if not ConfirmRunningGuard then Exit;
  if dlgOpenFiles.Execute then
    QueuePaths(StringListToArray(dlgOpenFiles.Files));
end;

procedure TMainForm.btnAddFolderClick(Sender: TObject);
var
  Paths: TStringArray;
  DirSel: string;
begin
  if not ConfirmRunningGuard then Exit;
  DirSel := GSettings.SaveDir;
  if SelectDirectory('选择文件夹', '', DirSel) then
  begin
    SetLength(Paths, 1);
    Paths[0] := DirSel;
    QueuePaths(Paths);
  end;
end;

procedure TMainForm.btnRemoveSelectedClick(Sender: TObject);
begin
  RemoveSendNode(tvSend.Selected);
end;
procedure TMainForm.btnClearAllClick(Sender: TObject);
begin
  if not ConfirmRunningGuard then Exit;
  if AddTaskRunning then
  begin
    CnMessageDlg('正在后台枚举文件，请先点"停止"再清空列表。', mtWarning,
      [mbOK], 0);
    Exit;
  end;
  if CnMessageDlg('确定清空全部待发送条目吗？', mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then Exit;
  GSendLock.Enter;
  try
    GSendItems.Clear;
  finally
    GSendLock.Leave;
  end;
  FNeedRebuild := True;
  RefreshSendTree;
end;

procedure TMainForm.btnRetryFailClick(Sender: TObject);
var
  __fi2: Integer;
  It: TSendItem;
  N: Integer;
begin
  if SendTaskRunning then
  begin
    CnMessageDlg('发送任务进行中，请在任务结束后重试。', mtWarning,
      [mbOK], 0);
    Exit;
  end;
  N := 0;
  GSendLock.Enter;
  try
    for __fi2 := 0 to GSendItems.Count - 1 do
    begin
      It := GSendItems[__fi2];
        if It.State = istFailed then
        begin
          It.State := istPending;
          It.Retried := 0;
          It.ErrorMsg := '';
          Inc(N);
          LogSimple('RETRY', '手动重试', Format('%s 重置为待发送（断点续传）',
            [It.DisplayName]));
        end;
    end;
  finally
    GSendLock.Leave;
  end;
  if N = 0 then
  begin
    ShowToast('没有失败项。');
    Exit;
  end;
  btnSendClick(nil); // 直接发起
end;

procedure TMainForm.btnSkipFailClick(Sender: TObject);
var
  __fi3: Integer;
  It: TSendItem;
  N: Integer;
begin
  N := 0;
  GSendLock.Enter;
  try
    for __fi3 := 0 to GSendItems.Count - 1 do
    begin
      It := GSendItems[__fi3];
        if It.State = istFailed then
        begin
          It.State := istSkipped;
          Inc(N);
          LogSimple('SKIP', '跳过', Format('%s 用户选择跳过（原因：%s）',
            [It.DisplayName, It.ErrorMsg]));
        end;
    end;
  finally
    GSendLock.Leave;
  end;
  if N = 0 then
    ShowToast('没有失败项。');
  RefreshSendTree;
end;

procedure TMainForm.btnExportFailedClick(Sender: TObject);
var
  __fi4, __fi5: Integer;
  SL: TStringList;
  It: TSendItem;
  HasFail: Boolean;
begin
  HasFail := False;
  GSendLock.Enter;
  try
    for __fi4 := 0 to GSendItems.Count - 1 do
    begin
      It := GSendItems[__fi4];
        if It.State = istFailed then HasFail := True;
    end;
  finally
    GSendLock.Leave;
  end;
  if not HasFail then
  begin
    ShowToast('没有失败项可导出。');
    Exit;
  end;
  if not dlgSaveCsv.Execute then Exit;
  SL := TStringList.Create;
  try
    SL.Add('名称,相对路径,源路径,大小,已传输,状态,失败原因');
    GSendLock.Enter;
    try
      for __fi5 := 0 to GSendItems.Count - 1 do
      begin
        It := GSendItems[__fi5];
          if It.State = istFailed then
            SL.Add(Format('%s,%s,%s,%d,%d,%s,%s', [
              It.DisplayName, It.RelPath, It.SourcePath, It.Size, It.BytesDone,
              '失败', StringReplace(It.ErrorMsg, '"', '""', [rfReplaceAll])]));
      end;
    finally
      GSendLock.Leave;
    end;
    SaveStringsUtf8(SL, dlgSaveCsv.FileName);
    ShowToast('失败清单已导出。');
  finally
    SL.Free;
  end;
end;

{ ---------------- 发送 ---------------- }

procedure TMainForm.btnSendClick(Sender: TObject);
var
  Host: string;
  Port: Integer;
begin
  if SendTaskRunning then Exit;
  if AddTaskRunning then
  begin
    CnMessageDlg('正在后台枚举文件，请等待枚举完成或点"停止"后再发送。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  Host := Trim(ComboText(cbxTarget));
  Port := StrToIntDef(edtTargetPort.Text, GSettings.TcpPort);
  if Host = '' then
  begin
    CnMessageDlg('请填写接收端 IP 或主机名。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Port < 1) or (Port > 65535) then
  begin
    CnMessageDlg('端口必须为 1~65535。', mtWarning, [mbOK], 0);
    Exit;
  end;
  { V0.8.1：加密开关与密码统一取自设置页（GSettings），发送页不再单独配置。 }
  if GSettings.EnableCrypto and (GSettings.Password = '') then
  begin
    CnMessageDlg('设置页已启用加密传输但未填写密码，请到设置页填写后再发送。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if not StartSendTask(Host, Port, GSettings.Password, GSettings.EnableCrypto) then
  begin
    ShowToast('没有待发送的文件（或任务已在运行）。');
    Exit;
  end;
  SetActiveSendRun(GSendRunSeq);
  LogSimple('SEND', '批次开始', Format('目标=%s:%d 加密=%s',
    [Host, Port, BoolToCn(GSettings.EnableCrypto)]));
  // 需求(10)：记录成功使用过的目标地址，供下次下拉选择
  AddHostHistory(Host);
  FillHostCombo;
  SetComboText(cbxTarget, Host);
  SaveSettings;
  // 需求(8)：新批次开始时进度条归零，结束后保持满格
  pgbSend.Position := 0;
  lblSendPct.Caption := '0%';
  ApplySendButtonsState;
end;

procedure TMainForm.btnStopClick(Sender: TObject);
begin
  if AddTaskRunning then
  begin
    StopAddTask;
    LogSimple('QUEUE', '用户中止', '已发出停止指令，后台枚举将在下一条目边界退出');
  end;
  if SendTaskRunning then
  begin
    StopSendTask;
    LogSimple('SEND', '用户中止', '已发出停止指令，线程将在当前块结束后退出');
  end;
end;

procedure TMainForm.ApplySendButtonsState;
var
  Busy: Boolean;
begin
  Busy := SendTaskRunning;
  btnSend.Enabled := not Busy and not AddTaskRunning;
  btnAddFiles.Enabled := not Busy and not AddTaskRunning;
  btnAddFolder.Enabled := not Busy and not AddTaskRunning;
  btnRemoveSelected.Enabled := not Busy and not AddTaskRunning;
  btnClearAll.Enabled := not Busy and not AddTaskRunning;
  btnRetryFail.Enabled := not Busy and not AddTaskRunning;
  btnExportFailed.Enabled := not Busy;
  btnStop.Enabled := Busy or AddTaskRunning;
end;

{ ---------------- 接收服务与网页端 ---------------- }

procedure TMainForm.chkEnableRecvClick(Sender: TObject);
begin
  ApplyServiceState(1);
  GSettings.RecvEnabled := chkEnableRecv.Checked;
  try
    SaveSettings;
  except
  end;
end;

procedure TMainForm.chkEnableWebClick(Sender: TObject);
begin
  ApplyServiceState(2);
  GSettings.EnableWeb := chkEnableWeb.Checked;
  try
    SaveSettings;
  except
  end;
end;

procedure TMainForm.ApplyServiceState(AWhich: Integer; ASilent: Boolean);
var
  WantOn: Boolean;
begin
  WantOn := False;
  // 接收服务（原生 TCP）--AWhich=2 时只处理网页端
  if (AWhich = 0) or (AWhich = 1) then
  try
    if chkEnableRecv.Checked then
    begin
      if not tcpReceiver.Active then
      begin
        tcpReceiver.DefaultPort := StrToIntDef(FFrameNet.edtTcpPort.Text, DEF_TCP_PORT);
        tcpReceiver.Active := True;
      end;
    end
    else if tcpReceiver.Active then
      tcpReceiver.Active := False;
  except
    on E: Exception do
    begin
      chkEnableRecv.Checked := False;
      // 端口占用/被防火墙拦截：Indy 抛出的原始消息多为英文，这里补一句中文定位建议
      LogSimple('SERVER', '失败', Format('接收服务启动失败（端口 %d）：%s。' +
        '常见原因：端口已被其他程序占用（如另一个 LANFileTransfer 实例）、' +
        '被安全软件拦截或需要管理员权限。',
        [StrToIntDef(FFrameNet.edtTcpPort.Text, DEF_TCP_PORT), LocalizeNetError(E.Message)]));
      if not ASilent then
        CnMessageDlg(Format('接收服务启动失败（端口 %d 可能已被占用）：' + sLineBreak +
          '%s' + sLineBreak + sLineBreak +
          '请换一个端口（如 7879）或关闭占用该端口的程序后重试。',
          [StrToIntDef(FFrameNet.edtTcpPort.Text, DEF_TCP_PORT), LocalizeNetError(E.Message)]),
          mtError, [mbOK], 0);
    end;
  end;

  // 网页端（HTTP 桥接）--AWhich=1 时只处理接收服务
  if (AWhich = 0) or (AWhich = 2) then
  begin
  WantOn := chkEnableWeb.Checked;
  try
    if WantOn then
    begin
      if not httpWeb.Active then
      begin
        httpWeb.DefaultPort := StrToIntDef(FFrameNet.edtWebPort.Text, DEF_WEB_PORT);
        httpWeb.Active := True;
      end;
    end
    else if httpWeb.Active then
      httpWeb.Active := False;
  except
    on E: Exception do
    begin
      chkEnableWeb.Checked := False;
      WantOn := False;
      LogSimple('WEB', '失败', '网页服务启动失败: ' + LocalizeNetError(E.Message));
    end;
  end;
  end;

  if (AWhich = 0) or (AWhich = 2) then
  begin
    if WantOn then
      lblWebInfo.Caption := Format('网页端地址：http://%s:%d  （其他设备用浏览器打开即可发送/接收）',
        [FLocalIPs, StrToIntDef(FFrameNet.edtWebPort.Text, DEF_WEB_PORT)])
    else
      lblWebInfo.Caption := '网页端未启用';
  end;
end;

procedure TMainForm.btnChooseDirClick(Sender: TObject);
var DirSel: string;
begin
  DirSel := inlndtSaveDir.Text;
  if SelectDirectory('选择接收保存目录', '', DirSel) then
  begin
    inlndtSaveDir.Text := DirSel;
    GSettings.SaveDir := DirSel;
    ForceDirectories(GSettings.SaveDir);
    SaveSettings;
  end;
end;

procedure TMainForm.btnSaveSettingsClick(Sender: TObject);
var
  Err: string;
begin
  SaveFromControls;
  if not ValidateSettings(Err) then
  begin
    CnMessageDlg(Err, mtWarning, [mbOK], 0);
    Exit;
  end;
  SaveSettings;
  ApplyShareServer;
  edtTargetPort.Text := IntToStr(GSettings.TcpPort);
  ApplyServiceState; // 端口等变化后重启服务
  LogSimple('APP', '设置保存', Format('TCP=%d WEB=%d 分块=%d 重试=%d 加密=%s 共享=%s 共享端口=%d 共享目录(%d)=%s 共享权限=%s',
    [GSettings.TcpPort, GSettings.WebPort, GSettings.ChunkSize,
     GSettings.RetryCount, BoolToCn(GSettings.EnableCrypto),
     BoolToCn(GSettings.ShareEnabled), GSettings.SharePort,
     Length(ShareRootsArray), ShareRootListText,
     SharePermsText(ShareEffectivePerms)]));
  ShowToast('设置已保存，服务已按新配置运行。');
end;

{ ---------------- V0.3：splitter / 日志复制 / 速度曲线 / 退出 ---------------- }

{ 双击 splitter：把"接收目录结构"缩到最小（仍保留标题、树头和 splitter，
  保证随时可以再双击恢复），而不是彻底隐藏。
  上方的会话列表是 alTop，改它的 Height 就能把下方 alClient 的树挤小。 }
procedure TMainForm.ToggleRecvTree;
var
  MaxH: Integer;
begin
  // 树容器至少保留：标题 22 + 表头/一行树 ~52 + 边距；splitter 本身 6px 仍在。
  // 注意 tab 内还有顶部设置面板（lvRecv.Top）与 splitter，必须一并扣除。
  MaxH := lvRecv.Parent.ClientHeight - lvRecv.Top - splRecv.Height - 82;
  if MaxH < 140 then MaxH := 140;
  if not FRecvTreeMin then
  begin
    if lvRecv.Height < MaxH then FRecvListSaveH := lvRecv.Height;
    FRecvTreeMin := True;
    lvRecv.Height := MaxH;
  end
  else
  begin
    FRecvTreeMin := False;
    if FRecvListSaveH < 140 then FRecvListSaveH := 216;
    if FRecvListSaveH > MaxH then FRecvListSaveH := MaxH;
    lvRecv.Height := FRecvListSaveH;
  end;
end;

{ 标准 TSplitter 没有 OnDblClick/OnMouseDown 发布事件，改用应用级消息钩子：
   双击落在 splRecv 上时切换树的折叠/恢复（同时不交给 TSplitter 去开始拖动）。 }
procedure TMainForm.AppException(Sender: TObject; E: Exception);
begin
  // 防重入：异常处理器内部再抛异常（尤其 OOM）时直接退出，绝不递归弹窗
  if GAppExceptionBusy then Exit;
  GAppExceptionBusy := True;
  try
    try
      if E is EOutOfMemory then
        LogSimple('ERROR', '内存不足',
          '捕获未处理的 EOutOfMemory：已抑制错误弹窗并保留当前状态，请查看日志/关闭占用内存的程序')
      else if not (E is EAbort) then
      begin
        LogSimple('ERROR', '未处理异常',
          E.ClassName + ': ' + E.Message, llError);
        try
          ShowToast('程序异常：' + E.Message, tkError);
        except
        end;
      end;
    except
    end;
  finally
    GAppExceptionBusy := False;
  end;
end;

procedure TMainForm.AppMessage(var Msg: TMsg; var Handled: Boolean);
var
  Pt: TPoint;
begin
  { V0.8.1：常驻 Toast 改为「点击提示条关闭」，不再需要全局 Esc 消息钩子，
    主窗体消息处理器恢复单一职责（仅处理 Splitter 双击）。 }
  if Msg.message = WM_LBUTTONDBLCLK then
  begin
    if (splRecv = nil) or (splRecv.Parent = nil) then Exit;
    Pt := splRecv.Parent.ScreenToClient(Mouse.CursorPos);
    if PtInRect(splRecv.BoundsRect, Pt) then
    begin
      ToggleRecvTree;
      Handled := True;
    end;
  end;
end;

{ 状态栏宽度按"当前实际文本"量出来，再按剩余空间微调。这样：
   - 文本短的段不会被固定的大宽度浪费（不再大片空白）；
   - 文本长的段（总进度、接收服务端口）不会因固定宽度被截断。 }
procedure TMainForm.FitStatusPanels;
const
  MINW: array[0..6] of Integer = (150, 100, 100, 200, 108, 108, 108);
  ORDER: array[0..6] of Integer = (1, 2, 4, 5, 6, 0, 3);
var
  Need: array[0..6] of Integer;
  I, K, Sum, ClientW, Extra, Deficit, Take, Cur: Integer;
  Sig: string;
begin
  if (sbMain = nil) or (sbMain.Panels.Count < 7) then Exit;
  ClientW := sbMain.ClientWidth;
  if ClientW <= 0 then Exit;

  // V0.15 性能：仅当状态栏文本或宽度变化时才重新测量（原实现每 100ms 创建 7 个 TBitmap）
  Sig := IntToStr(ClientW);
  for I := 0 to 6 do Sig := Sig + #1 + sbMain.Panels[I].Text;
  if Sig = FLastStatusSig then Exit;
  FLastStatusSig := Sig;
  for I := 0 to 6 do
    Need[I] := MeasureTextWidth(Self.Font, sbMain.Panels[I].Text) + 16;

  Sum := 0;
  for I := 0 to 6 do Sum := Sum + Need[I];

  if Sum < ClientW then
  begin
    // 富余空间一半给总进度（它最长），其余平均分配，保持整体均衡
    Extra := ClientW - Sum;
    Need[3] := Need[3] + Extra div 2;
    Extra := Extra - Extra div 2;
    for I := 0 to 6 do
      Need[I] := Need[I] + Extra div 7;
  end
  else if Sum > ClientW then
  begin
    // 先压速度/服务/网页等短段到最小，再压状态段，尽量保住总进度
    Deficit := Sum - ClientW;
    for K := 0 to 6 do
    begin
      I := ORDER[K];
      if Deficit <= 0 then Break;
      Take := Need[I] - MINW[I];
      if Take < 0 then Take := 0;
      if Take > Deficit then Take := Deficit;
      Need[I] := Need[I] - Take;
      Deficit := Deficit - Take;
    end;
  end;

  for I := 0 to 6 do
  begin
    Cur := sbMain.Panels[I].Width;
    if Abs(Need[I] - Cur) > 4 then
      sbMain.Panels[I].Width := Need[I];
  end;
end;

function LogRowText(Li: TListItem): string;
var
  J: Integer;
begin
  Result := Li.Caption;
  for J := 0 to Li.SubItems.Count - 1 do
    Result := Result + #9 + Li.SubItems[J];
end;

procedure TMainForm.miLogCopyRowClick(Sender: TObject);
var
  I: Integer;
  SL: TStringList;
begin
  if lvLog.SelCount = 0 then
  begin
    ShowToast('请先在日志列表中选中要复制的行。');
    Exit;
  end;
  SL := TStringList.Create;
  try
    for I := 0 to lvLog.Items.Count - 1 do
      if lvLog.Items[I].Selected then
        SL.Add(LogRowText(lvLog.Items[I]));
    Clipboard.AsText := SL.Text;
  finally
    SL.Free;
  end;
end;

procedure TMainForm.miLogCopyAllClick(Sender: TObject);
var
  I: Integer;
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    for I := 0 to lvLog.Items.Count - 1 do
      SL.Add(LogRowText(lvLog.Items[I]));
    Clipboard.AsText := SL.Text;
  finally
    SL.Free;
  end;
end;

{ 实时曲线：500ms 采样一次；切换页签继续采样（只有点"停止实时曲线"才停） }
procedure TMainForm.tmrChartTimer(Sender: TObject);
var
  I: Integer;
  SendSpd, RecvSpd, ShareSpd, ShareUpSpd: Double;
begin
  if not FChartOn then Exit;
  // V0.4 修正：切换页签不能停止采样；采样始终继续，只有本页可见时才重绘，
  // 既保证曲线连续，也避免在后台无意义地刷新 PaintBox。
  SendSpd := 0;
  GSendLock.Enter;
  try
    for I := 0 to GSendItems.Count - 1 do
      if GSendItems[I].State = istSending then
        SendSpd := SendSpd + GSendItems[I].SpeedBps;
  finally
    GSendLock.Leave;
  end;
  RecvSpd := 0;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if GRecvSessions[I].Active then
        RecvSpd := RecvSpd + GRecvSessions[I].SpeedBps;
  finally
    GRecvLock.Leave;
  end;
  // 远端共享下载/上传与普通收发并行时各占一条独立曲线，互不覆盖、互不混算
  ShareSpd := GetShareSpeedBps;
  ShareUpSpd := GetShareUploadSpeedBps;

  if FChartCount >= Length(FChartSend) then
  begin
    Move(FChartSend[1], FChartSend[0], (Length(FChartSend) - 1) * SizeOf(Double));
    Move(FChartRecv[1], FChartRecv[0], (Length(FChartRecv) - 1) * SizeOf(Double));
    Move(FChartShare[1], FChartShare[0], (Length(FChartShare) - 1) * SizeOf(Double));
    Move(FChartShareUp[1], FChartShareUp[0], (Length(FChartShareUp) - 1) * SizeOf(Double));
    FChartCount := Length(FChartSend) - 1;
  end;
  FChartSend[FChartCount] := SendSpd;
  FChartRecv[FChartCount] := RecvSpd;
  FChartShare[FChartCount] := ShareSpd;
  FChartShareUp[FChartCount] := ShareUpSpd;
  Inc(FChartCount);
  if pgcMain.ActivePage = tsChart then
    pbChartPaint(imgChart);
end;

{ 画网格坐标 + 两条曲线（红=发送，蓝=接收），比"无坐标的折线"更直观：
  横向 10 格 = 最近 120 个采样点，纵向 5 格 = 0..峰值 MB/s }
procedure TMainForm.pbChartPaint(Sender: TObject);
const
  GRID_X = 10;
  GRID_Y = 5;
var
  W, H, L, T, R, B, I, X, Y: Integer;
  MaxV: Double;
  MaxMB: Double;
  C: TCanvas;
  function XOf(AIndex: Integer): Integer;
  begin
    // 固定 120 个采样槽（60 秒）：最新点贴右边，历史向左生长；
    // 采样不足时曲线靠右，时间轴刻度 -60s..0s 始终一致，避免“点挤在左侧、刻度却是 -5s..0s”的错位。
    Result := R - Round((FChartCount - 1 - AIndex) * (R - L) / (Length(FChartSend) - 1));
  end;
  function YOf(ABytes: Double): Integer;
  begin
    Result := B - Round(ABytes / MaxV * (B - T));
    if Result < T then Result := T;
    if Result > B then Result := B;
  end;
begin
  W := imgChart.ClientWidth;
  H := imgChart.ClientHeight;
  L := 48; T := 28; R := W - 16; B := H - 30;
  if (R <= L) or (B <= T) then Exit;

  // 离屏绘制：先画满整幅位图再一次贴到 PaintBox，避免每 500ms 擦背景造成
  // "■ 发送 / ■ 接收"和当前速度文字持续闪动。
  if (FChartBmp.Width <> W) or (FChartBmp.Height <> H) then
  begin
    FChartBmp.Width := W;
    FChartBmp.Height := H;
  end;
  C := FChartBmp.Canvas;
  C.Brush.Color := clWhite;
  C.FillRect(Rect(0, 0, W, H));
  C.Font.Color := clGray;
  C.Font.Size := 8;

  // 纵向网格 + MB/s 刻度
  MaxV := 0;
  for I := 0 to FChartCount - 1 do
  begin
    if FChartSend[I] > MaxV then MaxV := FChartSend[I];
    if FChartRecv[I] > MaxV then MaxV := FChartRecv[I];
    if FChartShare[I] > MaxV then MaxV := FChartShare[I];
    if FChartShareUp[I] > MaxV then MaxV := FChartShareUp[I];
  end;
  MaxMB := MaxV / 1048576.0;
  if MaxMB < 1 then MaxMB := 1;
  MaxV := MaxMB * 1048576.0;
  for I := 0 to GRID_Y do
  begin
    Y := B - Round(I * (B - T) / GRID_Y);
    C.Pen.Color := clSilver;
    C.Pen.Style := psSolid;
    C.MoveTo(L, Y);
    C.LineTo(R, Y);
    C.TextOut(4, Y - 7, FormatFloat('0.#', MaxMB * I / GRID_Y) + ' MB/s');
  end;
  for I := 0 to GRID_X do
  begin
    X := L + Round(I * (R - L) / GRID_X);
    C.MoveTo(X, T);
    C.LineTo(X, B);
    if I mod 2 = 0 then
      C.TextOut(X - 12, B + 6,
        // 120 槽 × 0.5s = 60s 窗口
        Format('%.0fs', [-(GRID_X - I) * 6.0]));
  end;

  // 曲线（至少 2 个点才画）
  if FChartCount >= 2 then
  begin
    C.Pen.Width := 2;
    C.Pen.Color := clRed;
    C.MoveTo(XOf(0), YOf(FChartSend[0]));
    for I := 1 to FChartCount - 1 do
      C.LineTo(XOf(I), YOf(FChartSend[I]));

    C.Pen.Color := clBlue;
    C.MoveTo(XOf(0), YOf(FChartRecv[0]));
    for I := 1 to FChartCount - 1 do
      C.LineTo(XOf(I), YOf(FChartRecv[I]));

    C.Pen.Color := clGreen;
    C.MoveTo(XOf(0), YOf(FChartShare[0]));
    for I := 1 to FChartCount - 1 do
      C.LineTo(XOf(I), YOf(FChartShare[I]));

    C.Pen.Color := RGB(255, 128, 0);
    C.MoveTo(XOf(0), YOf(FChartShareUp[0]));
    for I := 1 to FChartCount - 1 do
      C.LineTo(XOf(I), YOf(FChartShareUp[I]));
    C.Pen.Width := 1;
  end;

  C.Font.Color := clRed;
  C.TextOut(L, 0, '■ 发送');
  C.Font.Color := clBlue;
  C.TextOut(L + 70, 0, '■ 接收');
  C.Font.Color := clGreen;
  C.TextOut(L + 140, 0, '■ 共享下载');
  C.Font.Color := RGB(255, 128, 0);
  C.TextOut(L + 220, 0, '■ 共享上传');
  C.Font.Color := clGray;
  if FChartCount > 0 then
    C.TextOut(L + 310, 0,
      Format('当前：发送 %s  接收 %s  共享下载 %s  共享上传 %s',
      [FormatSpeed(FChartSend[FChartCount - 1]),
       FormatSpeed(FChartRecv[FChartCount - 1]),
       FormatSpeed(FChartShare[FChartCount - 1]),
       FormatSpeed(FChartShareUp[FChartCount - 1])]))
  else
    C.TextOut(L + 310, 0, '点击"显示实时曲线"开始采样');
  imgChart.Picture.Bitmap.Assign(FChartBmp);
  imgChart.Invalidate;
end;

procedure TMainForm.btnShowChartClick(Sender: TObject);
begin
  if not FChartOn then
  begin
    if pgcMain.ActivePage <> tsChart then pgcMain.ActivePage := tsChart;
    FChartCount := 0;
    FillChar(FChartSend, SizeOf(FChartSend), 0);
    FillChar(FChartRecv, SizeOf(FChartRecv), 0);
    FillChar(FChartShare, SizeOf(FChartShare), 0);
    FillChar(FChartShareUp, SizeOf(FChartShareUp), 0);
    FChartOn := True;
    tmrChart.Enabled := True;
    btnShowChart.Caption := '停止实时曲线';
  end
  else
  begin
    FChartOn := False;
    tmrChart.Enabled := False;
    FChartCount := 0;
    FillChar(FChartSend, SizeOf(FChartSend), 0);
    FillChar(FChartRecv, SizeOf(FChartRecv), 0);
    FillChar(FChartShare, SizeOf(FChartShare), 0);
    FillChar(FChartShareUp, SizeOf(FChartShareUp), 0);
    btnShowChart.Caption := '显示实时曲线';
    pbChartPaint(imgChart); // 点停止立即清空并重画
  end;
  pbChartPaint(imgChart);
end;

{ 需求(14)：切换到其他选项卡后关闭实时曲线，避免持续占用资源 }
procedure TMainForm.pgcMainChange(Sender: TObject);
begin
  { 用户已看到对应页签，清除提醒文字标记，还原原生标题 }
  if pgcMain.ActivePage = tsSend then
  begin
    FSendTabAlert := False;
    tsSend.Caption := FSendTabCaption;
    { V0.8.1：同步重置跃迁状态机为真实运行状态。否则点开页签时若完成跃迁
      已发生，FWasRunning 残留 True，用户离开后新任务结束可能漏提醒/误提醒。 }
    FWasRunning := SendTaskRunning;
  end;
  if pgcMain.ActivePage = tsRecv then
  begin
    FRecvTabAlert := False;
    tsRecv.Caption := FRecvTabCaption;
    { 进入接收页视为"已看到全部接收状态"：重置为未检测态。
      若此刻仍有真实会话在传输，下一 tick 会重新由无到有给出提醒。 }
    FWasReceiving := False;
  end;
  if pgcMain.ActivePage = tsShare then
  begin
    FShareTabAlert := False;
    tsShare.Caption := FShareTabCaption;
  end;
  { V0.7：按需触发--进入设置页才采集本机信息并启动网页端；
    进入接收页才启动 TCP 接收服务；启动时不启动任何监听。 }
  if pgcMain.ActivePage = tsSettings then
  begin
    if not FMachineInfoLoaded then RefreshMachineInfo;
    ApplyServiceState(2);
  end
  else if pgcMain.ActivePage = tsRecv then
    ApplyServiceState(1);

  { 按用户要求：切换页签不停止实时曲线，只有点击"停止实时曲线"才停止。
    采样在其他页签下继续记录，返回本页时重绘已积累的曲线。 }
  if pgcMain.ActivePage = tsChart then
    pbChartPaint(imgChart);

  { V0.16：切换页签后强制整页重绘。Delphi 7 的 TPageControl 在隐藏旧页/显示新页时，
    新页中未被子控件覆盖的背景区域不会再收到 WM_PAINT，旧页像素残留在屏幕上
    （实测：设置页 → 接收端后，接收端空白区仍显示设置树与参数输入框）。 }
  if (pgcMain.ActivePage <> nil) and pgcMain.ActivePage.HandleAllocated then
  begin
    InvalidateRect(pgcMain.ActivePage.Handle, nil, True);
    RedrawWindow(pgcMain.ActivePage.Handle, nil, 0,
      RDW_ERASE or RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_FRAME or RDW_UPDATENOW);
  end;
end;

{ V0.8 原生页签提醒：
  原生 TPageControl/TTabControl 没有"单个页签改字体/颜色"的属性或消息
  （TCM_SETITEM 只能改文字、状态、图标），所以放弃 OwnerDraw，
  改用原生支持的 Caption 文字标记提醒：发送端【已完成】/接收端【传输中】。
  不使用任何圆点/emoji；用户切到该页时由 pgcMainChange 还原原标题。 }
procedure TMainForm.MarkTabAlert(APage: TTabSheet; const AMark: string);
var
  Mark: string;
begin
  Mark := AMark;
  if Mark = '' then
  begin
    if APage = tsSend then Mark := '【已完成】'
    else if APage = tsRecv then Mark := '【传输中】'
    else if APage = tsShare then Mark := '【共享完成】'
    else Exit;
  end;
  if pgcMain.ActivePage = APage then Exit;   // 当前页不提醒
  if APage = tsSend then
  begin
    if FSendTabAlert then Exit;              // 已提醒，不重复
    FSendTabAlert := True;
    tsSend.Caption := FSendTabCaption + ' ' + Mark;
  end
  else if APage = tsRecv then
  begin
    tsRecv.Caption := FRecvTabCaption + ' ' + Mark;
    FRecvTabAlert := True;                   // 开始/完成可再次标记
  end
  else if APage = tsShare then
  begin
    // V0.18：共享页签提醒（旧实现只处理 tsSend/tsRecv，共享完成标记被直接丢弃，标签永远不亮）
    tsShare.Caption := FShareTabCaption + ' ' + Mark;
    FShareTabAlert := True;
  end
  else Exit;
end;

{ V0.11：统一使用 StControls TStToast 组件。
  0 = TStToast 常驻轻提示（点击提示条/关闭按钮关闭，不自动消失，避免用户没看到）；
  1 = 弹窗 MessageBox（需手动点确定）。 }
procedure TMainForm.ShowToast(const AMsg: string; AKind: TStToastKind);
begin
  if StToast <> nil then
    StToast.ShowEx(AMsg, AKind);
end;

procedure TMainForm.ShareDonePrompt(const AMsg: string; AKind: TShareNoticeKind);
var
  K: TStToastKind;
begin
  case AKind of
    snSuccess: K := tkSuccess;
    snWarning: K := tkWarning;
    snError:   K := tkError;
  else
    K := tkInfo;
  end;
  if pgcMain.ActivePage <> tsShare then
  begin
    if AKind = snSuccess then MarkTabAlert(tsShare, '【共享完成】')
    else if AKind = snError then MarkTabAlert(tsShare, '【共享失败】')
    else MarkTabAlert(tsShare, '【共享提示】');
  end;
  { 严格遵循「界面与提醒」设置：0=Toast 常驻轻提示，1=弹窗 }
  DoDonePrompt(AMsg, K);
end;

procedure TMainForm.DoDonePrompt(const AMsg: string; AKind: TStToastKind);
var
  DlgType: TMsgDlgType;
begin
  if GSettings.DonePromptMode = 1 then
  begin
    case AKind of
      tkWarning: DlgType := mtWarning;
      tkError:   DlgType := mtError;
      tkSuccess: DlgType := mtInformation;
    else
      DlgType := mtInformation;
    end;
    CnMessageDlg(AMsg, DlgType, [mbOK], 0);
  end
  else if StToast <> nil then
    StToast.Persistent(AMsg, AKind);
end;

procedure TMainForm.inlndtSaveDirLabelContext(Sender: TObject; X, Y: Integer);
var
  P: TPoint;
begin
  if pmSaveDir = nil then Exit;
  P := inlndtSaveDir.ClientToScreen(Point(X, Y));
  pmSaveDir.Popup(P.X, P.Y);
end;

procedure TMainForm.inlndtSaveDirChange(Sender: TObject);
var
  D: string;
begin
  D := Trim(inlndtSaveDir.Text);
  if D <> '' then GSettings.SaveDir := D;
end;

procedure TMainForm.miSaveDirCommonClick(Sender: TObject);
var
  Dir: string;
  Tag: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  Tag := TMenuItem(Sender).Tag;
  if Tag = 0 then
  begin
    btnChooseDirClick(nil);
    Exit;
  end;
  Dir := CommonDirPath(Tag);
  if Dir = '' then
  begin
    ShowToast('未能定位该常用目录。', tkWarning);
    Exit;
  end;
  if (Tag <> 5) and (Tag <> 6) and (Tag <> 7) and (not DirectoryExists(Dir)) then
  begin
    ShowToast('目录不存在：' + Dir, tkWarning);
    Exit;
  end;
  inlndtSaveDir.Text := Dir;
  GSettings.SaveDir := Dir;
  SaveSettings;
  ShowToast('已设置接收保存目录：' + Dir, tkSuccess);
end;

{ ---------------- V0.11：InlineEdit 标签态右键菜单（含常用目录） ---------------- }

procedure TMainForm.CleanupEmptyPartDirs;
var
  Root: string;
  Files: TStringArray;
begin
  Root := Trim(inlndtSaveDir.Text);
  if Root = '' then Exit;
  Root := TPath.Combine(Root, '.lfpart');
  if not DirectoryExists(Root) then Exit;
  try
    Files := SafeGetFiles(Root, True);
    if Length(Files) = 0 then
      TDirectory.Delete(Root, True);
  except
    { 清理失败不影响传输，下一次再试 }
  end;
end;

procedure TMainForm.SetActiveSendRun(ARun: Int64);
begin
  FLastSendRun := ARun;
end;

procedure TMainForm.ShowTabAlert(APage: TTabSheet);
begin
  MarkTabAlert(APage);
end;

procedure TMainForm.UpdateTaskbarProgress(AState, APct: Integer);
var HrCreate, HrInit: HRESULT;
begin
  if (FLastBarState = AState) and
     ((AState <> TBPF_NORMAL) or (FLastBarPct = APct)) then Exit;
  FLastBarState := AState;
  FLastBarPct := APct;
  TaskbarProgressDiag(Handle, AState, APct,
    HrCreate, HrInit, FLastBarHrState, FLastBarHrValue);
end;

procedure TMainForm.btnExitAppClick(Sender: TObject);
begin
  Close;
end;

{ ---------------- 定时刷新 ---------------- }

procedure SetPanelText(P: TW11StatusPanel; const S: string);
begin
  if P.Text <> S then P.Text := S; // 文本不变则不重绘，状态栏也不闪
end;

procedure TMainForm.tmrRefreshTimer(Sender: TObject);
var
  Added, Scanned: Integer;
  Cur, S0, SPct, SendTxt, RecvTxt: string;
  Scanning: Boolean;
  SendTotal, SendDone, RecvTotal, RecvDone: Int64;
  SendSpd, RecvSpd: Double;
  AnySending: Boolean;
  SendVerifying: Boolean;
  RecvActiveCount: Integer;
  RecvHasRealItems: Boolean;               // V0.8.1：是否存在有实际条目的接收会话（空会话不触发完成提示）
  RecvVerifying: Boolean;
  RecvVerifyPct: Integer;
  I: Integer;
  H: Integer;
  __fi6, __fi7, __fi8: Integer;
  NewInterval: Cardinal;
  It: TSendItem;
  S: TRecvSession;
  SendPct, RecvPct: Double;
  TaskTotals, TaskDones: TStrI64Map;
  TaskDoneFiles, TaskItems: TStrIntMap;
  TaskActive, TaskVerifying, TaskVerifyPct: TStrIntMap;
  TaskLatest: TStrDblMap;
  BaseTask, TaskId: string;
  BestTime: TDateTime;
  AnyVerifying: Boolean;
  MaxVerifyPct: Integer;
  BaseDoneFiles, BaseItems: Integer;
  RecvComplete: Boolean;
  SendItemCount, SendDoneItems: Integer;
  TargetRun: Int64;
  UseRun: Boolean;
  ShareFile: string;
  ShareDoneBytes, ShareTotalBytes: Int64;
  ShareActive: Boolean;
  ShareSpd, SharePct: Double;
begin
  RefreshSendTree;
  RefreshRecvList;
  RefreshRecvTree;
  RefreshLogList;

  // 发送侧统计（总字节 / 已完成字节 / 瞬时速度）
  // 本次修复：只统计"最近一次发送批次"的文件。旧批次已完成的项目不再参与，
  // 否则连续发多个任务后再发新任务时，分母会混入旧任务，最终进度不正确。
  SendTotal := 0;
  SendDone := 0;
  SendSpd := 0;
  SendItemCount := 0;
  SendDoneItems := 0;
  AnySending := False;
  SendVerifying := False;
  GSendLock.Enter;
  try
    TargetRun := FLastSendRun;
    UseRun := False;
    if TargetRun > 0 then
      for I := 0 to GSendItems.Count - 1 do
      begin
        It := GSendItems[I];
        if (not It.IsDir) and (It.RunSeq = TargetRun) then
        begin
          UseRun := True;
          Break;
        end;
      end;
    if not UseRun then TargetRun := -1; // 兼容旧条目 / 列表被清空后的显示

    for I := 0 to GSendItems.Count - 1 do
    begin
      It := GSendItems[I];
      if It.IsDir then Continue;
      if (TargetRun >= 0) and (It.RunSeq <> TargetRun) then Continue;
      // V0.8.4：只有用户主动跳过的项才排除出分母；失败项必须留在分母中。
      // 此前把 istFailed 一并排除，文件失败时分母骤缩、进度瞬间跳到 100%/80%，
      // 自动重试后重新纳入分母且 BytesDone 归零，进度又跌回 30%，来回剧烈跳动。
      // 失败项留在分母可真实停留在失败位置，绝不虚报完成。
      if It.State = istSkipped then Continue;
      Inc(SendItemCount, 1);
      Inc(SendTotal, It.Size);
      if It.BytesDone >= It.Size then
        Inc(SendDone, It.Size)
      else if It.BytesDone > 0 then
        Inc(SendDone, It.BytesDone);
      if It.State = istDone then Inc(SendDoneItems, 1);
      if It.State = istSending then
      begin
        AnySending := True;
        SendSpd := SendSpd + It.SpeedBps;
      end;
      if It.Verifying then SendVerifying := True;
    end;
  finally
    GSendLock.Leave;
  end;

  // 接收侧统计
  // V0.4 修正：同一 task 的重连会产生多个 session（旧会话被标"中断"但保留）。
  // 如果只取"当前活动会话"，新连接从 0 开始会把已经完成的进度打回 0；
  // 因此按 TaskId 聚合，取同一任务所有 session 的最大 GrandTotal/GrandDone，
  // 旧会话完成的字节仍计入当前任务，历史记录也保留。
  RecvTotal := 0;
  RecvDone := 0;
  RecvSpd := 0;
  RecvActiveCount := 0;
  RecvHasRealItems := False;
  RecvVerifying := False;
  RecvVerifyPct := 0;
  AnyVerifying := False;
  MaxVerifyPct := 0;
  GRecvLock.Enter;
  try
    { V0.7：复用 InitTreeStructs 创建的常驻字典，只清空、不反复 Create/Free。
      下面 8 个局部变量仅作为常驻字典的别名，保持原有统计代码不变。 }
    FTaskTotals.Clear;
    FTaskDones.Clear;
    FTaskDoneFiles.Clear;
    FTaskItems.Clear;
    FTaskActive.Clear;
    FTaskVerifying.Clear;
    FTaskVerifyPct.Clear;
    FTaskLatest.Clear;
    TaskTotals := FTaskTotals;
    TaskDones := FTaskDones;
    TaskDoneFiles := FTaskDoneFiles;
    TaskItems := FTaskItems;
    TaskActive := FTaskActive;
    TaskVerifying := FTaskVerifying;
    TaskVerifyPct := FTaskVerifyPct;
    TaskLatest := FTaskLatest;
    try
      for I := 0 to GRecvSessions.Count - 1 do
      begin
        S := GRecvSessions[I];
        { V0.8.1：只有收到实际条目/清单的会话才算真实传输，
          空会话（密码拒绝等）不参与完成提醒。 }
        if (S.ItemCount > 0) or S.HasPlan then RecvHasRealItems := True;
        TaskId := S.TaskId;
        if TaskId = '' then TaskId := S.SessionId;
        if not TaskTotals.ContainsKey(TaskId) then
        begin
          TaskTotals.Add(TaskId, 0);
          TaskDones.Add(TaskId, 0);
          TaskDoneFiles.Add(TaskId, 0);
          TaskItems.Add(TaskId, 0);
          TaskActive.Add(TaskId, 0);
          TaskVerifying.Add(TaskId, 0);
          TaskVerifyPct.Add(TaskId, 0);
          TaskLatest.Add(TaskId, 0);
        end;
        if S.GrandTotal > TaskTotals[TaskId] then TaskTotals[TaskId] := S.GrandTotal;
        if S.GrandDone > TaskDones[TaskId] then TaskDones[TaskId] := S.GrandDone;
        if S.DoneCount > TaskDoneFiles[TaskId] then TaskDoneFiles[TaskId] := S.DoneCount;
        if S.ItemCount > TaskItems[TaskId] then TaskItems[TaskId] := S.ItemCount;
        if S.StartedAt > TaskLatest[TaskId] then TaskLatest[TaskId] := S.StartedAt;
        { V0.8.1：空会话（密码拒绝/连上即断，无任何条目）不计入活动会话，
          避免它短暂 Active 时被误判为"其他端开始发送"。 }
        if S.Active and (not S.Interrupted) and
           ((S.ItemCount > 0) or S.HasPlan) then
        begin
          TaskActive[TaskId] := TaskActive[TaskId] + 1;
          RecvSpd := RecvSpd + S.SpeedBps;
        end;
        if S.Verifying then
        begin
          TaskVerifying[TaskId] := TaskVerifying[TaskId] + 1;
          if S.VerifyPct > TaskVerifyPct[TaskId] then
            TaskVerifyPct[TaskId] := S.VerifyPct;
          AnyVerifying := True;
          if S.VerifyPct > MaxVerifyPct then
            MaxVerifyPct := S.VerifyPct;
        end;
      end;

      // 当前任务：优先最新活动任务；没有活动任务时取最近一个有清单/有完成的
      // 任务（旧会话即使是"已中断"，同一 task 的已完成字节仍然保留）。
      BaseTask := '';
      BestTime := 0;
      BaseDoneFiles := 0;
      BaseItems := 0;
      for __fi6 := 0 to Length(TaskActive.Keys) - 1 do
      begin
        TaskId := TaskActive.Keys[__fi6];
          if (TaskActive[TaskId] > 0) and (TaskLatest[TaskId] >= BestTime) then
          begin
            BestTime := TaskLatest[TaskId];
            BaseTask := TaskId;
          end;
      end;
      if BaseTask = '' then
        for __fi7 := 0 to Length(TaskTotals.Keys) - 1 do
        begin
          TaskId := TaskTotals.Keys[__fi7];
            if ((TaskTotals[TaskId] > 0) or (TaskDones[TaskId] > 0)) and
               (TaskLatest[TaskId] >= BestTime) then
            begin
              BestTime := TaskLatest[TaskId];
              BaseTask := TaskId;
            end;
        end;

      for __fi8 := 0 to Length(TaskActive.Keys) - 1 do
      begin
        TaskId := TaskActive.Keys[__fi8];
          if TaskActive[TaskId] > 0 then Inc(RecvActiveCount);
      end;

      if BaseTask <> '' then
      begin
        RecvTotal := TaskTotals[BaseTask];
        RecvDone := TaskDones[BaseTask];
        BaseDoneFiles := TaskDoneFiles[BaseTask];
        BaseItems := TaskItems[BaseTask];
      end;
      // 校验进度不跟随 BaseTask：同一任务的旧会话可能已在终验、新会话刚重连，
      // 只要任一会话在校验，就应显示“校验 SHA-256 xx%”，而不是退回“接收中”。
      RecvVerifying := AnyVerifying;
      RecvVerifyPct := MaxVerifyPct;
    finally
      { 常驻字典：只清空，交由 FreeTreeStructs 统一释放 }
      TaskTotals.Clear;
      TaskDones.Clear;
      TaskDoneFiles.Clear;
      TaskItems.Clear;
      TaskActive.Clear;
      TaskVerifying.Clear;
      TaskVerifyPct.Clear;
      TaskLatest.Clear;
    end;
  finally
    GRecvLock.Leave;
  end;

  { 本次修复：所有百分比一律"截断到 0.1%"而不是四舍五入。
    99.96% 必须显示 99.9%，绝不能提前显示 100%；只有全部文件状态为完成、
    且没有校验在途时，才允许 100%。 }
  SendPct := 0;
  if SendTotal > 0 then SendPct := SendDone * 100.0 / SendTotal;
  if SendPct > 100 then SendPct := 100;
  if (SendItemCount > 0) and (SendDoneItems = SendItemCount) and
     (not SendVerifying) then
    SendPct := 100                       // 真完成，含全 0 字节文件的批次
  else if SendPct >= 99.9 then
    SendPct := 99.9;                     // 未完成永远封顶 99.9%
  SendPct := Trunc(SendPct * 10 + 1E-7) / 10.0;  // 截断，不 Round

  RecvPct := 0;
  RecvComplete := (BaseItems > 0) and (BaseDoneFiles >= BaseItems);
  if RecvTotal > 0 then RecvPct := RecvDone * 100.0 / RecvTotal;
  if RecvPct > 100 then RecvPct := 100;
  if RecvComplete and (not RecvVerifying) then
    RecvPct := 100
  else if RecvPct >= 99.9 then
    RecvPct := 99.9;
  RecvPct := Trunc(RecvPct * 10 + 1E-7) / 10.0;

  // 进度条与数值标签：同一截断值，保证"条"和"字"永远一致（DFM 原生控件）
  pgbSend.Position := Trunc(SendPct * 10 + 1E-7);
  pgbRecv.Position := Trunc(RecvPct * 10 + 1E-7);
  lblSendPct.Caption := Format('%.1f%%', [SendPct]);
  lblRecvPct.Caption := Format('%.1f%%', [RecvPct]);

  { 任务栏按钮进度：覆盖发送、接收与远端共享，遵守「任务栏显示进度」设置 }
  ShareSpd := GetShareSpeedBps;
  GetShareProgress(ShareFile, ShareDoneBytes, ShareTotalBytes, ShareActive);
  if ShareActive and (ShareTotalBytes > 0) then
    SharePct := ShareDoneBytes * 100.0 / ShareTotalBytes
  else
    SharePct := 0;
  if SharePct > 100 then SharePct := 100;
  if FFrameUi.chkTaskbarProgress.Checked then
  begin
    if (SendTaskRunning or AnySending) and (SendTotal > 0) then
      UpdateTaskbarProgress(TBPF_NORMAL, Trunc(SendPct))
    else if (RecvActiveCount > 0) and (RecvTotal > 0) then
      UpdateTaskbarProgress(TBPF_NORMAL, Trunc(RecvPct))
    else if ShareActive and (ShareTotalBytes > 0) then
      UpdateTaskbarProgress(TBPF_NORMAL, Trunc(SharePct))
    else if RecvVerifying or SendVerifying then
      UpdateTaskbarProgress(TBPF_INDETERMINATE, 0)
    else
      UpdateTaskbarProgress(TBPF_NOPROGRESS, 0);
  end
  else
    UpdateTaskbarProgress(TBPF_NOPROGRESS, 0);

  { V0.12：状态栏 6 段共用，不再为共享单设 panel。
    发送 / 接收（含远端共享下载）共享同一组状态、速度、总进度段；
    任何模块有任务时，状态段、速度段、总进度段都实时更新。 }
  if (SendTaskRunning or AnySending) and (SendSpd > 0) then
    SendTxt := '发送：' + FormatSpeed(SendSpd)
  else
    SendTxt := '发送：-';
  if ((RecvActiveCount > 0) or ShareActive) and ((RecvSpd + ShareSpd) > 0) then
    RecvTxt := '接收：' + FormatSpeed(RecvSpd + ShareSpd)
  else
    RecvTxt := '接收：-';

  // V0.13：按「当前正在进行的任务」优先显示总进度；历史发送/接收只在无活动任务时回显。
  // 修复：曾经接收过一次后 RecvTotal 始终 > 0，导致远端共享传输时总进度仍显示旧的接收进度。
  if SendTaskRunning or AnySending then
    SPct := Format('发送总进度 %.1f%%（%s/%s）', [SendPct, FormatBytes(SendDone),
      FormatBytes(SendTotal)])
  else if RecvActiveCount > 0 then
    SPct := Format('接收总进度 %.1f%%（%s/%s）', [RecvPct, FormatBytes(RecvDone),
      FormatBytes(RecvTotal)])
  else if ShareActive and (ShareTotalBytes > 0) then
    SPct := Format('共享总进度 %.1f%%（%s/%s）', [SharePct,
      FormatBytes(ShareDoneBytes), FormatBytes(ShareTotalBytes)])
  else if RecvTotal > 0 then
    SPct := Format('接收总进度 %.1f%%（%s/%s）', [RecvPct, FormatBytes(RecvDone),
      FormatBytes(RecvTotal)])
  else if SendTotal > 0 then
    SPct := Format('发送总进度 %.1f%%（%s/%s）', [SendPct, FormatBytes(SendDone),
      FormatBytes(SendTotal)])
  else
    SPct := '总进度 -';
  SetPanelText(sbMain.Panels[1], SendTxt);
  SetPanelText(sbMain.Panels[2], RecvTxt);
  SetPanelText(sbMain.Panels[3], SPct);

  Scanning := AddTaskStat(Added, Scanned, Cur);
  if SendTaskRunning then
    FWasRunning := True
  else if FWasRunning then
  begin
    FWasRunning := False;
    if pgcMain.ActivePage <> tsSend then
    begin
      MarkTabAlert(tsSend, '【已完成】');
      DoDonePrompt('发送任务已完成，请查看发送页的结果。', tkSuccess);
    end;
    LogSimple('SEND', '批次结束', '发送线程已退出（是否全部成功请查看各任务状态与失败数）');
  end;

  { V0.8.1：接收提醒只针对"真实传输"（有清单/有条目），空会话（密码不一致
    被拒、连上即断）不再触发"检测到发送"和"接收完成"两条提示。
    统计 RecvActiveCount 时已跳过空会话（见上方 TaskActive 聚合处），
    这里再加一道 ItemCount 判定，双保险。 }
  if RecvActiveCount > 0 then
  begin
    if not FWasReceiving then
    begin
      if pgcMain.ActivePage <> tsRecv then
      begin
        MarkTabAlert(tsRecv, '【传输中】');   // 其他端开始发送
        DoDonePrompt('检测到其他端开始发送文件，请查看接收页。', tkInfo);
      end;
    end;
    FWasReceiving := True;
  end
  else if FWasReceiving then
  begin
    FWasReceiving := False;
    if (pgcMain.ActivePage <> tsRecv) and RecvHasRealItems then
    begin
      MarkTabAlert(tsRecv, '【已完成】');     // 接收完成（仅真实传输）
      DoDonePrompt('文件接收已完成，请查看接收页。', tkSuccess);
    end;
  end;

  { 传输结束后清理已空的 .lfpart 暂存目录（5 秒节流） }
  if GetTickCount - FLastPartCleanup > 5000 then
  begin
    FLastPartCleanup := GetTickCount;
    CleanupEmptyPartDirs;
  end;

  if Scanning then
  begin
    if Cur = '' then Cur := '...';
    S0 := Format('正在后台添加：已枚举 %d 项（%s）', [Scanned, Cur]);
  end
  else if SendTaskRunning then
    S0 := '发送任务运行中...'
  else if ShareActive then
    S0 := Format('共享传输中：%s  %.1f%%（%s）', [
      ExtractFileName(ShareFile), SharePct, FormatSpeed(ShareSpd)])
  else if RecvVerifying then
    S0 := Format('校验 SHA-256 %d%%', [RecvVerifyPct])
  else if RecvActiveCount > 0 then
    S0 := Format('接收中：%d 个会话', [RecvActiveCount])
  else if GetShareUploadSpeedBps > 0 then
    S0 := Format('共享上传中：%s', [FormatSpeed(GetShareUploadSpeedBps)])
  else
    S0 := Format('空闲（发送队列 %d 项）', [FSendCountCache]);
  SetPanelText(sbMain.Panels[0], S0);

  if tcpReceiver.Active then
    SetPanelText(sbMain.Panels[4], '接收服务：开 ' +
      IntToStr(StrToIntDef(FFrameNet.edtTcpPort.Text, DEF_TCP_PORT)))
  else
    SetPanelText(sbMain.Panels[4], '接收服务：关闭');
  if httpWeb.Active then
    SetPanelText(sbMain.Panels[5], '网页端：开 ' +
      IntToStr(StrToIntDef(FFrameNet.edtWebPort.Text, DEF_WEB_PORT)))
  else
    SetPanelText(sbMain.Panels[5], '网页端：关闭');
  // V0.15：共享监听端口状态实时反馈（此前共享已监听但状态栏无任何提示）
  if sbMain.Panels.Count >= 7 then
  begin
    if tcpShare.Active then
      SetPanelText(sbMain.Panels[6], '共享：开 ' + IntToStr(GSettings.SharePort))
    else
      SetPanelText(sbMain.Panels[6], '共享：关闭');
  end;
  { V0.12：接收保存目录下方常驻显示重名策略与最近一次处理结果 }
  Cur := '【重名处理】同名同内容：自动跳过重传，保留原文件；' +
    '同名不同内容：自动另存为「名称 (1).扩展名」，原文件绝不覆盖。';
  if GetRecvDupNotice <> '' then
    Cur := Cur + sLineBreak + GetRecvDupNotice;
  if lblDupHint.Caption <> Cur then lblDupHint.Caption := Cur;
  // V0.17：接收页说明文字（重名策略 + 最近处理结果）按实际换行高度自动撑开，
  // 旧实现固定 Height=42 且父面板只有 120 高，追加提示后第 2 行起被裁掉。
  H := MeasureWrappedHeight(lblDupHint.Font, lblDupHint.Caption, lblDupHint.Width) + 4;
  if H < 20 then H := 20;
  if H > 68 then H := 68;
  if lblDupHint.Height <> H then
  begin
    lblDupHint.Height := H;
    if pnlRecvTop.Height <> lblDupHint.Top + H + 6 then
      pnlRecvTop.Height := lblDupHint.Top + H + 6;
  end;
  FitStatusPanels; // 文本变化后按实际宽度分配，避免截断/大片空白
  ApplySendButtonsState;

  { V0.11：空闲 300ms；发送/接收/远端共享进行中 100ms，保证状态栏与日志实时。
    只在 interval 真的变化时才赋值，避免每次重置计时器。 }
  NewInterval := 300;
  if SendTaskRunning or AnySending or Scanning or (RecvActiveCount > 0) or
     ShareActive or FNeedRebuild or FRecvNeedRebuild or
     (pgcMain.ActivePage = tsLog) or (pgcMain.ActivePage = tsShare) then
    NewInterval := 100;
  if tmrRefresh.Interval <> NewInterval then
    tmrRefresh.Interval := NewInterval;
end;
{ ---------------- 发送树（需求(3)：文件夹分支 + 折叠展开） ---------------- }

function TMainForm.FolderLeafName(const ARel: string): string;
var
  P: Integer;
begin
  P := LastDelimiter('\', ARel);
  Result := Copy(ARel, P + 1, MaxInt);
  if Result = '' then Result := ARel;
end;

procedure TMainForm.SetFolderNodeText(Node: TTreeNode; const AFolderRel: string;
  ACount: Integer; ASize: Int64);
var
  Suffix: string;
  Total, Done, Failed: Integer;
begin
  if ASize > 0 then
    Suffix := Format('   %d 项 / %s', [ACount, FormatBytes(ASize)])
  else
    Suffix := Format('   %d 项', [ACount]);

  { 文件夹状态必须由"其下文件"的真实状态汇总，不能用目录条目自身的 State。
    目录条目在接收端建目录成功后立刻就是 istDone，若直接显示会把根节点
    在任务刚开始时就写成"完成"，让人误以为整个任务已结束。 }
  Total := 0; Done := 0; Failed := 0;
  FFolderFileTotal.TryGetValue(AFolderRel, Total);
  FFolderFileDone.TryGetValue(AFolderRel, Done);
  FFolderFileFailed.TryGetValue(AFolderRel, Failed);
  if Total = 0 then
    Suffix := Suffix + '   空文件夹'
  else if Failed > 0 then
    Suffix := Suffix + Format('   完成 %d/%d，失败 %d', [Done, Total, Failed])
  else if Done >= Total then
    Suffix := Suffix + Format('   完成 %d/%d', [Done, Total])
  else if Done = 0 then
    Suffix := Suffix + Format('   等待 0/%d', [Total])
  else
    Suffix := Suffix + Format('   进行中 %d/%d', [Done, Total]);

  Node.Text := FolderLeafName(AFolderRel) + '\' + Suffix;
end;

procedure TMainForm.BumpFolderCounts(const AFolderRel: string;
  ADoneDelta, AFailedDelta: Integer);
var
  P, N: string;
  C: Integer;
begin
  P := AFolderRel;
  while P <> '' do
  begin
    if ADoneDelta <> 0 then
    begin
      C := 0;
      FFolderFileDone.TryGetValue(P, C);
      C := C + ADoneDelta;
      if C < 0 then C := 0;
      FFolderFileDone.AddOrSetValue(P, C);
    end;
    if AFailedDelta <> 0 then
    begin
      C := 0;
      FFolderFileFailed.TryGetValue(P, C);
      C := C + AFailedDelta;
      if C < 0 then C := 0;
      FFolderFileFailed.AddOrSetValue(P, C);
    end;
    FDirtyFolders.Add(P);
    N := TPath.GetDirectoryName(P);
    if SameText(N, P) then Break;
    P := N;
  end;
end;

procedure TMainForm.UpdateFolderText(const AFolderRel: string);
var
  Node: TTreeNode;
  Obj: TObject;
  Cnt: Integer;
  Sz: Int64;
begin
  if not FFolderNode.TryGetValue(AFolderRel, Obj) then Exit;
  Node := TTreeNode(Obj);
  Cnt := 0;
  Sz := 0;
  FFolderCount.TryGetValue(AFolderRel, Cnt);
  FFolderSize.TryGetValue(AFolderRel, Sz);
  SetFolderNodeText(Node, AFolderRel, Cnt, Sz);
end;

function TMainForm.MakeFileNodeText(const It: TSendItem): string;
begin
  Result := Format('%s   [%s]   %s', [It.DisplayName, FormatBytes(It.Size),
    ItemStateText(It.State)]);
  // V0.4：数据已发完、接收端正在算 SHA-256：进度条会停在 100% 但速度 0，
  // 这里在文件节点末尾持续显示"等待对端校验 xx%"，避免被误判为卡死。
  if It.Hashing then
  begin
    Result := Format('%s   [%s]   %s   本地校验已有数据 %d%%',
      [It.DisplayName, FormatBytes(It.Size), '续传准备', It.VerifyPct]);
    Exit;
  end;
  if It.Verifying then
  begin
    Result := Format('%s   [%s]   %s   等待对端校验 %d%%',
      [It.DisplayName, FormatBytes(It.Size), '已发完', It.VerifyPct]);
    Exit;
  end;
  case It.State of
    istSending:
      Result := Result + Format('   %.1f%%   %s',
        [It.ProgressPct, It.SpeedText]);
    istDone:
      Result := Result + '   100%';
    istFailed:
      begin
        Result := Result + '   ';
        if It.Retried > 0 then
          Result := Result + Format('(重试%d) ', [It.Retried]);
        Result := Result + Copy(It.ErrorMsg, 1, 80);
      end;
    istPending:
      Result := Result + Format('   %.1f%%', [It.ProgressPct]);
    istSkipped:
      Result := Result + '   已跳过';
  end;
end;

function TMainForm.EnsureFolderNode(const AFolderRel: string): TTreeNode;
var
  ParentNode, Node: TTreeNode;
  ParentRel: string;
  Obj: TObject;
  Want: Boolean;
begin
  Result := nil;
  if AFolderRel = '' then Exit;
  if FFolderNode.TryGetValue(AFolderRel, Obj) then
  begin
    Result := TTreeNode(Obj);
    Exit;
  end;

  ParentRel := TPath.GetDirectoryName(AFolderRel);
  ParentNode := EnsureFolderNode(ParentRel);
  Node := tvSend.Items.AddChild(ParentNode, FolderLeafName(AFolderRel) + '\');
  Node.Data := nil;
  Want := (FKnownPaths.IndexOf(AFolderRel) < 0) or
    (FExpandedPaths.IndexOf(AFolderRel) >= 0);
  if FKnownPaths.IndexOf(AFolderRel) < 0 then
    FKnownPaths.Add(AFolderRel);
  FFolderNode.AddOrSetValue(AFolderRel, Node);
  FFolderPath.AddOrSetValue(Node, AFolderRel);
  if not FFolderCount.ContainsKey(AFolderRel) then FFolderCount.Add(AFolderRel, 0);
  if not FFolderSize.ContainsKey(AFolderRel) then FFolderSize.Add(AFolderRel, 0);
  Node.Text := Format('%s\   （0 项）', [FolderLeafName(AFolderRel)]);
  // 默认展开新分支；用户曾折叠过的保持折叠
  if Want then FExpandPending.AddOrSetValue(Node, True);
  Result := Node;
end;

procedure TMainForm.AppendNodeForItem(AIndex: Integer; It: TSendItem);
var
  Node, Parent: TTreeNode;
  FolderRel, P: string;
  Cnt: Integer;
  Sz: Int64;
begin
  FolderRel := TPath.GetDirectoryName(It.RelPath);
  if It.IsDir then
  begin
    Node := EnsureFolderNode(It.RelPath);
    Node.Data := It; // 目录条目本身可被移除/显示状态
  end
  else
  begin
    Parent := EnsureFolderNode(FolderRel);
    Node := tvSend.Items.AddChild(Parent, It.DisplayName);
    Node.Data := It;
  end;

  // 目录统计（含自身与全部祖先分支）
  if It.IsDir then P := It.RelPath else P := FolderRel;
  while P <> '' do
  begin
    Cnt := 0;
    Sz := 0;
    FFolderCount.TryGetValue(P, Cnt);
    FFolderSize.TryGetValue(P, Sz);
    FFolderCount.AddOrSetValue(P, Cnt + 1);
    FFolderSize.AddOrSetValue(P, Sz + It.Size);
    if not It.IsDir then
    begin
      Cnt := 0;
      FFolderFileTotal.TryGetValue(P, Cnt);
      FFolderFileTotal.AddOrSetValue(P, Cnt + 1);
      // 若节点是在任务已推进后才挂上（例如枚举较慢、任务已结束），
      // 需要把当前状态直接计入，否则文件夹会一直显示“等待 0/N”。
      if It.State = istDone then
      begin
        Cnt := 0;
        FFolderFileDone.TryGetValue(P, Cnt);
        FFolderFileDone.AddOrSetValue(P, Cnt + 1);
      end
      else if It.State = istFailed then
      begin
        Cnt := 0;
        FFolderFileFailed.TryGetValue(P, Cnt);
        FFolderFileFailed.AddOrSetValue(P, Cnt + 1);
      end;
    end;
    if FFolderNode.ContainsKey(P) then
      FDirtyFolders.Add(P); // 批次结束后统一刷一次，避免逐条重写节点文本
    P := TPath.GetDirectoryName(P);
  end;

  FItemNodes.Add(Node);
  FItemPct.Add(Trunc(It.ProgressPct));
  FItemState.Add(It.State);
end;

procedure TMainForm.FlushPendingExpand;
var
  __fi9: Integer;
  Node: TTreeNode;
  Want: Boolean;
begin
  if FExpandPending.Count = 0 then Exit;
  try
    for __fi9 := 0 to Length(FExpandPending.Keys) - 1 do
    begin
      Node := TTreeNode(FExpandPending.Keys[__fi9]);
      begin
        Want := FExpandPending[Node];
        if (Node <> nil) and Want and (Node.Count > 0) then
          Node.Expanded := True;
      end;
    end;
  finally
    FExpandPending.Clear;
  end;
end;

procedure TMainForm.FlushDirtyFolders;
var
  I: Integer;
begin
  if FDirtyFolders.Count = 0 then Exit;
  try
    for I := 0 to FDirtyFolders.Count - 1 do
      UpdateFolderText(FDirtyFolders[I]);
  finally
    FDirtyFolders.Clear;
  end;
end;

procedure TMainForm.UpdateSendNodes;
var
  I, N: Integer;
  It: TSendItem;
  Pct: Integer;
begin
  GSendLock.Enter;
  try
    N := GSendItems.Count;
    if FItemNodes.Count <> N then Exit;
    for I := 0 to N - 1 do
    begin
      It := GSendItems[I];
      if It.IsDir then
      begin
        if FItemState[I] <> It.State then
        begin
          FItemState[I] := It.State;
          UpdateFolderText(It.RelPath);
        end;
        Continue;
      end;
      Pct := Trunc(It.ProgressPct);
      if (FItemState[I] <> It.State) or (Pct <> FItemPct[I]) or
         (It.State = istSending) then
      begin
        if FItemState[I] <> It.State then
          BumpFolderCounts(TPath.GetDirectoryName(It.RelPath),
            Ord(It.State = istDone) - Ord(FItemState[I] = istDone),
            Ord(It.State = istFailed) - Ord(FItemState[I] = istFailed));
        FItemState[I] := It.State;
        FItemPct[I] := Pct;
        FItemNodes[I].Text := MakeFileNodeText(It);
      end;
    end;
  finally
    GSendLock.Leave;
  end;
end;

procedure TMainForm.RefreshSendTree;
var
  N, I, Last: Integer;
begin
  GSendLock.Enter;
  try
    N := GSendItems.Count;
  finally
    GSendLock.Leave;
  end;

  // 条目被移除/清空 -> 全量重建（保留用户展开状态）
  if FNeedRebuild or (N < FSendCountCache) or
     (FItemNodes.Count <> FSendCountCache) then
  begin
    RebuildSendTree;
    UpdateQueueCaption;
    Exit;
  end;

  // 只增不减 -> 增量挂节点：后台线程边枚举边显示，绝不整树重建。
  // 每次刷新最多挂 APPEND_BUDGET 个节点，避免"一次涌入上千条"导致单帧卡顿。
  if N > FSendCountCache then
  begin
    Last := N - 1;
    if Last > FSendCountCache + APPEND_BUDGET - 1 then
      Last := FSendCountCache + APPEND_BUDGET - 1;
    FInRebuild := True;
    tvSend.Items.BeginUpdate;
    try
      GSendLock.Enter;
      try
        for I := FSendCountCache to Last do
          AppendNodeForItem(I, GSendItems[I]);
      finally
        GSendLock.Leave;
      end;
      FlushPendingExpand;
      FlushDirtyFolders;
    finally
      tvSend.Items.EndUpdate;
      FInRebuild := False;
    end;
    FSendCountCache := Last + 1;
  end;

  UpdateSendNodes;
  FlushDirtyFolders;
  UpdateQueueCaption;
end;

procedure TMainForm.UpdateQueueCaption;
var
  Cap: string;
begin
  // 队列统计只在文本变化时写一次，避免标签无谓重绘
  Cap := Format('队列共 %d 项，按原文件夹结构分支配列（单击加减号或双击分支可折叠展开）',
    [FSendCountCache]);
  if lblSendCols.Caption <> Cap then
    lblSendCols.Caption := Cap;
end;

procedure TMainForm.RebuildSendTree;
var
  I, N: Integer;
begin
  FInRebuild := True;
  tvSend.Items.BeginUpdate;
  try
    tvSend.Items.Clear;
    FFolderNode.Clear;
    FFolderPath.Clear;
    FFolderCount.Clear;
    FFolderSize.Clear;
    FFolderFileTotal.Clear;
    FFolderFileDone.Clear;
    FFolderFileFailed.Clear;
    FExpandPending.Clear;
    FItemNodes.Clear;
    FItemPct.Clear;
    FItemState.Clear;
    GSendLock.Enter;
    try
      N := GSendItems.Count;
      for I := 0 to N - 1 do
        AppendNodeForItem(I, GSendItems[I]);
    finally
      GSendLock.Leave;
    end;
    FlushPendingExpand;
    FlushDirtyFolders;
  finally
    tvSend.Items.EndUpdate;
    FInRebuild := False;
  end;
  FSendCountCache := N;
  FNeedRebuild := False;
end;

procedure TMainForm.tvSendExpanded(Sender: TObject; Node: TTreeNode);
var
  P: string;
begin
  if FInRebuild then Exit;
  if FFolderPath.TryGetValue(Node, P) then
    if FExpandedPaths.IndexOf(P) < 0 then
      FExpandedPaths.Add(P);
end;

procedure TMainForm.tvSendCollapsed(Sender: TObject; Node: TTreeNode);
var
  P: string;
  K: Integer;
begin
  if FInRebuild then Exit;
  if FFolderPath.TryGetValue(Node, P) then
  begin
    K := FExpandedPaths.IndexOf(P);
    if K >= 0 then FExpandedPaths.Delete(K);
  end;
end;

procedure TMainForm.tvSendDblClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  Node := tvSend.Selected;
  if Node = nil then Exit;
  if Node.Count > 0 then
    Node.Expanded := not Node.Expanded;
end;

procedure TMainForm.FillLogRow(Li: TListItem; const R: TLogRec);
var
  SizeTxt: string;
begin
  // V0.13：日志列表与 CSV 的 15 个字段一一对应，界面直接展示完整细节（会话/加密/SHA/路径）
  Li.Caption := FormatLogTime(R.Time);
  Li.SubItems.Add(LogLevelText(R.Level));
  Li.SubItems.Add(R.Protocol);
  Li.SubItems.Add(R.Event);
  Li.SubItems.Add(R.SessionId);
  Li.SubItems.Add(R.Encrypted);
  Li.SubItems.Add(R.FileName);
  if R.Size > 0 then SizeTxt := FormatBytes(R.Size) else SizeTxt := '';
  Li.SubItems.Add(SizeTxt);
  Li.SubItems.Add(R.Progress);
  Li.SubItems.Add(R.Speed);
  Li.SubItems.Add(R.Result);
  Li.SubItems.Add(R.Sha256);
  Li.SubItems.Add(R.ServerPath);
  Li.SubItems.Add(R.ClientPath);
  Li.SubItems.Add(Copy(R.Detail, 1, 500));
end;

{ 接收列表：只有"活动会话集合"变化时才重建，否则原地改文本
  （需求(1)：不再每 200ms 清空重填，从而消除闪烁） }
function RecvProgressTextOf(S: TRecvSession): string;
var
  Pct: Double;
begin
  if S.GrandTotal > 0 then
  begin
    Pct := S.GrandDone * 100.0 / S.GrandTotal;
    if Pct > 100 then Pct := 100;
    Result := Format('%.1f%%（%s/%s）', [Pct, FormatBytes(S.GrandDone),
      FormatBytes(S.GrandTotal)]);
  end
  else if S.ItemCount > 0 then
    Result := Format('%d/%d 个文件', [S.DoneCount, S.ItemCount])
  else
    Result := '-';
end;

function RecvStateTextOf(S: TRecvSession): string;
begin
  // V0.4：校验阶段优先显示，避免"100% 但速度 0、无任何提示"的假死感。
  if S.Verifying then
    Result := Format('校验中 %d%%（SHA-256）', [S.VerifyPct])
  else if S.Interrupted then
  begin
    if (S.ItemCount > 0) and (S.DoneCount > 0) then
      Result := Format('已中断（%d/%d 个文件完成，可续传）', [S.DoneCount, S.ItemCount])
    else
      Result := '已中断（可续传）';
  end
  else if S.Active then
  begin
    // 文件已全部落盘/失败处理完，只是连接还没来得及关闭（等 BYE）时，
    // 显示真实的完成结果，而不是永远停在"接收中"，让用户误以为还在传。
    if (S.ItemCount > 0) and
       (S.DoneCount + S.FailedCount >= S.ItemCount) then
    begin
      if S.FailedCount > 0 then
        Result := Format('已完成（成功 %d / 失败 %d 个文件）',
          [S.DoneCount, S.FailedCount])
      else
        Result := Format('已完成（%d 个文件）', [S.DoneCount]);
    end
    else
      Result := '接收中';
  end
  else if S.ItemCount = 0 then
  begin
    // 连接建立后没收到 PLAN/条目就断开：不能显示成"已完成（0 项）"，
    // 否则用户会误以为任务成功；它也不参与总进度（见 RefreshStats）。
    // V0.8.3：有明确失败原因（如密码不一致）时显示原因，便于接收端直接排障；
    // 状态列空间有限，截断到 40 字符，完整原因仍可在 CSV 日志查看。
    if (S.LastError <> '') and (S.FailedCount > 0) then
      Result := '失败：' + Copy(S.LastError, 1, 40)
    else if S.FailedCount > 0 then
      Result := '失败（0 个文件，未传输）'
    else
      Result := '空会话（0 个文件，连接中断）';
  end
  else
  begin
    if S.FailedCount > 0 then
      Result := Format('已完成（成功 %d / 失败 %d 个文件）', [S.DoneCount, S.FailedCount])
    else
      Result := Format('已完成（%d 个文件）', [S.DoneCount]);
  end;
end;

{ 接收列表：显示所有会话（含已完成，需求(2)），会话集合不变时只原地改文本；
  列顺序：会话 / 对端 / 当前文件 / 速度（需求(3)）/ 进度 / 状态 }
procedure TMainForm.RefreshRecvList;
var
  I, N, Row, SelRow: Integer;
  S: TRecvSession;
  Li: TListItem;
  Sig: string;
  Found: Boolean;
  PctTxt, StTxt, SpdTxt: string;
begin
  GRecvLock.Enter;
  try
    Sig := '';
    N := GRecvSessions.Count;
    for I := 0 to N - 1 do
      Sig := Sig + GRecvSessions[I].SessionId + '|';

    if (Sig <> FRecvSig) or (lvRecv.Items.Count <> N) then
    begin
      lvRecv.Items.BeginUpdate;
      try
        lvRecv.Items.Clear;
        for I := N - 1 downto 0 do // 最新会话排最上
        begin
          S := GRecvSessions[I];
          Li := lvRecv.Items.Add;
          Li.Caption := S.SessionId;
          Li.SubItems.Add(S.Peer);
          Li.SubItems.Add('');
          Li.SubItems.Add('');
          Li.SubItems.Add('');
          Li.SubItems.Add('');
        end;
      finally
        lvRecv.Items.EndUpdate;
      end;
      FRecvSig := Sig;
    end;

    // 原地刷新（不重建行）
    for I := 0 to N - 1 do
    begin
      Row := N - 1 - I;
      S := GRecvSessions[I];
      if (Row < 0) or (Row >= lvRecv.Items.Count) then Continue;
      Li := lvRecv.Items[Row];
      if Li.Caption <> S.SessionId then Continue;
      if Li.SubItems[0] <> S.Peer then Li.SubItems[0] := S.Peer;
      if Li.SubItems[1] <> S.CurrentFile then Li.SubItems[1] := S.CurrentFile;
      if S.Active then
        SpdTxt := FormatSpeed(S.SpeedBps)
      else
        SpdTxt := '-';
      if Li.SubItems[2] <> SpdTxt then Li.SubItems[2] := SpdTxt;
      // 需求(9)：进度/状态列每 200ms 重写会持续闪烁；只有文本真的变了才赋值
      PctTxt := RecvProgressTextOf(S);
      if Li.SubItems[3] <> PctTxt then Li.SubItems[3] := PctTxt;
      StTxt := RecvStateTextOf(S);
      if Li.SubItems[4] <> StTxt then Li.SubItems[4] := StTxt;
    end;

    // 选中项：优先沿用上次选中，否则选最新一条
    Found := False;
    SelRow := -1;
    for I := 0 to lvRecv.Items.Count - 1 do
      if SameText(lvRecv.Items[I].Caption, FRecvSelected) then
      begin
        SelRow := I;
        Found := True;
        Break;
      end;
    if not Found and (lvRecv.Items.Count > 0) then
    begin
      SelRow := 0;
      FRecvSelected := lvRecv.Items[0].Caption;
    end;
    if (SelRow >= 0) and (lvRecv.ItemIndex <> SelRow) then
      lvRecv.ItemIndex := SelRow;
  finally
    GRecvLock.Leave;
  end;
end;
{ 运行日志：无新日志时一个控件都不碰；有新日志时只在顶部插入增量行
  （需求(1)：彻底消除"每 200ms 清空 80 行再重填"造成的持续闪烁） }
procedure TMainForm.RefreshLogList;
const
  LOG_VIEW = 200;
var
  Seq: Int64;
  Recs: TLogRecArray;
  I, K, N: Integer;
  Li: TListItem;
  Align: Boolean;
begin
  Seq := LogSeq;
  if Seq = FLogSeqCache then Exit; // 没有任何新日志 -> 直接返回，不重绘
  Recs := LogSnapshot(LOG_VIEW);
  N := Length(Recs);

  Align := (N > 0) and (FLogSeqs.Count > 0);
  if Align then
  begin
    K := Integer(Recs[0].Seq - FLogSeqs[0]);
    if (K <= 0) or (K > N) then
      Align := False
    else
      for I := K to N - 1 do
        if Recs[I].Seq <> FLogSeqs[I - K] then
        begin
          Align := False;
          Break;
        end;
  end;

  if not Align then
  begin
    // 全量重建（启动首屏、或环形缓冲被写满覆盖）
    if N = 0 then
    begin
      FLogSeqCache := Seq;
      Exit;
    end;
    lvLog.Items.BeginUpdate;
    try
      lvLog.Items.Clear;
      FLogSeqs.Clear;
      for I := 0 to N - 1 do
      begin
        Li := lvLog.Items.Add;
        FillLogRow(Li, Recs[I]);
        FLogSeqs.Add(Recs[I].Seq);
      end;
    finally
      lvLog.Items.EndUpdate;
    end;
  end
  else
  begin
    K := Integer(Recs[0].Seq - FLogSeqs[0]);
    lvLog.Items.BeginUpdate;
    try
      for I := K - 1 downto 0 do // 倒序插入 0 号位 -> 最新一条在最上
      begin
        Li := lvLog.Items.Insert(0);
        FillLogRow(Li, Recs[I]);
        FLogSeqs.Insert(0, Recs[I].Seq);
      end;
      while lvLog.Items.Count > LOG_VIEW do
      begin
        lvLog.Items.Delete(lvLog.Items.Count - 1);
        FLogSeqs.Delete(FLogSeqs.Count - 1);
      end;
    finally
      lvLog.Items.EndUpdate;
    end;
  end;
  FLogSeqCache := Seq;
end;
{ ---------------- 接收目录树（需求(5)） ---------------- }

function RecvEntryTextOf(const E: TRecvEntryInfo): string;
var
  Pct: Double;
begin
  if E.IsDir then
    Result := Format('%s\   （目录）', [E.DisplayName])
  else
  begin
    Result := Format('%s   [%s]   %s', [E.DisplayName, FormatBytes(E.Size),
      ItemStateText(E.State)]);
    if E.State = istVerifying then
      Result := Result + ' / SHA-256'
    else if E.Size > 0 then
    begin
      Pct := E.BytesDone * 100.0 / E.Size;
      if Pct > 100 then Pct := 100;
      Result := Result + Format('   %.1f%%', [Pct]);
    end;
  end;
end;

function TMainForm.PreferRecvSession: string;
var
  I: Integer;
  StillThere: Boolean;
begin
  Result := FRecvSelected;
  GRecvLock.Enter;
  try
    StillThere := False;
    if Result <> '' then
      for I := 0 to GRecvSessions.Count - 1 do
        if SameText(GRecvSessions[I].SessionId, Result) then
        begin
          StillThere := True;
          Break;
        end;
    if not StillThere then
    begin
      if GRecvSessions.Count > 0 then
        Result := GRecvSessions[GRecvSessions.Count - 1].SessionId
      else
        Result := '';
    end;
  finally
    GRecvLock.Leave;
  end;
  FRecvSelected := Result;
end;

function TMainForm.RecvRootCaption(const ASess: string): string;
var
  I: Integer;
  S: TRecvSession;
  Cap: string;
begin
  Cap := '会话 ' + ASess;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if SameText(GRecvSessions[I].SessionId, ASess) then
      begin
        S := GRecvSessions[I];
        Cap := Format('会话 %s（来自 %s）  %s   %s', [ASess, S.Peer,
          RecvProgressTextOf(S), RecvStateTextOf(S)]);
        Break;
      end;
  finally
    GRecvLock.Leave;
  end;
  Result := Cap;
end;

function TMainForm.RecvEnsureFolder(const ASess, AFolderRel: string): TTreeNode;
var
  Key, Leaf: string;
  ParentNode: TTreeNode;
  Obj: TObject;
begin
  // 根节点直接复用会话根（AFolderRel = '' 时不能继续递归，否则无限递归栈溢出）
  if Trim(AFolderRel) = '' then
  begin
    Result := FRecvRoot;
    Exit;
  end;
  // 目录节点去重键必须带会话号 + 相对路径，否则每个条目都会重复建目录节点
  Key := ASess + #1 + AFolderRel;
  if FRecvFolderNode.TryGetValue(Key, Obj) then
  begin
    Result := TTreeNode(Obj);
    Exit;
  end;
  if FRecvRoot = nil then
  begin
    Result := nil;
    Exit;
  end;

  ParentNode := RecvEnsureFolder(ASess, TPath.GetDirectoryName(AFolderRel));
  if ParentNode = nil then ParentNode := FRecvRoot;
  Leaf := TPath.GetFileName(AFolderRel);
  if Leaf = '' then Leaf := AFolderRel;
  Result := tvRecv.Items.AddChild(ParentNode, Leaf + '\');
  FRecvFolderNode.AddOrSetValue(Key, Result);
  FRecvFolderPath.AddOrSetValue(Result, AFolderRel);
  if not FRecvFolderCount.ContainsKey(Key) then FRecvFolderCount.Add(Key, 0);
  if not FRecvFolderSize.ContainsKey(Key) then FRecvFolderSize.Add(Key, 0);
  Result.Text := Leaf + '\   0 项';
end;

procedure TMainForm.AppendRecvEntry(const ASess: string; const E: TRecvEntryInfo);
var
  Key, Rel, ParentRel, P, FKey: string;
  Node, Parent, FN: TTreeNode;
  Obj: TObject;
  Pct, Cnt: Integer;
  Sz: Int64;

  procedure RefreshFolderText(const AKey, ARel: string);
  var
    L: string;
  begin
    if not FRecvFolderNode.TryGetValue(AKey, Obj) then Exit;
    FN := TTreeNode(Obj);
    L := TPath.GetFileName(ARel);
    if L = '' then L := ARel;
    Cnt := 0;
    Sz := 0;
    FRecvFolderCount.TryGetValue(AKey, Cnt);
    FRecvFolderSize.TryGetValue(AKey, Sz);
    FN.Text := Format('%s\   %d 项 / %s', [L, Cnt, FormatBytes(Sz)]);
  end;

begin
  Key := E.Key;
  Rel := E.RelPath;
  if E.IsDir then
    Node := RecvEnsureFolder(ASess, Rel)
  else
  begin
    ParentRel := TPath.GetDirectoryName(Rel);
    Parent := RecvEnsureFolder(ASess, ParentRel);
    if Parent = nil then Parent := FRecvRoot;
    Node := tvRecv.Items.AddChild(Parent, E.DisplayName);
  end;
  if Node = nil then Exit;

  FRecvEntryNode.AddOrSetValue(Key, Node);
  FRecvNodeKey.AddOrSetValue(Node, Key);
  FRecvEntryState.AddOrSetValue(Key, Integer(E.State));
  Pct := 0;
  if (not E.IsDir) and (E.Size > 0) then
    Pct := Trunc(E.BytesDone * 100.0 / E.Size);
  FRecvEntryPct.AddOrSetValue(Key, Pct);
  Node.Text := RecvEntryTextOf(E);

  // 目录聚合（沿祖先链累加，条目含目录自身）
  if E.IsDir then P := Rel else P := TPath.GetDirectoryName(Rel);
  while P <> '' do
  begin
    FKey := ASess + #1 + P;
    Cnt := 0;
    Sz := 0;
    FRecvFolderCount.TryGetValue(FKey, Cnt);
    FRecvFolderSize.TryGetValue(FKey, Sz);
    FRecvFolderCount.AddOrSetValue(FKey, Cnt + 1);
    FRecvFolderSize.AddOrSetValue(FKey, Sz + E.Size);
    RefreshFolderText(FKey, P);
    P := TPath.GetDirectoryName(P);
  end;
end;

procedure TMainForm.UpdateRecvNodes(const ASess: string);
var
  Entries: TRecvEntryInfoArray;
  I, Pct: Integer;
  Node: TTreeNode;
  Obj: TObject;
  Text: string;
begin
  Entries := RecvSnapshot(ASess);
  for I := 0 to Length(Entries) - 1 do
  begin
    if not FRecvEntryNode.TryGetValue(Entries[I].Key, Obj) then Continue;
    Node := TTreeNode(Obj);
    Pct := 0;
    if (not Entries[I].IsDir) and (Entries[I].Size > 0) then
      Pct := Trunc(Entries[I].BytesDone * 100.0 / Entries[I].Size);
    if (FRecvEntryState[Entries[I].Key] <> Integer(Entries[I].State)) or
       (FRecvEntryPct[Entries[I].Key] <> Pct) then
    begin
      FRecvEntryState[Entries[I].Key] := Integer(Entries[I].State);
      FRecvEntryPct[Entries[I].Key] := Pct;
      Text := RecvEntryTextOf(Entries[I]);
      if Node.Text <> Text then Node.Text := Text;
    end;
  end;
end;

procedure TMainForm.RebuildRecvTree(const ASess: string);
var
  Entries: TRecvEntryInfoArray;
  I: Integer;
begin
  FInRecvRebuild := True;
  tvRecv.Items.BeginUpdate;
  try
    tvRecv.Items.Clear;
    FRecvFolderNode.Clear;
    FRecvFolderPath.Clear;
    FRecvFolderCount.Clear;
    FRecvFolderSize.Clear;
    FRecvEntryNode.Clear;
    FRecvNodeKey.Clear;
    FRecvEntryPct.Clear;
    FRecvEntryState.Clear;
    FRecvRoot := nil;
    FRecvTreeCount := 0;
    FRecvSessionKey := ASess;
    if ASess = '' then Exit;
    Entries := RecvSnapshot(ASess);
    FRecvRoot := tvRecv.Items.Add(nil, RecvRootCaption(ASess));
    for I := 0 to Length(Entries) - 1 do
      AppendRecvEntry(ASess, Entries[I]);
    FRecvRoot.Expanded := True; // 默认展开根，直接看到顶层文件夹
    FRecvTreeCount := Length(Entries);
  finally
    tvRecv.Items.EndUpdate;
    FInRecvRebuild := False;
    FRecvNeedRebuild := False;
  end;
end;

procedure TMainForm.RefreshRecvTree;
var
  Entries: TRecvEntryInfoArray;
  N, I, Last: Integer;
  Cap: string;
begin
  // 会话被移除/淘汰后自动改选；无会话则清空树
  FRecvSelected := PreferRecvSession;
  if FRecvSelected = '' then
  begin
    if tvRecv.Items.Count > 0 then RebuildRecvTree('');
    Exit;
  end;

  if (FRecvSessionKey <> FRecvSelected) or FRecvNeedRebuild then
  begin
    RebuildRecvTree(FRecvSelected);
    Exit;
  end;

  Entries := RecvSnapshot(FRecvSelected);
  N := Length(Entries);
  if N < FRecvTreeCount then
  begin
    RebuildRecvTree(FRecvSelected);
    Exit;
  end;

  if N > FRecvTreeCount then
  begin
    Last := N - 1;
    if Last > FRecvTreeCount + APPEND_BUDGET - 1 then
      Last := FRecvTreeCount + APPEND_BUDGET - 1;
    tvRecv.Items.BeginUpdate;
    try
      for I := FRecvTreeCount to Last do
        AppendRecvEntry(FRecvSelected, Entries[I]);
    finally
      tvRecv.Items.EndUpdate;
    end;
    FRecvTreeCount := Last + 1;
  end;

  UpdateRecvNodes(FRecvSelected);
  if FRecvRoot <> nil then
  begin
    Cap := RecvRootCaption(FRecvSelected);
    if FRecvRoot.Text <> Cap then FRecvRoot.Text := Cap;
  end;
end;

procedure TMainForm.SelectRecvSession(const ASess: string);
begin
  if SameText(FRecvSelected, ASess) then Exit;
  FRecvSelected := ASess;
  FRecvNeedRebuild := True;
end;

procedure TMainForm.lvRecvSelectItem(Sender: TObject; Item: TListItem;
  Selected: Boolean);
begin
  if Selected and (Item <> nil) then
    SelectRecvSession(Item.Caption);
end;

procedure TMainForm.tvRecvDblClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  Node := tvRecv.Selected;
  if (Node <> nil) and (Node.Count > 0) and not FInRecvRebuild then
    Node.Expanded := not Node.Expanded;
end;

{ ---------------- 打开 / 移除 / 右键菜单 ---------------- }

procedure TMainForm.OpenFileOrFolder(const APath: string; AIsFolder: Boolean);
begin
  if APath = '' then Exit;
  if not AIsFolder and not TFile.Exists(APath) then
  begin
    CnMessageDlg('文件不存在：' + APath, mtWarning, [mbOK], 0);
    Exit;
  end;
  ShellExecute(Handle, 'open', PChar(APath), nil, nil, SW_SHOWNORMAL);
end;

function TMainForm.FindFirstSendLeaf(Node: TTreeNode): TTreeNode;
var
  C, R: TTreeNode;
begin
  Result := nil;
  if Node = nil then Exit;
  C := Node.GetFirstChild;
  while C <> nil do
  begin
    if (C.Data <> nil) and (TObject(C.Data) is TSendItem) then
    begin
      if not TSendItem(C.Data).IsDir then Result := C; Exit;
    end;
    R := FindFirstSendLeaf(C);
    if R <> nil then Result := R; Exit;
    C := C.GetNextSibling;
  end;
end;

function TMainForm.SendFolderPath(Node: TTreeNode;
  const AFolderRel: string): string;
var
  Leaf: TTreeNode;
  It: TSendItem;
  Tail: string;
  I, Segs: Integer;
begin
  Result := '';
  if (Node <> nil) and (Node.Data <> nil) and (TObject(Node.Data) is TSendItem) then
    Result := TSendItem(Node.Data).SourcePath;
    Exit;
  Leaf := FindFirstSendLeaf(Node);
  if (Leaf = nil) or (Leaf.Data = nil) then Exit;
  It := TSendItem(Leaf.Data);
  Result := It.SourcePath;
  Segs := 1; // 先去掉文件名
  if Length(It.RelPath) > Length(AFolderRel) then
  begin
    Tail := Copy(It.RelPath, Length(AFolderRel) + 2, MaxInt);
    for I := 1 to Length(Tail) do
      if Tail[I] = '\' then Inc(Segs);
  end;
  for I := 1 to Segs do
    Result := ExtractFileDir(Result);
end;

procedure TMainForm.RemoveSendNode(Node: TTreeNode);
var
  FolderRel: string;
  Target: TSendItem;
  I, N: Integer;
begin
  if not ConfirmRunningGuard then Exit;
  if Node = nil then
  begin
    ShowToast('请先在列表中选中一个文件或其所在文件夹分支。');
    Exit;
  end;
  Target := nil;
  FolderRel := '';
  if FFolderPath.TryGetValue(Node, FolderRel) then
    Target := nil
  else if (Node.Data <> nil) and (TObject(Node.Data) is TSendItem) then
    Target := TSendItem(Node.Data);
  if (FolderRel = '') and (Target = nil) then
  begin
    ShowToast('请选中一个文件或其所在文件夹分支。');
    Exit;
  end;

  N := 0;
  GSendLock.Enter;
  try
    for I := GSendItems.Count - 1 downto 0 do
    begin
      if FolderRel <> '' then
      begin
        if SameText(GSendItems[I].RelPath, FolderRel) or
           SameText(Copy(GSendItems[I].RelPath, 1, Length(FolderRel) + 1),
             FolderRel + '\') then
        begin
          GSendItems.Delete(I);
          Inc(N);
        end;
      end
      else if GSendItems[I] = Target then
      begin
        GSendItems.Delete(I);
        Inc(N);
      end;
    end;
  finally
    GSendLock.Leave;
  end;
  if FolderRel <> '' then
    LogSimple('QUEUE', '移除分支', Format('%s：移除 %d 项', [FolderRel, N]))
  else if Target <> nil then
    LogSimple('QUEUE', '移除条目', Format('%s：%s', [Target.RelPath, Target.DisplayName]));
  FNeedRebuild := True;
  RefreshSendTree;
end;

function TMainForm.RecvTarget(out ASess, ARel: string;
  out AIsDir: Boolean): Boolean;
var
  Node: TTreeNode;
  Key: string;
  P: Integer;
  I: Integer;
  S: TRecvSession;
begin
  Result := False;
  ASess := '';
  ARel := '';
  AIsDir := False;

  if (pmRecv.PopupComponent = tvRecv) or
     ((tvRecv.Selected <> nil) and (lvRecv.Selected = nil)) then
  begin
    Node := tvRecv.Selected;
    if Node = nil then Exit;
    ASess := FRecvSelected;
    if Node = FRecvRoot then
    begin
      Result := True;
      AIsDir := True;
      Exit;
    end;
    if FRecvFolderPath.TryGetValue(Node, ARel) then
    begin
      Result := ASess <> '';
      AIsDir := True;
      Exit;
    end;
    if FRecvNodeKey.TryGetValue(Node, Key) then
    begin
      P := Pos(#1, Key);
      if P > 0 then
      begin
        ASess := Copy(Key, 1, P - 1);
        ARel := Copy(Key, P + 1, MaxInt);
        AIsDir := False;
        Result := True;
      end;
    end;
    Exit;
  end;

  if lvRecv.Selected = nil then Exit;
  ASess := lvRecv.Selected.Caption;
  ARel := '';
  AIsDir := True;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if SameText(GRecvSessions[I].SessionId, ASess) then
      begin
        S := GRecvSessions[I];
        ARel := S.CurrentFile;
        AIsDir := False;
        Break;
      end;
  finally
    GRecvLock.Leave;
  end;
  Result := ASess <> '';
end;

procedure TMainForm.RemoveRecvSession(const ASess: string);
var
  I: Integer;
  Act, Found: Boolean;
begin
  if ASess = '' then Exit;
  Act := False;
  Found := False;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if SameText(GRecvSessions[I].SessionId, ASess) then
      begin
        Found := True;
        Act := GRecvSessions[I].Active;
        Break;
      end;
  finally
    GRecvLock.Leave;
  end;
  if not Found then Exit;
  if Act then
  begin
    CnMessageDlg('该会话正在接收，不能移除记录。', mtWarning,
      [mbOK], 0);
    Exit;
  end;
  if CnMessageDlg('移除该接收记录？（已接收的文件不会被删除）', mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then Exit;
  GRecvLock.Enter;
  try
    for I := GRecvSessions.Count - 1 downto 0 do
      if SameText(GRecvSessions[I].SessionId, ASess) then
        GRecvSessions.Delete(I);
  finally
    GRecvLock.Leave;
  end;
  RecvRemoveSession(ASess);
  FRecvSig := '';
  FRecvNeedRebuild := True;
  if SameText(FRecvSelected, ASess) then FRecvSelected := '';
end;

procedure TMainForm.pmSendPopup(Sender: TObject);
var
  HasSel: Boolean;
  Cnt: Integer;
begin
  HasSel := tvSend.Selected <> nil;
  GSendLock.Enter;
  try
    Cnt := GSendItems.Count;
  finally
    GSendLock.Leave;
  end;
  miSendOpen.Enabled := HasSel;
  miSendOpenDir.Enabled := HasSel;
  miSendRemove.Enabled := HasSel and (not SendTaskRunning) and (not AddTaskRunning);
  miSendClear.Enabled := (Cnt > 0) and (not SendTaskRunning) and (not AddTaskRunning);
end;

procedure TMainForm.miSendOpenClick(Sender: TObject);
var
  Node: TTreeNode;
  FolderRel, Path: string;
  It: TSendItem;
begin
  Node := tvSend.Selected;
  if Node = nil then Exit;
  if FFolderPath.TryGetValue(Node, FolderRel) then
  begin
    Path := SendFolderPath(Node, FolderRel);
    if Path <> '' then OpenFileOrFolder(Path, True);
  end
  else if (Node.Data <> nil) and (TObject(Node.Data) is TSendItem) then
  begin
    It := TSendItem(Node.Data);
    OpenFileOrFolder(It.SourcePath, It.IsDir);
  end;
end;

procedure TMainForm.miSendOpenDirClick(Sender: TObject);
var
  Node: TTreeNode;
  FolderRel, Path: string;
  It: TSendItem;
begin
  Node := tvSend.Selected;
  if Node = nil then Exit;
  if FFolderPath.TryGetValue(Node, FolderRel) then
  begin
    Path := SendFolderPath(Node, FolderRel);
    if Path <> '' then OpenFileOrFolder(Path, True);
    Exit;
  end;
  if (Node.Data <> nil) and (TObject(Node.Data) is TSendItem) then
  begin
    It := TSendItem(Node.Data);
    if It.IsDir then
      OpenFileOrFolder(It.SourcePath, True)
    else
      OpenFileOrFolder(ExtractFileDir(It.SourcePath), True);
  end;
end;

procedure TMainForm.miSendRemoveClick(Sender: TObject);
begin
  RemoveSendNode(tvSend.Selected);
end;

procedure TMainForm.miSendClearClick(Sender: TObject);
begin
  btnClearAllClick(nil);
end;

procedure TMainForm.pmRecvPopup(Sender: TObject);
var
  Sess, Rel: string;
  IsDir, Act: Boolean;
  I: Integer;
  Cnt: Integer;
  Inactive: Integer;
begin
  Cnt := lvRecv.Items.Count;
  miRecvOpen.Enabled := False;
  miRecvOpenDir.Enabled := False;
  miRecvRemove.Enabled := False;
  miRecvClear.Enabled := False;
  if Cnt = 0 then Exit;

  if RecvTarget(Sess, Rel, IsDir) then
  begin
    miRecvOpen.Enabled := True;
    miRecvOpenDir.Enabled := True;
    Act := False;
    GRecvLock.Enter;
    try
      for I := 0 to GRecvSessions.Count - 1 do
        if SameText(GRecvSessions[I].SessionId, Sess) then
          Act := GRecvSessions[I].Active;
    finally
      GRecvLock.Leave;
    end;
    miRecvRemove.Enabled := not Act;
  end;

  Inactive := 0;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if not GRecvSessions[I].Active then Inc(Inactive);
  finally
    GRecvLock.Leave;
  end;
  miRecvClear.Enabled := Inactive > 0;
end;

procedure TMainForm.miRecvOpenClick(Sender: TObject);
var
  Sess, Rel, Path: string;
  IsDir: Boolean;
begin
  if not RecvTarget(Sess, Rel, IsDir) then Exit;
  if Rel = '' then
    OpenFileOrFolder(GSettings.SaveDir, True)
  else
  begin
    Path := TPath.Combine(GSettings.SaveDir, Rel);
    OpenFileOrFolder(Path, IsDir);
  end;
end;

procedure TMainForm.miRecvOpenDirClick(Sender: TObject);
var
  Sess, Rel: string;
  IsDir: Boolean;
begin
  if not RecvTarget(Sess, Rel, IsDir) then Exit;
  if Rel = '' then
    OpenFileOrFolder(GSettings.SaveDir, True)
  else if IsDir then
    OpenFileOrFolder(TPath.Combine(GSettings.SaveDir, Rel), True)
  else
    OpenFileOrFolder(TPath.GetDirectoryName(TPath.Combine(GSettings.SaveDir, Rel)), True);
end;

procedure TMainForm.miRecvRemoveClick(Sender: TObject);
var
  Sess, Rel: string;
  IsDir: Boolean;
begin
  if RecvTarget(Sess, Rel, IsDir) then
    RemoveRecvSession(Sess);
end;

procedure TMainForm.miRecvClearClick(Sender: TObject);
var
  I, __fi10: Integer;
  IDs: TStringList;
  Id: string;
  Inactive: Integer;
begin
  Inactive := 0;
  GRecvLock.Enter;
  try
    for I := 0 to GRecvSessions.Count - 1 do
      if not GRecvSessions[I].Active then Inc(Inactive);
  finally
    GRecvLock.Leave;
  end;
  if Inactive = 0 then
  begin
    ShowToast('没有可清空的已完成记录（正在进行中的会话会保留）。');
    Exit;
  end;
  if CnMessageDlg(Format('清空 %d 条已完成接收记录？（已接收文件不会被删除）', [Inactive]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;

  IDs := TStringList.Create;
  try
    GRecvLock.Enter;
    try
      for I := GRecvSessions.Count - 1 downto 0 do
        if not GRecvSessions[I].Active then
        begin
          IDs.Add(GRecvSessions[I].SessionId);
          GRecvSessions.Delete(I);
        end;
    finally
      GRecvLock.Leave;
    end;
    for __fi10 := 0 to IDs.Count - 1 do
    begin
      Id := IDs[__fi10];
        RecvRemoveSession(Id);
    end;
  finally
    IDs.Free;
  end;
  FRecvSig := '';
  FRecvSelected := '';
  FRecvNeedRebuild := True;
end;
{ ---------------- Indy 事件 ---------------- }

procedure TMainForm.tcpReceiverExecute(AContext: TIdContext);
begin
  // 一个 TCP 连接只服务一次会话：HandleSession 返回后必须断开连接，
  // 否则 Indy 会继续对同一连接回调 OnExecute，把残留字节解析成伪帧。
  try
    HandleSession(AContext);
  finally
    try
      AContext.Connection.Disconnect;
    except
    end;
  end;
end;

procedure TMainForm.httpWebCommandGet(AContext: TIdContext;
  ARequestInfo: TIdHTTPRequestInfo; AResponseInfo: TIdHTTPResponseInfo);
begin
  HandleWebRequest(AContext, ARequestInfo, AResponseInfo); // 全部 HTTP 逻辑在 uWebBridge
end;

{ ---------------- 菜单 ---------------- }

procedure TMainForm.miExitClick(Sender: TObject);
begin
  Close;
end;

procedure TMainForm.miOpenSaveDirClick(Sender: TObject);
begin
  ForceDirectories(GSettings.SaveDir);
  ShellExecute(Handle, 'open', PChar(GSettings.SaveDir), nil, nil, SW_SHOWNORMAL);
end;

procedure TMainForm.miOpenLogDirClick(Sender: TObject);
begin
  ForceDirectories(GSettings.LogDir);
  ShellExecute(Handle, 'open', PChar(GSettings.LogDir), nil, nil, SW_SHOWNORMAL);
end;

procedure TMainForm.btnOpenLogDir2Click(Sender: TObject);
begin
  miOpenLogDirClick(nil);
end;

procedure TMainForm.miHelpDocClick(Sender: TObject);
begin
  FFrameAbout.OpenHelpDoc;
end;

procedure TMainForm.ApplyShareServer;
var
  Enabled, Ok: Boolean;
  Roots: TStringArray;
  I: Integer;
  RootText, RootNames: string;
begin
  Enabled := GSettings.ShareEnabled;
  Roots := ShareRootsArray;
  RootText := '';
  RootNames := '';
  for I := 0 to High(Roots) do
  begin
    if RootText <> '' then RootText := RootText + ' | ';
    RootText := RootText + Roots[I];
    if RootNames <> '' then RootNames := RootNames + ' / ';
    RootNames := RootNames + ExtractFileName(ExcludeTrailingPathDelimiter(Roots[I]));
  end;
  try
    tcpShare.Active := False;
    Ok := Enabled and (Length(Roots) > 0) and
      (GSettings.SharePassword <> '') and
      (GSettings.SharePort >= 1) and (GSettings.SharePort <= 65535);
    if Ok then
      for I := 0 to High(Roots) do
        if not DirectoryExists(Roots[I]) then
        begin
          Ok := False;
          Break;
        end;
    if Ok then
    begin
      tcpShare.DefaultPort := GSettings.SharePort;
      tcpShare.Bindings.Clear;
      tcpShare.Active := True;
      Ok := tcpShare.Active;
    end;
    if Ok then
    begin
      ShareLog('LISTEN', '已启动', RootText, 0, '',
        Format('监听端口=%d，共享目录 %d 个=%s，权限位=%d（%s），认证=SHA-256 挑战应答，传输加密=AES-256-GCM',
          [GSettings.SharePort, Length(Roots), RootText, ShareEffectivePerms,
           SharePermsText(ShareEffectivePerms)]));
      FFrameShare.SetShareStatus(Format('当前状态：正在监听端口 %d；共享目录 %d 个：%s；权限：%s',
        [GSettings.SharePort, Length(Roots), RootNames, SharePermsText(ShareEffectivePerms)]));
    end
    else
    begin
      if Enabled then
        ShareLog('LISTEN', '未运行', RootText, 0, '',
          Format('共享会话配置不完整或端口绑定失败（启用=%s 端口=%d 共享目录数=%d 目录="%s" 口令长度=%d）',
            [BoolToCn(Enabled), GSettings.SharePort, Length(Roots), RootText,
             Length(GSettings.SharePassword)]), llWarn);
      FFrameShare.SetShareStatus('当前状态：未启用共享会话（不会开放共享监听端口）。');
    end;
  except
    on E: Exception do
    begin
      ShareLog('LISTEN', '启动失败', RootText, 0, '',
        Format('共享端口=%d 启动失败：%s: %s',
          [GSettings.SharePort, E.ClassName, LocalizeNetError(E.Message)]), llError);
      FFrameShare.SetShareStatus('当前状态：共享服务启动失败：' + LocalizeNetError(E.Message));
    end;
  end;
end;

procedure TMainForm.tcpShareExecute(AContext: TIdContext);
begin
  // V0.15：Indy10 的 TIdTCPServer.DoExecute 会在 Connection.Connected 仍为真时循环重入 OnExecute。
  // 由于 Connected 只要 IOHandler.InputBuffer 还有残留字节就返回 True（即使套接字已关闭），
  // 必须在会话结束后强制清空缓冲并关闭 IOHandler，确保每个 TCP 连接只处理一次会话，
  // 彻底杜绝“断开/连接/断开/连接”日志风暴与重复握手。
  // V0.16：HandleShareSession 抛出异常时也必须执行清理（旧实现 try 只在正常返回后执行，
  // 异常路径会把带残留缓冲的连接交还 Indy，继续重入 OnExecute）。
  try
    HandleShareSession(AContext);
  finally
    try
      if AContext.Connection.IOHandler <> nil then
      begin
        AContext.Connection.IOHandler.InputBuffer.Clear;
        AContext.Connection.IOHandler.Close;
      end;
    except
    end;
  end;
end;

procedure TMainForm.miShareSettingsClick(Sender: TObject);
begin
  // 原独立「共享设置」窗口已并入设置页的「共享会话」分支（树 + Frame）
  pgcMain.ActivePage := tsSettings;
  SelectSettingsFrame(SF_SHARE);
end;

procedure TMainForm.miBrowseShareClick(Sender: TObject);
begin
  pgcMain.ActivePage := tsShare;
  FrameShareBrowse.FocusHost;
end;


initialization
  RegisterClass(TStToast);
end.
