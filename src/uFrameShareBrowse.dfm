object FrameShareBrowse: TFrameShareBrowse
  Left = 0
  Top = 0
  Width = 990
  Height = 602
  Align = alClient
  Color = clBtnFace
  ParentColor = False
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  TabOrder = 0
  object pnlTop: TPanel
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 0
    Top = 0
    Width = 990
    Height = 128
    Align = alTop
    BevelOuter = bvNone
    TabOrder = 0
    object lblHost: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 18
      Width = 64
      Height = 17
      Caption = #20849#20139#26041' IP'
    end
    object edtHost: TComboBox
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 90
      Top = 12
      Width = 160
      Height = 25
      ItemHeight = 17
      TabOrder = 0
    end
    object lblPort: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 266
      Top = 18
      Width = 32
      Height = 17
      Caption = #31471#21475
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
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 390
      Top = 18
      Width = 64
      Height = 17
      Caption = #35775#38382#21475#20196
    end
    object edtPass: TEdit
      Left = 458
      Top = 12
      Width = 200
      Height = 25
      TabOrder = 2
      BorderStyle = bsSingle
      Color = clWindow
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      PasswordChar = '*'
    end
    object btnShowPass: TW11Button
      Left = 662
      Top = 12
      Width = 54
      Height = 25
      Caption = '#26174#31034'
      TabOrder = 6
      OnClick = btnShowPassClick
    end
    object btnConnect: TW11Button
      Left = 848
      Top = 12
      Width = 126
      Height = 26
      Caption = #36830#25509#24182#27983#35272
      TabOrder = 3
      OnClick = btnConnectClick
    end
    object lblSave: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 56
      Width = 88
      Height = 17
      Caption = #26412#22320#20445#23384#30446#24405
    end
    object edtSaveDir: TInlineEdit
      Left = 112
      Top = 50
      Width = 746
      Height = 25
      PopupMenu = pmSaveDir
      TabOrder = 4
      ShowContextMenu = False
      OnChange = edtSaveDirChange
    end
    object btnPickSave: TW11Button
      Left = 870
      Top = 50
      Width = 104
      Height = 26
      Caption = #27983#35272'...'
      TabOrder = 5
      OnClick = btnPickSaveClick
    end
    object lblSaveDupHint: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = 2833024
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = [fsBold]
      ParentFont = False
      Left = 16
      Top = 84
      Width = 950
      Height = 38
      AutoSize = False
      Caption = #12304#37325#21517#22788#29702#12305#21516#21517#21516#20869#23481#65306#33258#21160#36339#36807#37325#20256#65292#20445#30041#21407#25991#20214#65307#21516#21517#19981#21516#20869#23481#65306#33258#21160#21478#23384#20026#12300#21517#31216' (1).'#25193#23637#21517#12301#65292#21407#25991#20214#32477#19981#35206#30422#12290
      WordWrap = True
    end
  end
  object tvFiles: TTreeView
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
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
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 0
    Top = 476
    Width = 990
    Height = 126
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 2
    object lblFileCap: TLabel
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 8
      Width = 72
      Height = 17
      Caption = #24403#21069#25991#20214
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
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Left = 16
      Top = 30
      Width = 72
      Height = 17
      Caption = #24635#36827#24230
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
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
    Anchors = [akLeft, akRight, akBottom]
    Left = 16
      Top = 52
      Width = 958
      Height = 34
      AutoSize = False
      Caption = #35831#36755#20837#20849#20139#26041#65288#23545#26041#30005#33041#65289#30340#23616#22495#32593' IP #19982#35775#38382#21475#20196#65292#28857#20987#12300#36830#25509#24182#27983#35272#12301#12290'
      WordWrap = True
    end
    object btnRefresh: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 16
      Top = 90
      Width = 72
      Height = 30
      Caption = #21047#26032
      TabOrder = 0
      OnClick = btnRefreshClick
    end
    object btnUpload: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 96
      Top = 90
      Width = 96
      Height = 30
      Caption = #19978#20256#25991#20214
      TabOrder = 1
      OnClick = btnUploadClick
    end
    object btnMkdir: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 200
      Top = 90
      Width = 96
      Height = 30
      Caption = #26032#24314#25991#20214#22841
      TabOrder = 2
      OnClick = btnMkdirClick
    end
    object btnRename: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 304
      Top = 90
      Width = 96
      Height = 30
      Caption = #37325#21629#21517
      TabOrder = 3
      OnClick = btnRenameClick
    end
    object btnDelete: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 408
      Top = 90
      Width = 72
      Height = 30
      Caption = #21024#38500
      TabOrder = 4
      OnClick = btnDeleteClick
    end
    object btnShareStop: TW11Button
    Anchors = [akLeft, akBottom]
    Left = 492
      Top = 90
      Width = 72
      Height = 30
      Caption = #20572#27490
      Enabled = False
      TabOrder = 5
      OnClick = btnShareStopClick
    end
    object btnDownload: TW11Button
    Anchors = [akRight, akBottom]
    Left = 760
      Top = 90
      Width = 110
      Height = 30
      Caption = #25509#25910#25152#36873
      TabOrder = 6
      OnClick = btnDownloadClick
    end
    object btnDisconnect: TW11Button
    Anchors = [akRight, akBottom]
    Left = 878
      Top = 90
      Width = 96
      Height = 30
      Caption = #26029#24320#36830#25509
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
      Caption = #25509#25910#27492#25991#20214'/#25991#20214#22841'
      OnClick = miReceiveClick
    end
    object miDownloadChecked: TMenuItem
      Caption = #25509#25910#25152#36873#65288#24050#21246#36873#65289
      OnClick = miDownloadCheckedClick
    end
    object miUpload: TMenuItem
      Caption = #19978#20256#25991#20214#21040#27492#22788'...'
      OnClick = miUploadClick
    end
    object miMkdir: TMenuItem
      Caption = #26032#24314#25991#20214#22841'...'
      OnClick = miMkdirClick
    end
    object miRename: TMenuItem
      Caption = #37325#21629#21517'...'
      OnClick = miRenameClick
    end
    object miDelete: TMenuItem
      Caption = #21024#38500
      OnClick = miDeleteClick
    end
    object miSep1: TMenuItem
      Caption = '-'
    end
    object miRefresh: TMenuItem
      Caption = #21047#26032
      OnClick = miRefreshClick
    end
    object miSelectAll: TMenuItem
      Caption = #20840#36873
      OnClick = miSelectAllClick
    end
    object miUnselectAll: TMenuItem
      Caption = #20840#19981#36873
      OnClick = miUnselectAllClick
    end
    object miExpandAll: TMenuItem
      Caption = #23637#24320#20840#37096
      OnClick = miExpandAllClick
    end
    object miCollapseAll: TMenuItem
      Caption = #25240#21472#20840#37096
      OnClick = miCollapseAllClick
    end
    object miSep2: TMenuItem
      Caption = '-'
    end
    object miDisconnect: TMenuItem
      Caption = #26029#24320#36830#25509
      OnClick = miDisconnectClick
    end
  end
  object pmSaveDir: TPopupMenu
    Left = 808
    Top = 16
    object miSaveDirBrowse: TMenuItem
      Caption = '#27983#35272#20445#23384#30446#24405...'
      Tag = 0
      OnClick = miSaveDirClick
    end
    object miSaveDirSep: TMenuItem
      Caption = '-'
    end
    object miSaveDirDesktop: TMenuItem
      Caption = '#26700#38754'
      Tag = 1
      OnClick = miSaveDirClick
    end
    object miSaveDirDocs: TMenuItem
      Caption = '#25105#30340#25991#26723'
      Tag = 2
      OnClick = miSaveDirClick
    end
    object miSaveDirDownloads: TMenuItem
      Caption = '#19979#36733'
      Tag = 3
      OnClick = miSaveDirClick
    end
    object miSaveDirApp: TMenuItem
      Caption = '#31243#24207#30446#24405'
      Tag = 4
      OnClick = miSaveDirClick
    end
    object miSaveDirSave: TMenuItem
      Caption = '#25509#25910#20445#23384#30446#24405'
      Tag = 5
      OnClick = miSaveDirClick
    end
    object miSaveDirLog: TMenuItem
      Caption = '#26085#24535#30446#24405'
      Tag = 6
      OnClick = miSaveDirClick
    end
    object miSaveDirShare: TMenuItem
      Caption = '#20849#20139#30446#24405'
      Tag = 7
      OnClick = miSaveDirClick
    end
  end
  object dlgUpload: TOpenDialog
    Title = #36873#25321#35201#19978#20256#21040#20849#20139#30446#24405#30340#25991#20214
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Left = 760
    Top = 16
  end
end
