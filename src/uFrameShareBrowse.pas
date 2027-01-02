unit uFrameShareBrowse;

{ 方案 B：远端共享浏览与选择性接收 Frame（V0.18，设计期嵌入主窗体 tsShare，接收端主动连接共享方）
  V0.18：上传完成速度写入“共享上传”独立通道（SetShareUploadSpeedBps），不再与共享下载混用；
         修复 DFM 中带引号的 #数字字面量（保存目录右键菜单与显示按钮）；SHA-256 文案统一为 SHA-256。
  V0.17：SetVerifyHandler 接入校验进度回调，状态栏显示「SHA-256 校验中 xx%（a / b）」；
         SHAREP 进度日志节流 2s、Synchronize 节流 100ms，校验期间不再一直显示“传输中”。
  V0.16：批量下载单个文件失败不再中断整批，统计成功/失败数并在结束时统一提示；
         单文件重试由 TShareClient 断线重建会话后重试。
  权限由共享方授权：基础只读（浏览/下载），可选上传、覆盖、新建目录、删除。
  顶部/树/底部三段面板均在 uFrameShareBrowse.dfm 设计期创建，避免缩放时控件重叠；
  底部同时显示「当前文件」与「总进度」两条进度条及右侧百分比；
  三态复选框使用 1 基 StateImages 映射（空框/对勾/横线），折叠不改变勾选状态；
  接收/上传支持停止按钮与共享端关闭/断连提示；仅「本地保存目录」为 TInlineEdit，其余输入控件统一 W11Components 风格。
  默认不填写 127.0.0.1 环回地址，连接时要求填写共享方（对方电脑）局域网 IP；
  所有网络与文件操作在后台线程执行，通过 Synchronize 回到主线程刷新界面。 }

interface

uses
  Windows, SysUtils, Classes, Controls, ExtCtrls, Forms, StdCtrls, ComCtrls,
  Dialogs, FileCtrl, SyncObjs, Graphics, ImgList, Menus, W11Range, W11Edits, W11Buttons, IdException,
  InlineEdit_vcl, uD7Compat, uModels, uShareSession, uShareClient, uLog;

type
  PNodeData = ^TNodeData;
  TNodeData = record
    RelPath: string;
    IsDir: Boolean;
    Size: Int64;
    Loaded: Boolean;
  end;

  TBrowseWork = (bwConnectRoot, bwListDir, bwDownload, bwUpload, bwMkdir, bwDelete, bwRename);

  TShareNoticeKind = (snInfo, snSuccess, snWarning, snError);
  TShareDoneEvent = procedure(const AMsg: string; AKind: TShareNoticeKind) of object;

  TDownloadFile = record
    Rel: string;
    Size: Int64;
  end;
  TDownloadFileArray = array of TDownloadFile;

  TFrameShareBrowse = class;

  TBrowseThread = class(TThread)
  private
    FForm: TFrameShareBrowse;
    FWork: TBrowseWork;
    FHost: string;
    FPort: Integer;
    FPassword: string;
    FPath: string;
    FSaveDir: string;
    FLocalFile: string;
    FNewName: string;
    FItems: TStringList;
    FEntries: TShareEntryArray;
    FRootName: string;
    FErr: string;
    FCurFile: string;
    FDone, FTotal: Int64;
    FGrandDone, FGrandTotal, FBaseDone: Int64;
    FFiles: TDownloadFileArray;
    FFileCount, FCurIndex: Integer;
    FFailCount: Integer;      // V0.16：批量下载中失败文件数（单文件失败不再中断整批）
    FFirstErr: string;
    FLastSyncTick, FSpeedTick, FLogTick: DWORD;
    FSpeedBytes: Int64;
    FSpeedBps: Double;
    FCancelRequested: Boolean;
    FCancelled: Boolean;
    FConnLost: Boolean;
    FPerms: Integer;
    { V0.17：大文件本地 SHA-256 校验（下载终验 / 上传前哈希 / 同名文件校验）进度 }
    FVerifyDone, FVerifyTotal: Int64;
    FLastVerifySyncTick: DWORD;
    procedure SyncFinish;
    procedure SyncProgress;
    procedure AddFile(const ARel: string; ASize: Int64);
    procedure CollectFiles(AClient: TShareClient; const ARel: string;
      ADepth: Integer; var ATotal: Int64);
    procedure CheckStop;
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TFrameShareBrowse; AWork: TBrowseWork;
      const AHost: string; APort: Integer; const APassword, APath,
      ASaveDir: string; AItems: TStringList = nil;
      const ALocalFile: string = ''; const ANewName: string = '');
    destructor Destroy; override;
    procedure ReportProgress(const ARelPath: string; ADone, ATotal: Int64);
    procedure ReportVerify(const ARelPath: string; ADone, ATotal: Int64);
    procedure DetachForm;
    procedure RequestStop;
    function StopRequested: Boolean;
  end;

  TFrameShareBrowse = class(TFrame)
    pnlTop: TPanel;
    lblHost: TLabel;
    edtHost: TComboBox;
    lblPort: TLabel;
    edtPort: TW11TextBox;
    lblPass: TLabel;
    edtPass: TEdit;
    btnShowPass: TW11Button;
    btnConnect: TW11Button;
    lblSave: TLabel;
    edtSaveDir: TInlineEdit;
    btnPickSave: TW11Button;
    tvFiles: TTreeView;
    pnlBottom: TPanel;
    lblFileCap: TLabel;
    pbFileProgress: TW11ProgressBar;
    lblFilePct: TLabel;
    lblTotalCap: TLabel;
    pbProgress: TW11ProgressBar;
    lblProgressPct: TLabel;
    lblStatus: TLabel;
    btnRefresh: TW11Button;
    btnUpload: TW11Button;
    btnMkdir: TW11Button;
    btnRename: TW11Button;
    btnDelete: TW11Button;
    btnShareStop: TW11Button;
    btnDownload: TW11Button;
    btnDisconnect: TW11Button;
    ilChecks: TImageList;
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
    pmBrowse: TPopupMenu;
    miReceive: TMenuItem;
    miDownloadChecked: TMenuItem;
    miUpload: TMenuItem;
    miMkdir: TMenuItem;
    miRename: TMenuItem;
    miDelete: TMenuItem;
    miSep1: TMenuItem;
    miRefresh: TMenuItem;
    miSelectAll: TMenuItem;
    miUnselectAll: TMenuItem;
    miExpandAll: TMenuItem;
    miCollapseAll: TMenuItem;
    miSep2: TMenuItem;
    miDisconnect: TMenuItem;
    dlgUpload: TOpenDialog;
    procedure btnConnectClick(Sender: TObject);
    procedure btnShowPassClick(Sender: TObject);
    procedure miSaveDirClick(Sender: TObject);
    procedure edtSaveDirChange(Sender: TObject);
    procedure btnPickSaveClick(Sender: TObject);
    procedure btnDownloadClick(Sender: TObject);
    procedure btnDisconnectClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnUploadClick(Sender: TObject);
    procedure btnMkdirClick(Sender: TObject);
    procedure btnRenameClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure btnShareStopClick(Sender: TObject);
    procedure tvFilesDblClick(Sender: TObject);
    procedure tvFilesDeletion(Sender: TObject; Node: TTreeNode);
    procedure tvFilesClick(Sender: TObject);
    procedure tvFilesMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure tvFilesExpanding(Sender: TObject; Node: TTreeNode;
      var AllowExpansion: Boolean);
    procedure PopupMenuPopup(Sender: TObject);
    procedure miRenameClick(Sender: TObject);
    procedure miDeleteClick(Sender: TObject);
    procedure miReceiveClick(Sender: TObject);
    procedure miDownloadCheckedClick(Sender: TObject);
    procedure miUploadClick(Sender: TObject);
    procedure miMkdirClick(Sender: TObject);
    procedure miRefreshClick(Sender: TObject);
    procedure miSelectAllClick(Sender: TObject);
    procedure miUnselectAllClick(Sender: TObject);
    procedure miExpandAllClick(Sender: TObject);
    procedure miCollapseAllClick(Sender: TObject);
    procedure miDisconnectClick(Sender: TObject);
  private
    FBusy: Boolean;
    FConnected: Boolean;
    FPerms: Integer;
    FPendingNote: string;
    FThread: TBrowseThread;
    FActiveWork: TBrowseWork;
    FCanStop: Boolean;
    FOnShareDone: TShareDoneEvent;
    procedure DoShareDone(const AMsg: string; AKind: TShareNoticeKind);
    procedure SetBusy(AValue: Boolean);
    procedure ApplyPermButtons;
    procedure FillHostCombo;
    procedure SaveHost(const AHost: string);
    procedure StartRootList;
    procedure LoadDirNode(ANode: TTreeNode);
    function CurrentDirNode: TTreeNode;
    procedure OnWorkFinish(AWork: TBrowseWork; const ARootName, APath: string;
      const AEntries: TShareEntryArray; const AErr: string; APerms: Integer;
      ACancelled, AConnLost: Boolean);
    procedure OnWorkProgress(const AFile: string; ADone, ATotal, AGrandDone,
      AGrandTotal: Int64; AFileIndex, AFileCount: Integer; ASpeedBps: Double;
      AVerifyDone: Int64 = 0; AVerifyTotal: Int64 = 0);
    procedure ApplyEntries(AParent: TTreeNode; const AEntries: TShareEntryArray);
    procedure CollectChecked(ANode: TTreeNode; AItems: TStringList);
    procedure SetSubtreeState(ANode: TTreeNode; AState: Integer);
    procedure UpdateAncestors(ANode: TTreeNode);
    procedure StartDownload(AItems: TStringList; const ASaveDir: string);
    function CheckSaveDir(out ASaveDir: string): Boolean;
    function ValidEntryName(const AName: string): Boolean;
  public
    procedure InitFrame;
    procedure CleanupFrame;
    procedure StartBrowse(const AHost: string; APort: Integer;
      const APassword: string);
    procedure FocusHost;
    procedure SetNodeChecked(ANode: TTreeNode; ACheck: Boolean);
    procedure SelectAllNodes(ACheck: Boolean);
    procedure ResetBars;
    procedure GetCheckedItems(AItems: TStringList);
    procedure ShowWorkProgress(const AFile: string; ADone, ATotal,
      AGrandDone, AGrandTotal: Int64; AFileIndex, AFileCount: Integer;
      ASpeedBps: Double; AVerifyDone: Int64 = 0; AVerifyTotal: Int64 = 0);
    procedure RenameNode(ANode: TTreeNode);
    procedure DeleteNode(ANode: TTreeNode);
    procedure ReceiveNode(ANode: TTreeNode);
    property OnShareDone: TShareDoneEvent read FOnShareDone write FOnShareDone;
  end;

