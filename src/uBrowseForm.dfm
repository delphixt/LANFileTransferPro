object frmBrowse: TfrmBrowse
  Left = 0
  Top = 0
  Width = 990
  Height = 602
  Caption = '远端共享（接收 / 上传 / 新建 / 重命名 / 删除按共享方授权）'
  Color = clBtnFace
  BorderStyle = bsNone
  Font.Charset = GB2312_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  OldCreateOrder = False
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 17
  object lblHost: TLabel
    Left = 16
    Top = 18
    Width = 64
    Height = 17
    Anchors = [akLeft, akTop]
    Caption = '共享方 IP'
  end
  object edtHost: TComboBox
    Left = 90
    Top = 14
    Width = 160
    Height = 21
    Anchors = [akLeft, akTop]
    ItemHeight = 13
    TabOrder = 0
    Text = '127.0.0.1'
  end
  object lblPort: TLabel
    Left = 266
    Top = 18
    Width = 32
    Height = 17
    Anchors = [akLeft, akTop]
    Caption = '端口'
  end
  object edtPort: TEdit
    Left = 304
    Top = 14
    Width = 70
    Height = 23
    Anchors = [akLeft, akTop]
    TabOrder = 1
    Text = '7879'
  end
  object lblPass: TLabel
    Left = 390
    Top = 18
    Width = 64
    Height = 17
    Anchors = [akLeft, akTop]
    Caption = '访问口令'
  end
  object edtPass: TEdit
    Left = 458
    Top = 14
    Width = 200
    Height = 23
    Anchors = [akLeft, akTop]
    PasswordChar = '*'
    TabOrder = 2
  end
  object btnConnect: TButton
    Left = 848
    Top = 14
    Width = 126
    Height = 26
    Anchors = [akTop, akRight]
    Caption = '连接并浏览'
    TabOrder = 3
    OnClick = btnConnectClick
  end
  object lblSave: TLabel
    Left = 16
    Top = 56
    Width = 88
    Height = 17
    Anchors = [akLeft, akTop]
    Caption = '本地保存目录'
  end
  object edtSaveDir: TEdit
    Left = 112
    Top = 52
    Width = 746
    Height = 23
    Anchors = [akLeft, akTop, akRight]
    TabOrder = 4
  end
  object btnPickSave: TButton
    Left = 870
    Top = 52
    Width = 104
    Height = 26
    Anchors = [akTop, akRight]
    Caption = '浏览...'
    TabOrder = 5
    OnClick = btnPickSaveClick
  end
  object tvFiles: TTreeView
    Left = 16
    Top = 88
    Width = 958
    Height = 390
    Anchors = [akLeft, akTop, akRight, akBottom]
    HideSelection = False
    Indent = 20
    PopupMenu = pmBrowse
    ReadOnly = True
    RowSelect = True
    StateImages = ilChecks
    TabOrder = 6
    OnClick = tvFilesClick
    OnDblClick = tvFilesDblClick
    OnDeletion = tvFilesDeletion
    OnExpanding = tvFilesExpanding
    OnMouseDown = tvFilesMouseDown
  end
  object pbProgress: TW11ProgressBar
    Left = 16
    Top = 486
    Width = 898
    Height = 18
    Anchors = [akLeft, akTop, akRight]
    Max = 1000
  end
  object lblProgressPct: TLabel
    Left = 922
    Top = 486
    Width = 52
    Height = 18
    Anchors = [akTop, akRight]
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
    Left = 16
    Top = 510
    Width = 958
    Height = 36
    Anchors = [akLeft, akRight, akBottom]
    AutoSize = False
    Caption = '请输入共享方地址与口令，点击「连接并浏览」查看目录。'
    WordWrap = True
  end
  object btnRefresh: TButton
    Left = 16
    Top = 556
    Width = 72
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '刷新'
    TabOrder = 8
    OnClick = btnRefreshClick
  end
  object btnUpload: TButton
    Left = 96
    Top = 556
    Width = 96
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '上传文件'
    TabOrder = 9
    OnClick = btnUploadClick
  end
  object btnMkdir: TButton
    Left = 200
    Top = 556
    Width = 96
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '新建文件夹'
    TabOrder = 10
    OnClick = btnMkdirClick
  end
  object btnRename: TButton
    Left = 304
    Top = 556
    Width = 96
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '重命名'
    TabOrder = 11
    OnClick = btnRenameClick
  end
  object btnDelete: TButton
    Left = 408
    Top = 556
    Width = 72
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '删除'
    TabOrder = 12
    OnClick = btnDeleteClick
  end
  object btnStop: TButton
    Left = 492
    Top = 556
    Width = 72
    Height = 30
    Anchors = [akLeft, akBottom]
    Caption = '停止'
    Enabled = False
    TabOrder = 13
    OnClick = btnStopClick
  end
  object btnDownload: TButton
    Left = 760
    Top = 556
    Width = 110
    Height = 30
    Anchors = [akRight, akBottom]
    Caption = '接收所选'
    TabOrder = 14
    OnClick = btnDownloadClick
  end
  object btnDisconnect: TButton
    Left = 878
    Top = 556
    Width = 96
    Height = 30
    Anchors = [akRight, akBottom]
    Caption = '断开连接'
    TabOrder = 15
    OnClick = btnDisconnectClick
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
