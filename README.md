# 网驿 · 局域网高速加密传输工具 V0.18（Delphi 7 版 LANFileTransferPro）

一个**单文件、零运行时依赖**的局域网文件/文件夹传输工具：TCP 直连、AES-256-GCM 加密、断点续传、SHA-256 终验、完整保留目录结构；内置网页端与 FTP 式共享会话，支持多共享目录、重命名与递归删除。

- 版本：**V0.18**（Delphi 7 + Indy 10.6.3 + W11Components + StControls + CnPack）
- 平台：Windows 7 及以上（32 位，RTL/VCL 与第三方组件全部静态链接进单个 EXE）
- 仓库：仅包含源码与运行/编译必需的说明文档；不含配置、日志、构建产物与本机资料

---

## 主要功能

- **发送端 / 接收端**：拖入文件夹即整棵目录树（含空文件夹）；分块 64KB–32MB 可调；断点续传（`.lfpart` 暂存）；SHA-256 逐文件终验；失败重试 / 跳过 / 导出清单。
- **加密**：AES-256-GCM 认证加密 + PBKDF2-SHA256 密钥派生；两端加密开关与密码必须一致。
- **网页端**：内嵌 HTTP 桥（默认 8090），其他设备浏览器直接上传/下载。
- **共享会话**：口令认证、白名单目录（**支持多个共享目录**，`[Share] Roots` 以 `|` 分隔）、权限位（下载 / 上传 / 覆盖 / 新建 / 删除 / 重命名）。
- **远端共享页**：右键菜单（接收 / 接收所选 / 上传 / 新建文件夹 / 重命名 / 删除 / 刷新 / 全选 / 全不选 / 展开全部 / 折叠全部 / 断开）；根目录复选框三态全选；目录树与控件随窗口自适应；非空目录可递归删除（需权限）。
- **设置页**：左侧树状分支 + 右侧 Frame 页面（网络与传输 / 带宽限制 / 安全设置 / 界面与提醒 / 共享会话 / 本机信息 / 关于），底部固定保存/退出栏。
- **提示组件**：统一使用 StControls 的 `TStToast`（`tpActiveCenterBottom`，显示在当前活动窗体中下部并随窗体移动）；全部提示为中文（`CnMessageDlg` 替代 D7 英文 `MessageDlg`，`LocalizeNetError` 中文化 Indy 英文异常）。
- **控件风格**：全界面统一微软雅黑 UI `Microsoft YaHei UI / -12` 字体；W11Components（按钮/文本框/进度条/状态栏）+ VCL 原生复选框/单选框；仅「接收保存目录」与「共享本地保存目录」两处保留 `TInlineEdit`；口令框统一为原生 `TEdit` + `PasswordChar='*'` 掩码与「显示/隐藏」切换；本机信息展示框全部 `ReadOnly=True`，不能误输入。
- **日志**：15 列 UTF-8（带 BOM）CSV 日志（按天写入 `logs\transfer_YYYYMMDD.csv`）与 15 列实时日志页签同步展示（时间/级别/协议/事件/会话/加密/文件/大小/进度/速度/结果/SHA-256/服务端路径/客户端路径/详情），DATA 阶段每 10% 或每秒一条含速度与分块。

---

## 源码结构

