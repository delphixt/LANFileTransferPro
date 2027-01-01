unit uBrowseForm;

{ 方案 B：远端共享浏览与选择性接收窗体（接收端主动连接共享方）
  权限由共享方授权：基础只读（浏览/下载），可选上传、覆盖、新建目录、删除。
  所有网络与文件操作在后台线程执行，通过 Synchronize 回到主线程刷新界面。 }

interface

uses
  Windows, SysUtils, Classes, Controls, Forms, StdCtrls, ComCtrls,
  Dialogs, FileCtrl, SyncObjs, Graphics, ImgList, Menus,
  uD7Compat, uModels, uShareSession, uShareClient;

type
  PNodeData = ^TNodeData;
  TNodeData = record
    RelPath: string;
    IsDir: Boolean;
    Size: Int64;
    Loaded: Boolean;
  end;

  TBrowseWork = (bwConnectRoot, bwListDir, bwDownload, bwUpload, bwMkdir, bwDelete, bwRename);

  TfrmBrowse = class;

  TBrowseThread = class(TThread)
  private
    FForm: TfrmBrowse;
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
    FPerms: Integer;
    procedure SyncFinish;
    procedure SyncProgress;
    procedure CollectFiles(AClient: TShareClient; const ARel: string;
      AItems: TStringList; ADepth: Integer);
  protected
    procedure Execute; override;
  public
    constructor Create(AForm: TfrmBrowse; AWork: TBrowseWork;
      const AHost: string; APort: Integer; const APassword, APath,
      ASaveDir: string; AItems: TStringList = nil;
      const ALocalFile: string = ''; const ANewName: string = '');
    destructor Destroy; override;
    procedure ReportProgress(const ARelPath: string; ADone, ATotal: Int64);
    procedure DetachForm;
  end;

  TfrmBrowse = class(TForm)
    lblHost: TLabel;
    edtHost: TComboBox;
    lblPort: TLabel;
    edtPort: TEdit;
    lblPass: TLabel;
    edtPass: TEdit;
    btnConnect: TButton;
    lblSave: TLabel;
    edtSaveDir: TEdit;
    btnPickSave: TButton;
    tvFiles: TTreeView;
    pbProgress: TProgressBar;
    lblStatus: TLabel;
    btnRefresh: TButton;
    btnUpload: TButton;
    btnMkdir: TButton;
    btnRename: TButton;
    btnDelete: TButton;
    btnDownload: TButton;
    btnDisconnect: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure btnConnectClick(Sender: TObject);
    procedure btnPickSaveClick(Sender: TObject);
    procedure btnDownloadClick(Sender: TObject);
    procedure btnDisconnectClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnUploadClick(Sender: TObject);
    procedure btnMkdirClick(Sender: TObject);
    procedure btnRenameClick(Sender: TObject);
    procedure btnDeleteClick(Sender: TObject);
    procedure tvFilesDblClick(Sender: TObject);
    procedure tvFilesDeletion(Sender: TObject; Node: TTreeNode);
    procedure tvFilesClick(Sender: TObject);
    procedure tvFilesMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure tvFilesExpanding(Sender: TObject; Node: TTreeNode;
      var AllowExpansion: Boolean);
  private
    FBusy: Boolean;
    FConnected: Boolean;
    FPerms: Integer;
    FPendingNote: string;
    FCheckImages: TImageList;
    FThread: TBrowseThread;
    FPopup: TPopupMenu;
    FMIReceive: TMenuItem;
    FMIDownloadChecked: TMenuItem;
    FMIUpload: TMenuItem;
    FMIMkdir: TMenuItem;
    FMIRename: TMenuItem;
    FMIDelete: TMenuItem;
    FMIRefresh: TMenuItem;
    FMISelectAll: TMenuItem;
    FMIUnselectAll: TMenuItem;
    FMIExpandAll: TMenuItem;
    FMICollapseAll: TMenuItem;
    FMIDisconnect: TMenuItem;
    procedure SetBusy(AValue: Boolean);
    procedure ApplyPermButtons;
    procedure FillHostCombo;
    procedure SaveHost(const AHost: string);
    procedure StartRootList;
    procedure LoadDirNode(ANode: TTreeNode);
    function CurrentDirNode: TTreeNode;
    procedure OnWorkFinish(AWork: TBrowseWork; const ARootName, APath: string;
      const AEntries: TShareEntryArray; const AErr: string; APerms: Integer);
    procedure OnWorkProgress(const AFile: string; ADone, ATotal: Int64);
    procedure ApplyEntries(AParent: TTreeNode; const AEntries: TShareEntryArray);
    procedure CollectChecked(ANode: TTreeNode; AItems: TStringList);
    procedure BuildPopupMenu;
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
    procedure SetSubtreeState(ANode: TTreeNode; AState: Integer);
    procedure UpdateAncestors(ANode: TTreeNode);
    procedure StartDownload(AItems: TStringList; const ASaveDir: string);
    function CheckSaveDir(out ASaveDir: string): Boolean;
    function ValidEntryName(const AName: string): Boolean;
  public
    procedure StartBrowse(const AHost: string; APort: Integer;
      const APassword: string);
    procedure FocusHost;
    procedure SetNodeChecked(ANode: TTreeNode; ACheck: Boolean);
    procedure SelectAllNodes(ACheck: Boolean);
    procedure RenameNode(ANode: TTreeNode);
    procedure DeleteNode(ANode: TTreeNode);
    procedure ReceiveNode(ANode: TTreeNode);
  end;

