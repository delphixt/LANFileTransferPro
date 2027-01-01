unit uFrameInfo;

{ 本机信息框架（V1.0：设置页树分支 + Frame 架构）
  控件全部在设计期 uFrameInfo.dfm 中创建；信息采集、提示刷新、复制与常用目录
  右键菜单逻辑全部迁入本 Frame，Toast 通过 OnToast 回调交给主窗体统一显示。 }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls,
  Menus, Clipbrd, ShellAPI,
  W11Buttons, W11Edits, W11Lists, InlineEdit_vcl,
  uModels, uMachineInfo, uD7Compat, StToastManager;

type
  TInfoToastEvent = procedure(const AMsg: string; AKind: TStToastKind) of object;

  TFrameInfo = class(TFrame)
    grpInfo: TGroupBox;
    lblHostNameCap: TLabel;
    lblOSCap: TLabel;
    lblUserCap: TLabel;
    lblCPUCap: TLabel;
    lblMemCap: TLabel;
    lblIPCap: TLabel;
    lblMACCap: TLabel;
    lblMaskCap: TLabel;
    lblGatewayCap: TLabel;
    lblListenCap: TLabel;
    lblWebUrlCap: TLabel;
    edtHostName: TInlineEdit;
    edtOS: TInlineEdit;
    edtUser: TInlineEdit;
    cbxCPU: TW11ComboBox;
    edtMem: TInlineEdit;
    cbxIP: TW11ComboBox;
    cbxMAC: TW11ComboBox;
    cbxMask: TW11ComboBox;
    cbxGateway: TW11ComboBox;
    edtListen: TInlineEdit;
    edtWebUrl: TInlineEdit;
    btnCopyAllInfo: TW11Button;
    pmInfoCopy: TPopupMenu;
    miCopyInfoItem: TMenuItem;
    miCopyInfoAll: TMenuItem;
    pmInfoUrl: TPopupMenu;
    miInfoCopyUrl: TMenuItem;
    miInfoOpenUrl: TMenuItem;
    miInfoSep1: TMenuItem;
    miInfoDirs: TMenuItem;
    miInfoDirDesktop: TMenuItem;
    miInfoDirDocs: TMenuItem;
    miInfoDirDownloads: TMenuItem;
    miInfoDirApp: TMenuItem;
    miInfoDirSave: TMenuItem;
    miInfoDirLog: TMenuItem;
    miInfoDirShare: TMenuItem;
    procedure lblIPCapDblClick(Sender: TObject);
    procedure edtInfoMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure edtInfoClick(Sender: TObject);
    procedure cbxInfoKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtWebUrlLabelContext(Sender: TObject; X, Y: Integer);
    procedure btnCopyAllInfoClick(Sender: TObject);
    procedure miCopyInfoItemClick(Sender: TObject);
    procedure miCopyInfoAllClick(Sender: TObject);
    procedure miInfoCopyUrlClick(Sender: TObject);
    procedure miInfoOpenUrlClick(Sender: TObject);
    procedure miInfoCommonDirClick(Sender: TObject);
  private
    FOnToast: TInfoToastEvent;
    procedure FillInfoCombo(C: TW11ComboBox; const MultiLine: string);
    function ComboAllItems(C: TW11ComboBox): string;
    procedure SetInfoPairHint(ALbl: TLabel; ACtl: TControl;
      const ATitle, ADesc, AValue: string);
    procedure DoToast(const AMsg: string; AKind: TStToastKind = tkInfo);
  public
    procedure RefreshMachineInfo(const ATcpPortText, AWebPortText: string;
      out APrimaryIP: string);
    procedure UpdateInfoHints;
    property OnToast: TInfoToastEvent read FOnToast write FOnToast;
  end;

implementation

{$R *.dfm}

procedure TFrameInfo.DoToast(const AMsg: string; AKind: TStToastKind);
begin
  if Assigned(FOnToast) then
    FOnToast(AMsg, AKind);
end;

{ 把以 #13#10 分隔的多行文本填入只读下拉框：每项占一行，默认选第一项，
  用户下拉即可查看全部网卡 / 全部处理器；csDropDownList 不可输入、不可修改。 }