| 路径 | 说明 |
| --- | --- |
| `LanFileTransfer.dpr` / `.ico` / `.rc` / `.res` | 主程序、图标、资源脚本（`brcc32` 生成 `.res`）与已编译资源 |
| `src/MainForm.pas/.dfm` | 主窗体：发送端 / 接收端 / 远端共享 / 运行日志 / 速度曲线 / 设置 |
| `src/uModels.pas` | 数据模型、INI 设置（多共享目录等）、线程安全共享状态 |
| `src/uSender.pas` / `uReceiver.pas` | 发送线程与接收会话（断点续传、SHA-256 终验） |
| `src/uProtocol.pas` / `uCrypto.pas` | LANTCP v1.0 帧协议；Windows CNG AES-256-GCM / PBKDF2 |
| `src/uShareSession.pas` / `uShareClient.pas` | 共享会话服务端与客户端（AUTH/LIST/RETR/STOR/MKDIR/DELE/REN） |
| `src/uFrameShareBrowse.pas/.dfm` | 远端共享浏览 Frame（设计期嵌入 `MainForm.dfm` 的 `tsShare`，三段式面板、当前文件+总进度双进度条、三态复选、停止/断连处理） |
| `src/uWebBridge.pas` | 内嵌网页端 HTTP 桥 |
| `src/uFrame*.pas/.dfm` | 设置页各分支对应的 Frame 页面（7 个，控件全部在设计期 DFM 创建，加载/保存/交互逻辑在各自 Frame 内） |
| `src/uLog.pas` / `uAddTask.pas` / `uMachineInfo.pas` / `uTaskbarProgress.pas` | 日志、后台扫描、本机信息、任务栏进度 |
| `src/compat/uD7Compat.pas` / `uD7IO.pas` / `uD7Json.pas` | Delphi 7 兼容层（Indy 10 适配、JSON、IO 包装） |

---

## 编译（Delphi 7）

1. 依赖组件源码路径需在 Delphi 7 的 Library Path（或命令行 `-U`/`-I`）中：
   - Delphi 7 自带 RTL/VCL 与 `Imports`
   - Indy 10.6.3（`Lib\D7`）
   - W11Components、StControls、CnPack（`Common` / `Crypto`）
2. 用 Delphi 7 IDE 打开 `LanFileTransfer.dpr` 直接 Build，或命令行（在工程目录执行）：

```bat
<Delphi7>\Bin\dcc32.exe -B -Q -U"src;src\compat;<Indy10>\Lib\D7;<Delphi7>\Lib;<Delphi7>\Projects\Bpl;<Delphi7>\Components\W11;<StControls>;<CnPack>\Source\Common;<CnPack>\Source\Crypto" -I"src;src\compat;<Delphi7>\Imports;<StControls>;<CnPack>\Source\Common" LanFileTransfer.dpr
```

3. 输出为工程目录下的 `LanFileTransfer.exe`，单文件静态链接，不依赖外部 BPL/DLL。
4. 源码与 DFM 为 GBK/CRLF；`LanFileTransfer.res` 由 `LanFileTransfer.rc` 经 `brcc32` 生成（含 BMP 格式多尺寸图标 + V0.18 VERSIONINFO，无 STRINGTABLE，避免 `Duplicate resource(s)` / `Internal error: LA30`）：
   ```bat
   <Delphi7>\Bin\brcc32.exe -c936 -l0804 -fo LanFileTransfer.res LanFileTransfer.rc
   ```
   图标 `LanFileTransfer.ico` 已转换为 BMP(DIB) 条目格式（Delphi 7 的 `brcc32 5.40` 不识别 PNG 压缩图标）。
   **不要在 Delphi 7 IDE 的「项目选项 → 版本信息」里重新生成 .res**，否则会覆盖本文件并重新引入重复字符串表/RLINK32 崩溃；改版本请改 `.rc` 后重新执行上述命令。

---

## 首次运行

