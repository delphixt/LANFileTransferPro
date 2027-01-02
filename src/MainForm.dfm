object FrmMain: TMainForm
  Left = 265
  Top = 120
  Width = 1016
  Height = 680
  Hint = #23616#22495#32593#25991#20214#20256#36755#24037#20855#20027#31383#21475#65307#39029#31614#20381#27425#20026#21457#36865#31471#12289#25509#25910#31471#12289#36816#34892#26085#24535#12289#36895#24230#26354#32447#12289#35774#32622#12290
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Microsoft YaHei UI'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  OnShow = FormShow
  PixelsPerInch = 96
  TextHeight = 17
  object pgcMain: TPageControl
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -12
    Font.Name = 'Microsoft YaHei UI'
    Font.Style = []
    ParentFont = False
    Left = 0
    Top = 0
    Width = 1000
    Height = 620
    Hint = #20027#21151#33021#39029#31614#65306#21457#36865#31471#12289#25509#25910#31471#12289#36816#34892#26085#24535#12289#36895#24230#26354#32447#12289#35774#32622#65288#35774#32622#22266#23450#26368#21518#65289#12290
    ActivePage = tsRecv
    Align = alClient
    TabOrder = 0
    OnChange = pgcMainChange
    object tsSend: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #21457#36865#31471#65306#36873#25321#30446#26631#12289#28155#21152#25991#20214'/'#25991#20214#22841#12289#26597#30475#21457#36865#26641#19982#36827#24230#12290
      Caption = #21457#36865#31471
      object pnlSendTop: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 0
        Width = 992
        Height = 76
        Hint = #21457#36865#30446#26631#19982#21152#23494#35774#32622#21306#12290
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblTarget: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 12
          Top = 12
          Width = 104
          Height = 17
          Hint = #30446#26631#25509#25910#31471#65306#36755#20837#25110#36873#25321#23545#26041' IP/'#20027#26426#21517#12290
          Caption = #25509#25910#31471' IP/'#20027#26426#21517#65306
        end
        object lblTargetPort: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 316
          Top = 12
          Width = 36
          Height = 17
          Hint = #25509#25910#31471' TCP '#31471#21475#65292#40664#35748' 7878'#12290
          Caption = #31471#21475#65306
        end
        object lblSendHint: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 12
          Top = 46
          Width = 586
          Height = 17
          Hint = #25552#31034#65306#25302#25341#25991#20214'/'#25991#20214#22841#21040#31383#21475#21363#21487#28155#21152#65307#22833#36133#33258#21160#26029#28857#32493#20256#37325#35797#12290
          Caption = #25552#31034#65306#23558#25991#20214#25110#25991#20214#22841#25302#25341#21040#31383#21475#21363#21487#28155#21152#65307#21457#36865#22833#36133#33258#21160#26029#28857#32493#20256#37325#35797#65292#20063#21487#25163#21160#37325#35797'/'#36339#36807'/'#23548#20986#22833#36133#28165#21333#12290
        end
        object lblCryptoHint: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 424
          Top = 12
          Width = 144
          Height = 17
          Hint = #21152#23494#20256#36755#30001#35774#32622#39029#32479#19968#25511#21046#65292#21457#36865#31471#19981#20877#21333#29420#35774#32622#12290
          Caption = #21152#23494#20256#36755#30001#35774#32622#39029#32479#19968#37197#32622
        end
        object cbxTarget: TComboBox
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 128
          Top = 8
          Width = 172
          Height = 25
          ItemHeight = 17
          Hint = #36755#20837#25110#36873#25321#25509#25910#31471' IP/'#20027#26426#21517#65307#21487#20174#21382#21490#35760#24405#36873#25321#12290
          TabOrder = 0
          Text = ''
        end
        object edtTargetPort: TW11TextBox
          Left = 360
          Top = 8
          Width = 56
          Height = 25
          Hint = #25509#25910#31471' TCP '#31471#21475#21495#65307#40664#35748' 7878'#65292#38656#19982#25509#25910#31471#19968#33268#12290
          TabOrder = 1
          Text = '7878'
        end
        object btnSend: TW11Button
          Left = 700
          Top = 6
          Width = 90
          Height = 27
          Hint = #24320#22987#21457#36865#24403#21069#38431#21015#65307#21457#36865#32447#31243#19982#25509#25910#26381#21153#30456#20114#29420#31435#12290
          Caption = #24320#22987#21457#36865
          TabOrder = 2
          OnClick = btnSendClick
        end
        object btnStop: TW11Button
          Left = 800
          Top = 6
          Width = 60
          Height = 27
          Hint = #20572#27490#21457#36865#65307#24050#21457#36865#37096#20998#20445#30041#26029#28857#65292#19979#27425#21487#32493#20256#12290
          Caption = #20572#27490
          TabOrder = 3
          OnClick = btnStopClick
        end
      end
      object pnlSendBtns: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 548
        Width = 992
        Height = 40
        Hint = #21457#36865#38431#21015#25805#20316#25353#38062#21306#12290
        Align = alBottom
        BevelOuter = bvNone
        TabOrder = 1
        object btnAddFiles: TW11Button
          Left = 8
          Top = 7
          Width = 80
          Height = 26
          Hint = #28155#21152#19968#20010#25110#22810#20010#25991#20214#21040#21457#36865#38431#21015#12290
          Caption = #28155#21152#25991#20214
          TabOrder = 0
          OnClick = btnAddFilesClick
        end
        object btnAddFolder: TW11Button
          Left = 96
          Top = 7
          Width = 90
          Height = 26
          Hint = #28155#21152#25972#20010#25991#20214#22841#65288#21547#31354#23376#25991#20214#22841#65289#21040#21457#36865#38431#21015#12290
          Caption = #28155#21152#25991#20214#22841
          TabOrder = 1
          OnClick = btnAddFolderClick
        end
        object btnRemoveSelected: TW11Button
          Left = 194
          Top = 7
          Width = 80
          Height = 26
          Hint = #20174#21457#36865#38431#21015#31227#38500#36873#20013#30340#25991#20214'/'#25991#20214#22841#33410#28857#12290
          Caption = #31227#38500#36873#20013
          TabOrder = 2
          OnClick = btnRemoveSelectedClick
        end
        object btnClearAll: TW11Button
          Left = 282
          Top = 7
          Width = 80
          Height = 26
          Hint = #28165#31354#21457#36865#38431#21015#65288#19981#21024#38500#30913#30424#25991#20214#65289#12290
          Caption = #28165#31354#21015#34920
          TabOrder = 3
          OnClick = btnClearAllClick
        end
        object btnRetryFail: TW11Button
          Left = 370
          Top = 7
          Width = 90
          Height = 26
          Hint = #25226#25152#26377#22833#36133#39033#37325#26032#21152#20837#21457#36865#38431#21015#24182#37325#35797#12290
          Caption = #37325#35797#22833#36133#39033
          TabOrder = 4
          OnClick = btnRetryFailClick
        end
        object btnSkipFail: TW11Button
          Left = 468
          Top = 7
          Width = 90
          Height = 26
          Hint = #25226#22833#36133#39033#26631#35760#20026#36339#36807#65292#19981#20877#37325#35797#12290
          Caption = #36339#36807#22833#36133#39033
          TabOrder = 5
          OnClick = btnSkipFailClick
        end
        object btnExportFailed: TW11Button
          Left = 566
          Top = 7
          Width = 100
          Height = 26
          Hint = #25226#22833#36133#28165#21333#23548#20986#20026' CSV '#25991#20214#12290
          Caption = #23548#20986#22833#36133#28165#21333
          TabOrder = 6
          OnClick = btnExportFailedClick
        end
        object pgbSend: TW11ProgressBar
          Left = 680
          Top = 6
          Width = 252
          Height = 18
          Max = 1000
        end
        object lblSendPct: TLabel
          Left = 938
          Top = 6
          Width = 48
          Height = 18
          AutoSize = False
          Caption = '0.0%'
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
        end
      end
      object pnlSendBody: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 76
        Width = 992
        Height = 472
        Hint = #21457#36865#30446#24405#26641#21306#22495#12290
        Align = alClient
        BevelOuter = bvNone
        TabOrder = 2
        object lblSendCols: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 0
          Width = 992
          Height = 17
          Hint = #21457#36865#26641#21015#35828#26126#65306#25991#20214#21517#12289#22823#23567#12289#29366#24577#12289#36827#24230'/'#36895#24230#12290
          Align = alTop
          Caption = #21457#36865#38431#21015#65306#25353#21407#25991#20214#22841#32467#26500#20998#25903#37197#21015#65292#21452#20987#25110#28857#20987#21152#20943#21495#21487#25240#21472#23637#24320
          Layout = tlCenter
        end
        object tvSend: TTreeView
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 17
          Width = 992
          Height = 455
          Hint = #21457#36865#30446#24405#26641#65307#25991#20214#22841#21487#25240#21472#65292#25991#20214#33410#28857#26411#23614#26174#31034#36827#24230#21644#31561#24453#26657#39564#30334#20998#27604#12290
          Align = alClient
          HideSelection = False
          Indent = 20
          PopupMenu = pmSend
          ReadOnly = True
          RowSelect = True
          TabOrder = 0
          OnCollapsed = tvSendCollapsed
          OnDblClick = tvSendDblClick
          OnExpanded = tvSendExpanded
        end
      end
    end
    object tsRecv: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #25509#25910#31471#65306#26381#21153#24320#20851#12289#20445#23384#30446#24405#12289#32593#39029#31471#12289#25509#25910#21015#34920#19982#30446#24405#26641#12290
      Caption = #25509#25910#31471
      object splRecv: TSplitter
        Left = 0
        Top = 336
        Width = 992
        Height = 6
        Cursor = crVSplit
        Hint = #25509#25910#21015#34920#19982#30446#24405#26641#30340#20998#38548#26465#65307#21452#20987#21487#25240#21472'/'#24674#22797#30446#24405#26641#12290
        Align = alTop
      end
      object pnlRecvTop: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 0
        Width = 992
        Height = 120
        Hint = #25509#25910#26381#21153#19982#20445#23384#20301#32622#35774#32622#21306#12290
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblSaveDir: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 180
          Top = 12
          Width = 84
          Height = 17
          Hint = #25509#25910#25991#20214#20445#23384#30446#24405#12290
          Caption = #25509#25910#20445#23384#30446#24405#65306
        end
        object lblWebInfo: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 212
          Top = 46
          Width = 72
          Height = 17
          Hint = #26174#31034#32593#39029#31471#35775#38382#22320#22336#19982#29366#24577#12290
          Caption = #32593#39029#31471#22320#22336#65306
        end
        object chkEnableRecv: TCheckBox
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 12
          Top = 10
          Width = 160
          Height = 22
          Hint = #24320#21551'/'#20851#38381#20869#32622' TCP '#25509#25910#26381#21153#65307#21457#36865#19982#25509#25910#21487#21516#26102#36827#34892#12290
          Checked = True
          Caption = #21551#29992#25509#25910#26381#21153
          TabOrder = 0
          OnClick = chkEnableRecvClick
        end
        object btnChooseDir: TW11Button
          Left = 744
          Top = 6
          Width = 70
          Height = 26
          Hint = #36873#25321#25509#25910#25991#20214#20445#23384#30446#24405#12290
          Caption = #27983#35272'...'
          TabOrder = 2
          OnClick = btnChooseDirClick
        end
        object chkEnableWeb: TCheckBox
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 12
          Top = 44
          Width = 190
          Height = 22
          Hint = #24320#21551'/'#20851#38381#27983#35272#22120#32593#39029#19978#20256'/'#19979#36733#26381#21153#12290
          Caption = #21551#29992#32593#39029#31471#65288#27983#35272#22120#65289
          TabOrder = 3
          OnClick = chkEnableWebClick
        end
        object pgbRecv: TW11ProgressBar
          Left = 12
          Top = 69
          Width = 912
          Height = 18
          Max = 1000
        end
        object lblRecvPct: TLabel
          Left = 930
          Top = 69
          Width = 54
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
        object lblDupHint: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = 2833024
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = [fsBold]
          ParentFont = False
          Left = 12
          Top = 90
          Width = 968
          Height = 42
          AutoSize = False
          Caption = #12304#37325#21517#22788#29702#12305#21516#21517#21516#20869#23481#65306#33258#21160#36339#36807#37325#20256#65292#20445#30041#21407#25991#20214#65307#21516#21517#19981#21516#20869#23481#65306#33258#21160#21478#23384#20026#12300#21517#31216' (1).'#25193#23637#21517#12301#65292#21407#25991#20214#32477#19981#35206#30422#12290
          WordWrap = True
        end
        object inlndtSaveDir: TInlineEdit
          Left = 272
          Top = 8
          Width = 456
          Height = 24
          Hint = #25509#25910#25991#20214#20445#23384#26681#30446#24405#65307#30456#23545#36335#24452#20250#20445#30041#21457#36865#31471#30446#24405#32467#26500#12290
          TabOrder = 6
          TabStop = True
          OnLabelContext = inlndtSaveDirLabelContext
        end
      end
      object lvRecv: TListView
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 120
        Width = 992
        Height = 196
        Hint = #25509#25910#20250#35805#21015#34920#65307#29366#24577#21015#26174#31034#25509#25910#20013'/'#26657#39564#20013#30334#20998#27604'/'#24050#20013#26029'/'#23436#25104#12290
        Align = alTop
        Columns = <
          item
            Caption = #20250#35805
            Width = 110
          end
          item
            Caption = #23545#31471#22320#22336
            Width = 120
          end
          item
            Caption = #24403#21069#25991#20214
            Width = 250
          end
          item
            Caption = #36895#24230
            Width = 90
          end
          item
            Caption = #36827#24230
            Width = 150
          end
          item
            Caption = #29366#24577
            Width = 250
          end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        PopupMenu = pmRecv
        TabOrder = 1
        ViewStyle = vsReport
        OnSelectItem = lvRecvSelectItem
      end
      object pnlRecvTree: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 322
        Width = 992
        Height = 266
        Hint = #25509#25910#30446#24405#26641#23481#22120#12290
        Align = alClient
        BevelOuter = bvNone
        TabOrder = 2
        object lblRecvTree: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 0
          Width = 992
          Height = 17
          Hint = #25509#25910#30446#24405#26641#26631#39064#12290
          Align = alTop
          Caption = #25509#25910#30446#24405#32467#26500#65288#19982#21457#36865#31471#19968#33268#65292#36873#20013#19978#26041#20250#35805#21487#20999#25442#65307#21491#38190#21487#25171#24320'/'#31227#38500#65289
          Layout = tlCenter
        end
        object tvRecv: TTreeView
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 17
          Width = 992
          Height = 249
          Hint = #25509#25910#30446#24405#26641#65307#26174#31034#19982#21457#36865#31471#19968#33268#30340#30446#24405#32467#26500#21644#27599#20010#26465#30446#30340#29366#24577#12290
          Align = alClient
          HideSelection = False
          Indent = 20
          PopupMenu = pmRecv
          ReadOnly = True
          RowSelect = True
          TabOrder = 0
          OnDblClick = tvRecvDblClick
        end
      end
    end
    object tsShare: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #36828#31471#20849#20139#65306#25509#25910#31471#36830#25509#20849#20139#26041#21518#27983#35272#30446#24405#12289#21246#36873#24182#25509#25910#25991#20214#65288#19978#20256'/'#26032#24314'/'#21024#38500#25353#20849#20139#26041#25480#26435#65289#65292#20250#35805#27963#21160#35814#32454#35760#24405#22312#36816#34892#26085#24535#12290
      Caption = #36828#31471#20849#20139
      object FrameShareBrowse: TFrameShareBrowse
        Left = 0
        Top = 0
        Width = 992
        Height = 598
        Align = alClient
        Color = clBtnFace
        ParentColor = False
        TabOrder = 0
      end
    end
    object tsLog: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #36816#34892#26085#24535#65306#25353#34892#26174#31034#20256#36755#12289#26657#39564#12289#38169#35823#31561#32467#26500#21270#26085#24535#12290
      Caption = #36816#34892#26085#24535
      object pnlLogTop: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 0
        Width = 992
        Height = 40
        Hint = #26085#24535#25805#20316#21306#12290
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblLogHint: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 130
          Top = 12
          Width = 604
          Height = 17
          Hint = #26085#24535#25552#31034#65306#21487#21491#38190#22797#21046#21333#34892#25110#20840#37096#65307#26085#24535#21516#26102#20889#20837' CSV'#12290
          Caption = #35814#32454#26085#24535#65288'15 '#21015#65292#19982' CSV '#21516#27493#65289#65306#26368#26032#35760#24405#32622#39030#24182#23454#26102#21047#26032#65307#25903#25345#21491#38190#22797#21046#21333#34892#25110#20840#37096#12290
        end
        object btnOpenLogDir2: TW11Button
          Left = 8
          Top = 7
          Width = 110
          Height = 26
          Hint = #25171#24320#26085#24535#25991#20214#25152#22312#30446#24405#12290
          Caption = #25171#24320#26085#24535#30446#24405
          TabOrder = 0
          OnClick = btnOpenLogDir2Click
        end
      end
      object lvLog: TListView
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 40
        Width = 992
        Height = 548
        Hint = #36816#34892#26085#24535#21015#34920#65307#25903#25345#21491#38190#22797#21046#12290
        Align = alClient
        Columns = <
          item
            Caption = #26102#38388
            Width = 100
          end
          item
            Caption = #32423#21035
            Width = 48
          end
          item
            Caption = #21327#35758
            Width = 80
          end
          item
            Caption = #20107#20214
            Width = 95
          end
          item
            Caption = #20250#35805
            Width = 120
          end
          item
            Caption = #21152#23494
            Width = 44
          end
          item
            Caption = #25991#20214'/'#25991#20214#22841
            Width = 180
          end
          item
            Caption = #22823#23567
            Width = 80
          end
          item
            Caption = #36827#24230
            Width = 70
          end
          item
            Caption = #36895#24230
            Width = 85
          end
          item
            Caption = #32467#26524
            Width = 95
          end
          item
            Caption = 'SHA-256'
            Width = 130
          end
          item
            Caption = #26381#21153#31471#36335#24452
            Width = 180
          end
          item
            Caption = #23458#25143#31471#36335#24452
            Width = 180
          end
          item
            Caption = #35814#24773
            Width = 360
          end>
        GridLines = True
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        PopupMenu = pmLog
        TabOrder = 1
        ViewStyle = vsReport
      end
    end
    object tsChart: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #36895#24230#26354#32447#65306#40664#35748#20851#38381#65292#28857#20987#8220#24320#22987#23454#26102#26354#32447#8221#21518#25165#37319#26679#12290
      Caption = #36895#24230#26354#32447
      object imgChart: TImage
        Left = 0
        Top = 40
        Width = 992
        Height = 548
        Align = alClient
      end
      object pbChart: TPaintBox
        Left = 0
        Top = 40
        Width = 992
        Height = 548
        Hint = #21457#36865'/'#25509#25910#36895#24230#26354#32447#30011#24067#65307#40664#35748#19981#37319#26679#12290
        Align = alClient
        Visible = False
        OnPaint = pbChartPaint
      end
      object pnlChartTop: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 0
        Width = 992
        Height = 40
        Hint = #36895#24230#26354#32447#25805#20316#21306#12290
        Align = alTop
        BevelOuter = bvNone
        TabOrder = 0
        object lblChartHint: TLabel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 148
          Top = 12
          Width = 543
          Height = 17
          Hint = #26354#32447#35828#26126#65306#21457#36865'/'#25509#25910#21452#33394#65292#27178#36724#26368#36817' 60 '#31186#12290
          Caption = #32418#33394'='#21457#36865#36895#24230#65292#34013#33394'='#25509#25910#36895#24230#65307#32437#36724' MB/s'#65292#37319#26679#25345#32493#21040#28857#20987#8220#20572#27490#23454#26102#26354#32447#8221#65292#20999#25442#39029#31614#20063#32487#32493#35760#24405
        end
        object btnShowChart: TW11Button
          Left = 8
          Top = 7
          Width = 130
          Height = 26
          Hint = #24320#22987'/'#20572#27490#23454#26102#26354#32447#65307#40664#35748#20851#38381#20197#33410#30465#36164#28304#65292#20999#25442#39029#31614#20063#32487#32493#37319#26679#12290
          Caption = #26174#31034#23454#26102#26354#32447
          TabOrder = 0
          OnClick = btnShowChartClick
        end
      end
    end
    object tsSettings: TTabSheet
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Microsoft YaHei UI'
      Font.Style = []
      ParentFont = False
      Hint = #35774#32622#39029#65288#22266#23450#25918#22312#26368#21518#65289#65306#32593#32476#31471#21475#12289#20256#36755#21442#25968#12289#23433#20840#12289#24102#23485#38480#21046#12289#20851#20110#12290
      Caption = #35774#32622
      object splSettings: TSplitter
        Left = 200
        Top = 0
        Width = 5
        Height = 588
      end
      object pnlSettingsNav: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 0
        Top = 0
        Width = 200
        Height = 588
        Align = alLeft
        BevelOuter = bvNone
        TabOrder = 1
        object tvSettings: TTreeView
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 2
          Top = 5
          Width = 196
          Height = 583
          Anchors = [akLeft, akTop, akRight, akBottom]
          Indent = 19
          ReadOnly = True
          TabOrder = 0
          OnChange = tvSettingsChange
        end
      end
      object pnlSettingsHost: TPanel
        Font.Charset = DEFAULT_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Microsoft YaHei UI'
        Font.Style = []
        ParentFont = False
        Left = 205
        Top = 0
        Width = 787
        Height = 588
        Align = alClient
        BevelOuter = bvNone
        TabOrder = 2
        object pnlSettingsBottom: TPanel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 553
          Width = 787
          Height = 46
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 0
          object btnSaveSettings: TW11Button
            Left = 96
            Top = 8
            Width = 120
            Height = 30
            Hint = #20445#23384#24403#21069#35774#32622#21040#37197#32622#25991#20214#12290
            Caption = #20445#23384#35774#32622#24182#29983#25928
            TabOrder = 0
            OnClick = btnSaveSettingsClick
          end
          object btnExitApp: TW11Button
            Left = 224
            Top = 8
            Width = 120
            Height = 30
            Hint = #36864#20986#31243#24207#65307#33509#26377#20219#21153#36816#34892#20250#20808#30830#35748#12290
            Caption = #36864#20986#31243#24207
            TabOrder = 1
            OnClick = btnExitAppClick
          end
        end
        object pnlSettingsPage: TPanel
          Font.Charset = DEFAULT_CHARSET
          Font.Color = clWindowText
          Font.Height = -12
          Font.Name = 'Microsoft YaHei UI'
          Font.Style = []
          ParentFont = False
          Left = 0
          Top = 0
          Width = 787
          Height = 553
          Align = alClient
          BevelOuter = bvNone
          TabOrder = 1
          object FFrameNet: TFrameNet
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameBandwidth: TFrameBandwidth
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameSecurity: TFrameSecurity
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameUi: TFrameUi
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameShare: TFrameShare
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameInfo: TFrameInfo
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
          object FFrameAbout: TFrameAbout
            Left = 0
            Top = 0
            Width = 787
            Height = 553
            Align = alClient
            Color = clBtnFace
            ParentColor = False
            Visible = False
          end
        end
      end
    end
  end
  object sbMain: TW11StatusBar
    Left = 0
    Top = 620
    Width = 1000
    Height = 21
    Hint = #29366#24577#26639#65306#24038#20391#29366#24577#12289#21457#36865#36895#24230#12289#25509#25910#36895#24230#12289#24635#36827#24230#12289#25509#25910#26381#21153#12289#32593#39029#31471#12290
    ParentShowHint = False
    ShowHint = True
    Panels = <
      item
        Width = 210
      end
      item
        Width = 140
      end
      item
        Width = 140
      end
      item
        Width = 280
      end
      item
        Width = 135
      end
      item
        Width = 135
      end>
  end
  object mmMain: TMainMenu
    Left = 680
    Top = 8
    object miFile: TMenuItem
      Caption = #25991#20214'(&F)'
      object miExit: TMenuItem
        Caption = #36864#20986'(&X)'
        OnClick = miExitClick
      end
    end
    object miTools: TMenuItem
      Caption = #24037#20855'(&T)'
      object miOpenSaveDir: TMenuItem
        Caption = #25171#24320#25509#25910#20445#23384#30446#24405
        OnClick = miOpenSaveDirClick
      end
      object miOpenLogDir: TMenuItem
        Caption = #25171#24320#26085#24535#30446#24405
        OnClick = miOpenLogDirClick
      end
      object miShareSettings: TMenuItem
        Caption = #21482#35835#20849#20139#35774#32622'(&S)'
        OnClick = miShareSettingsClick
      end
      object miBrowseShare: TMenuItem
        Caption = #27983#35272#36828#31471#20849#20139'(&B)'
        OnClick = miBrowseShareClick
      end
    end
    object miHelpMenu: TMenuItem
      Caption = #24110#21161'(&H)'
      object miHelpDoc: TMenuItem
        Caption = #24110#21161#25991#26723
        OnClick = miHelpDocClick
      end
    end
  end
  object pmSend: TPopupMenu
    OnPopup = pmSendPopup
    Left = 960
    Top = 8
    object miSendOpen: TMenuItem
      Caption = #25171#24320
      OnClick = miSendOpenClick
    end
    object miSendOpenDir: TMenuItem
      Caption = #25171#24320#30446#24405
      OnClick = miSendOpenDirClick
    end
    object miSendSep: TMenuItem
      Caption = '-'
    end
    object miSendRemove: TMenuItem
      Caption = #31227#38500
      OnClick = miSendRemoveClick
    end
    object miSendClear: TMenuItem
      Caption = #28165#31354
      OnClick = miSendClearClick
    end
  end
  object pmRecv: TPopupMenu
    OnPopup = pmRecvPopup
    Left = 960
    Top = 40
    object miRecvOpen: TMenuItem
      Caption = #25171#24320
      OnClick = miRecvOpenClick
    end
    object miRecvOpenDir: TMenuItem
      Caption = #25171#24320#30446#24405
      OnClick = miRecvOpenDirClick
    end
    object miRecvSep: TMenuItem
      Caption = '-'
    end
    object miRecvRemove: TMenuItem
      Caption = #31227#38500
      OnClick = miRecvRemoveClick
    end
    object miRecvClear: TMenuItem
      Caption = #28165#31354
      OnClick = miRecvClearClick
    end
  end
  object pmLog: TPopupMenu
    Left = 960
    Top = 72
    object miLogCopyRow: TMenuItem
      Caption = #22797#21046#36873#20013#34892
      OnClick = miLogCopyRowClick
    end
    object miLogCopyAll: TMenuItem
      Caption = #22797#21046#20840#37096#26085#24535
      OnClick = miLogCopyAllClick
    end
  end
  object tmrChart: TTimer
    Interval = 500
    OnTimer = tmrChartTimer
    Left = 888
    Top = 72
  end
  object tmrRefresh: TTimer
    Interval = 100
    OnTimer = tmrRefreshTimer
    Left = 920
    Top = 8
  end
  object tcpReceiver: TIdTCPServer
    Bindings = <>
    UseNagle = False
    DefaultPort = 0
    OnExecute = tcpReceiverExecute
    Left = 880
    Top = 8
  end
  object tcpShare: TIdTCPServer
    Bindings = <>
    UseNagle = False
    DefaultPort = 7879
    OnExecute = tcpShareExecute
    Left = 920
    Top = 8
  end
  object httpWeb: TIdHTTPServer
    Bindings = <>
    UseNagle = False
    OnCommandGet = httpWebCommandGet
    Left = 840
    Top = 8
  end
  object dlgOpenFiles: TOpenDialog
    Filter = #25152#26377#25991#20214'|*.*'
    Options = [ofHideReadOnly, ofAllowMultiSelect, ofFileMustExist]
    Left = 800
    Top = 8
  end
  object w11Win: TW11Window
    Corners = wcRound
  end
  object dlgSaveCsv: TSaveDialog
    DefaultExt = 'csv'
    Filter = 'CSV '#25991#20214'|*.csv'
    Left = 720
    Top = 8
  end
  object pmSaveDir: TPopupMenu
    Left = 888
    Top = 48
    object miSaveDirBrowse: TMenuItem
      Caption = #27983#35272#36873#25321#30446#24405'...'
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirSep: TMenuItem
      Caption = '-'
    end
    object miSaveDirDesktop: TMenuItem
      Caption = #26700#38754
      Tag = 1
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirDocs: TMenuItem
      Caption = #25105#30340#25991#26723
      Tag = 2
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirDownloads: TMenuItem
      Caption = #19979#36733
      Tag = 3
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirApp: TMenuItem
      Caption = #31243#24207#30446#24405
      Tag = 4
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirSave: TMenuItem
      Caption = #25509#25910#20445#23384#30446#24405
      Tag = 5
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirLog: TMenuItem
      Caption = #26085#24535#30446#24405
      Tag = 6
      OnClick = miSaveDirCommonClick
    end
    object miSaveDirShare: TMenuItem
      Caption = #20849#20139#30446#24405
      Tag = 7
      OnClick = miSaveDirCommonClick
    end
  end
  object StToast: TStToast
    Position = tpActiveCenterBottom
    Duration = 4000
    MaxCount = 4
    ShowIcon = True
    ShowCloseButton = True
    ClickToClose = True
    PauseOnHover = True
  end
end