procedure TFrameInfo.FillInfoCombo(C: TW11ComboBox; const MultiLine: string);
var
  SL: TStringList;
  I: Integer;
begin
  SL := TStringList.Create;
  try
    SL.Text := MultiLine;
    C.Items.BeginUpdate;
    try
      C.Items.Clear;
      for I := 0 to SL.Count - 1 do
        if Trim(SL[I]) <> '' then
          C.Items.Add(SL[I]);
      if C.Items.Count > 0 then
        C.ItemIndex := 0;
    finally
      C.Items.EndUpdate;
    end;
  finally
    SL.Free;
  end;
end;

procedure TFrameInfo.RefreshMachineInfo(const ATcpPortText, AWebPortText: string;
  out APrimaryIP: string);
var
  M: TMachineInfo;
  P: Integer;
  WebPort, FirstIP: string;
begin
  M := GetMachineInfo;
  APrimaryIP := M.PrimaryIP;
  edtHostName.Text := M.HostName;
  FillInfoCombo(cbxIP, M.IPs);
  FillInfoCombo(cbxMAC, M.MACs);
  FillInfoCombo(cbxMask, M.Masks);
  FillInfoCombo(cbxGateway, M.Gateways);
  edtOS.Text := M.OSVersion;
  FillInfoCombo(cbxCPU, M.CPU);
  edtMem.Text := M.TotalMem;
  edtUser.Text := M.UserName;

  // 监听端口：取当前设置值（未启动也显示配置值）
  P := StrToIntDef(Trim(ATcpPortText), 7878);
  WebPort := Trim(AWebPortText);
  if WebPort = '' then WebPort := '8090';
  edtListen.Text := Format('TCP %d（接收服务）  /  HTTP %s（网页端）', [P, WebPort]);

  // 网页地址：使用采集单元给出的首选 IP（多网卡时不再拼接成非法 URL）
  FirstIP := M.PrimaryIP;
  if (FirstIP = '') or (Pos('127.0.0.1', FirstIP) = 1) then
    FirstIP := '127.0.0.1';
  edtWebUrl.Text := Format('http://%s:%s', [FirstIP, WebPort]);
  UpdateInfoHints; // Hint 随当前值实时更新（标题/功能说明/当前值/全部项）
end;

procedure TFrameInfo.edtInfoMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  edtInfoClick(Sender);
end;

procedure TFrameInfo.edtInfoClick(Sender: TObject);
begin
  // 信息展示框：单击进入编辑态并全选文本，方便用户自行 Ctrl+C；绝不自动写剪贴板。
  if Sender is TInlineEdit then
  begin
    TInlineEdit(Sender).BeginEdit;
    TInlineEdit(Sender).SelectAll;
  end;
end;

{ 只读信息下拉框：TComboBox 无 ReadOnly 属性，采用设计期原生 csDropDown 样式，
  用 OnKeyDown 拦掉键入/粘贴，保留方向键、Alt+Down、Ctrl+A、Ctrl+C 与右键菜单。 }
procedure TFrameInfo.cbxInfoKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key in [VK_LEFT, VK_RIGHT, VK_HOME, VK_END, VK_UP, VK_DOWN,
             VK_PRIOR, VK_NEXT, VK_TAB, VK_RETURN, VK_ESCAPE] then
    Exit;
  if ssCtrl in Shift then
  begin
    if Key in [Ord('A'), Ord('C'), Ord('F')] then
      Exit;
    Key := 0;   // 屏蔽 Ctrl+V / Ctrl+X / Ctrl+Z 等改动文本的组合键
    Exit;
  end;
  if ssAlt in Shift then
    Exit;      // Alt+Down / Alt+Up 保留，用于展开原生下拉列表
  Key := 0;    // 普通字符一律不进入编辑区
end;

{ 把只读下拉框的全部项用 " / " 连接成一行，供"复制全部"使用（不遗漏任何网卡） }
function TFrameInfo.ComboAllItems(C: TW11ComboBox): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to C.Items.Count - 1 do
  begin
    if I > 0 then Result := Result + ' / ';
    Result := Result + C.Items[I];
  end;