首次运行会在 EXE 同目录生成 `LanFileTransfer.ini`、`logs\`、`Received\`；请将程序放在有写入权限的目录。默认端口：TCP 7878、网页 8090、共享 7879。首次运行若 Windows 防火墙弹窗，请允许「专用网络 / 公用网络」。

> 运行期产物（ini、日志、接收目录、断点暂存）均未纳入仓库，请勿提交含本机路径或口令的配置文件。

---

## 版本要点

- **V0.18**（共享上传速度曲线 / 页签完成提醒 / DFM 字面量 `#数字` 修复 / SHA-256 引擎可靠性）：
  - **实时速度曲线新增“共享上传”**：`uModels` 新增共享上传速率槽位（`SetShareUploadSpeedBps/ClearShareUploadSpeedBps/GetShareUploadSpeedBps`），远端共享上传与共享服务端 `STOR` 接收上传都纳入采样；曲线新增橙色第 4 条曲线、图例“■ 共享上传”、当前值“共享上传 xx”、状态栏“共享上传中：xx”；实测 harness 采样 8MB/s 正常绘制。
  - **传输完成后页签不亮修复**：`MarkTabAlert` 旧实现只处理发送/接收，`tsShare` 的 `【共享完成】` 被丢弃；现支持共享页签标记（成功/失败/提示），`pgcMainChange` 进入共享页还原标题；实测“远端共享 【共享完成】”正常点亮与还原。
  - **`#27983#35272…` 真乱码根治**：根因是 DFM 中带单引号的 `#数字` 是字面文本（非转义），`uFrameShareBrowse.dfm` 的保存目录右键菜单 8 项、显示按钮与 `uFrameShare.dfm` 的显示按钮共 12 处被引号包住；已全部解码为中文并全仓扫描确认 0 处残留，实测菜单显示“浏览保存目录/桌面/我的文档/下载/程序目录/接收保存目录/日志目录/共享目录”。
  - **SHA-256 引擎可靠性**：新增 CNG 开机已知答案自检（KAT，SHA256("abc") 标准值），失败或 `bcrypt.dll` 不可用自动回退 CnSHA2；`LFT_SHA_FORCE_CNPACK=1` 可强制回退测试；双引擎 NIST 向量与 Python hashlib 实测一致（800MB 摘要一致，耗时 CNG 4.27s vs CnSHA2 21.1s）。详细可靠性对比见开发文档 V0.18 章节。
  - **算法命名核对**：源码、界面与日志统一显示 SHA-256，本轮以原始字节与截图核对无残留笔误。
  - **版本号**：0.17→0.18，`APP_VERSION`、DPR/源码头注释、资源 VERSIONINFO、标题/关于/README 全部同步。

- **V0.17**（编译修复 / 设置持久化 / 默认关闭 / 页签残留 / 大文件校验反馈 / 日志瘦身 / 稳定性总排查）：
  - **Delphi 7 编译报错修复**：`TMainForm.tvSettingsChange` 参数改为 `(Sender: TObject; Node: TTreeNode)`，与 `tvSettings.OnChange` 一致；`dcc32 -B` 全量 0 Error。
  - **设置重启不保存**：`FormDestroy` 先 `SaveFromControls` 再 `SaveSettings`；补齐保存目录/接收服务/网页端/上次目标主机与端口的读写；两个服务复选框勾选即落盘；重启恢复退出前状态（含不点保存直接关窗）。
  - **接收服务与网页端默认关闭**：`Web.EnableWeb`、`Recv.Enabled` 缺省改为 `False`；启动按配置决定是否开服务；复选框由配置同步。实测全新目录首次启动状态栏“接收服务：关闭 网页端：关闭 共享：关闭”。
  - **页签切换残留根治**：删除 `LVS_EX_DOUBLEBUFFER`/`TVS_EX_DOUBLEBUFFER` 双缓冲设置及 helper（与主题化 `TPageControl` 的 `PaintPageAtOnce` 冲突是残留根因）；10 页循环切换截屏验证无残留。
  - **接收端说明文字裁切**：`MeasureWrappedHeight` 动态计算 `lblDupHint` 高度并联动 `pnlRecvTop`，完整显示。
  - **大文件校验实时反馈**：哈希引擎改用 Windows CNG BCrypt（约 5 倍提速，不可用回退 CnSHA2）；常规/共享/远端共享四端接入校验进度：状态栏与树节点显示“校验中 xx%（a / b）”、日志按 5%/10% 步进写 `VERIFY/校验中`、共享新增 `HASHP` 进度帧（`prog=true`，服务端 ≥64MB 每 500ms 推送）；同时修掉 `istVerifying` 被 `istSending` 覆盖与共享下载重复整文件哈希。
  - **日志瘦身方案**：分级节流（`RETRP/STORP` 1s、`SHAREP` 2s、`HASHP` 500ms、`Synchronize` 100ms、共享 `VERIFY` ≥900ms、接收端校验日志 5%、续传哈希 10%）；容量硬上限（内存环 400 条；CSV 8MB×4 片/日，超出仅保留内存环）。
  - **共享临时文件隔离**：`LIST` 与路径解析过滤上传临时文件 `*.~sharetmp.*`，避免半截上传内容被列出/下载。
  - **评审与排查记录**：本轮性能/安全隐患逐项列表、常规/共享失败原因逐字清单、稳定性影响矩阵、旧要求复核表见 `docs/开发文档.md` / `docs/修复记录.md` 的「V0.17 专项」章节。
  - **风格说明**：DFM 中未加引号的 `#27983#35272…` 是 Delphi 7 文本 DFM 对中文的标准转义；但带单引号的 `'#…'` 是字面文本（V0.18 已逐处修复并全仓扫描清零，详见 V0.18 条目与开发文档）。
  - **版本号**：0.16→0.17，`uModels.APP_VERSION = 'V0.17'`、DPR/源码头注释、资源 VERSIONINFO、关于/标题/README 全部同步。

