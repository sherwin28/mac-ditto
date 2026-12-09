# MacDitto

> 语言：[English](README.md) · 简体中文

一款适用于 macOS 的剪贴板管理器，借鉴了 Windows 上的 [Ditto](https://github.com/sabrogden/Ditto)。

MacDitto 会保存你复制过的所有内容——文本、富文本、HTML、图片和文件，并让你通过一次按键把其中任意一条粘贴回当前正在使用的应用。

本地优先：无需登录、不使用云端、不收集遥测数据。历史记录保存在本地 JSON 文件中。

![弹出面板](docs/popup.png)

完整的历史记录浏览器位于主窗口中（包含侧边栏的分组树），通过 `⌘⇧M` 打开：

![主窗口](docs/main-window.png)

---

## 构建

环境要求：macOS 13+，以及 Xcode 的命令行工具。

```bash
./build_app.sh          # 调试构建  -> build/MacDitto.app
./build_app.sh release  # 发布构建
```

然后打开 `build/MacDitto.app`，并将它移动到 `/Applications`。

> **注意：** 构建需要 Xcode 自带的 Swift 工具链（而不只是 Command Line Tools），
> 因为 SwiftUI 的 `@State` / `@Observable` 宏随 Xcode 的插件集一起提供。
> 构建脚本会自动为你设置 `DEVELOPER_DIR`。

### 应用图标

图标是一个写有历史记录行的剪贴板，其中最新一条被高亮显示。图标通过代码绘制，而非手工绘制，因此在各种尺寸下都能保持一致：

```bash
./Tools/make_icons.sh    # 重新生成 Resources/MacDitto.icns
```

绘制代码位于 `Tools/make_icon.swift`。菜单栏图标是独立的，并且简单得多，因为它需要在 18 磅大小下仍然清晰可辨：它由 `Sources/MacDitto/UI/MenuBarIcon.swift` 在运行时绘制为*模板图像*，因此 macOS 会根据菜单栏外观将它渲染为黑色或白色。

### 辅助功能权限

全局快捷键通过 `CGEventTap` 捕获，而 macOS 只允许拥有**辅助功能**权限的应用使用这一机制。首次启动时，MacDitto 会向 macOS 请求该权限，这会将应用加入授权列表：

**系统设置 → 隐私与安全性 → 辅助功能 → MacDitto → 开启**

即使没有该权限，也可以通过菜单栏图标打开弹出面板。

如果缺少权限，状态栏菜单会显示警告（“⚠︎ 需要辅助功能权限”），偏好设置中也会显示相同提示，因此无需猜测就能发现问题。

> **为什么更新后权限看起来会“失效”**
>
> macOS 会将辅助功能授权绑定到应用的*代码签名要求*。临时签名（ad-hoc signed）应用的默认要求基于 `cdhash`，而每次重新构建都会改变 cdhash——因此授权会被静默撤销，全局快捷键随之失效。
>
> 因此，`build_app.sh` 使用**基于标识符**的要求对应用签名（`designated => identifier "com.macditto.app"`），该要求在多次重建之间保持稳定。只需授予一次辅助功能权限，之后即可一直生效。
>
> 旧版本遗留的失效授权还可能导致应用根本不出现在辅助功能列表中，因为 macOS 会将列表项与签名要求进行匹配。可通过以下命令清除：
>
> ```bash
> tccutil reset Accessibility com.macditto.app
> ```
>
> 之后启动一次 MacDitto，让应用再次请求权限，然后在系统设置中开启它。

> **为什么应用检查事件监听，而不是 `AXIsProcessTrusted()`**
>
> `AXIsProcessTrusted()` 会从受信任的父进程继承。因此，从一个自身已受信任的终端启动应用时，它会返回 `true`，即使 macOS 根本不会向该应用的事件监听传递任何事件。
>
> 可靠的信号是事件监听本身：macOS 不会为没有辅助功能权限的应用创建事件监听，因此监听成功启动就意味着快捷键可以正常工作。状态命令会报告这一点：
>
> ```
> $ macditto-ctl status
> clips=12 visible=false tap=running shortcuts=working
> ```
>
> 这里不会发送合成按键事件来进行测试——这些事件会被交给当前输入法，并可能变成用户正在输入的应用中的文字。

### 修改快捷键

在**偏好设置 → 键盘**中，点击某个快捷键（或其*录制*按钮），然后按下新的组合键；更改会立即生效，无需重启。录制时按 <kbd>Escape</kbd> 可取消，点击*清除*可完全移除快捷键，点击*恢复默认*可还原为内置设置。

macOS 保留的组合键——例如用于截图的 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>5</kbd>、用于 Spotlight 的 <kbd>⌘</kbd><kbd>Space</kbd>、用于调度中心的 <kbd>⌃</kbd><kbd>↑</kbd> 等——会被检测并拒绝，同时会指出冲突的系统功能。

### 开机时自动启动

在**偏好设置 → 通用 → 开机时自动启动**中打开该开关。应用通过 `SMAppService.mainApp` 向 macOS 注册登录项，因此该条目会出现在「系统设置 › 通用 › 登录项」中，也可以从那里关闭。

有两点值得注意：

* 开关显示的是 macOS **实际**记录的态，而不是应用自己记住的状态。如果 macOS 拒绝了这次修改——应用没有有效签名、不在「应用程序」文件夹中，或者登录项被用户在系统设置里禁用了——应用会明确说明原因，而不是假装设置成功。
* 只要应用包被替换，macOS 就会丢弃原有的登录项记录；因此重新构建或重新安装应用后，自动启动会悄无声息地失效。只要该选项仍然打开，MacDitto 会在下次启动时自动重新注册。

### 双键序列

Ditto 可以通过依次按下两个键来打开弹出面板，例如先按 <kbd>d</kbd> 再按 <kbd>v</kbd>。该功能**默认关闭**，可在*偏好设置 → 键盘 → 双键序列*中启用。

序列的第一个键只用于启动 350 毫秒计时器，**绝不会被拦截**，因此它在其他所有应用中仍可正常工作。只有完成序列的第二个键会被消耗。

### 已修复的常见问题

* **某个按键失效。** 事件监听过去会吞掉所匹配快捷键的按下事件，却放行抬起事件，导致系统其余部分认为该键仍处于按下状态。现在监听会同时吞掉这一对事件。
* **某个字母变得无法使用。** 双键序列过去会吞掉第一个键，这导致 MacDitto 运行时，<kbd>d</kbd> 在其他所有应用中都失效。
* **快捷键静默失效。** 现在，当缺少辅助功能权限时，事件监听会明确报告；应用也会轮询权限，并在获得授权后立即启动监听——无需重启。

---

## 语言

应用默认使用**简体中文**，也可切换为英语。可在**偏好设置 → 通用 → 语言**中切换，更改会立即生效，无需重启。

所有菜单、窗口、对话框和冲突提示都已完成翻译，包括状态栏菜单和右键上下文菜单。

翻译存放在 Swift 表中，而不是 `.strings` 文件，因此可以进行类型检查：

| 文件 | 内容 |
|---|---|
| `Sources/MacDitto/Core/Localization.swift` | 查找辅助函数与英文字符串（同时也是回退语言） |
| `Sources/MacDitto/Core/Localization+zh-Hans.swift` | 简体中文字符串 |

使用 `L("menu.paste")` 查找字符串，并通过 `L("general.maximumNumberOfClips", 500)` 替换占位符。缺少翻译的键会回退到英文，因此不会出现界面空白。

## 使用方式

| 操作 | 快捷键 |
|---|---|
| 打开剪贴板弹出面板 | `⌘⇧V`（默认）或菜单栏图标 |
| 打开主历史记录窗口 | `⌘⇧M` |
| 切换所选剪贴项的星标 | `⌘⇧F` |
| 粘贴所选剪贴项 | `⏎` |
| 以纯文本粘贴 | `⇧⏎` |
| 粘贴第 1–10 条剪贴项 | `⌃1` … `⌃0` |
| 移动选中项 | `↑` / `↓` |
| 查看完整描述 | `F3` |
| 切换分组视图 | `⌃G` |
| 返回父分组 | `⌫` |
| 在分组之间剪切 / 复制 / 粘贴剪贴项 | `⌃X` / `⌃C` / `⌃V` |
| 粘贴复制缓冲区 1–3 | `⌥⌘1` … `⌥⌘3` |
| 将当前选中项复制到缓冲区 1–3 | `⌥⇧⌘1` … `⌥⇧⌘3` |
| 关闭弹出面板 | `⎋` |

在弹出面板中，直接输入即可即时搜索历史记录。

### 命令行

应用包提供了一个用于脚本调用的 `macditto-ctl` 辅助程序。

该辅助程序会构建在应用旁边，即 `build/macditto-ctl`（它位于应用包之外，以保持应用签名稳定）：

```bash
macditto-ctl popup              # 打开弹出面板
macditto-ctl hide               # 关闭弹出面板
macditto-ctl toggle             # 切换弹出面板显示状态
macditto-ctl mainwindow         # 打开主历史记录窗口
macditto-ctl status             # 打印当前状态
macditto-ctl quit               # 退出 MacDitto

macditto-ctl newgroup Work      # 创建分组
macditto-ctl newgroup Projects Work   # …嵌套在 “Work” 下
macditto-ctl entergroup Work    # 浏览某个分组内部
macditto-ctl moveclip 0 Work    # 将第 0 条剪贴项移入分组
macditto-ctl paste 0            # 粘贴第 0 条剪贴项
macditto-ctl pastetext 0        # 仅将第 0 条剪贴项放入剪贴板

macditto-ctl loginitem          # 打印登录项状态
macditto-ctl loginitem on       # 开机时自动启动 MacDitto
macditto-ctl loginitem off      # 开机时不自动启动 MacDitto
```

Ditto 自身的命令行支持 `/Open`、`/Close`、`/Exit`、`/Connect`、`/Disconnect`、`/PlainTextPaste`、`/Edit:<id>` 和 `/Paste:<id>`；MacDitto 的通道使用对应的小写名称。

---

## 与 Ditto 的功能对照

功能集直接来源于 Ditto 上游源码（`src/Options.cpp`、`src/ActionEnums.h`、`src/Accels.cpp`、`CP_Main.rc`）以及[项目 Wiki](https://github.com/sabrogden/Ditto/wiki)。在 macOS 存在对应概念时，默认设置与 Ditto 保持一致。

### 已实现

| Ditto 功能 | MacDitto | 说明 |
|---|---|---|
| 剪贴板历史 | ✅ | 文本、RTF、HTML、PNG 图片、文件 URL |
| 快速粘贴弹出面板 | ✅ | 位于光标处的浮动面板，多列网格 |
| 输入即搜索 | ✅ | 描述 / 全文 / 正则 / 通配符模式 |
| 前十项快捷键 | ✅ | `⌃1`–`⌃0`，前十行旁会显示数字 |
| 置顶剪贴项 | ✅ | “设为顶部置顶剪贴项” / “设为末尾置顶剪贴项” / “替换顶部置顶剪贴项” |
| 永不自动删除 | ✅ | 位于*快速属性*中 |
| 剪贴项顺序 | ✅ | 移到顶部 / 上移 / 下移 / 移到底部 |
| 特殊粘贴 | ✅ | Ditto 的所有转换——见下文 |
| 查看完整描述 | ✅ | `F3`，按文本 / RTF / HTML / 图片渲染 |
| 编辑剪贴项 | ✅ | 粘贴前编辑文本 |
| 分组 | ✅ | 嵌套分组层级、分组树侧边栏、`新建分组`、`移到分组`、`进入分组`、`Backspace` 返回父分组 |
| 内部剪贴项剪贴板 | ✅ | `⌃X` / `⌃C` / `⌃V` 在分组间移动剪贴项，不影响系统剪贴板，与 Ditto 一致 |
| 比较 | ✅ | 两条剪贴项的差异比较：*选择左侧文本*、*选择右侧文本并与左侧比较*、*比较*。差异在进程内计算，而非启动外部比较工具 |
| 复制缓冲区 | ✅ | 三个缓冲区，各自拥有粘贴与复制快捷键。捕获最前台应用选中的文本，同时保留剪贴板 |
| 按正则表达式排除剪贴项 | ✅ | 正则 + 应用名称配对，这是 Ditto 用于防止密码进入历史的机制 |
| 按应用包含 / 排除列表 | ✅ | `CopyAppInclude` / `CopyAppExclude` |
| 最大条目数 / 过期条目数 | ✅ | `MaxEntries`（500）、`ExpiredEntries`（5） |
| 允许重复项 | ✅ | 默认关闭，与 Ditto 一致 |
| 显示缩略图 | ✅ | 默认开启，与 Ditto 一致 |
| 每行行数 | ✅ | 1–4（Ditto 允许 1–5） |
| 透明度 | ✅ | 5–40% |
| 定位（光标处 / 居中） | ✅ | 对应 Ditto 的 `POS_AT_CARET` |
| 始终置顶 | ✅ | |
| 删除所有未使用剪贴项 | ✅ | |
| 导入 / 导出到文本文件 | ✅ | |
| 二维码导出 | ✅ | **本地**生成——剪贴板内容不会离开本机 |
| Google 翻译 / 网页搜索导出 | ✅ | |
| 开机时自动启动 | ✅ | 通过 `SMAppService` 注册为系统登录项，因此会出现在「系统设置 › 通用 › 登录项」中 |
| 命令行控制 | ✅ | `macditto-ctl` |
| 本地历史数据库 | ✅ | 保存在 Application Support 中的 JSON 文件（Ditto 使用 SQLite） |

### 特殊粘贴转换

Ditto 的所有 `Special Paste` 条目均已实现：

仅纯文本 · 全大写 · 全小写 · 首字母大写 · 句首字母大写 · 反转大小写 · 去除首尾空白 · 路径规范化（Posixify/Paths）· 驼峰命名（CamelCase）· 仅 ASCII 字符 · 删除换行 · 粘贴并追加一个换行 · 粘贴并追加两个换行 · 粘贴当前时间 · Typoglycemia（打乱单词中间字母）· Slugify（生成 URL 友好字符串）· 粘贴新的 GUID · 粘贴且不改变剪贴顺序

### 有意与 Ditto 不同之处

以下是在 macOS 上需要采用不同方式，或上游行为无法直接沿用的地方：

| Ditto | MacDitto | 原因 |
|---|---|---|
| 全局快捷键 Ctrl+反引号 | `⌘⇧V` | Ctrl+反引号 不是 macOS 快捷键；`⌘⇧V` 未被占用。Ditto 还有 `DittoHotKey2` / `DittoHotKey3` 槽位，在这里作为独立快捷键提供。 |
| 双键序列 | 默认未启用 | Ditto 自己的 Wiki 表示其内置热键无法表达序列，并建议用户使用 AutoHotKey。这里实现了 `d,v` 序列（`DoubleKeySequence`，350 毫秒窗口，与 Ditto 的 `doubleKeyStrokeTimeout` 一致），但默认关闭，因为它会拦截普通输入。 |
| “收藏夹” | 星标 | **Ditto 没有收藏夹功能。** 其对应功能是置顶剪贴项和“永不自动删除”，两者均已实现。星标只是额外便利，并非 Ditto 功能。 |
| 密码保护 | 正则排除列表 | Ditto 没有内置的密码检测器——它通过匹配源进程的正则表达式排除剪贴项。该机制已忠实实现。 |
| 比较时启动外部比较工具 | 进程内计算差异 | Ditto 会将两条剪贴项写入临时文件并启动配置好的比较应用。MacDitto 自行渲染差异，因此无需额外软件。 |
| 通过 Web 服务生成二维码 | 本地生成 | Ditto 会将剪贴文本发送到二维码 Web 服务。MacDitto 在本机生成二维码，剪贴板内容绝不离开设备。 |
| 复制缓冲区快捷键 Ctrl+反引号 / Ctrl+Shift+反引号 | `⌥⌘1`–`⌥⌘3` | Ctrl+反引号 在 Windows 上已被 Ditto 自身的弹出快捷键占用；在 macOS 上，`⌥⌘1`–`3` 可避免与系统快捷键冲突。 |
| SQLite 数据库 | JSON 文件 | 避免原生依赖；磁盘格式与 Ditto 不兼容。 |
| 托盘图标 | 菜单栏图标 | macOS 上的对应形式。 |

### 尚未移植

- **“Send To” 好友功能**——Ditto 的局域网文件共享功能（TCP 端口 23443，最多 15 位好友）。它在 macOS 上没有对应概念，如今也用处不大。
- **分组快捷键**——Ditto 可以为分组绑定快捷键，用于跳转到该分组，或直接在分组内打开 Ditto。
- **按应用自定义粘贴 / 复制 / 剪切字符串**——Ditto 允许为个别应用覆盖按键（`PasteStrings`、`CopyStrings`、`CutStrings` 注册表项）。
- **粘贴脚本 / 插件**——Ditto 的可脚本化粘贴动作。

---

## 架构

```
Sources/
  MacDitto/
    AppDelegate.swift          app 生命周期、快捷键、捕获过滤器
    MacDittoApp.swift          SwiftUI 入口
    Core/
      Clip.swift               剪贴板条目模型
      ClipboardMonitor.swift   剪贴板轮询与格式检测
      ClipStore.swift          历史记录、分组、排序与持久化
      Group.swift              分组模型与树结构
      Options.swift            所有设置，包含 Ditto 的默认值
      PasteEngine.swift        写入剪贴板并发送 ⌘V
      CopyBuffer.swift         Ditto 的三个辅助复制缓冲区
      ExclusionRules.swift     Ditto 基于正则的剪贴项排除
      QRCodeGenerator.swift    本地二维码编码（版本 1–10，纠错级别 M）
      CommandChannel.swift     用于 CLI 控制的本地 socket
    Hotkeys/
      GlobalHotKeyManager.swift  基于 CGEventTap 的全局快捷键
      DoubleKeySequence.swift    Ditto 风格的双键序列
    SpecialPaste/
      SpecialPaste.swift      所有文本转换
    UI/
      QuickPasteView.swift    弹出面板：搜索、网格、单元格
      PopupWindowController.swift 浮动面板定位
      ClipContextMenu.swift   右键菜单
      ClipDetailView.swift    完整描述 + 剪贴项编辑器
      CompareView.swift       两条剪贴项的差异比较
      QRCodeView.swift        二维码窗口
      MainWindowController.swift 历史浏览器 + 分组树
      PreferencesView.swift   设置界面
  macditto-ctl/
    main.swift                命令行客户端
```

### 捕获机制

macOS 没有公开的剪贴板变更通知，因此 `ClipboardMonitor` 每 350 毫秒轮询一次 `NSPasteboard.changeCount`，并在发生变化时读取内容。检测顺序为：文件、图片、富文本 / HTML / 纯文本——与 Ditto 的多格式捕获方式一致。

### 粘贴机制

与 Ditto 一样，选中的条目会被写入系统剪贴板，并向弹出面板被调用时处于焦点中的应用发送粘贴按键（macOS 上为 `⌘V`）。目标应用在弹出面板获得焦点之前就被记录下来。

剪贴板始终包含该条目的纯文本形式，因为这是大多数应用请求的格式。富文本尤其需要注意：从网页或 Electron 应用复制的内容会带有 HTML 和纯文本，但没有 RTF；如果粘贴缺失的 RTF，剪贴板中可能没有任何文本形式，目标应用将粘贴不出任何内容。此时该条目会回退到纯文本（或去除标签后的 HTML）。

图片条目以 PNG 存储，并同时以 PNG 和*转换后的* TIFF 提供；如果把 PNG 字节直接提供给请求 TIFF 的应用，图片会显示损坏。

MacDitto 自身的写入不会被剪贴板监视器再次捕获，因此粘贴条目不会产生重复记录。不过刚使用过的条目会移到历史记录顶部——列表按“最近使用优先”排序，与 Ditto 一致。*特殊粘贴 → 粘贴且不改变剪贴顺序* 会使用条目但不移动它。

---

## 数据位置

| 内容 | 位置 |
|---|---|
| 历史记录 | `~/Library/Application Support/MacDitto/ditto-history.json` |
| 设置 | `com.macditto.app` 的 `UserDefaults` |

设置 `MACDITTO_DATA_DIR` 可覆盖数据目录，适用于便携式安装：

```bash
MACDITTO_DATA_DIR=~/Documents/MacDitto ./MacDitto.app/Contents/MacOS/MacDitto
```

---

## 许可证

MacDitto 借鉴了 [Ditto](https://github.com/sabrogden/Ditto)，后者采用 GPL-3.0 许可证。本项目是一个独立重新实现。