end;

{ 把标题/功能说明/当前值写成一个多行 Hint，标签与值框共用，鼠标悬停即见。 }
procedure TFrameInfo.SetInfoPairHint(ALbl: TLabel; ACtl: TControl;
  const ATitle, ADesc, AValue: string);
var
  H: string;
begin
  H := ATitle + sLineBreak + '功能：' + ADesc + sLineBreak + AValue;
  ALbl.Hint := H;
  ALbl.ShowHint := True;
  ACtl.Hint := H;
  ACtl.ShowHint := True;
end;

{ 本机信息区：11 项全部刷新 Hint（含实时值与下拉列表全部项） }
procedure TFrameInfo.UpdateInfoHints;
begin
  SetInfoPairHint(lblHostNameCap, edtHostName,   '计算机名',
    '本机在网络中的标识名称，接收端可用它定位本机', '当前值：' + edtHostName.Text);
  SetInfoPairHint(lblOSCap,       edtOS,          '操作系统',
    '本机 Windows 版本、内部版本号与系统架构',     '当前值：' + edtOS.Text);
  SetInfoPairHint(lblUserCap,     edtUser,        '当前用户',
    '当前登录 Windows 的账户名称',                 '当前值：' + edtUser.Text);
  SetInfoPairHint(lblCPUCap,      cbxCPU,         '处理器',
    'CPU 型号与核心数量；同型号多核已合并，展开下拉查看全部',
    '当前项：' + cbxCPU.Text + sLineBreak + '全部处理器：' + ComboAllItems(cbxCPU));
  SetInfoPairHint(lblMemCap,      edtMem,         '物理内存',
    '本机已安装内存（RAM）总容量',                 '当前值：' + edtMem.Text);
  SetInfoPairHint(lblIPCap,       cbxIP,          '本机 IP',
    '所有活动网卡的 IPv4 地址；多网卡展开下拉查看全部。可在框内拖曳选中文本后按 Ctrl+C 复制；双击本标签只复制纯 IP',
    '当前项：' + cbxIP.Text + sLineBreak + '全部地址：' + ComboAllItems(cbxIP));
  SetInfoPairHint(lblMACCap,      cbxMAC,         'MAC 地址',
    '各网卡的物理硬件地址；多网卡展开下拉查看全部',
    '当前项：' + cbxMAC.Text + sLineBreak + '全部地址：' + ComboAllItems(cbxMAC));
  SetInfoPairHint(lblMaskCap,     cbxMask,        '子网掩码',
    '各网卡 IPv4 地址对应的子网掩码',
    '当前项：' + cbxMask.Text + sLineBreak + '全部掩码：' + ComboAllItems(cbxMask));
  SetInfoPairHint(lblGatewayCap,  cbxGateway,     '默认网关',
    '各网卡配置的默认网关地址',
    '当前项：' + cbxGateway.Text + sLineBreak + '全部网关：' + ComboAllItems(cbxGateway));
  SetInfoPairHint(lblListenCap,   edtListen,      '监听端口',
    '接收服务 TCP 端口与网页桥接 HTTP 端口',       '当前值：' + edtListen.Text);
  SetInfoPairHint(lblWebUrlCap,   edtWebUrl,      '网页地址',
    '浏览器打开此地址可访问网页端（需启用网页桥接）', '当前值：' + edtWebUrl.Text);
end;

{ 双击"本机 IP"标签：只复制纯 IP（去掉 "（网卡名）" 后缀），Toast 轻提示 }
procedure TFrameInfo.lblIPCapDblClick(Sender: TObject);
var
  V, IP: string;
  P: Integer;
begin
  if cbxIP.Items.Count = 0 then Exit;
  if cbxIP.ItemIndex < 0 then cbxIP.ItemIndex := 0;
  V := cbxIP.Items[cbxIP.ItemIndex];
  P := Pos('（', V);
  if P > 0 then
    IP := Trim(Copy(V, 1, P - 1))
  else
    IP := Trim(V);
  if IP = '' then Exit;
  Clipboard.AsText := IP;
  DoToast('已复制纯 IP：' + IP);