- **V0.16**（可用性恢复 / 安全 / 资源编译专项）：
  - **未启用加密仍报“密码校验失败”**：`uSender.DoHandshake` 仅在启用加密且密码非空时才发送 `pwdhash`；`uReceiver` 仅在加密传输且带 `pwdhash` 时才比较；明文传输不再比较口令。
  - **共享口令不再混入传输密码**：`uModels.ShareKeyPassword` 只返回共享访问口令（`[Share] Password`），不再拼接 `Security.Password`；共享会话与发送端加密开关/传输密码解耦。
  - **常规发送 HELLO 风暴**：`uSender` 收到配置类拒绝后立即终止整批（`if FatalErr <> '' then Break`），不再每个文件重连握手一次。
  - **共享下载重试必败**（“期望控制帧，收到数据帧” / AES-GCM 认证失败）：`TShareClient.DisconnectCore` 在重试前断开并清理残留帧，下次重试重建会话与密钥；`uFrameShareBrowse` 批量下载单文件失败不再中断整批，结束时汇总成功/失败数。
  - **AES-GCM nonce 唯一性**：发送端每文件 nonce 基址改为会话内递增 `FFileSeq`；共享服务端 RETR 与客户端 STOR 改为会话内单调递增 4 字节序号，杜绝 4 字节随机数的生日碰撞风险。
  - **共享服务端异常重入**：`tcpShareExecute` 将清空缓冲/关闭 IOHandler 的清理放入 `finally`，异常路径同样不会把残留连接交还 Indy 重入 `OnExecute`。
  - **接收端页签残留**：`pgcMainChange` 末尾对当前页 `InvalidateRect + RedrawWindow(RDW_ERASE|INVALIDATE|ALLCHILDREN|FRAME|UPDATENOW)`，消除 Delphi 7 `TPageControl` 切换后背景不重绘的旧界面残留。
  - **Delphi 7 编译崩溃**（`[Fatal Error] Internal error: LA30` / `Duplicate resource(s) Type 6 (STRING) ID 65040..65122` / `RLINK32.DLL` 访问冲突）：旧 `LanFileTransfer.res` 损坏且含重复 STRINGTABLE；新建 `LanFileTransfer.rc`（BMP 图标 + VERSIONINFO 0.16.0.0，无字符串表），`brcc32` 重新生成 `LanFileTransfer.res`，`dcc32 -B` 全量编译 0 Error。
  - **网页端列目录摘要缓存**：`uWebBridge.ShaOfFile` 缓存键补全修改日期（旧键只有当日毫秒时间，跨天同大小修改会命中旧哈希）。
  - **DFM 中的 `#数字` 说明**：未加引号的 `#27983#35272…` 是 DFM 对中文的标准编码；带引号字面量的显示问题在 V0.18 定位并修复。
  - **版本号**：0.15→0.16，`uModels.APP_VERSION = 'V0.16'`、DPR/源码头注释、资源 VERSIONINFO、关于/标题/README 全部同步。