implementation

{$R *.dfm}

const
  // 实测 Delphi 7 TTreeView（stateidx_probe.dpr 验证）：
  //   StateIndex = -1 或 0 → 不显示状态图；
  //   StateIndex = N (N>=1) → 显示 StateImages[N]（即 StateImages[0] 为占位图）。
  // 因此必须保留 4 张图：[0]占位 [1]空复选框 [2]对勾 [3]横线。
  IDX_NONE      = -1;
  IDX_UNCHECKED = 1;
  IDX_CHECKED   = 2;
  IDX_PARTIAL   = 3;

procedure AddCheckImages(AImages: TImageList);
var
  B: TBitmap;

  procedure DrawBox;
  begin
    B.Canvas.Brush.Style := bsSolid;
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    B.Canvas.Pen.Color := clWindowText;
    B.Canvas.Pen.Width := 1;
    B.Canvas.Brush.Style := bsClear;
    B.Canvas.Rectangle(1, 1, 15, 15);
  end;

begin
  AImages.Width := 16;
  AImages.Height := 16;
  B := TBitmap.Create;
  try
    B.Width := 16;
    B.Height := 16;
    // [0] 占位图：StateIndex=0 不显示，仅为 1 基映射占位
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    AImages.Add(B, nil);
    // [1] 未勾选：空复选框（白底 + 深色方框）
    DrawBox;
    AImages.Add(B, nil);
    // [2] 已勾选：方框 + 蓝色对勾
    DrawBox;
    B.Canvas.Pen.Color := clBlue;
    B.Canvas.Pen.Width := 2;
    B.Canvas.MoveTo(4, 8);
    B.Canvas.LineTo(7, 11);
    B.Canvas.LineTo(12, 4);
    AImages.Add(B, nil);
    // [3] 部分勾选：方框 + 蓝色横杠
    DrawBox;
    B.Canvas.Pen.Color := clBlue;
    B.Canvas.Pen.Width := 2;
    B.Canvas.MoveTo(4, 8);
    B.Canvas.LineTo(11, 8);
    AImages.Add(B, nil);
  finally
    B.Free;
  end;
end;

procedure BrowseProgressCallback(const ARelPath: string;
  ADone, ATotal: Int64; AData: Pointer);
var
  Th: TBrowseThread;
begin
  Th := TBrowseThread(AData);
  if Th <> nil then Th.ReportProgress(ARelPath, ADone, ATotal);
end;

procedure BrowseVerifyCallback(const ARelPath: string;
  ADone, ATotal: Int64; AData: Pointer);
var
  Th: TBrowseThread;
begin
  Th := TBrowseThread(AData);
  if Th <> nil then Th.ReportVerify(ARelPath, ADone, ATotal);
end;

function BrowseCancelCallback(AData: Pointer): Boolean;
begin
  Result := (AData <> nil) and TBrowseThread(AData).StopRequested;
end;

{ ---------------- TBrowseThread ---------------- }

constructor TBrowseThread.Create(AForm: TFrameShareBrowse; AWork: TBrowseWork;
  const AHost: string; APort: Integer; const APassword, APath,
  ASaveDir: string; AItems: TStringList; const ALocalFile: string;
  const ANewName: string);
begin
  inherited Create(True);
  // 线程结束后自释放；主线程只保留弱引用，绝不显式 Free/WaitFor。
  FreeOnTerminate := True;
  FForm := AForm;
  FWork := AWork;
  FHost := AHost;
  FPort := APort;
  FPassword := APassword;
  FPath := APath;
  FSaveDir := ASaveDir;
  FLocalFile := ALocalFile;
  FNewName := ANewName;
  FItems := AItems;
  FErr := '';
  FRootName := '';
  FCurFile := '';
  FDone := 0;
  FTotal := 0;
  FGrandDone := 0;
  FGrandTotal := 0;
  FBaseDone := 0;
  FFiles := nil;
  FFileCount := 0;
  FCurIndex := 0;
  FLastSyncTick := 0;
  FSpeedTick := 0;
  FSpeedBytes := 0;
  FSpeedBps := 0;
  FCancelRequested := False;
  FCancelled := False;
  FConnLost := False;
  FPerms := 0;
  SetLength(FEntries, 0);
end;

destructor TBrowseThread.Destroy;
begin
  if FItems <> nil then FItems.Free;
  inherited;
end;

procedure TBrowseThread.RequestStop;
begin
  FCancelRequested := True;
end;

function TBrowseThread.StopRequested: Boolean;
begin
  Result := FCancelRequested;
end;

procedure TBrowseThread.CheckStop;
begin
  if FCancelRequested then
    raise EShareCancelled.Create('用户已停止');
end;

procedure TBrowseThread.AddFile(const ARel: string; ASize: Int64);
begin
  if FFileCount >= Length(FFiles) then
    SetLength(FFiles, FFileCount * 2 + 16);
  FFiles[FFileCount].Rel := ARel;
  FFiles[FFileCount].Size := ASize;
  Inc(FFileCount);
end;

procedure TBrowseThread.DetachForm;
begin
  FForm := nil;
end;

procedure TBrowseThread.ReportProgress(const ARelPath: string;
  ADone, ATotal: Int64);
var
  NowTick: DWORD;
  Dt: DWORD;
