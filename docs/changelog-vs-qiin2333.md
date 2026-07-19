# Moonlight-Qt 办公增强版 (macOS → Windows 远程办公)

> 本分支基于 [qiin2333/moonlight-qt](https://github.com/qiin2333/moonlight-qt) 的 `v6.1.1.Mic` 标签定制，面向 **macOS 用户远程连接 Windows 主机进行办公操作**的场景，重点优化键盘快捷键映射、系统键拦截与远程桌面交互体验。

---

## 版本基线

| 项目 | 值 |
|---|---|
| 上游仓库 | [qiin2333/moonlight-qt](https://github.com/qiin2333/moonlight-qt) |
| 基线标签 | `v6.1.1.Mic`（commit `bc5e0ee7`） |
| 本分支版本 | `6.1.2` |
| 目标场景 | macOS 客户端 → Windows 主机，**办公/远程桌面** |

---

## 一、本分支独有改动

以下改动均为在 qiin2333 `v6.1.1.Mic` 基础上新增，**核心思路**：在 macOS 上使用 `CGEventTap` 全局拦截系统键盘快捷键，将 macOS 的 `Command（⌘）` 组合映射为 Windows 的 `Control（Ctrl）` 组合发送到远程主机，实现无缝办公体验。

### 1.1 新增文件

| 文件 | 说明 |
|---|---|
| `app/streaming/input/keyblocker.h` | 全局快捷键拦截器头文件 |
| `app/streaming/input/keyblocker.mm` | macOS `CGEventTap` 全局事件监听，拦截快捷键并转发到远程 |
| `app/streaming/input/mackeyboard.h` | macOS 本地键盘事件模拟器头文件 |
| `app/streaming/input/mackeyboard.mm` | 使用 `CGEventPost` 在本地模拟键盘事件 |
| `app/streaming/input/staticvalue.h` | 全局 `SdlInputHandler` 指针，供 C 回调跨模块访问 |
| `app/streaming/input/staticvalue.cpp` | 全局指针实现，析构时自动置 null 防止野指针 |
| `app/gui/accessibilitydialog.h` | 辅助功能权限对话框头文件 |
| `app/gui/accessibilitydialog.mm` | macOS Accessibility 权限检测与引导弹窗 |

### 1.2 修改文件

| 文件 | 改动内容 |
|---|---|
| `app/main.cpp` | `QGuiApplication` → `QApplication`（支持 QWidget 弹窗）；启动时检查 Accessibility 权限，无权限则显示引导弹窗；启动 `keyblocker::startBlocking()` 全局快捷键拦截 |
| `app/app.pro` | 添加 `widgets` 模块；加入新文件编译 |
| `app/streaming/input/input.cpp` | 添加 SDL 事件过滤器 `installEventFilter()`；实现 `SendRemoteKeyCombo()` 远程组合键发送；实现 `SendCtrlKey()` / `SendAltF4Combo()` / `SendCtrlShiftEscCombo()`；`notifyFocusGained()` 中修复 macOS 相对鼠标模式退化问题；新增 `restoreCaptureAfterWake()` 处理睡眠唤醒后捕获恢复 |
| `app/streaming/input/input.h` | 添加前述新方法的声明 |
| `app/streaming/session.cpp` | 串流生命周期中配合快捷键拦截器的清理与恢复 |
| `app/version.txt` | `6.1.1.212333` → `6.1.2` |
| `app/Info.plist` | 添加 `LSApplicationCategoryType` = `public.app-category.games` |
| `app/gui/main.qml` | 主题色改为蓝色系；窗口位置持久化保存；移除 QQ 群按钮 |
| `app/gui/PcView.qml` | 电脑圆形头像统一蓝色（`#5BA3E6`）；背景图默认关闭；纯色背景（`#1e2022`） |
| `app/gui/SettingsView.qml` | 整体主题色从粉红改为蓝色；移除背景图叠加层；纯色背景 |
| `app/gui/AppView.qml` | 背景图默认关闭（`useBackgroundImage: false`） |

---

## 二、快捷键映射表

### 2.1 全局事件 Tap 层（keyblocker.mm）

通过 `CGEventTapCreate` 在系统层拦截快捷键，仅当前台窗口为 Moonlight 时生效。

| macOS 快捷键 | → 发送到远程 | 对应 Windows 功能 |
|---|---|---|
| `⌘A` | `Ctrl+A` | 全选 |
| `⌘C` | `Ctrl+C` | 复制 |
| `⌘V` | `Ctrl+V` | 粘贴 |
| `⌘X` | `Ctrl+X` | 剪切 |
| `⌘Z` | `Ctrl+Z` | 撤销 |
| `⌘⇧Z` | `Ctrl+Y` | 重做 |
| `⌘S` | `Ctrl+S` | 保存 |
| `⌘O` | `Ctrl+O` | 打开 |
| `⌘N` | `Ctrl+N` | 新建 |
| `⌘W` | `Ctrl+W` | 关闭窗口/标签 |
| `⌘F` | `Ctrl+F` | 查找 |
| `⌘P` | `Ctrl+P` | 打印 |
| `⌘I` | `Ctrl+I` | 斜体/格式 |
| `⌘Y` | `Ctrl+H` | 历史记录 |
| `⌘/` | `Ctrl+/` | 快捷键帮助 |
| `⌘Q` | `Alt+F4` | 关闭应用 |
| `⌘R` | `F5` | 刷新 |
| `⌘⇧R` | `Ctrl+F5` | 强制刷新 |
| `⌘⌥Esc` | `Ctrl+Shift+Esc` | 任务管理器 |
| `F11` | `Win+D` | 显示桌面 |
| `⇧⌘C` | 不拦截（透传） | 保留系统剪贴板文本复制 |
| `⇧⌘V` | 不拦截（透传） | 保留系统剪贴板文本粘贴 |

### 2.2 SDL 事件过滤器层（input.cpp）

通过 `SDL_SetEventFilter` 在 SDL 事件层处理键盘组合。

| SDL 事件 | → 操作 | 用途 |
|---|---|---|
| `Ctrl+←` | 本地 `CGEventPost` 模拟左箭头 | 系统级光标跳词左 |
| `Ctrl+→` | 本地 `CGEventPost` 模拟右箭头 | 系统级光标跳词右 |
| `⇧⌘V`（SDL） | 本地 `Shift+Alt+V` | 纯文本粘贴（无格式） |
| `⇧⌘C`（SDL） | 本地 `Shift+Alt+C` | 复制纯文本 |
| `⌘ + 字母/数字/Fn/符号` | **拦截**（不向远程发送） | 避免与全局 Tap 层重复转发 |

### 2.3 架构示意

```
┌─────────────────────────────────────────────────┐
│                   macOS 系统层                     │
│                                                   │
│  keyblocker.mm — CGEventTapCreate()              │
│       │                                           │
│       ├─ ShouldInterceptHotkey()                  │
│       │    └─ 前台应用名包含 "Moonlight"?          │
│       │                                           │
│       ├─ 命中映射表 → SendRemoteKeyCombo()        │
│       │    └─ LiSendKeyboardEvent2() → 远程主机    │
│       │                                           │
│       └─ 系统唤醒 → 自动重连 CGEventTap           │
│                                                   │
├─────────────────────────────────────────────────┤
│                   SDL 事件层                       │
│                                                   │
│  input.cpp — SDL_SetEventFilter()                 │
│       │                                           │
│       ├─ Ctrl+←/→ → mackeyboard::sendCtrlArrow() │
│       │    └─ CGEventPost() → 本地系统级跳词      │
│       │                                           │
│       └─ ⇧⌘C/V → 本地 Shift+Alt+C/V              │
│                                                   │
├─────────────────────────────────────────────────┤
│                 权限管理                           │
│                                                   │
│  accessibilitydialog.mm                           │
│       ├─ AXIsProcessTrustedWithOptions() 检测      │
│       ├─ 无权限 → 置顶引导弹窗                     │
│       └─ 授权后 → 重启应用                         │
└─────────────────────────────────────────────────┘
```

---

## 三、继承自 qiin2333 v6.1.1.Mic 的基础增强

以下功能继承自上游 fork，本分支未做改动。

### 3.1 快捷键与输入

| 功能 | 说明 | 贡献者 |
|---|---|---|
| **Swap Alt & Win keys** | 交换 Alt 和 Win 键码，适配 macOS 键盘布局 | qiin2333 |
| **Show local cursor（`Ctrl+Alt+Shift+C`）** | 显示/隐藏本地鼠标指针 | Yundi339 |
| **串流时禁用输入法** | 窗口聚焦时 `SDL_StopTextInput()` 防止 IME 弹窗 | Qian23333 |

### 3.2 远程桌面增强

| 功能 | 说明 |
|---|---|
| **自定义远程分辨率/帧率** | 串流使用独立分辨率帧率，与显示器解耦，适合不同尺寸的远程桌面 |
| **实时带宽计算器** | 显示当前网络带宽使用情况 |
| **性能覆盖层** | 显示渲染时间等统计 |

### 3.3 视频增强

| 功能 | 说明 |
|---|---|
| **Video AI Enhancement** | 利用 GPU 的 AI 超分能力提升清晰度（AMD/NVIDIA/Intel/macOS） |
| **Stretch presentation** | 忽略长宽比，适配特殊显示器 |

### 3.4 音频

| 功能 | 说明 |
|---|---|
| **麦克风重定向** | 将 macOS 麦克风音频发送到 Windows 主机 |
| **持久化配对名** | 多台电脑场景下配对名称持久保存 |

---

## 四、各版本功能对比一览

| 功能 | moonlight-stream v6.1.0 | qiin2333 v6.1.1.Mic | **本分支** |
|---|---|---|---|
| `Cmd→Ctrl` 快捷键映射 | ✗ | ✗ | **✓** |
| macOS 系统键拦截（Cmd+Tab/Q） | ✗ | ✗ | **✓** |
| Accessibility 权限引导 | ✗ | ✗ | **✓** |
| 睡眠唤醒后捕获恢复 | ✗ | ✗ | **✓** |
| 远程剪贴板快捷键映射 | ✗ | ✗ | **✓** |
| Swap Alt & Win keys | ✗ | ✓ | ✓ |
| Show local cursor | ✗ | ✓ | ✓ |
| 禁用输入法 | ✗ | ✓ | ✓ |
| 自定义远程分辨率 | ✗ | ✓ | ✓ |
| 麦克风重定向 | ✗ | ✓ | ✓ |
| Video AI Enhancement | ✗ | ✓ | ✓ |
| 实时带宽显示 | ✗ | ✓ | ✓ |
| GitHub Actions CI | ✗ | ✓ | ✓ |
| UI 美化（主题色/圆形头像） | ✗ | ✓ | ✓（蓝色改版） |

---

## 五、构建与使用

```bash
# 克隆后初始化子模块
git submodule update --init --recursive

# macOS 构建
qmake6 moonlight-qt.pro
make release

# 首次运行需要授予辅助功能权限：
# 系统设置 → 隐私与安全性 → 辅助功能 → 添加 Moonlight
```

---

## 六、致谢

- [moonlight-stream/moonlight-qt](https://github.com/moonlight-stream/moonlight-qt) — 上游项目
- [qiin2333/moonlight-qt](https://github.com/qiin2333/moonlight-qt) — 本分支基础 fork
- [Yundi339](https://github.com/Yundi339) — 远程分辨率、本地光标等特性贡献