- **V0.15**（稳定性 / 安全 / 日志专项）：
  - 任务栏预览修复：`LanFileTransfer.dpr` 启动时设置 `Forms.MainFormOnTaskbar := True`，主窗体成为任务栏按钮与缩略图宿主，悬停预览显示主窗体本身（不再是被隐藏的 `TApplication` 弹窗），任务栏进度条与 Jump List 同步归属主窗体。
  - 共享会话日志风暴根治：`uShareSession.HandleShareSession` 改为“延迟记账”——只有收到合法 LANTCP 协议帧才记录 CONNECT/AUTH；握手前断开、文本帧长度非法（HTTP 代理 CONNECT/GET、端口扫描）、空闲超时等一律按探测节流汇总为单条 `PROBE`（60 秒窗口，附忽略次数与样本），不再产生无限 CONNECT/DISCONNECT 与 ERROR；`tcpShareExecute` 会话结束后强制清空 IOHandler 残留缓冲并关闭，杜绝 Indy10 `DoExecute` 因残留字节重复重入 `OnExecute` 的死循环。
  - 共享监听状态栏反馈：状态栏第 7 段显示 `共享：开 <端口>` / `共享：关闭`，由 `tcpShare.Active` 实时驱动。
  - 共享接收稳定性：`SyncProgress/SyncFinish` 回调异常保护；`FormCreate` 调整 `LoadSettings → ApplyShareServer → FrameShareBrowse.InitFrame` 顺序，修复共享页保存目录为空；`FormDestroy` 保存设置并停止共享监听。
  - 远端共享保存目录右键菜单：`ShowContextMenu=False` + 设计期 `pmSaveDir`，去掉“插入日期/时间”，一级直接提供常用目录（桌面/我的文档/下载/程序目录/接收保存目录/日志目录/共享目录）与“浏览保存目录...”，选择后立即写回设置。
  - 口令显示/隐藏：共享会话设置页与远端共享页密码框均增加「显示/隐藏」按钮。
  - 历史自动回填：目标 IP 下拉自动选中最近使用项；共享端口/保存目录在修改与退出时写回 INI；共享页保存目录由 `GSettings.SaveDir` 初始化。
  - 日志时间与容量：`uLog.FormatLogTime` 钳制小时 00–23 并统一 `hh:nn:ss.zzz`；单日 CSV 达 8MB 自动滚动分片（最多 4 片），超出后停止落盘；实时日志页时间列改用同一格式化。
  - 界面健壮性：`Application.OnException := AppException`（防重入；`EOutOfMemory` 只记日志不弹窗，杜绝“内存资源不足”无限弹窗）；`FitStatusPanels` 增加签名缓存（未变化不重建 7 个 TBitmap）；删除重复/死控件 `pbChart`，修正 `pbChartPaint` 悬空语句。
  - 编译警告清理：`uSender.TransferItem` 的 `Offset` 显式初始化；`uWebBridge` 未用变量清理。
  - 版本号 0.14→0.15：`uModels.APP_VERSION`、主程序 DPR 头注释、关于/标题/README 同步为 V0.15。

- **V0.14**：
  - 共享下载改为「先探测元数据（RETR probe）再按需传输」：本地已有同名同内容文件时零数据块跳过并保留原文件（此前仍会整文件下载后丢弃），同名不同内容仍自动另存为「名称 (1).扩展名」；未命中重名时仅多一次轻量探测往返。
  - 共享服务端按「物理路径 + 大小 + 修改时间」缓存文件 SHA-256（最多 32 条），探测与续传不再重复整文件哈希；RETR 续传偏移改为 Int64 校验后再使用。
  - 共享会话在 AUTH_OK 时派生一次会话级 AES 密钥并由本次连接的所有 RETR/STOR 复用（此前每次请求都重跑 PBKDF2 60000 次）；共享下载/上传收尾日志的本地摘要只计算一次（此前同一文件被重复整文件哈希 3 次）。
  - 共享服务端（`tcpReceiver` / `tcpShare` / `httpWeb`）与共享/发送客户端统一关闭 Nagle（`UseNagle=False`），控制帧与探测应答不再被延迟确认拖慢。
  - 共享认证失败按连续失败次数递增等待（250ms 起，每次 +250ms，封顶 3 秒），认证成功即清零；并发共享会话上限 32，防止口令暴力猜测与连接耗尽。
  - 共享上传（STOR）临时文件按线程唯一命名（`*.~sharetmp.<线程号>`），避免并发上传同一目标互相覆盖；失败仍自动清理。
  - 设置树顶部留白 5px 且树字体由 -12 调为 -11（微软雅黑 UI 12 号在 D7 原生 TTreeView 行高下上下被裁切），节点文字完整显示，层级结构不变。
  - 版本号按 0.13→0.14 递增。