var
  frmBrowse: TfrmBrowse;

implementation

{$R *.dfm}

const
  // 实测 VCL TTreeView：StateIndex = N（N>=1）时显示 StateImages[N]（0 基索引），
  // StateIndex 为 0 或 -1 不显示状态图。因此 StateImages 布局为：
  //   [0] 占位   [1] 未勾选   [2] 已勾选
  IDX_NONE      = -1;
  IDX_UNCHECKED = 1;
  IDX_CHECKED   = 2;
  IDX_PARTIAL   = 3;

procedure AddCheckImages(AImages: TImageList);
var
  B: TBitmap;
begin
  AImages.Width := 16;
  AImages.Height := 16;
  B := TBitmap.Create;
  try
    B.Width := 16;
    B.Height := 16;
    // [0] 占位（StateIndex=0 时不显示）
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    AImages.Add(B, nil);
    // [1] 未勾选：白底 + 深色方框，确保清晰可见
    B.Canvas.Brush.Style := bsSolid;
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    B.Canvas.Pen.Color := clWindowText;
    B.Canvas.Brush.Style := bsSolid;
    B.Canvas.Rectangle(1, 1, 15, 15);
    AImages.Add(B, nil);
    // [2] 已勾选：方框 + 蓝色对勾
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    B.Canvas.Pen.Color := clWindowText;
    B.Canvas.Rectangle(1, 1, 15, 15);
    B.Canvas.Pen.Color := clBlue;
    B.Canvas.Pen.Width := 2;
    B.Canvas.MoveTo(4, 8);
    B.Canvas.LineTo(7, 11);
    B.Canvas.LineTo(12, 4);
    AImages.Add(B, nil);
    // [3] 部分勾选：方框 + 横杠
    B.Canvas.Pen.Width := 1;
    B.Canvas.Brush.Color := clWhite;
    B.Canvas.FillRect(Rect(0, 0, 16, 16));
    B.Canvas.Pen.Color := clWindowText;
    B.Canvas.Rectangle(1, 1, 15, 15);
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

{ ---------------- TBrowseThread ---------------- }