begin
  FCurFile := ARelPath;
  // V0.17：传输进度到来即退出「校验中」显示
  FVerifyDone := 0;
  FVerifyTotal := 0;
  // 服务端给出的实际大小可能与此前预统计不同（如上传前大小未知），动态修正总进度分母
  if ATotal <> FTotal then
  begin
    FGrandTotal := FGrandTotal - FTotal + ATotal;
    FTotal := ATotal;
  end;
  FDone := ADone;
  FGrandDone := FBaseDone + ADone;

  NowTick := GetTickCount;
  if FSpeedTick = 0 then
  begin
    FSpeedTick := NowTick;
    FSpeedBytes := FBaseDone;
  end
  else
  begin
    Dt := NowTick - FSpeedTick;
    { V0.12：小文件在 250ms 内完成时也必须上报一次实测速度，
      否则状态栏「接收：」段会一直显示 "-"。 }
    if (Dt >= 250) or (FDone >= FTotal) then
    begin
      if Dt < 1 then Dt := 1;
      FSpeedBps := (FGrandDone - FSpeedBytes) * 1000.0 / Dt;
      FSpeedBytes := FGrandDone;
      FSpeedTick := NowTick;
      { V0.18：上传走“共享上传”独立通道，下载走“共享下载”通道，速度曲线可分别显示 }
      if FWork = bwUpload then
        SetShareUploadSpeedBps(0, FSpeedBps)
      else
        SetShareSpeedBps(FSpeedBps);
    end;
  end;

  // 每块都 Synchronize 会拖慢大文件传输；V0.17 起按 100ms 节流（降低 UI 线程/GDI 重绘占用），
  // 完成/首个进度必刷。
  if (FDone >= FTotal) or (NowTick - FLastSyncTick >= 100) then
  begin
    FLastSyncTick := NowTick;
    SetShareProgress(FCurFile, FGrandDone, FGrandTotal, True);
    { V0.17：实时进度日志降频为最多 1 秒一条（原 250ms，与 SHAREC 的 RETRP 双写导致日志暴涨） }
    if (NowTick - FLogTick >= 2000) or (FDone >= FTotal) then
    begin
      FLogTick := NowTick;
      LogSimple('SHAREP', '传输中',
        Format('共享文件=%s 文件 %d/%d 当前 %s/%s(%.1f%%) 总进度 %s/%s(%.1f%%) 速度=%s 接收限速=%dKB/s 发送限速=%dKB/s 分块=%dKB 重试=%d 认证=SHA-256 加密=AES-256-GCM',
          [FCurFile, FCurIndex + 1, FFileCount,
           FormatBytes(FDone), FormatBytes(FTotal),
           FDone * 100.0 / MaxI64(1, FTotal),
           FormatBytes(FGrandDone), FormatBytes(FGrandTotal),
           FGrandDone * 100.0 / MaxI64(1, FGrandTotal),
           FormatSpeed(FSpeedBps), GSettings.RecvLimitKB, GSettings.SendLimitKB,
           GSettings.ChunkSize div 1024, GSettings.RetryCount]));
    end;
    Synchronize(SyncProgress);
  end;
end;

procedure TBrowseThread.ReportVerify(const ARelPath: string;
  ADone, ATotal: Int64);
var
  NowTick: DWORD;
begin
  FCurFile := ARelPath;
  FVerifyDone := ADone;
  FVerifyTotal := ATotal;
  NowTick := GetTickCount;
  if (NowTick - FLastVerifySyncTick >= 150) or (ADone >= ATotal) then
  begin
    FLastVerifySyncTick := NowTick;
    if FForm <> nil then
      Synchronize(SyncProgress);
  end;
end;

procedure TBrowseThread.SyncProgress;
begin
  if FForm = nil then Exit;
  try
    FForm.OnWorkProgress(FCurFile, FDone, FTotal, FGrandDone, FGrandTotal,
      FCurIndex, FFileCount, FSpeedBps, FVerifyDone, FVerifyTotal);
  except
    on E: Exception do
      LogSimple('SHAREC', '界面进度异常', E.ClassName + ': ' + E.Message, llError);
  end;
end;

procedure TBrowseThread.SyncFinish;
begin
  if FForm = nil then Exit;
  try
    FForm.OnWorkFinish(FWork, FRootName, FPath, FEntries, FErr, FPerms,
      FCancelled, FConnLost);
  except
    on E: Exception do
      LogSimple('SHAREC', '界面完成回调异常', E.ClassName + ': ' + E.Message, llError);
  end;
end;

procedure TBrowseThread.CollectFiles(AClient: TShareClient; const ARel: string;
  ADepth: Integer; var ATotal: Int64);
var
  Trunc: Boolean;
  Arr: TShareEntryArray;
  I: Integer;
begin
  if ADepth > 32 then Exit;
  CheckStop;
  Arr := AClient.List(ARel, Trunc);
  for I := 0 to High(Arr) do
  begin
    CheckStop;
    if Arr[I].IsDir then
      CollectFiles(AClient, Arr[I].RelPath, ADepth + 1, ATotal)
    else
    begin
      AddFile(Arr[I].RelPath, Arr[I].Size);
      Inc(ATotal, Arr[I].Size);
    end;
  end;
end;

procedure TBrowseThread.Execute;
var
  Client: TShareClient;
  Trunc: Boolean;
  I, P: Integer;
  Rel, Val, Flag, SizeText: string;
begin
  FLogTick := 0;
  Client := TShareClient.Create(FHost, FPort, ShareKeyPassword(FPassword));
  try
    try
      Client.Connect;
      Client.SetCancelHandler(@BrowseCancelCallback, Self);
      Client.SetVerifyHandler(@BrowseVerifyCallback, Self);
      FPerms := Client.Perms;
      FRootName := Client.RootName;
      case FWork of
        bwConnectRoot, bwListDir:
          FEntries := Client.List(FPath, Trunc);
        bwDownload:
          begin
            if (FItems <> nil) and (FItems.Count > 0) then
            begin
              SetLength(FFiles, 0);
              FFileCount := 0;
              FGrandTotal := 0;
              for I := 0 to FItems.Count - 1 do
              begin
                CheckStop;
                Rel := FItems.Names[I];
                Val := FItems.ValueFromIndex[I];
                P := Pos('|', Val);
                if P > 0 then
                begin
                  Flag := Copy(Val, 1, P - 1);
                  SizeText := Copy(Val, P + 1, MaxInt);
                end
                else
                begin
                  Flag := Val;
                  SizeText := '';
                end;
                if Flag = '1' then
                  CollectFiles(Client, Rel, 0, FGrandTotal)
                else
                begin
                  AddFile(Rel, StrToInt64Def(Trim(SizeText), 0));
                  Inc(FGrandTotal, StrToInt64Def(Trim(SizeText), 0));
                end;
              end;
              FBaseDone := 0;
              FSpeedTick := GetTickCount;
              FSpeedBytes := 0;
              FSpeedBps := 0;
              FDone := 0;
              FTotal := 0;
              FGrandDone := 0;
              FLastSyncTick := 0;
              FFailCount := 0;
              FFirstErr := '';
              SetShareSpeedBps(0);
              ClearShareUploadSpeedBps(0);
              for I := 0 to FFileCount - 1 do
              begin
                CheckStop;
                FCurIndex := I;
                FCurFile := FFiles[I].Rel;
                FDone := 0;
                FTotal := FFiles[I].Size;
                FGrandDone := FBaseDone;
                FLastSyncTick := 0;
                FVerifyDone := 0;
                FVerifyTotal := 0;
                Synchronize(SyncProgress);
                try
                  Client.Download(FFiles[I].Rel, FSaveDir, BrowseProgressCallback, Self);
                except
                  on E: EShareCancelled do raise;
                  on E: EIdException do raise;   // 连接级错误：终止整批并提示重新连接
                  on E: Exception do
                  begin
                    { V0.16：单文件失败（GCM 校验/摘要不一致/服务端拒绝等）继续下一个文件，
                      旧实现一失败就跳出循环，剩余文件全部被放弃。 }
                    Inc(FFailCount);
                    if FFirstErr = '' then FFirstErr := E.Message;
                  end;
                end;
                Inc(FBaseDone, FTotal);
                FGrandDone := FBaseDone;
              end;
              if FGrandTotal > 0 then FGrandDone := FGrandTotal;
              Synchronize(SyncProgress);
              if FFailCount > 0 then
                raise EShareClientError.CreateFmt(
                  '批量接收部分失败：成功 %d 个，失败 %d 个（共 %d 个）；首个错误：%s',
                  [FFileCount - FFailCount, FFailCount, FFileCount, FFirstErr]);
            end;
          end;
        bwUpload:
          begin
            FCurIndex := 0;
            FFileCount := 1;
            FCurFile := FPath;
            FDone := 0;
            FTotal := 0;
            FGrandTotal := 0;
            FBaseDone := 0;
            FGrandDone := 0;
            FSpeedTick := GetTickCount;
            FSpeedBytes := 0;
            FSpeedBps := 0;
            FLastSyncTick := 0;
            FVerifyDone := 0;
            FVerifyTotal := 0;
            SetShareSpeedBps(0);
            ClearShareUploadSpeedBps(0);
            Synchronize(SyncProgress);
            Client.Upload(FPath, FLocalFile, BrowseProgressCallback, Self);
            FVerifyDone := 0;
            FVerifyTotal := 0;
            Synchronize(SyncProgress);
          end;
        bwMkdir:
          Client.MkDir(FPath);
        bwDelete:
          Client.DeletePath(FPath);
        bwRename:
          Client.Rename(FPath, FNewName);
      end;
    except
      on E: EShareCancelled do
      begin
        FCancelled := True;
        FErr := '';
      end;
      on E: EIdException do
      begin
        FConnLost := True;
        FErr := LocalizeNetError(E.Message);
        if Pos('共享', FErr) = 0 then
          FErr := '共享方已关闭共享或连接已断开，请重新连接后再试（' + FErr + '）。';
      end;
      on E: Exception do
      begin
        FErr := E.Message;
        if (Pos('Connection', FErr) > 0) or (Pos('Socket', FErr) > 0) then
        begin
          FConnLost := True;
          FErr := '共享方已关闭共享或连接已断开，请重新连接后再试（' +
            LocalizeNetError(FErr) + '）。';
        end
        else
          FErr := LocalizeNetError(FErr);
      end;
    end;
  finally
    SetShareSpeedBps(0);
    ClearShareUploadSpeedBps(0);
    SetShareProgress('', 0, 0, False);
    try Client.Quit; except end;
    Client.Free;
  end;
  Synchronize(SyncFinish);
