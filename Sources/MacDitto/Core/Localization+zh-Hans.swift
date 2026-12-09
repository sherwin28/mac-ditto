/// The Simplified Chinese strings — the default language of the app.
enum ChineseStrings {
    static let table: [String: String] = [
        // 通用
        "tab.general": "通用",
        "tab.keyboard": "键盘",
        "tab.copyBuffers": "复制缓冲区",
        "tab.quickPaste": "快速粘贴",
        "tab.search": "搜索",
        "tab.exclusions": "排除规则",
        "tab.about": "关于",

        // 通用
        "general.showIconInMenuBar": "在菜单栏显示图标",
        "general.runOnStartUp": "开机时自动启动",
        "general.runOnStartUp.needsApproval": "还需要你在系统设置中允许 MacDitto 开机时自动启动。",
        "general.runOnStartUp.openSettings": "打开登录项…",
        "general.language": "语言",
        "general.language.footer": "菜单、窗口和对话框所使用的语言。",
        "section.history": "历史记录",
        "general.limitNumberOfClips": "限制剪贴条目的数量",
        "general.maximumNumberOfClips": "剪贴板条目上限：{0}",
        "general.expiredEntriesKept": "保留的过期条目：{0}",
        "section.behaviour": "行为",
        "general.allowDuplicates": "允许重复的剪贴条目",
        "general.allowBackToBackDuplicates": "允许连续重复的条目",
        "general.hideOnPaste": "粘贴后隐藏窗口",
        "general.hideOnDeactivate": "失去焦点时隐藏窗口",
        "general.promptWhenDeletingClips": "删除剪贴条目前先询问",
        "general.updateTimeOnPaste": "粘贴时更新时间戳",
        "section.content": "内容",
        "general.drawThumbnail": "显示图片缩略图",
        "general.drawRTF": "显示富文本",
        "general.wrapDescriptionText": "长描述自动换行",
        "general.clearAllHistory": "清空全部剪贴板历史",
        "general.clearAllHistory.confirm": "这将永久删除剪贴板历史中的所有条目，是否继续？",

        // 键盘
        "keyboard.globalShortcuts": "全局快捷键",
        "keyboard.globalShortcuts.footer": "点击快捷键后按下新的组合键即可。录制时按 Esc 键取消。",
        "keyboard.openClipboard": "打开剪贴板",
        "keyboard.showMainWindow": "显示主窗口",
        "keyboard.toggleFavorite": "切换收藏",
        "keyboard.restoreDefaults": "恢复默认",
        "keyboard.explanation": "Ditto 在 Windows 上的默认快捷键是 Ctrl+`。在 macOS 上我们使用 Cmd+Shift+V，以避免与系统快捷键冲突。macOS 保留的组合键（例如用于截图的 Shift-⌘-5）会被标记出来，无法选择。",
        "keyboard.twoKeySequence": "双键序列",
        "keyboard.enableTwoKeySequence": "启用双键序列",
        "keyboard.sequenceKeys": "按键",
        "keyboard.sequenceTimeout": "超时",
        "keyboard.sequenceTimeoutValue": "{0} 毫秒",
        "keyboard.twoKeySequence.footer": "Ditto 可以用依次按下的两个键打开弹出窗口，例如 \"d,v\"。第一个键永远不会被吞掉，在其他程序中依然正常输入——不过用常见字母组合仍可能让人困惑，因此默认关闭。",
        "section.permission": "权限",
        "keyboard.permissionGranted": "已授予辅助功能权限",
        "keyboard.permissionRequired": "需要辅助功能权限",
        "keyboard.requestPermission": "请求权限",
        "keyboard.permissionHint": "如果「系统设置 → 隐私与安全性 → 辅助功能」里没有 MacDitto，请点击上面的按钮并在弹出的提示中允许。",

        // 快速粘贴
        "quickPaste.layout": "布局",
        "quickPaste.linesPerRow": "每行条数：{0}",
        "quickPaste.width": "宽度：{0}",
        "quickPaste.height": "高度：{0}",
        "quickPaste.positioning": "位置",
        "quickPaste.centerBelowCursor": "在光标下方居中",
        "quickPaste.keepEntireWindowOnScreen": "保持整个窗口在屏幕内",
        "quickPaste.appearance": "外观",
        "quickPaste.enableTransparency": "启用透明效果",
        "quickPaste.transparency": "透明度：{0}%",
        "quickPaste.alwaysOnTop": "总在最前",

        // 搜索
        "search.section": "搜索",
        "search.findAsYouType": "边输入边搜索",
        "search.maintainSearchView": "保留搜索视图",
        "search.matchAgainst": "匹配范围",
        "search.searchDescription": "搜索描述",
        "search.searchFullText": "搜索完整文本",
        "search.method": "匹配方式",
        "search.simpleTextSearch": "简单文本搜索",
        "search.regExTextSearch": "正则表达式搜索",
        "search.regexCaseInsensitive": "正则表达式不区分大小写",

        // 复制缓冲区
        "copyBuffers.explanation": "缓冲区用于保存从其他程序中捕获的选区，与剪贴板历史相互独立。",
        "copyBuffers.buffer": "缓冲区 {0}",
        "copyBuffers.empty": "空",
        "copyBuffers.captured": "捕获于 {0}",
        "copyBuffers.shortcuts": "粘贴缓冲区 1–3：⌥⌘1–3 · 复制选区到缓冲区 1–3：⌥⇧⌘1–3",

        // 排除规则
        "exclusions.explanation": "此处列出的程序和匹配模式所复制的内容不会被记录。",
        "exclusions.processNames": "程序名称",
        "exclusions.processNames.placeholder": "例如 1Password、LastPass",
        "exclusions.patterns": "正则表达式",
        "exclusions.patterns.placeholder": "例如 ^https?://",
        "exclusions.appPlaceholder": "程序（留空表示全部）",
        "exclusions.addRule": "添加规则",

        // 关于
        "about.name": "MacDitto",
        "about.tagline": "macOS 上的剪贴板管理器，参照 Windows 版 Ditto 设计。",
        "about.localFirst": "本地优先 —— 无需登录，不上传云端，无遥测",
        "about.formats": "支持文本、富文本、HTML、图片和文件",
        "about.hotkey": "全局快捷键可在任何位置打开历史窗口",
        "about.features": "搜索、收藏、置顶条目和特殊粘贴",
        "about.version": "版本 {0}",
        "about.basedOn": "基于 Windows 版 Ditto（sabrogden/Ditto，GPL-3.0）。",
        "about.copyright": "参照 Windows 版 Ditto（sabrogden/Ditto，GPL-3.0）设计。",

        // 主窗口
        "main.title": "MacDitto — 剪贴板历史",
        "main.history": "历史记录",
        "main.allClips": "全部条目",
        "main.starred": "已收藏",
        "main.sticky": "已置顶",
        "main.groups": "分组",
        "main.noGroupsYet": "暂无分组",
        "main.newGroup": "新建分组",
        "main.actions": "操作",
        "main.deleteUnusedClips": "删除未使用的条目",
        "main.deleteAll": "全部删除",
        "main.searchPlaceholder": "搜索剪贴板历史",
        "main.noClips": "没有剪贴条目",
        "main.noClips.hint": "复制一些内容，它会出现在这里。",
        "main.renameGroup": "重命名分组",
        "main.name": "名称",
        "main.cancel": "取消",
        "main.rename": "重命名",
        "main.openGroup": "打开分组",
        "main.newSubGroup": "新建子分组",
        "main.renameEllipsis": "重命名…",
        "main.deleteGroup": "删除分组",
        "main.preferencesHelp": "偏好设置",
        "main.pastedCount": "已粘贴 ×{0}",
        "main.fromApp": "来自 {0}",

        // 右键菜单
        "menu.paste": "粘贴",
        "menu.pasteAsPlainText": "以纯文本粘贴",
        "menu.filterOnSelectedClip": "按选中条目筛选",
        "menu.viewFullDescription": "查看完整描述",
        "menu.editClip": "编辑条目",
        "menu.removeStar": "取消收藏",
        "menu.addStar": "加入收藏",
        "menu.deleteEntry": "删除条目",
        "menu.clip": "剪贴条目",
        "menu.specialPaste": "特殊粘贴",
        "menu.plainTextOnly": "仅纯文本",
        "menu.upperCase": "全部大写",
        "menu.lowerCase": "全部小写",
        "menu.capitalizeCase": "首字母大写",
        "menu.sentenceCase": "句首字母大写",
        "menu.invertCase": "反转大小写",
        "menu.trimWhiteSpace": "去除首尾空白",
        "menu.posixifyPaths": "转换 POSIX 路径",
        "menu.camelCase": "驼峰命名",
        "menu.asciiTextOnly": "仅 ASCII 文本",
        "menu.removeLineFeeds": "移除换行符",
        "menu.pasteOneLineFeed": "粘贴 + 一个换行符",
        "menu.pasteTwoLineFeeds": "粘贴 + 两个换行符",
        "menu.pasteCurrentTime": "粘贴 + 当前时间",
        "menu.typoglycemia": "乱序单词（Typoglycemia）",
        "menu.slugify": "转换为 Slug",
        "menu.pasteNewGuid": "粘贴新的 Guid",
        "menu.pasteDontChangeOrder": "粘贴但不改变条目顺序",
        "menu.clipOrder": "条目顺序",
        "menu.moveToTop": "移到最前",
        "menu.moveUp": "上移",
        "menu.moveDown": "下移",
        "menu.moveToLast": "移到最后",
        "menu.makeTopStickyClip": "置顶为固定条目",
        "menu.makeLastStickyClip": "置底为固定条目",
        "menu.replaceTopStickyClip": "替换顶部固定条目",
        "menu.removeStickySetting": "取消固定设置",
        "menu.quickProperties": "快速属性",
        "menu.neverAutoDelete": "永不自动删除",
        "menu.autoDelete": "自动删除",
        "menu.newGroup": "新建分组",
        "menu.newGroupSelection": "用选中项新建分组",
        "menu.moveToGroup": "移动到分组",
        "menu.topLevel": "顶层",
        "menu.groups": "分组",
        "menu.selectLeftText": "选为左侧文本",
        "menu.selectRightTextAndCompare": "选为右侧文本并与左侧比较",
        "menu.compare": "比较",
        "menu.importExport": "导入/导出",
        "menu.exportToTextFile": "导出条目到文本文件",
        "menu.viewAsQRCode": "查看二维码",
        "menu.exportToGoogleTranslate": "用 Google 翻译打开",
        "menu.exportToWebSearch": "用网络搜索打开",

        // 条目描述
        "clip.imageSize": "图片 {0} x {1}",
        "clip.copiedFile": "已复制文件 - ",
        "clip.copiedFiles": "已复制文件 - ",

        // 内容类型
        "kind.text": "文本",
        "kind.richText": "富文本",
        "kind.html": "HTML",
        "kind.image": "图片",
        "kind.files": "文件",

        // 条目详情
        "detail.fullDescription": "完整描述",
        "detail.close": "关闭",
        "detail.type": "类型：{0}",
        "detail.from": "来源：{0}",
        "detail.copied": "复制时间：{0}",
        "detail.editClip": "编辑条目",
        "detail.cancel": "取消",
        "detail.save": "保存",
        "detail.wrapText": "自动换行",

        // 比较视图
        "compare.title": "比较剪贴条目",
        "compare.close": "关闭",
        "compare.summary": "新增 {0} · 删除 {1} · 修改 {2}",
        "compare.copyDiff": "复制差异",

        // 二维码
        "qr.title": "二维码",
        "qr.copyImage": "复制图片",
        "qr.saveAsPNG": "保存为 PNG…",

        // 弹出窗口
        "popup.search": "搜索",
        "popup.favoritesOnly": "仅看收藏",
        "popup.countOfTotal": "{1} 中的 {0}",
        "popup.hint": "⏎ 粘贴 · ⌘↩ 纯文本 · ⎋ 关闭",

        // 状态栏菜单
        "status.openClipboard": "打开剪贴板（{0}）",
        "status.showMainWindow": "显示主窗口",
        "status.showFavoritesOnly": "只看收藏",
        "status.copyBuffers": "复制缓冲区",
        "status.pasteBuffer": "粘贴缓冲区 {0} — {1}",
        "status.copySelectionToBuffer": "复制选区到缓冲区 {0}",
        "status.permissionMissing": "⚠︎ 需要辅助功能权限",
        "status.preferences": "偏好设置…",
        "status.quit": "退出 MacDitto",

        // 提示框
        "alert.permission.title": "MacDitto 需要辅助功能权限",
        "alert.permission.body": """
        全局快捷键通过事件监听捕获，而 macOS 只允许拥有辅助功能权限的程序这样做。

        请打开「系统设置 › 隐私与安全性 › 辅助功能」，启用 MacDitto，然后重新启动。

        在此之前，你仍然可以通过菜单栏图标打开剪贴板历史。
        """,
        "alert.permission.openSettings": "打开系统设置",
        "alert.permission.later": "稍后",
        "alert.running.title": "MacDitto 已在运行",
        "alert.running.body": """
        MacDitto 已经在菜单栏中运行。点击菜单栏图标可以打开剪贴板历史，或者按下全局快捷键。
        """,
        "alert.running.hint": "在任意位置按下 {0} 即可打开剪贴板历史。",
        "alert.running.ok": "好",
        "alert.loginItem.title": "MacDitto 无法修改登录项",
        "alert.loginItem.notPermitted": """
        macOS 不允许 MacDitto 把自身加入登录项。通常是因为应用不在「应用程序」文件夹中，或者签名被拒绝了。

        请把 MacDitto 移动到「应用程序」文件夹后重试。
        """,
        "alert.loginItem.deniedByUser": """
        登录项已在系统设置中被关闭。请打开「登录项」并启用 MacDitto，它才会自动启动。
        """,
        "alert.loginItem.invalidSignature": """
        macOS 只接受有有效签名的应用作为登录项，而 MacDitto 的签名被拒绝了。请重新安装应用后重试。
        """,
        "alert.loginItem.notFound": """
        没有找到可以修改的登录项。请先把该选项关闭再重新打开。
        """,
        "alert.loginItem.notAccepted": """
        macOS 接受了请求，但没有把 MacDitto 加入登录项。请确认应用位于「应用程序」文件夹中，然后重试。
        """,
        "alert.loginItem.unknown": """
        macOS 拒绝修改登录项。
        """,
        "alert.loginItem.openSettings": "打开系统设置",
        "alert.loginItem.later": "稍后",

        // 系统快捷键冲突
        "conflict.screenshot": "屏幕截图（Shift-⌘-5）",
        "conflict.screenshotToClipboard": "截图到剪贴板（Control-Shift-⌘-5）",
        "conflict.missionControl": "调度中心（Control-↑）",
        "conflict.applicationWindows": "应用程序窗口（Control-↓）",
        "conflict.spotlight": "聚焦搜索（⌘-Space）",
        "conflict.spotlightWindowSearch": "聚焦搜索窗口（⌥-⌘-Space）",
        "conflict.changeInputSource": "切换输入法（Control-Space）",
        "conflict.systemPreferences": "系统设置（⌥-⌘-,）",
        "conflict.keyboardShortcuts": "键盘快捷键",
        "conflict.focusDock": "将焦点移到程序坞（⌘-⇧-Delete）",
        "conflict.focusMenuBar": "将焦点移到菜单栏（⌘-⇧-Escape）",
        "conflict.focusDockF3": "将焦点移到程序坞（⌘-F3）",
        "conflict.focusToolbar": "将焦点移到窗口工具栏（⌥-⌘-T）",
        "conflict.forceQuit": "强制退出（⌥-⌘-Esc）",
        "conflict.systemUses": "macOS 已将该组合键用于{0}",
        "conflict.alreadyAssigned": "已分配给 {0}",

        // 快捷键录制
        "hotkey.record": "录制",
        "hotkey.clear": "清除",
        "hotkey.pressKeys": "请按键…",
        "hotkey.noShortcut": "未设置",
    ]
}