constructor TBrowseThread.Create(AForm: TfrmBrowse; AWork: TBrowseWork;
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
  FPerms := 0;
  SetLength(FEntries, 0);
end;

destructor TBrowseThread.Destroy;
begin
  if FItems <> nil then FItems.Free;
  inherited;
end;

procedure TBrowseThread.DetachForm;
begin
  FForm := nil;
end;

procedure TBrowseThread.ReportProgress(const ARelPath: string;
  ADone, ATotal: Int64);
begin
  FCurFile := ARelPath;
  FDone := ADone;
  FTotal := ATotal;
  Synchronize(SyncProgress);
end;

procedure TBrowseThread.SyncProgress;
begin
  if FForm = nil then Exit;
  FForm.OnWorkProgress(FCurFile, FDone, FTotal);
end;

procedure TBrowseThread.SyncFinish;
begin
  if FForm = nil then Exit;
  FForm.OnWorkFinish(FWork, FRootName, FPath, FEntries, FErr, FPerms);
end;

procedure TBrowseThread.CollectFiles(AClient: TShareClient;
  const ARel: string; AItems: TStringList; ADepth: Integer);
var
  Trunc: Boolean;
  Arr: TShareEntryArray;
  I: Integer;
begin
  if ADepth > 32 then Exit;
  Arr := AClient.List(ARel, Trunc);
  for I := 0 to High(Arr) do
  begin
    if Arr[I].IsDir then
      CollectFiles(AClient, Arr[I].RelPath, AItems, ADepth + 1)
    else
      AItems.Add(Arr[I].RelPath);
  end;
end;

procedure TBrowseThread.Execute;
var
  Client: TShareClient;
  Trunc: Boolean;
  I, J: Integer;
  Rel, Flag: string;
  Files: TStringList;
begin
  Client := TShareClient.Create(FHost, FPort, FPassword);
  Files := TStringList.Create;
  try
    try
      Client.Connect;
      FPerms := Client.Perms;
      FRootName := Client.RootName;
      case FWork of
        bwConnectRoot, bwListDir:
          FEntries := Client.List(FPath, Trunc);
        bwDownload:
          begin
            if (FItems = nil) or (FItems.Count = 0) then Exit;
            for I := 0 to FItems.Count - 1 do
            begin
              if Terminated then Break;
              Rel := FItems.Names[I];
              Flag := FItems.ValueFromIndex[I];
              Files.Clear;
              if Flag = '1' then
                CollectFiles(Client, Rel, Files, 0)
              else
                Files.Add(Rel);
              for J := 0 to Files.Count - 1 do
              begin
                if Terminated then Break;
                FCurFile := Files.Strings[J];
                FDone := 0;
                FTotal := 0;
                Synchronize(SyncProgress);
                Client.Download(Files.Strings[J], FSaveDir,
                  BrowseProgressCallback, Self);
              end;
            end;
          end;
        bwUpload:
          begin
            FCurFile := FPath;
            FDone := 0;
            FTotal := 0;
            Client.Upload(FPath, FLocalFile, BrowseProgressCallback, Self);
          end;
        bwMkdir:
          Client.MkDir(FPath);
        bwDelete:
          Client.DeletePath(FPath);
        bwRename:
          Client.Rename(FPath, FNewName);
      end;
    except
      on E: Exception do FErr := E.Message;
    end;
  finally
    Files.Free;
    try Client.Quit; except end;
    Client.Free;
  end;
  Synchronize(SyncFinish);
end;

{ ---------------- TfrmBrowse ---------------- }

procedure TfrmBrowse.FormCreate(Sender: TObject);
begin
  edtPort.Text := IntToStr(DEF_SHARE_PORT);
  edtSaveDir.Text := GSettings.SaveDir;
  FBusy := False;
  FConnected := False;
  FPerms := 0;
  FPendingNote := '';
  FThread := nil;
  FCheckImages := TImageList.Create(Self);
  AddCheckImages(FCheckImages);
  tvFiles.StateImages := FCheckImages;
  BuildPopupMenu;
  pbProgress.Position := 0;
  FillHostCombo;
  ApplyPermButtons;
  lblStatus.Caption := '请输入共享方地址与口令，点击「连接并浏览」查看目录。';
end;

procedure TfrmBrowse.FormDestroy(Sender: TObject);
begin
  // 主线程不能 WaitFor 工作线程：工作线程可能正阻塞在 Synchronize 等主线程，
  // 双方互等会死锁。只解除关联并请求取消，由线程自行释放；
  // 已置空的窗体引用会让后续回调安全跳过。
  if FThread <> nil then
  begin
    FThread.DetachForm;
    FThread.Terminate;
    FThread := nil; // 线程结束时会自释放
  end;
end;

procedure TfrmBrowse.FillHostCombo;
var
  SL: TStringList;
  I: Integer;
  Cur: string;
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
        if Trim(SL[I]) <> '' then
          edtHost.Items.Add(Trim(SL[I]));
    finally
      edtHost.Items.EndUpdate;
    end;
    if Cur <> '' then
      edtHost.Text := Cur
    else if edtHost.Items.Count > 0 then
      edtHost.Text := edtHost.Items[0];
  finally
    SL.Free;
  end;
end;

procedure TfrmBrowse.SaveHost(const AHost: string);
begin
  AddHostHistory(AHost);
  SaveSettings;
  FillHostCombo;
  edtHost.Text := AHost;
end;

procedure TfrmBrowse.ApplyPermButtons;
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

procedure TfrmBrowse.SetBusy(AValue: Boolean);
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
  ApplyPermButtons;
end;

procedure TfrmBrowse.StartBrowse(const AHost: string; APort: Integer;
  const APassword: string);
begin
  edtHost.Text := AHost;
  edtPort.Text := IntToStr(APort);
  edtPass.Text := APassword;
  btnConnectClick(nil);
end;

procedure TfrmBrowse.StartRootList;
var
  Host, Pass: string;
  Port: Integer;
begin
  Host := Trim(edtHost.Text);
  Pass := edtPass.Text;
  Port := StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT);
  SetBusy(True);
  lblStatus.Caption := '正在刷新目录...';
  FThread := TBrowseThread.Create(Self, bwConnectRoot, Host, Port, Pass, '', '');
  FThread.Resume;