end;

{ ---------------- TFrameShareBrowse ---------------- }

procedure TFrameShareBrowse.DoShareDone(const AMsg: string; AKind: TShareNoticeKind);
begin
  if Assigned(FOnShareDone) then
    FOnShareDone(AMsg, AKind)
  else
    CnMessageDlg(AMsg, mtInformation, [mbOK], 0);
end;

procedure TFrameShareBrowse.InitFrame;
begin
  
  if (GSettings.SharePort >= 1) and (GSettings.SharePort <= 65535) then
    edtPort.Text := IntToStr(GSettings.SharePort)
  else
    edtPort.Text := IntToStr(DEF_SHARE_PORT);
  edtSaveDir.Text := GSettings.SaveDir;
  edtPass.PasswordChar := '*';
  btnShowPass.Caption := '显示';
  FBusy := False;
  FConnected := False;
  FPerms := 0;
  FPendingNote := '';
  FThread := nil;
  FCanStop := False;
  FActiveWork := bwConnectRoot;
  // 图像列表组件 ilChecks 已在设计期 DFM 创建，这里仅填充 1 基映射的四张复选位图。
  AddCheckImages(ilChecks); 
  tvFiles.StateImages := ilChecks;
  pbFileProgress.Max := 1000;
  pbFileProgress.Position := 0;
  lblFilePct.Caption := '0.0%';
  pbProgress.Max := 1000;
  ResetBars;
  btnShareStop.Enabled := False;
  FillHostCombo;
  ApplyPermButtons;
  lblStatus.Caption := '请输入共享方（对方电脑）的局域网 IP 与访问口令，点击「连接并浏览」。'; 
end;

procedure TFrameShareBrowse.ResetBars;
begin
  pbFileProgress.Position := 0;
  lblFilePct.Caption := '0.0%';
  pbProgress.Position := 0;
  lblProgressPct.Caption := '0.0%';
end;

procedure TFrameShareBrowse.CleanupFrame;
var
  D: string;
begin
  D := Trim(edtSaveDir.Text);
  if D <> '' then
  begin
    GSettings.SaveDir := D;
    try
      SaveSettings;
    except
    end;
  end;
  // 主线程不能 WaitFor 工作线程：工作线程可能正阻塞在 Synchronize 等主线程，
  // 双方互等会死锁。只解除关联并请求取消，由线程自行释放；
  // 已置空的窗体引用会让后续回调安全跳过。
  if FThread <> nil then
  begin
    FThread.DetachForm;
    FThread.RequestStop;
    FThread.Terminate;
    FThread := nil; // 线程结束时会自释放
  end;
end;

procedure TFrameShareBrowse.FillHostCombo;
var
  SL: TStringList;
  I: Integer;
  Cur, Host: string;
begin
  Cur := Trim(edtHost.Text);
  SL := TStringList.Create;
  try
    SL.Delimiter := '|';
    if GSettings.HostHistory <> '' then
      SL.DelimitedText := GSettings.HostHistory;
    edtHost.Items.BeginUpdate;
    try
      edtHost.Items.Clear;
      for I := 0 to SL.Count - 1 do
      begin
        Host := Trim(SL[I]);
        if (Host <> '') and (not SameText(Host, '127.0.0.1')) and
           (not SameText(Host, 'localhost')) then
          edtHost.Items.Add(Host);
      end;
    finally
      edtHost.Items.EndUpdate;
    end;
    if (Cur <> '') and (not SameText(Cur, '127.0.0.1')) then
      edtHost.Text := Cur
    else if edtHost.Items.Count > 0 then
      edtHost.Text := edtHost.Items[0]
    else
      edtHost.Text := '';
  finally
    SL.Free;
  end;
end;

procedure TFrameShareBrowse.SaveHost(const AHost: string);
begin
  AddHostHistory(AHost);
  // V0.15：保存上次使用的共享地址、端口与本地保存目录，下次启动自动填入
  if Trim(edtSaveDir.Text) <> '' then
    GSettings.SaveDir := Trim(edtSaveDir.Text);
  GSettings.SharePort := StrToIntDef(Trim(edtPort.Text), GSettings.SharePort);
  SaveSettings;
  FillHostCombo;
  edtHost.Text := AHost;
end;

procedure TFrameShareBrowse.edtSaveDirChange(Sender: TObject);
var
  D: string;
begin
  // TInlineEdit 文本变化/提交时同步内存设置；落盘在浏览/接收/关闭时统一 SaveSettings
  D := Trim(edtSaveDir.Text);
  if D <> '' then GSettings.SaveDir := D;
end;

procedure TFrameShareBrowse.miSaveDirClick(Sender: TObject);
var
  Dir: string;
  Tag: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  Tag := TMenuItem(Sender).Tag;
  if Tag = 0 then
  begin
    btnPickSaveClick(nil);
    Exit;
  end;
  Dir := CommonDirPath(Tag);
  if Dir = '' then
  begin
    CnMessageDlg('未能定位该常用目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (Tag <> 5) and (Tag <> 6) and (Tag <> 7) and (not DirectoryExists(Dir)) then
  begin
    CnMessageDlg('目录不存在：' + Dir, mtWarning, [mbOK], 0);
    Exit;
  end;
  edtSaveDir.Text := Dir;
  GSettings.SaveDir := Dir;
  SaveSettings;
end;

procedure TFrameShareBrowse.ApplyPermButtons;
begin
  btnRefresh.Enabled := (not FBusy) and FConnected;
  btnDownload.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_DOWNLOAD) <> 0);
  btnUpload.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_UPLOAD) <> 0);
  btnMkdir.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_MKDIR) <> 0);
  btnRename.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_RENAME) <> 0);
  btnDelete.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_DELETE) <> 0);
end;

procedure TFrameShareBrowse.SetBusy(AValue: Boolean);
begin
  FBusy := AValue;
  btnConnect.Enabled := not AValue;
  btnDisconnect.Enabled := not AValue;
  edtHost.Enabled := not AValue;
  edtPort.Enabled := not AValue;
  edtPass.Enabled := not AValue;
  tvFiles.Enabled := not AValue;
  edtSaveDir.Enabled := not AValue;
  btnPickSave.Enabled := not AValue;
  btnShareStop.Enabled := AValue and FCanStop;
  ApplyPermButtons;
end;

procedure TFrameShareBrowse.StartBrowse(const AHost: string; APort: Integer;
  const APassword: string);
begin
  edtHost.Text := AHost;
  edtPort.Text := IntToStr(APort);
  edtPass.Text := APassword;
  btnConnectClick(nil);
end;

procedure TFrameShareBrowse.StartRootList;
var
  Host, Pass: string;
  Port: Integer;
begin
  Host := Trim(edtHost.Text);
  Pass := edtPass.Text;
  Port := StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT);
  FActiveWork := bwConnectRoot;
  FCanStop := False;
  SetBusy(True);
  lblStatus.Caption := '正在刷新目录...';
  FThread := TBrowseThread.Create(Self, bwConnectRoot, Host, Port, Pass, '', '');
  FThread.Resume;