- **V0.13**：
  - 设置树重组：「传输设置 / 共享设置」两个分组之外，「本机信息」「关于」独立为各自的根级节点，不再与共享设置混在同一节点下。
  - 发送目标输入框改为可编辑原生 `TComboBox`（`Style=csDropDown`），恢复手工输入任意 IP/主机名；不再强行写入或默认选中 `127.0.0.1 / 本机 IP`，下拉列表仅保留历史发送地址。
  - 任务栏进度与状态栏 6 段共享面板按「发送 → 接收活动 → 远端共享活动 → 历史回显」优先级实时更新；修复曾接收过文件后远端共享传输时总进度仍显示旧接收进度的问题；`chkTaskbarProgress` 设计期默认勾选。
  - 重名处理：同名同内容在终验比对通过后保留原文件并丢弃重复数据（Web 端 commit 同步同样跳过），同名不同内容另存为「名称 (1).扩展名」；接收页与远端共享保存目录下方粗体红字常驻策略并显示最近一次处理结果。
  - 日志：接收/发送 DATA 每 10% 或每秒输出含速度/分块/加密/限速的详细记录；`lvLog` 扩充为与 CSV 一一对应的 15 列，日志页签 100ms 实时刷新；CSV 复用文件句柄并统一 UTF-8（带 BOM）编码。
  - 控件：全部 `TW11CheckBox/TW11RadioButton` 替换为原生 `TCheckBox/TRadioButton`（解决文本截断与显示不全），修正带宽/共享页控件重叠；全界面可视控件显式统一微软雅黑 UI 字体。
  - 安全/性能：Web 桥增加局域网 Peer 校验（非内网来源 403）、上传 64MB 上限、`/api/size|upload|commit` 文件锁、修复网页端 SHA-256 JS 常量笔误、超 256MB 文件跳过预哈希；`uCrypto` 改为静态导入 `BCryptGenRandom`、PBKDF2 迭代 10000→60000；帧写入合并缓冲减少系统调用；接收/发送终验阶段每 10% 或每秒输出一次进度日志。
  - 版本号按 0.10→0.11→0.12→0.13 递增；关于、标题与注释同步为 V0.13。
- **V0.12**：
  - 密码框全部改为原生 `TEdit` + `PasswordChar='*'`（替代 D7 下掩码乱码的 `TW11PasswordBox`），安全设置 / 共享会话 / 远端共享三处一致。
  - 主状态栏统一为 6 段，取消共享独立 panel；发送、接收、远端共享的速度与总进度共用同一状态/速度/进度段，任务栏图标进度与完成提醒统一适用全部模块；传输期间任务栏进度按 `TBPF_NORMAL` 实时刷新。
  - 设置树按类别拆分为「传输设置 / 共享设置 / 系统信息」三根节点；远端共享浏览由独立 Form 改为 `MainForm.dfm` 设计期嵌入的 `TFrameShareBrowse`（`{FrameShareBrowse: TFrame}`），DPR 不再 `CreateForm` 该窗体；原设置页残留控件清理完毕。
  - 全部 `TW11CheckBox` 高度与宽度统一（共享设置页 7 个复选框高度 17→22），字体统一 `Microsoft YaHei UI / -12`；共享方 IP 默认留空，`FillHostCombo` 过滤并拒绝 `127.0.0.1 / localhost` 环回地址。
  - 共享日志 250ms 节流输出 `RETRP / STORP / SHAREP` 块偏移、进度、速度、限速、加密与认证细节；`tmrRefreshTimer` 实时刷新状态栏与任务栏。
  - 接收重名策略：同名同内容按大小与 SHA-256 跳过重传并保留原文件；同名不同内容自动另存为「名称 (1).扩展名」，绝不覆盖或删除用户原文件；接收页与远端共享保存目录下方常驻显示策略及最近处理结果。
  - 版本号按 0.9→0.10→0.11→0.12 序列递增，关于、标题、日志前缀与文档同步更新。