end;

procedure TfrmBrowse.btnConnectClick(Sender: TObject);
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
    MessageDlg('请输入有效的共享方 IP 与端口。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if Pass = '' then
  begin
    MessageDlg('请输入共享访问口令。', mtWarning, [mbOK], 0);
    Exit;
  end;
  FConnected := False;
  FPerms := 0;
  FPendingNote := '';
  SaveHost(Host);
  tvFiles.Items.Clear;
  SetBusy(True);
  lblStatus.Caption := '正在连接并认证...';
  FThread := TBrowseThread.Create(Self, bwConnectRoot, Host, Port, Pass, '', '');
  FThread.Resume;
end;

procedure TfrmBrowse.btnRefreshClick(Sender: TObject);
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    MessageDlg('请先连接共享方后再刷新。', mtInformation, [mbOK], 0);
    Exit;
  end;
  FPendingNote := '';
  StartRootList;
end;

procedure TfrmBrowse.btnPickSaveClick(Sender: TObject);
var
  Dir: string;
begin
  Dir := Trim(edtSaveDir.Text);
  if SelectDirectory('选择接收保存目录', '', Dir) then
    edtSaveDir.Text := Dir;
end;

function TfrmBrowse.CurrentDirNode: TTreeNode;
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

procedure TfrmBrowse.LoadDirNode(ANode: TTreeNode);
var
  D: PNodeData;
begin
  if (ANode = nil) or FBusy then Exit;
  D := PNodeData(ANode.Data);
  if (D = nil) or (not D^.IsDir) or D^.Loaded then Exit;
  D^.Loaded := True;
  SetBusy(True);
  lblStatus.Caption := '正在读取目录: ' + D^.RelPath;
  FThread := TBrowseThread.Create(Self, bwListDir, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, D^.RelPath, '');
  FThread.Resume;
end;

procedure TfrmBrowse.tvFilesExpanding(Sender: TObject; Node: TTreeNode;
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

procedure TfrmBrowse.tvFilesDblClick(Sender: TObject);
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

procedure TfrmBrowse.tvFilesDeletion(Sender: TObject; Node: TTreeNode);
begin
  if Node.Data <> nil then
  begin
    Dispose(PNodeData(Node.Data));
    Node.Data := nil;
  end;
end;

procedure TfrmBrowse.OnWorkProgress(const AFile: string;
  ADone, ATotal: Int64);
var
  Pct: Double;
begin
  if ATotal > 0 then
  begin
    Pct := ADone * 100.0 / ATotal;
    if Pct > 100 then Pct := 100;
    pbProgress.Position := Trunc(Pct);
  end;
  lblStatus.Caption := Format('传输中: %s (%s / %s)',
    [AFile, FormatBytes(ADone), FormatBytes(ATotal)]);
end;

procedure TfrmBrowse.ApplyEntries(AParent: TTreeNode;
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

procedure TfrmBrowse.OnWorkFinish(AWork: TBrowseWork;
  const ARootName, APath: string; const AEntries: TShareEntryArray;
  const AErr: string; APerms: Integer);
var
  RootNode, Node: TTreeNode;
  D: PNodeData;
begin
  // 注意：OnWorkFinish 是在本工作线程的 Synchronize 回调中（主线程）执行的，
  // 此刻线程自身还阻塞在 Synchronize 里等待回调返回。不能在此 Free 线程。
  FThread := nil; // 线程已自释放（FreeOnTerminate），这里仅清引用
  if APerms > 0 then FPerms := APerms;
  SetBusy(False);
  if AErr <> '' then
  begin
    if AWork = bwConnectRoot then
    begin
      FConnected := False;
      FPerms := 0;
      ApplyPermButtons;
    end;
    lblStatus.Caption := '错误: ' + AErr;
    MessageDlg(AErr, mtError, [mbOK], 0);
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
        pbProgress.Position := 100;
        lblStatus.Caption := '所选文件接收完成。';
        MessageDlg('所选文件已接收完成。', mtInformation, [mbOK], 0);
      end;
    bwUpload:
      begin
        FPendingNote := '上传完成: ' + ExtractFileName(APath);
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

procedure TfrmBrowse.CollectChecked(ANode: TTreeNode; AItems: TStringList);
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
      AItems.Add(D^.RelPath + '=1')
    else
      AItems.Add(D^.RelPath + '=0');
    Exit;
  end;
  Child := ANode.GetFirstChild;
  while Child <> nil do
  begin
    CollectChecked(Child, AItems);
    Child := Child.GetNextSibling;
  end;
end;

procedure TfrmBrowse.btnDownloadClick(Sender: TObject);
var
  Items: TStringList;
  SaveDir: string;
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    MessageDlg('请先连接共享方。', mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DOWNLOAD) = 0 then
  begin
    MessageDlg('共享方未授予下载（接收）权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if not CheckSaveDir(SaveDir) then Exit;
  Items := TStringList.Create;
  CollectChecked(tvFiles.Items.GetFirstNode, Items);
  if Items.Count = 0 then
  begin
    Items.Free;
    MessageDlg('请先勾选需要接收的文件或目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  StartDownload(Items, SaveDir);
end;

procedure TfrmBrowse.btnUploadClick(Sender: TObject);
var
  Dlg: TOpenDialog;
  DirNode: TTreeNode;
  D: PNodeData;
  LocalFile, Rel: string;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  try
    Dlg := TOpenDialog.Create(Self);
    try
      Dlg.Title := '选择要上传到共享目录的文件';
      Dlg.Options := [ofFileMustExist, ofHideReadOnly, ofEnableSizing];
      if not Dlg.Execute then Exit;
      LocalFile := Dlg.FileName;
    finally
      Dlg.Free;
    end;
    DirNode := CurrentDirNode;
    if (DirNode <> nil) and (DirNode.Data <> nil) then
      D := PNodeData(DirNode.Data)
    else
      D := nil;
    if (D <> nil) and (D^.RelPath <> '') then
      Rel := D^.RelPath + '/' + ExtractFileName(LocalFile)
    else
      Rel := ExtractFileName(LocalFile);
    SetBusy(True);
    pbProgress.Position := 0;
    lblStatus.Caption := '正在上传: ' + ExtractFileName(LocalFile);
    FThread := TBrowseThread.Create(Self, bwUpload, Trim(edtHost.Text),
      StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
      Rel, '', nil, LocalFile);
    FThread.Resume;
  except
    on E: Exception do
    begin
      SetBusy(False);
      MessageDlg('上传失败: ' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TfrmBrowse.btnMkdirClick(Sender: TObject);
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
    MessageDlg('文件夹名称不能包含 \ / : * ? " < > |，也不能是 . 或 ..。',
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
  SetBusy(True);
  pbProgress.Position := 0;
  lblStatus.Caption := '正在新建文件夹: ' + Rel;
  FThread := TBrowseThread.Create(Self, bwMkdir, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, Rel, '');
  FThread.Resume;
end;

procedure TfrmBrowse.btnDeleteClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  Node := tvFiles.Selected;
  if Node = nil then
  begin
    MessageDlg('请先选中要删除的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  DeleteNode(Node);
end;

procedure TfrmBrowse.btnRenameClick(Sender: TObject);
var
  Node: TTreeNode;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  Node := tvFiles.Selected;
  if Node = nil then
  begin
    MessageDlg('请先选中要重命名的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  RenameNode(Node);
end;

{ ---------------- 复选框：父子联动 / 全选 / 全不选 ---------------- }

procedure TfrmBrowse.SetSubtreeState(ANode: TTreeNode; AState: Integer);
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

procedure TfrmBrowse.UpdateAncestors(ANode: TTreeNode);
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

procedure TfrmBrowse.SetNodeChecked(ANode: TTreeNode; ACheck: Boolean);
var
  St: Integer;
begin
  if ANode = nil then Exit;
  if ACheck then St := IDX_CHECKED else St := IDX_UNCHECKED;
  SetSubtreeState(ANode, St);
  UpdateAncestors(ANode.Parent);
end;

procedure TfrmBrowse.SelectAllNodes(ACheck: Boolean);
var
  Root: TTreeNode;
begin
  Root := tvFiles.Items.GetFirstNode;
  if Root = nil then Exit;
  SetNodeChecked(Root, ACheck);
end;

procedure TfrmBrowse.tvFilesClick(Sender: TObject);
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

procedure TfrmBrowse.tvFilesMouseDown(Sender: TObject; Button: TMouseButton;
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

function AddPopupItem(APopup: TPopupMenu; const ACaption: string;
  AEvent: TNotifyEvent): TMenuItem;
begin
  Result := TMenuItem.Create(APopup);
  Result.Caption := ACaption;
  Result.OnClick := AEvent;
  APopup.Items.Add(Result);
end;

procedure TfrmBrowse.BuildPopupMenu;
begin
  FPopup := TPopupMenu.Create(Self);
  FPopup.OnPopup := PopupMenuPopup;
  FMIReceive := AddPopupItem(FPopup, '接收此文件/文件夹', miReceiveClick);
  FMIDownloadChecked := AddPopupItem(FPopup, '接收所选（已勾选）', miDownloadCheckedClick);
  FMIUpload := AddPopupItem(FPopup, '上传文件到此处...', miUploadClick);
  FMIMkdir := AddPopupItem(FPopup, '新建文件夹...', miMkdirClick);
  FMIRename := AddPopupItem(FPopup, '重命名...', miRenameClick);
  FMIDelete := AddPopupItem(FPopup, '删除', miDeleteClick);
  AddPopupItem(FPopup, '-', nil);
  FMIRefresh := AddPopupItem(FPopup, '刷新', miRefreshClick);
  FMISelectAll := AddPopupItem(FPopup, '全选', miSelectAllClick);
  FMIUnselectAll := AddPopupItem(FPopup, '全不选', miUnselectAllClick);
  FMIExpandAll := AddPopupItem(FPopup, '展开全部', miExpandAllClick);
  FMICollapseAll := AddPopupItem(FPopup, '折叠全部', miCollapseAllClick);
  AddPopupItem(FPopup, '-', nil);
  FMIDisconnect := AddPopupItem(FPopup, '断开连接', miDisconnectClick);
  tvFiles.PopupMenu := FPopup;
end;

procedure TfrmBrowse.PopupMenuPopup(Sender: TObject);
var
  Node: TTreeNode;
  D: PNodeData;
  CanDownload, HasTarget: Boolean;
begin
  if FPopup = nil then Exit;
  Node := tvFiles.Selected;
  D := nil;
  if Node <> nil then D := PNodeData(Node.Data);
  CanDownload := (FPerms and SHARE_PERM_DOWNLOAD) <> 0;
  HasTarget := (not FBusy) and FConnected and CanDownload and
    (D <> nil) and (D^.RelPath <> '');

  FMIReceive.Visible := True;
  FMIReceive.Enabled := HasTarget;
  if (D <> nil) and D^.IsDir then
    FMIReceive.Caption := '接收此文件夹'
  else
    FMIReceive.Caption := '接收此文件';

  FMIDownloadChecked.Enabled := (not FBusy) and FConnected and CanDownload;
  FMIUpload.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_UPLOAD) <> 0);
  FMIMkdir.Enabled := (not FBusy) and FConnected and
    ((FPerms and SHARE_PERM_MKDIR) <> 0);
  FMIRename.Enabled := HasTarget and ((FPerms and SHARE_PERM_RENAME) <> 0);
  FMIDelete.Enabled := HasTarget and ((FPerms and SHARE_PERM_DELETE) <> 0);
  FMIRefresh.Enabled := (not FBusy) and FConnected;
  FMISelectAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  FMIUnselectAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  FMIExpandAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  FMICollapseAll.Enabled := (not FBusy) and FConnected and (tvFiles.Items.Count > 0);
  FMIDisconnect.Enabled := (not FBusy) and FConnected;
end;

procedure TfrmBrowse.miReceiveClick(Sender: TObject);
begin
  ReceiveNode(tvFiles.Selected);
end;

procedure TfrmBrowse.miDownloadCheckedClick(Sender: TObject);
begin
  btnDownloadClick(nil);
end;

procedure TfrmBrowse.miUploadClick(Sender: TObject);
begin
  btnUploadClick(nil);
end;

procedure TfrmBrowse.miMkdirClick(Sender: TObject);
begin
  btnMkdirClick(nil);
end;

procedure TfrmBrowse.miRenameClick(Sender: TObject);
begin
  RenameNode(tvFiles.Selected);
end;

procedure TfrmBrowse.miDeleteClick(Sender: TObject);
begin
  DeleteNode(tvFiles.Selected);
end;

procedure TfrmBrowse.miRefreshClick(Sender: TObject);
begin
  btnRefreshClick(nil);
end;

procedure TfrmBrowse.miSelectAllClick(Sender: TObject);
begin
  if FBusy then Exit;
  SelectAllNodes(True);
end;

procedure TfrmBrowse.miUnselectAllClick(Sender: TObject);
begin
  if FBusy then Exit;
  SelectAllNodes(False);
end;

procedure TfrmBrowse.miExpandAllClick(Sender: TObject);
var
  Root: TTreeNode;
begin
  if FBusy then Exit;
  Root := tvFiles.Items.GetFirstNode;
  if Root <> nil then
    Root.Expand(True);
end;

procedure TfrmBrowse.miCollapseAllClick(Sender: TObject);
var
  Root: TTreeNode;
begin
  if FBusy then Exit;
  Root := tvFiles.Items.GetFirstNode;
  if Root <> nil then
    Root.Collapse(True);
end;

procedure TfrmBrowse.miDisconnectClick(Sender: TObject);
begin
  btnDisconnectClick(nil);
end;

{ ---------------- 接收 / 重命名 / 删除 --------------- }

function TfrmBrowse.CheckSaveDir(out ASaveDir: string): Boolean;
var
  Dir: string;
begin
  Result := False;
  ASaveDir := '';
  Dir := Trim(edtSaveDir.Text);
  if Dir = '' then
  begin
    MessageDlg('请先选择一个存在的本地保存目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  Dir := ExcludeTrailingPathDelimiter(ExpandFileName(Dir));
  if (Dir = '') or (not DirectoryExists(Dir)) then
  begin
    MessageDlg('请先选择一个存在的本地保存目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  ASaveDir := Dir;
  Result := True;
end;

procedure TfrmBrowse.StartDownload(AItems: TStringList; const ASaveDir: string);
begin
  SetBusy(True);
  pbProgress.Position := 0;
  lblStatus.Caption := Format('准备接收 %d 项...', [AItems.Count]);
  FThread := TBrowseThread.Create(Self, bwDownload, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
    '', ASaveDir, AItems);
  FThread.Resume;
end;

procedure TfrmBrowse.ReceiveNode(ANode: TTreeNode);
var
  D: PNodeData;
  Items: TStringList;
  SaveDir: string;
begin
  if FBusy then Exit;
  if not FConnected then
  begin
    MessageDlg('请先连接共享方。', mtInformation, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DOWNLOAD) = 0 then
  begin
    MessageDlg('共享方未授予下载（接收）权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (ANode = nil) or (ANode.Data = nil) then
  begin
    MessageDlg('请先选中要接收的文件或目录。', mtInformation, [mbOK], 0);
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
        MessageDlg('请先勾选需要接收的文件或目录。', mtWarning, [mbOK], 0);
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

function TfrmBrowse.ValidEntryName(const AName: string): Boolean;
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

procedure TfrmBrowse.RenameNode(ANode: TTreeNode);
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
    MessageDlg('不能重命名共享根目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_RENAME) = 0 then
  begin
    MessageDlg('共享方未授予重命名权限。', mtWarning, [mbOK], 0);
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
    MessageDlg('名称不能包含 \ / : * ? " < > |，不能以空格或点结尾，也不能是保留设备名。',
      mtWarning, [mbOK], 0);
    Exit;
  end;
  SetBusy(True);
  pbProgress.Position := 0;
  lblStatus.Caption := '正在重命名: ' + D^.RelPath;
  FThread := TBrowseThread.Create(Self, bwRename, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text,
    D^.RelPath, '', nil, '', NewName);
  FThread.Resume;
end;

procedure TfrmBrowse.DeleteNode(ANode: TTreeNode);
var
  D: PNodeData;
  Msg, Rel: string;
begin
  if FBusy then Exit;
  if not FConnected then Exit;
  if (ANode = nil) or (ANode.Data = nil) then
  begin
    MessageDlg('请先选中要删除的文件或目录。', mtInformation, [mbOK], 0);
    Exit;
  end;
  D := PNodeData(ANode.Data);
  if D^.RelPath = '' then
  begin
    MessageDlg('不能删除共享根目录。', mtWarning, [mbOK], 0);
    Exit;
  end;
  if (FPerms and SHARE_PERM_DELETE) = 0 then
  begin
    MessageDlg('共享方未授予删除权限。', mtWarning, [mbOK], 0);
    Exit;
  end;
  Rel := D^.RelPath;
  if D^.IsDir then
    Msg := Format('确定要删除远端目录 [%s] 及其中的全部文件与子目录吗？', [Rel])
  else
    Msg := Format('确定要删除远端文件 [%s] 吗？', [Rel]);
  if MessageDlg(Msg + #13#10 + '此操作不可撤销。', mtConfirmation,
     [mbYes, mbNo], 0) <> mrYes then Exit;
  SetBusy(True);
  pbProgress.Position := 0;
  lblStatus.Caption := '正在删除: ' + Rel;
  FThread := TBrowseThread.Create(Self, bwDelete, Trim(edtHost.Text),
    StrToIntDef(Trim(edtPort.Text), DEF_SHARE_PORT), edtPass.Text, Rel, '');
  FThread.Resume;
end;

procedure TfrmBrowse.FocusHost;
begin
  if edtHost.CanFocus then edtHost.SetFocus;
end;

procedure TfrmBrowse.btnDisconnectClick(Sender: TObject);
begin
  // 本页签为嵌入式页面，不再作为独立窗口关闭；按钮改为断开当前浏览状态。
  if FBusy then Exit;
  FConnected := False;
  FPerms := 0;
  tvFiles.Items.Clear;
  pbProgress.Position := 0;
  ApplyPermButtons;
  lblStatus.Caption := '已断开与共享方的浏览会话。';
end;

end.