end;

procedure TFrameShareBrowse.btnConnectClick(Sender: TObject);
var
  Host, Pass: string;
  Port: Integer;
begin
  if FBusy then Exit;
  Host := Trim(edtHost.Text);
  Pass := edtPass.Text;
  Port := StrToIntDef(Trim(edtPort.Text), -1);
  if (Host = '') or (Port < 1) or (Port > 65535) then
  begin
    CnMessageDlg('请输入共享方（对方电脑）的局域网 IP 与端口，不能留空。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if SameText(Host, '127.0.0.1') or SameText(Host, 'localhost') or
     SameText(Host, '127.0.0.2') then
  begin
    CnMessageDlg('127.0.0.1 / localhost 只指向本机，不能用于连接对方电脑的共享。' +
      sLineBreak + '请输入共享方（对方电脑）在同一局域网内的 IP，例如 192.168.1.23。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  if Pass = '' then
  begin
    CnMessageDlg('请输入共享访问口令。', mtWarning, [mbOK], 0);
    Exit;
  end;
  FConnected := False;
  FPerms := 0;
  FPendingNote := '';
  SaveHost(Host);
  tvFiles.Items.Clear;
  FActiveWork := bwConnectRoot;
  FCanStop := False;
  SetBusy(True);
  lblStatus.Caption := '正在连接并认证...';
  FThread := TBrowseThread.Create(Self, bwConnectRoot, Host, Port, Pass, '', '');
  FThread.Resume;
end;

procedure TFrameShareBrowse.btnRefreshClick(Sender: TObject);
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    CnMessageDlg('请先连接共享方后再刷新。', mtInformation, [mbOK], 0);
    Exit;
  end;
  FPendingNote := '';
  StartRootList;
end;

procedure TFrameShareBrowse.btnPickSaveClick(Sender: TObject);
var
  Dir: string;
begin
  Dir := Trim(edtSaveDir.Text);
  if SelectDirectory('选择接收保存目录', '', Dir) then
  begin
    edtSaveDir.Text := Dir;
    GSettings.SaveDir := Dir;
    SaveSettings;
    LogSimple('SHARE', '保存目录', '共享接收保存目录已更新为：' + Dir);
  end;
end;

procedure TFrameShareBrowse.btnShowPassClick(Sender: TObject);
begin
  if edtPass.PasswordChar = #0 then
  begin
    edtPass.PasswordChar := '*';
    btnShowPass.Caption := '显示';
  end
  else
  begin
    edtPass.PasswordChar := #0;
    btnShowPass.Caption := '隐藏';
  end;
end;

function TFrameShareBrowse.CurrentDirNode: TTreeNode;
var
  Node: TTreeNode;
  D: PNodeData;
begin
  Result := nil;
  Node := tvFiles.Selected;
  if Node = nil then
  begin
    Result := tvFiles.Items.GetFirstNode;
    Exit;
  end;
  D := PNodeData(Node.Data);
  if (D <> nil) and D^.IsDir then
    Result := Node
  else if Node.Parent <> nil then
    Result := Node.Parent
  else
    Result := tvFiles.Items.GetFirstNode;
end;

procedure TFrameShareBrowse.LoadDirNode(ANode: TTreeNode);
var
  D: PNodeData;
begin
  if (ANode = nil) or FBusy then Exit;
  D := PNodeData(ANode.Data);
  if (D = nil) or (not D^.IsDir) or D^.Loaded then Exit;
  D^.Loaded := True;
  FActiveWork := bwListDir;
  FCanStop := False;
  SetBusy(True);
  lblStatus.Caption := '正在读取目录: ' + D^.RelPath;
  FThread := TBrowseThread.Create(Self, bwListDir, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, D^.RelPath, '');
  FThread.Resume;
end;

procedure TFrameShareBrowse.tvFilesExpanding(Sender: TObject; Node: TTreeNode;
  var AllowExpansion: Boolean);
var
  D: PNodeData;
begin
  D := PNodeData(Node.Data);
  if (D = nil) or (not D^.IsDir) or D^.Loaded then Exit;
  // 尚未加载子项：先阻止展开（否则树会展开成空节点），异步拉取后再展开
  AllowExpansion := False;
  LoadDirNode(Node);
end;

procedure TFrameShareBrowse.tvFilesDblClick(Sender: TObject);
var
  Node: TTreeNode;
  D: PNodeData;
begin
  if FBusy then Exit;
  Node := tvFiles.Selected;
  if Node = nil then Exit;
  D := PNodeData(Node.Data);
  if (D = nil) or (not D^.IsDir) then Exit;
  if not D^.Loaded then
    LoadDirNode(Node)
  else
    Node.Expanded := not Node.Expanded;
end;

procedure TFrameShareBrowse.tvFilesDeletion(Sender: TObject; Node: TTreeNode);
begin
  if Node.Data <> nil then
  begin
    Dispose(PNodeData(Node.Data));
    Node.Data := nil;
  end;
end;

procedure TFrameShareBrowse.OnWorkProgress(const AFile: string; ADone, ATotal,
  AGrandDone, AGrandTotal: Int64; AFileIndex, AFileCount: Integer;
  ASpeedBps: Double; AVerifyDone, AVerifyTotal: Int64);
var
  Pct, FilePct: Double;
  Prefix, LimitTxt: string;
  VPct: Integer;
begin
  // V0.17：大文件本地 SHA-256 校验阶段：状态栏实时显示校验百分比（不再一直显示传输中/假死）
  if AVerifyTotal > 0 then
  begin
    VPct := Round(AVerifyDone * 100.0 / AVerifyTotal);
    if VPct < 0 then VPct := 0;
    if VPct > 100 then VPct := 100;
    if AFileCount > 1 then
      lblStatus.Caption := Format('正在校验 (%d/%d): %s   SHA-256 校验中 %d%%（%s / %s）   总进度 %s / %s',
        [AFileIndex + 1, AFileCount, AFile, VPct, FormatBytes(AVerifyDone),
         FormatBytes(AVerifyTotal), FormatBytes(AGrandDone), FormatBytes(AGrandTotal)])
    else
      lblStatus.Caption := Format('正在校验: %s   SHA-256 校验中 %d%%（%s / %s）   总进度 %s / %s',
        [AFile, VPct, FormatBytes(AVerifyDone), FormatBytes(AVerifyTotal),
         FormatBytes(AGrandDone), FormatBytes(AGrandTotal)]);
    Exit;
  end;
  if ATotal > 0 then
    FilePct := ADone * 100.0 / ATotal
  else
    FilePct := 0;
  if AGrandTotal > 0 then
    Pct := AGrandDone * 100.0 / AGrandTotal
  else if AFileCount > 0 then
    Pct := AFileIndex * 100.0 / AFileCount
  else
    Pct := 0;
  if FilePct < 0 then FilePct := 0;
  if FilePct > 100 then FilePct := 100;
  if Pct < 0 then Pct := 0;
  if Pct > 100 then Pct := 100;
  pbFileProgress.Position := Round(FilePct * 10);
  lblFilePct.Caption := Format('%.1f%%', [FilePct]);
  pbProgress.Position := Round(Pct * 10);
  lblProgressPct.Caption := Format('%.1f%%', [Pct]);
  if FActiveWork = bwUpload then
    Prefix := '正在上传'
  else
    Prefix := '正在接收';
  if FActiveWork = bwUpload then
  begin
    if GSettings.SendLimitKB > 0 then
      LimitTxt := Format('限速 %dKB/s', [GSettings.SendLimitKB])
    else
      LimitTxt := '不限速';
  end
  else if GSettings.RecvLimitKB > 0 then
    LimitTxt := Format('限速 %dKB/s', [GSettings.RecvLimitKB])
  else
    LimitTxt := '不限速';
  if AFileCount > 1 then
    lblStatus.Caption := Format('%s (%d/%d): %s   %s / %s   速度 %s   总进度 %s / %s   %s   SHA-256校验',
      [Prefix, AFileIndex + 1, AFileCount, AFile, FormatBytes(ADone),
       FormatBytes(ATotal), FormatSpeed(ASpeedBps), FormatBytes(AGrandDone),
       FormatBytes(AGrandTotal), LimitTxt])
  else
    lblStatus.Caption := Format('%s: %s   %s / %s   速度 %s   总进度 %s / %s   %s   SHA-256校验',
      [Prefix, AFile, FormatBytes(ADone), FormatBytes(ATotal),
       FormatSpeed(ASpeedBps), FormatBytes(AGrandDone), FormatBytes(AGrandTotal), LimitTxt]);
end;

procedure TFrameShareBrowse.ApplyEntries(AParent: TTreeNode;
  const AEntries: TShareEntryArray);
var
  I: Integer;
  Node: TTreeNode;
  D: PNodeData;
begin
  for I := 0 to High(AEntries) do
  begin
    Node := tvFiles.Items.AddChild(AParent, AEntries[I].Name);
    New(D);
    D^.RelPath := AEntries[I].RelPath;
    D^.IsDir := AEntries[I].IsDir;
    D^.Size := AEntries[I].Size;
    D^.Loaded := False;
    Node.Data := D;
    Node.ImageIndex := -1;
    Node.SelectedIndex := -1;
    if (AParent <> nil) and (AParent.StateIndex = IDX_CHECKED) then
      Node.StateIndex := IDX_CHECKED
    else
      Node.StateIndex := IDX_UNCHECKED;
    if AEntries[I].IsDir then
    begin
      Node.HasChildren := True;
      Node.Text := AEntries[I].Name + ' [目录]';
    end
    else
      Node.Text := AEntries[I].Name + ' (' + FormatBytes(AEntries[I].Size) + ')';
  end;
  if AParent <> nil then
  begin
    AParent.HasChildren := AParent.Count > 0;
    if AParent.Count > 0 then
      AParent.Expand(False);
    UpdateAncestors(AParent);
  end;
end;

procedure TFrameShareBrowse.OnWorkFinish(AWork: TBrowseWork;
  const ARootName, APath: string; const AEntries: TShareEntryArray;
  const AErr: string; APerms: Integer; ACancelled, AConnLost: Boolean);
var
  RootNode, Node: TTreeNode;
  D: PNodeData;
begin
  // 注意：OnWorkFinish 是在本工作线程的 Synchronize 回调中（主线程）执行的，
  // 此刻线程自身还阻塞在 Synchronize 里等待回调返回。不能在此 Free 线程。
  FThread := nil; // 线程已自释放（FreeOnTerminate），这里仅清引用
  if APerms > 0 then FPerms := APerms;
  SetBusy(False);
  FCanStop := False;
  btnShareStop.Enabled := False;
  SetShareSpeedBps(0);
  ClearShareUploadSpeedBps(0);
  SetShareProgress('', 0, 0, False);
  if ACancelled then
  begin
    lblStatus.Caption := '已停止接收：未完成的当前文件已清理，可重新勾选后再次接收。';
    DoShareDone('远端共享任务已停止。', snWarning);
    Exit;
  end;
  if AErr <> '' then
  begin
    if AConnLost or (AWork = bwConnectRoot) then
    begin
      FConnected := False;
      FPerms := 0;
      ApplyPermButtons;
    end;
    if AConnLost then
      lblStatus.Caption := '连接中断：' + AErr
    else
      lblStatus.Caption := '错误: ' + AErr;
    DoShareDone(AErr, snError);
    Exit;
  end;
  case AWork of
    bwConnectRoot:
      begin
        FConnected := True;
        ApplyPermButtons;
        tvFiles.Items.Clear;
        RootNode := tvFiles.Items.Add(nil, ARootName);
        New(D);
        D^.RelPath := '';
        D^.IsDir := True;
        D^.Size := 0;
        D^.Loaded := True;
        RootNode.Data := D;
        RootNode.StateIndex := IDX_UNCHECKED;
        RootNode.HasChildren := True;
        ApplyEntries(RootNode, AEntries);
        if FPendingNote <> '' then
        begin
          lblStatus.Caption := Format('%s；目录已刷新（共享目录 [%s]）。',
            [FPendingNote, ARootName]);
          FPendingNote := '';
        end
        else
          lblStatus.Caption := Format('已连接共享目录 [%s]，勾选需要的文件后点击「接收所选」。',
            [ARootName]);
      end;
    bwListDir:
      begin
        // 先按选中节点匹配，不匹配（或未选中）则整树按相对路径查找
        Node := tvFiles.Selected;
        D := nil;
        if Node <> nil then D := PNodeData(Node.Data);
        if (D = nil) or (D^.RelPath <> APath) then
        begin
          Node := tvFiles.Items.GetFirstNode;
          while Node <> nil do
          begin
            D := PNodeData(Node.Data);
            if (D <> nil) and (D^.RelPath = APath) then
              Break;
            Node := Node.GetNext;
          end;
          if (Node = nil) or (D = nil) or (D^.RelPath <> APath) then
            Node := nil;
        end;
        if Node <> nil then
          ApplyEntries(Node, AEntries);
        lblStatus.Caption := '目录已加载: ' + APath;
      end;
    bwDownload:
      begin
        pbFileProgress.Position := 1000;
        lblFilePct.Caption := '100.0%';
        pbProgress.Position := 1000;
        lblProgressPct.Caption := '100.0%';
        lblStatus.Caption := '所选文件接收完成（已通过 SHA-256 校验与 AES-GCM 认证）。';
        DoShareDone('远端共享文件接收完成，已通过 SHA-256 完整性校验。', snSuccess);
      end;
    bwUpload:
      begin
        pbFileProgress.Position := 1000;
        lblFilePct.Caption := '100.0%';
        pbProgress.Position := 1000;
        lblProgressPct.Caption := '100.0%';
        FPendingNote := '上传完成: ' + ExtractFileName(APath);
        DoShareDone('远端共享上传完成：' + ExtractFileName(APath) + '（服务端 SHA-256 校验通过）。', snSuccess);
        StartRootList;
        Exit;
      end;
    bwMkdir:
      begin
        FPendingNote := '新建文件夹完成: ' + APath;
        StartRootList;
        Exit;
      end;
    bwDelete:
      begin
        FPendingNote := '删除完成: ' + APath;
        StartRootList;
        Exit;
      end;
    bwRename:
      begin
        FPendingNote := '重命名完成: ' + APath;
        StartRootList;
        Exit;
      end;
  end;
end;

procedure TFrameShareBrowse.CollectChecked(ANode: TTreeNode; AItems: TStringList);
var
  Child: TTreeNode;
  D: PNodeData;
begin
  if ANode = nil then Exit;
  D := PNodeData(ANode.Data);
  if (D <> nil) and (ANode.StateIndex = IDX_CHECKED) then
  begin
    if D^.RelPath = '' then
    begin
      // 勾选根目录表示下载根下全部文件（递归遍历已展开节点）
      Child := ANode.GetFirstChild;
      while Child <> nil do
      begin
        CollectChecked(Child, AItems);
        Child := Child.GetNextSibling;
      end;
      Exit;
    end;
    if D^.IsDir then
      AItems.Add(D^.RelPath + '=1|0')
    else
      AItems.Add(D^.RelPath + '=0|' + IntToStr(D^.Size));
    Exit;
  end;
  Child := ANode.GetFirstChild;
  while Child <> nil do
  begin
    CollectChecked(Child, AItems);
    Child := Child.GetNextSibling;
  end;
end;

procedure TFrameShareBrowse.GetCheckedItems(AItems: TStringList);
begin
  CollectChecked(tvFiles.Items.GetFirstNode, AItems);
end;

procedure TFrameShareBrowse.ShowWorkProgress(const AFile: string; ADone, ATotal,
  AGrandDone, AGrandTotal: Int64; AFileIndex, AFileCount: Integer;
  ASpeedBps: Double; AVerifyDone, AVerifyTotal: Int64);
begin
  OnWorkProgress(AFile, ADone, ATotal, AGrandDone, AGrandTotal,
    AFileIndex, AFileCount, ASpeedBps, AVerifyDone, AVerifyTotal);
end;

procedure TFrameShareBrowse.btnDownloadClick(Sender: TObject);
var
  Items: TStringList;
  SaveDir: string;
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    CnMessageDlg('请先连接共享方。', mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DOWNLOAD) = 0 then
  begin
    CnMessageDlg('共享方未授予下载（接收）权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if not CheckSaveDir(SaveDir) then Exit;
  Items := TStringList.Create;
  CollectChecked(tvFiles.Items.GetFirstNode, Items);
  if Items.Count = 0 then
  begin
    Items.Free;
    CnMessageDlg('请先勾选需要接收的文件或目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  StartDownload(Items, SaveDir);
end;

procedure TFrameShareBrowse.btnUploadClick(Sender: TObject);
var
  DirNode: TTreeNode;
  D: PNodeData;
  LocalFile, Rel: string;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  if (FPerms and SHARE_PERM_UPLOAD) = 0 then
  begin
    CnMessageDlg('共享方未授予上传权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  // 上传文件对话框 dlgUpload 已在设计期 DFM 创建
  if not dlgUpload.Execute then Exit;
  LocalFile := dlgUpload.FileName;
  try
    DirNode := CurrentDirNode;
    if (DirNode <> nil) and (DirNode.Data <> nil) then
      D := PNodeData(DirNode.Data)
    else
      D := nil;
    if (D <> nil) and (D^.RelPath <> '') then
      Rel := D^.RelPath + '/' + ExtractFileName(LocalFile)
    else
      Rel := ExtractFileName(LocalFile);
    FActiveWork := bwUpload;
    FCanStop := True;
    SetBusy(True);
    ResetBars;
    lblStatus.Caption := '正在上传: ' + ExtractFileName(LocalFile);
    FThread := TBrowseThread.Create(Self, bwUpload, Trim(edtHost.Text),
      StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
      Rel, '', nil, LocalFile);
    FThread.Resume;
  except
    on E: Exception do
    begin
      FCanStop := False;
      SetBusy(False);
      CnMessageDlg('上传失败: ' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TFrameShareBrowse.btnShareStopClick(Sender: TObject);
begin
  if (not FBusy) or (FThread = nil) then Exit;
  FThread.RequestStop;
  btnShareStop.Enabled := False;
  lblStatus.Caption := '正在停止接收，请稍候（当前分块完成后结束并清理未完成文件）...';
end;

procedure TFrameShareBrowse.btnMkdirClick(Sender: TObject);
var
  Name, Rel: string;
  DirNode: TTreeNode;
  D: PNodeData;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  Name := '';
  if not InputQuery('新建文件夹', '请输入新文件夹名称:', Name) then Exit;
  Name := Trim(Name);
  if Name = '' then Exit;
  if (Pos('\', Name) > 0) or (Pos('/', Name) > 0) or (Pos(':', Name) > 0) or
     (Pos('*', Name) > 0) or (Pos('?', Name) > 0) or (Pos('"', Name) > 0) or
     (Pos('<', Name) > 0) or (Pos('>', Name) > 0) or (Pos('|', Name) > 0) or
     (Name = '.') or (Name = '..') then
  begin
    CnMessageDlg('文件夹名称不能包含 \ / : * ? " < > |，也不能是 . 或 ..。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  DirNode := CurrentDirNode;
  if (DirNode <> nil) and (DirNode.Data <> nil) then
    D := PNodeData(DirNode.Data)
  else
    D := nil;
  if (D <> nil) and (D^.RelPath <> '') then
    Rel := D^.RelPath + '/' + Name
  else
    Rel := Name;
  FActiveWork := bwMkdir;
  FCanStop := False;
  SetBusy(True);
  ResetBars;
  lblStatus.Caption := '正在新建文件夹: ' + Rel;
  FThread := TBrowseThread.Create(Self, bwMkdir, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, Rel, '');
  FThread.Resume;
end;

procedure TFrameShareBrowse.btnDeleteClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  Node := tvFiles.Selected;
  if Node = nil then
  begin
    CnMessageDlg('请先选中要删除的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  DeleteNode(Node);
end;

procedure TFrameShareBrowse.btnRenameClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  Node := tvFiles.Selected;
  if Node = nil then
  begin
    CnMessageDlg('请先选中要重命名的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  RenameNode(Node);
end;

{ ---------------- 复选框：父子联动 / 全选 / 全不选 ---------------- }

procedure TFrameShareBrowse.SetSubtreeState(ANode: TTreeNode; AState: Integer);
var
  Child: TTreeNode;
begin
  if ANode = nil then Exit;
  ANode.StateIndex := AState;
  Child := ANode.GetFirstChild;
  while Child <> nil do
  begin
    SetSubtreeState(Child, AState);
    Child := Child.GetNextSibling;
  end;
end;

procedure TFrameShareBrowse.UpdateAncestors(ANode: TTreeNode);
var
  Child: TTreeNode;
  AnyChild, AllChecked, AnyChecked: Boolean;
  St: Integer;
begin
  while ANode <> nil do
  begin
    AnyChild := False;
    AllChecked := True;
    AnyChecked := False;
    Child := ANode.GetFirstChild;
    while Child <> nil do
    begin
      AnyChild := True;
      if Child.StateIndex = IDX_CHECKED then
        AnyChecked := True
      else if Child.StateIndex = IDX_PARTIAL then
      begin
        AnyChecked := True;
        AllChecked := False;
      end
      else
        AllChecked := False;
      Child := Child.GetNextSibling;
    end;
    if (not AnyChild) or (not AnyChecked) then
      St := IDX_UNCHECKED
    else if AllChecked then
      St := IDX_CHECKED
    else
      St := IDX_PARTIAL;
    ANode.StateIndex := St;
    ANode := ANode.Parent;
  end;
end;

procedure TFrameShareBrowse.SetNodeChecked(ANode: TTreeNode; ACheck: Boolean);
var
  St: Integer;
begin
  if ANode = nil then Exit;
  if ACheck then St := IDX_CHECKED else St := IDX_UNCHECKED;
  SetSubtreeState(ANode, St);
  UpdateAncestors(ANode.Parent);
end;

procedure TFrameShareBrowse.SelectAllNodes(ACheck: Boolean);
var
  Root: TTreeNode;
begin
  Root := tvFiles.Items.GetFirstNode;
  if Root = nil then Exit;
  SetNodeChecked(Root, ACheck);
end;

procedure TFrameShareBrowse.tvFilesClick(Sender: TObject);
var
  Node: TTreeNode;
  D: PNodeData;
  P: TPoint;
  Hits: THitTests;
begin
  if FBusy then Exit;
  Node := tvFiles.Selected;
  if Node = nil then Exit;
  D := PNodeData(Node.Data);
  if D = nil then Exit;
  // 只有点击复选框区域才切换勾选，避免展开/选中节点时误触发
  GetCursorPos(P);
  P := tvFiles.ScreenToClient(P);
  Hits := tvFiles.GetHitTestInfoAt(P.X, P.Y);
  if not (htOnStateIcon in Hits) then Exit;
  // 已全选 -> 取消；未选或部分选中 -> 全选（含所有已加载子项）
  SetNodeChecked(Node, Node.StateIndex <> IDX_CHECKED);
end;

procedure TFrameShareBrowse.tvFilesMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Node: TTreeNode;
begin
  if Button = mbRight then
  begin
    Node := tvFiles.GetNodeAt(X, Y);
    tvFiles.Selected := Node;
  end;
end;

{ ---------------- 右键菜单 ---------------- }

procedure TFrameShareBrowse.PopupMenuPopup(Sender: TObject);
var
  Node: TTreeNode;
  D: PNodeData;
  CanDownload, HasTarget: Boolean;
begin
  if pmBrowse = nil then Exit;
  Node := tvFiles.Selected;
  D := nil;
  if Node <> nil then D := PNodeData(Node.Data);
  CanDownload := (FPerms and SHARE_PERM_DOWNLOAD) <> 0;
  HasTarget := (not FBusy) and FConnected and CanDownload and
    (D <> nil) and (D^.RelPath <> '');

  miReceive.Visible := True;
  miReceive.Enabled := HasTarget;
  if (D <> nil) and D^.IsDir then
    miReceive.Caption := '接收此文件夹'
  else
    miReceive.Caption := '接收此文件';

  miDownloadChecked.Enabled := (not FBusy) and FConnected and CanDownload;
  miUpload.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_UPLOAD) <> 0);
  miMkdir.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_MKDIR) <> 0);
  miRename.Enabled := HasTarget and ((FPerms and SHARE_PERM_RENAME) <> 0);
  miDelete.Enabled := HasTarget and ((FPerms and SHARE_PERM_DELETE) <> 0);
  miRefresh.Enabled := (not FBusy) and FConnected;
  miSelectAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  miUnselectAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  miExpandAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  miCollapseAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  miDisconnect.Enabled := (not FBusy) and FConnected;
end;

procedure TFrameShareBrowse.miReceiveClick(Sender: TObject);
begin
  ReceiveNode(tvFiles.Selected);
end;

procedure TFrameShareBrowse.miDownloadCheckedClick(Sender: TObject);
begin
  btnDownloadClick(nil);
end;

procedure TFrameShareBrowse.miUploadClick(Sender: TObject);
begin
  btnUploadClick(nil);
end;

procedure TFrameShareBrowse.miMkdirClick(Sender: TObject);
begin
  btnMkdirClick(nil);
end;

procedure TFrameShareBrowse.miRenameClick(Sender: TObject);
begin
  RenameNode(tvFiles.Selected);
end;

procedure TFrameShareBrowse.miDeleteClick(Sender: TObject);
begin
  DeleteNode(tvFiles.Selected);
end;

procedure TFrameShareBrowse.miRefreshClick(Sender: TObject);
begin
  btnRefreshClick(nil);
end;

procedure TFrameShareBrowse.miSelectAllClick(Sender: TObject);
begin
  if FBusy then Exit;
  SelectAllNodes(True);
end;

procedure TFrameShareBrowse.miUnselectAllClick(Sender: TObject);
begin
  if FBusy then Exit;
  SelectAllNodes(False);
end;

procedure TFrameShareBrowse.miExpandAllClick(Sender: TObject);
var
  Root: TTreeNode;
begin
  if FBusy then Exit;
  Root := tvFiles.Items.GetFirstNode;
  if Root <> nil then
    Root.Expand(True);
end;

procedure TFrameShareBrowse.miCollapseAllClick(Sender: TObject);
var
  Root: TTreeNode;
begin
  if FBusy then Exit;
  Root := tvFiles.Items.GetFirstNode;
  if Root <> nil then
    Root.Collapse(True);
end;

procedure TFrameShareBrowse.miDisconnectClick(Sender: TObject);
begin
  btnDisconnectClick(nil);
end;

{ ---------------- 接收 / 重命名 / 删除 --------------- }

function TFrameShareBrowse.CheckSaveDir(out ASaveDir: string): Boolean;
var
  Dir: string;
begin
  Result := False;
  ASaveDir := '';
  Dir := Trim(edtSaveDir.Text);
  if Dir = '' then
  begin
    CnMessageDlg('请先选择一个存在的本地保存目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  Dir := ExcludeTrailingPathDelimiter(ExpandFileName(Dir));
  if (Dir = '') or (not DirectoryExists(Dir)) then
  begin
    CnMessageDlg('请先选择一个存在的本地保存目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  ASaveDir := Dir;
  if Trim(GSettings.SaveDir) <> Dir then
  begin
    GSettings.SaveDir := Dir;
    SaveSettings;
  end;
  Result := True;
end;

procedure TFrameShareBrowse.StartDownload(AItems: TStringList; const ASaveDir: string);
begin
  FActiveWork := bwDownload;
  FCanStop := True;
  SetBusy(True);
  ResetBars;
  lblStatus.Caption := Format('准备接收 %d 项...', [AItems.Count]);
  FThread := TBrowseThread.Create(Self, bwDownload, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
    '', ASaveDir, AItems);
  FThread.Resume;
end;

procedure TFrameShareBrowse.ReceiveNode(ANode: TTreeNode);
var
  D: PNodeData;
  Items: TStringList;
  SaveDir: string;
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    CnMessageDlg('请先连接共享方。', mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DOWNLOAD) = 0 then
  begin
    CnMessageDlg('共享方未授予下载（接收）权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (ANode = nil) or (ANode.Data = nil) then
  begin
    CnMessageDlg('请先选中要接收的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  D := PNodeData(ANode.Data);
  if not CheckSaveDir(SaveDir) then Exit;
  Items := TStringList.Create;
  try
    if D^.RelPath = '' then
    begin
      // 虚拟根/根目录：按当前已勾选的项目接收；未勾选任何项时提示
      CollectChecked(ANode, Items);
      if Items.Count = 0 then
      begin
        CnMessageDlg('请先勾选需要接收的文件或目录。', mtWarning, [mbOK], 0);
        Items.Free;
        Exit;
      end;
    end
    else if D^.IsDir then
      Items.Add(D^.RelPath + '=1')
    else
      Items.Add(D^.RelPath + '=0');
  except
    Items.Free;
    raise;
  end;
  StartDownload(Items, SaveDir);
  Items := nil; // 所有权已交给后台线程
end;

function TFrameShareBrowse.ValidEntryName(const AName: string): Boolean;
var
  I: Integer;
  Base: string;
begin
  Result := False;
  if (AName = '') or (Length(AName) > 255) then Exit;
  if (AName = '.') or (AName = '..') then Exit;
  for I := 1 to Length(AName) do
    if AName[I] in ['\', '/', ':', '*', '?', '"', '<', '>', '|'] then Exit;
  if (AName[Length(AName)] = '.') or (AName[Length(AName)] = ' ') or
     (AName[1] = ' ') then Exit;
  Base := UpperCase(Copy(AName, 1, Pos('.', AName) - 1 +
    Ord(Pos('.', AName) = 0) * Length(AName)));
  if (Base = 'CON') or (Base = 'PRN') or (Base = 'AUX') or (Base = 'NUL') then Exit;
  if (Length(Base) = 4) and ((Copy(Base, 1, 3) = 'COM') or (Copy(Base, 1, 3) = 'LPT')) and
     (Base[4] in ['1'..'9']) then Exit;
  Result := True;
end;

procedure TFrameShareBrowse.RenameNode(ANode: TTreeNode);
var
  D: PNodeData;
  CurName, NewName: string;
  P: Integer;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  if (ANode = nil) or (ANode.Data = nil) then Exit;
  D := PNodeData(ANode.Data);
  if D^.RelPath = '' then
  begin
    CnMessageDlg('不能重命名共享根目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_RENAME) = 0 then
  begin
    CnMessageDlg('共享方未授予重命名权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  CurName := D^.RelPath;
  P := LastDelimiter('/\', CurName);
  if P > 0 then
    CurName := Copy(CurName, P + 1, MaxInt);
  NewName := CurName;
  if not InputQuery('重命名', '请输入新名称:', NewName) then Exit;
  NewName := Trim(NewName);
  if (NewName = '') or (NewName = CurName) then Exit;
  if not ValidEntryName(NewName) then
  begin
    CnMessageDlg('名称不能包含 \ / : * ? " < > |，不能以空格或点结尾，也不能是保留设备名。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  FActiveWork := bwRename;
  FCanStop := False;
  SetBusy(True);
  ResetBars;
  lblStatus.Caption := '正在重命名: ' + D^.RelPath;
  FThread := TBrowseThread.Create(Self, bwRename, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
    D^.RelPath, '', nil, '', NewName);
  FThread.Resume;
end;

procedure TFrameShareBrowse.DeleteNode(ANode: TTreeNode);
var
  D: PNodeData;
  Msg, Rel: string;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  if (ANode = nil) or (ANode.Data = nil) then
  begin
    CnMessageDlg('请先选中要删除的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  D := PNodeData(ANode.Data);
  if D^.RelPath = '' then
  begin
    CnMessageDlg('不能删除共享根目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DELETE) = 0 then
  begin
    CnMessageDlg('共享方未授予删除权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  Rel := D^.RelPath;
  if D^.IsDir then
    Msg := Format('确定要删除远端目录 [%s] 及其中的全部文件与子目录吗？', [Rel])
  else
    Msg := Format('确定要删除远端文件 [%s] 吗？', [Rel]);
  if CnMessageDlg(Msg + #13#10 + '此操作不可撤销。', mtConfirmation,
     [mbYes, mbNo], 0) <> mrYes then Exit;
  FActiveWork := bwDelete;
  FCanStop := False;
  SetBusy(True);
  ResetBars;
  lblStatus.Caption := '正在删除: ' + Rel;
  FThread := TBrowseThread.Create(Self, bwDelete, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, Rel, '');
  FThread.Resume;
end;

procedure TFrameShareBrowse.FocusHost;
begin
  if edtHost.CanFocus then edtHost.SetFocus;
end;

procedure TFrameShareBrowse.btnDisconnectClick(Sender: TObject);
begin
  // 本页签为嵌入式页面，不再作为独立窗口关闭；按钮改为断开当前浏览状态。
  if FBusy then Exit;
  FConnected := False;
  FPerms := 0;
  tvFiles.Items.Clear;
  ResetBars;
  SetShareSpeedBps(0);
  ClearShareUploadSpeedBps(0);
  ApplyPermButtons;
  FillHostCombo;
  lblStatus.Caption := '已断开与共享方的浏览会话。';
end;

end.
