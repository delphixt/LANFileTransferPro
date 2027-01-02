# 网驿 · 局域网高速加密传输工具 V0.10（Delphi 7 版 LANFileTransferPro）

一个**单文件、零运行时依赖**的局域网文件/文件夹传输工具：TCP 直连、AES-256-GCM 加密、断点续传、SHA-256 终验、完整保留目录结构；内置网页端与 FTP 式共享会话，支持多共享目录、重命名与递归删除。

- 版本：**V0.10**（Delphi 7 + Indy 10.6.3 + W11Components + StControls + CnPack）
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
- **提示组件**：统一使用 StControls 的 `TStToast`；仅「接收保存目录」与「共享本地保存目录」两处保留 `TInlineEdit`（右键菜单提供常用目录），其余编辑框均为设计期原生控件（桌面、我的文档、下载、程序目录、接收保存目录、日志目录、共享目录）。
- **日志**：15 字段 CSV 日志（按天写入 `logs\transfer_YYYYMMDD.csv`）与内存日志页签。

---

## 源码结构

| 路径 | 说明 |
| --- | --- |
| `LanFileTransfer.dpr` / `.ico` / `.res` | 主程序、图标与资源 |
| `src/MainForm.pas/.dfm` | 主窗体：发送端 / 接收端 / 远端共享 / 运行日志 / 速度曲线 / 设置 |
| `src/uModels.pas` | 数据模型、INI 设置（多共享目录等）、线程安全共享状态 |
| `src/uSender.pas` / `uReceiver.pas` | 发送线程与接收会话（断点续传、SHA-256 终验） |
| `src/uProtocol.pas` / `uCrypto.pas` | LANTCP v1.0 帧协议；Windows CNG AES-256-GCM / PBKDF2 |
| `src/uShareSession.pas` / `uShareClient.pas` | 共享会话服务端与客户端（AUTH/LIST/RETR/STOR/MKDIR/DELE/REN） |
| `src/uBrowseForm.pas/.dfm` | 远端共享浏览窗体（三段式面板、当前文件+总进度双进度条、三态复选、停止/断连处理） |
| `src/uWebBridge.pas` | 内嵌网页端 HTTP 桥 |
| `src/uFrame*.pas/.dfm` | 设置页各分支对应的 Frame 页面（7 个，控件全部在设计期 DFM 创建，加载/保存/交互逻辑在各自 Frame 内） |
| `src/uLog.pas` / `uAddTask.pas` / `uMachineInfo.pas` / `uTaskbarProgress.pas` | 日志、后台扫描、本机信息、任务栏进度 |
| `src/compat/uD7Compat.pas` / `uD7IO.pas` / `uD7Json.pas` | Delphi 7 兼容层（Indy 10 适配、JSON、IO 包装） |
| `src/uInlinePwd.pas` | TInlineEdit 口令掩码辅助（标签态星号、编辑态真实口令与显示切换） |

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
4. 源码与 DFM 为 GBK/CRLF；`LanFileTransfer.res` 已含图标，无需 `brcc32`。

---

## 首次运行

首次运行会在 EXE 同目录生成 `LanFileTransfer.ini`、`logs\`、`Received\`；请将程序放在有写入权限的目录。默认端口：TCP 7878、网页 8090、共享 7879。首次运行若 Windows 防火墙弹窗，请允许「专用网络 / 公用网络」。

> 运行期产物（ini、日志、接收目录、断点暂存）均未纳入仓库，请勿提交含本机路径或口令的配置文件。

---

## 版本要点

- **V0.10**：修复 Delphi 7 IDE 打开项目报 `Call to Application.CreateForm is missing or incorrect`（Frame 单元统一使用 `{实例: TFrame}` 注释，窗体注释与 `Application.CreateForm` 严格对应）；远端共享传输接入状态栏
  「共享：速度」与「共享总进度」、任务栏图标进度（遵守「任务栏显示进度」开关），完成/错误提醒统一走 `DonePromptMode`（Toast/弹窗）；
  共享接收/上传遵守「网络与传输」分块与重试、「带宽限制」RecvLimitKB/SendLimitKB、「安全设置」加密开关与传输密码（叠加共享口令派生密钥）；
  新增 `VERIFY` / `RETRP` / `STORP` / `SHAREP` 实时详细日志（含 SHA-256 终验一致、AES-GCM 认证、限速等待）；
  仅保留两处 `TInlineEdit`，其余编辑框回退为设计期原生控件；本机信息面板加宽、标签完整显示；安全设置页补充传输密码用途说明；版本号按 0.10 序列修正。
- **V0.9（修订）**：修复 D7 窗体设计器 `Call to Application.CreateForm is missing or incorrect`（DFM 根对象 `FrmMain` 与 DPR 一致，浏览窗体也在 DPR 设计期创建）；修复三态复选框 1 基 `StateImages` 映射（空框/对勾/横线，部分勾选不再空白），折叠目录保持勾选状态、全选后待接收清单非空；远端共享页改为顶部/树/底部面板布局，杜绝控件重叠，同时显示「当前文件」与「总进度」两条进度条及右侧百分比；全部编辑框统一为 `TInlineEdit`（口令框带掩码与显示切换），全部界面控件与 `TStToast` 均在设计期 DFM 创建；设置页 7 个 Frame 直接布置在 `MainForm.dfm`，旧控件已清理。
- **V0.9**：修复接收端正常接收文件时闪退（兼容哈希表清空/扩容/重插缺陷、接收树空路径递归）；共享会话支持多目录、重命名（`REN`，权限位 `SHARE_PERM_RENAME=32`）与递归删除非空目录；远端共享页增加右键菜单、根节点三态复选框与自适应布局；设置页改为树状分支 + Frame；Toast 改用 StControls `TStToast`，`TInlineEdit` 右键加入常用目录；安全加固（认证失败节流、常量时间摘要比较、路径规范化与 reparse point 防护）。 远端共享接收/上传增加总进度与百分比、停止按钮、共享下载速度曲线（独立统计通道）及共享端关闭/断连提示；修复勾选目录下部分文件后折叠目录变成全选的问题；报表进度条百分比统一置于右侧；`TStToast` 与全部界面控件均在设计期 DFM 创建，代码不再创建界面组件。
- **V0.8.x**：原生页签、页签提醒、加密双向一致性校验、非协议流量静默过滤、发送进度分母稳定、配置类拒绝终止整批等。
