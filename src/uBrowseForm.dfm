object frmBrowse: TfrmBrowse
  Left = 0
  Top = 0
  Width = 990
  Height = 602
  Caption = '远端共享（接收 / 上传 / 新建 / 重命名 / 删除按共享方授权）'
  Color = clBtnFace
  BorderStyle = bsNone
  Visible = False
  Font.Charset = GB2312_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  OldCreateOrder = False
  Position = poScreenCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 17
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 990
    Height = 88
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblHost: TLabel
      Left = 16
      Top = 18
      Width = 64
      Height = 17
      Caption = '共享方 IP'
    end
    object edtHost: TComboBox
      Left = 90
      Top = 12
      Width = 160
      Height = 25
      ItemHeight = 17
      TabOrder = 0
      Text = '127.0.0.1'
    end
    object lblPort: TLabel
      Left = 266
      Top = 18
      Width = 32
      Height = 17
      Caption = '端口'
    end
    object edtPort: TW11TextBox
      Left = 304
      Top = 12
      Width = 70
      Height = 25
      TabOrder = 1
      Text = '7879'
    end
    object lblPass: TLabel
      Left = 390
      Top = 18
      Width = 64
      Height = 17
      Caption = '访问口令'
    end
    object edtPass: TW11PasswordBox
      Left = 458
      Top = 12
      Width = 200
      Height = 25
      TabOrder = 2
    end
    object btnConnect: TW11Button
      Left = 848
      Top = 12
      Width = 126
      Height = 26
      Caption = '连接并浏览'
      TabOrder = 3
      OnClick = btnConnectClick
    end
    object lblSave: TLabel
      Left = 16
      Top = 56
      Width = 88
      Height = 17
      Caption = '本地保存目录'
    end
    object edtSaveDir: TInlineEdit
      Left = 112
      Top = 50
      Width = 746
      Height = 25
      TabOrder = 4
    end
    object btnPickSave: TW11Button
      Left = 870
      Top = 50
      Width = 104
      Height = 26
      Caption = '浏览...'
      TabOrder = 5
      OnClick = btnPickSaveClick
    end
  end
  object tvFiles: TTreeView
    Left = 0
    Top = 88
    Width = 990
    Height = 388
    Align = alClient
    HideSelection = False
    Indent = 20
    PopupMenu = pmBrowse
    ReadOnly = True
    RowSelect = True
    StateImages = ilChecks
    TabOrder = 1
    OnClick = tvFilesClick
    OnDblClick = tvFilesDblClick
    OnDeletion = tvFilesDeletion
    OnExpanding = tvFilesExpanding
    OnMouseDown = tvFilesMouseDown
  end
  object pnlBottom: TPanel
    Left = 0
    Top = 476
    Width = 990
    Height = 126
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblFileCap: TLabel
      Left = 16
      Top = 8
      Width = 72
      Height = 17
      Caption = '当前文件'
    end
    object pbFileProgress: TW11ProgressBar
    Anchors = [akLeft, akTop, akRight]
    Left = 92
      Top = 4
      Width = 800
      Height = 18
      Max = 1000
    end
    object lblFilePct: TLabel
    Anchors = [akTop, akRight]
    Left = 900
      Top = 4
      Width = 74
      Height = 18
      Alignment = taRightJustify
      AutoSize = False
      Caption = '0.0%'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblTotalCap: TLabel
      Left = 16
      Top = 30
      Width = 72
      Height = 17
      Caption = '总进度'
    end
    object pbProgress: TW11ProgressBar
    Anchors = [akLeft, akTop, akRight]
    Left = 92
      Top = 26
      Width = 800
      Height = 18
      Max = 1000
    end
    object lblProgressPct: TLabel
    Anchors = [akTop, akRight]
    Left = 900
      Top = 26
      Width = 74
      Height = 18
      Alignment = taRightJustify
      AutoSize = False
      Caption = '0.0%'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
    end
    object lblStatus: TLabel
    Anchors = [akLeft, akRight, akBottom]
    Left = 16
      Top = 52
      Width = 958
      Height = 34
      AutoSize = False
      Caption = '请输入共享方地址与口令，点击「连接并浏览」查看目录。'
      WordWrap = True
    end
    object btnRefresh: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 16
      Top = 90
      Width = 72
      Height = 30
      Caption = '刷新'
      TabOrder = 0
      OnClick = btnRefreshClick
    end
    object btnUpload: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 96
      Top = 90
      Width = 96
      Height = 30
      Caption = '上传文件'
      TabOrder = 1
      OnClick = btnUploadClick
    end
    object btnMkdir: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 200
      Top = 90
      Width = 96
      Height = 30
      Caption = '新建文件夹'
      TabOrder = 2
      OnClick = btnMkdirClick
    end
    object btnRename: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 304
      Top = 90
      Width = 96
      Height = 30
      Caption = '重命名'
      TabOrder = 3
      OnClick = btnRenameClick
    end
    object btnDelete: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 408
      Top = 90
      Width = 72
      Height = 30
      Caption = '删除'
      TabOrder = 4
      OnClick = btnDeleteClick
    end
    object btnStop: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 492
      Top = 90
      Width = 72
      Height = 30
      Caption = '停止'
      Enabled = False
      TabOrder = 5
      OnClick = btnStopClick
    end
    object btnDownload: TW11Button
    Anchors = [akRight, akBottom]
    Left = 760
      Top = 90
      Width = 110
      Height = 30
      Caption = '接收所选'
      TabOrder = 6
      OnClick = btnDownloadClick
    end
    object btnDisconnect: TW11Button
    Anchors = [akRight, akBottom]
    Left = 878
      Top = 90
      Width = 96
      Height = 30
      Caption = '断开连接'
      TabOrder = 7
      OnClick = btnDisconnectClick
    end
  end
  object ilChecks: TImageList
    Width = 16
    Height = 16
    Left = 664
    Top = 16
  end
  object pmBrowse: TPopupMenu
    OnPopup = PopupMenuPopup
    Left = 712
    Top = 16
    object miReceive: TMenuItem
      Caption = '接收此文件/文件夹'
      OnClick = miReceiveClick
    end
    object miDownloadChecked: TMenuItem
      Caption = '接收所选（已勾选）'
      OnClick = miDownloadCheckedClick
    end
    object miUpload: TMenuItem
      Caption = '上传文件到此处...'
      OnClick = miUploadClick
    end
    object miMkdir: TMenuItem
      Caption = '新建文件夹...'
      OnClick = miMkdirClick
    end
    object miRename: TMenuItem
      Caption = '重命名...'
      OnClick = miRenameClick
    end
    object miDelete: TMenuItem
      Caption = '删除'
      OnClick = miDeleteClick
    end
    object miSep1: TMenuItem
      Caption = '-'
    end
    object miRefresh: TMenuItem
      Caption = '刷新'
      OnClick = miRefreshClick
    end
    object miSelectAll: TMenuItem
      Caption = '全选'
      OnClick = miSelectAllClick
    end
    object miUnselectAll: TMenuItem
      Caption = '全不选'
      OnClick = miUnselectAllClick
    end
    object miExpandAll: TMenuItem
      Caption = '展开全部'
      OnClick = miExpandAllClick
    end
    object miCollapseAll: TMenuItem
      Caption = '折叠全部'
      OnClick = miCollapseAllClick
    end
    object miSep2: TMenuItem
      Caption = '-'
    end
    object miDisconnect: TMenuItem
      Caption = '断开连接'
      OnClick = miDisconnectClick
    end
  end
  object dlgUpload: TOpenDialog
    Title = '选择要上传到共享目录的文件'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Left = 760
    Top = 16
  end
end