end;

{ 右键"复制当前项"：对来源控件执行复制 }
procedure TFrameInfo.miCopyInfoItemClick(Sender: TObject);
var
  Combo: TW11ComboBox;
  EditCtl: TInlineEdit;
begin
  if pmInfoCopy.PopupComponent is TW11ComboBox then
  begin
    Combo := TW11ComboBox(pmInfoCopy.PopupComponent);
    if Combo.Items.Count = 0 then Exit;
    if Combo.ItemIndex < 0 then Combo.ItemIndex := 0;
    Clipboard.AsText := Combo.Items[Combo.ItemIndex];
    DoToast('已复制：' + Combo.Items[Combo.ItemIndex]);
  end
  else if pmInfoCopy.PopupComponent is TInlineEdit then
  begin
    EditCtl := TInlineEdit(pmInfoCopy.PopupComponent);
    Clipboard.AsText := EditCtl.Text;
    DoToast('已复制：' + EditCtl.Text);
  end;
end;

{ 右键"复制全部项"：把下拉框所有项连接后复制 }
procedure TFrameInfo.miCopyInfoAllClick(Sender: TObject);
var
  Combo: TW11ComboBox;
begin
  if not (pmInfoCopy.PopupComponent is TW11ComboBox) then Exit;
  Combo := TW11ComboBox(pmInfoCopy.PopupComponent);
  Clipboard.AsText := ComboAllItems(Combo);
  DoToast('已复制全部项（共 ' + IntToStr(Combo.Items.Count) + ' 项）');
end;

procedure TFrameInfo.btnCopyAllInfoClick(Sender: TObject);
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Add('计算机名：' + edtHostName.Text);
    SL.Add('本机 IP：' + ComboAllItems(cbxIP));
    SL.Add('MAC 地址：' + ComboAllItems(cbxMAC));
    SL.Add('子网掩码：' + ComboAllItems(cbxMask));
    SL.Add('默认网关：' + ComboAllItems(cbxGateway));
    SL.Add('操作系统：' + edtOS.Text);
    SL.Add('处理器：' + ComboAllItems(cbxCPU));
    SL.Add('物理内存：' + edtMem.Text);
    SL.Add('当前用户：' + edtUser.Text);
    SL.Add('监听端口：' + edtListen.Text);
    SL.Add('网页地址：' + edtWebUrl.Text);
    Clipboard.AsText := SL.Text;
  finally
    SL.Free;
  end;
  DoToast('本机信息已复制到剪贴板。');
end;

procedure TFrameInfo.edtWebUrlLabelContext(Sender: TObject; X, Y: Integer);
var
  P: TPoint;
begin
  if pmInfoUrl = nil then Exit;
  P := edtWebUrl.ClientToScreen(Point(X, Y));
  pmInfoUrl.Popup(P.X, P.Y);
end;

procedure TFrameInfo.miInfoCopyUrlClick(Sender: TObject);
begin
  if Trim(edtWebUrl.Text) = '' then Exit;
  Clipboard.AsText := edtWebUrl.Text;
  DoToast('已复制网页地址：' + edtWebUrl.Text, tkSuccess);
end;

procedure TFrameInfo.miInfoOpenUrlClick(Sender: TObject);
begin
  if Trim(edtWebUrl.Text) = '' then Exit;
  ShellExecute(Handle, 'open', PChar(edtWebUrl.Text), nil, nil, SW_SHOWNORMAL);
end;

procedure TFrameInfo.miInfoCommonDirClick(Sender: TObject);
var
  Dir: string;
  Tag: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  Tag := TMenuItem(Sender).Tag;
  Dir := CommonDirPath(Tag);
  if Dir = '' then
  begin
    DoToast('未能定位该常用目录。', tkWarning);
    Exit;
  end;
  if not DirectoryExists(Dir) then
  begin
    DoToast('目录不存在：' + Dir, tkWarning);
    Exit;
  end;
  Clipboard.AsText := Dir;
  DoToast('已复制常用目录：' + Dir, tkSuccess);
end;

end.