- **V0.11**：
  - 连接可用性：启动即开启 TCP 接收服务（默认勾选）与已配置网页端，目标地址自动补全 `127.0.0.1` 与当前本机 IP，避免历史 IP 过期导致无法连接；实测 `HELLO/HELLO_ACK` 握手成功。
  - IDE 兼容：Frame 单元注释统一 `{实例: TFrame}`、DFM 根实例与 DPR 注释严格一致，并修复 `uBrowseForm.dfm` 同行多属性语法异常。
  - 远端共享接入状态栏「共享：速度」与「共享总进度」、任务栏图标进度（遵守「任务栏显示进度」开关），完成/错误提醒统一走 `DonePromptMode`；共享进行中 UI 刷新周期降至 100ms。
  - 共享接收/上传遵守「网络与传输」分块与重试、「带宽限制」RecvLimitKB/SendLimitKB、「安全设置」加密开关与传输密码（叠加共享口令派生密钥），输出 `VERIFY` / `RETRP` / `STORP` / `SHAREP` 实时详细日志与 SHA-256 终验一致结果。
  - 全中文提示：`CnMessageDlg` 替代 D7 英文 `MessageDlg`，`LocalizeNetError` 将 Indy 英文异常中文化；`TStToast` 改为 `tpActiveCenterBottom`，固定在当前窗体中下部并跟随窗体。
  - 控件与设置页：全界面统一 W11Components 风格（含 `TW11PasswordBox`）；仅两处保存目录保留 `TInlineEdit`；本机信息 6 个展示框全部只读；删除发送页「共享设置...」与接收页「浏览远端共享...」冗余按钮；传输密码下方补充用途说明；版本号按 0.10→0.11 序列递增。
- **V0.10**：远端共享双进度、停止与断连提示；设置页树分支 + 7 个设计期 Frame；`TStToast` 与全部控件设计期 DFM 创建；清除仓库内私密文档。
- **V0.9（修订）**：修复 D7 窗体设计器 `Call to Application.CreateForm is missing or incorrect`（DFM 根对象 `FrmMain` 与 DPR 一致，浏览窗体也在 DPR 设计期创建）；修复三态复选框 1 基 `StateImages` 映射（空框/对勾/横线，部分勾选不再空白），折叠目录保持勾选状态、全选后待接收清单非空；远端共享页改为顶部/树/底部面板布局，杜绝控件重叠，同时显示「当前文件」与「总进度」两条进度条及右侧百分比；全部编辑框统一为 `TInlineEdit`（口令框带掩码与显示切换），全部界面控件与 `TStToast` 均在设计期 DFM 创建；设置页 7 个 Frame 直接布置在 `MainForm.dfm`，旧控件已清理。
- **V0.9**：修复接收端正常接收文件时闪退（兼容哈希表清空/扩容/重插缺陷、接收树空路径递归）；共享会话支持多目录、重命名（`REN`，权限位 `SHARE_PERM_RENAME=32`）与递归删除非空目录；远端共享页增加右键菜单、根节点三态复选框与自适应布局；设置页改为树状分支 + Frame；Toast 改用 StControls `TStToast`，`TInlineEdit` 右键加入常用目录；安全加固（认证失败节流、常量时间摘要比较、路径规范化与 reparse point 防护）。 远端共享接收/上传增加总进度与百分比、停止按钮、共享下载速度曲线（独立统计通道）及共享端关闭/断连提示；修复勾选目录下部分文件后折叠目录变成全选的问题；报表进度条百分比统一置于右侧；`TStToast` 与全部界面控件均在设计期 DFM 创建，代码不再创建界面组件。
- **V0.8.x**：原生页签、页签提醒、加密双向一致性校验、非协议流量静默过滤、发送进度分母稳定、配置类拒绝终止整批等。
