# 云熙 · Liquid Glass 外壳（2026-12-18）

> 这一版是 SwiftUI 原生复刻，commit `8baf1f7c`。之后默认外壳已切到 Electron/React + coss ui Chat，见 [ELECTRON-CHAT-UI-20261218.md](ELECTRON-CHAT-UI-20261218.md)；本文保留为设计参考。

这次不是看截图猜样式，而是把 21st.dev 上选中组件的源码取下来，按源码里的结构、数值、颜色和动效在原生 SwiftUI 里复刻。

- 侧栏：`Liquid Glass Expandable Sidebar`（MIT，Troy Lorents / Automate Flows）
- 输入框：`AI Prompt Input Box`（Mosaic Kit，Kedhareshwer Naidu）
- 水光背景：`Liquid Glass`（Suraj Gaud）
- 顶部胶囊：`Apple Liquid Glass Switcher` 的液态玻璃思路（用原生 `glassEffect` 实现，段位文案改成了云熙的「自动 / 思考 / 不思考」）
- 消息区：`Chat With Model Menu (chat-02)` 的对话优先排版 + 暖色用户气泡

## 按源码复刻了什么

### 背景 — Suraj `Liquid Glass`

- 源码实际不是视频，而是 1480×1480 的水纹图 `Resources/water-texture.jpg`（来源：组件 CDN 素材，见 `Resources/README.md`）+ `background-position: 0 → -1000%`，`60s linear infinite`。
- 等价实现：每 6s 走一个图块高度（60s/10 块），`LiquidBackdrop` 用 3 块拼接循环，`reduceMotion` 时停住。
- 原图很亮，源码只承载一句 prompt；长聊天会难读。所以加了深青 scrim、暗角、上下压暗，正文再加黑字影。水纹依然从玻璃侧栏和 composer 里透出来。

### 侧栏 — `Liquid Glass Expandable Sidebar`

- 尺寸：展开 260px、收起 68px、圆角 26 / 32px、行高 44px、搜索框高 44px 圆角 13px。
- 品牌 mark：34×34、圆角 11、选中色底 + 内高光；标题 14/700，这里用 SF Pro 14 bold；说明文字 11px。
- 选中项：源码用 `--gn-selection`（accent 15% 混 card）和 44px 高的玻璃透镜；SwiftUI 用 `matchedGeometryEffect` 让选中透镜在会话之间滑动。
- 阴影/边缘：源码是 scrim 66% + face-light 4% + 多层 inset highlight；SwiftUI 用原生 `.glassEffect(.regular, in: RoundedRectangle)` + 渐变描边 + 深色投影近似。
- 图标：源码 17px / stroke 1.8；SwiftUI SF Symbols 15px medium（视觉重量对齐）。
- 未搬：GSAP Flip、嵌套目录、折叠时的悬浮 tooltip、明暗主题切换（当前只做深色）。

### 输入框 — `AI Prompt Input Box`

- 卡片：圆角 26、padding `22 / 18 / 16 / 24`、最大宽 720、`rgba(32,32,36,.62)` 玻璃底、阴影 `0 24 70 rgba(0,0,0,.5)`、1px `rgba(214,228,255,.13)` 描边 + 顶部高光。
- 输入：16px / 最小高 52 / 最大高 180；placeholder `#85868b`；点击聚焦后显示「和云熙说点什么…」。
- **打字 placeholder**：源码 900ms 后逐字打出示例 → 停留 2.2s → 每 14ms 删 3 个字 → 停 380ms 换下一条。`ComposerView.swift` 里的 `TypingPlaceholder` 用 `TimelineView` + 纯时间函数复刻；示例换成了云熙的日常句子。`reduceMotion` 或聚焦时静止。
- 工具行：model chip、prompt chips、回形针、发送键；高 32、圆角 10、字号 12.5、间距 8；发送键 38×38，Ember 渐变。
- Ember accent 取源码原值：`#fcc8a6 → #f49d70 → #e07a45`，glow `rgba(224,122,69,.42)`，ink `#3a1606`；发送键就绪时按源码 `ppc-ready` 的 2.4s 呼吸。
- 底部 `kbd` 提示：Enter / Shift + Enter，深色键帽 + 内描边。
- 未搬：平台选择、模型菜单的完整列表、附件文件选择、demo 的「build log / preview card」模拟。回形针当前只是占位（不可点）。
- 顶部多了 `Qwen4 · 512K` 的 model chip（为云熙本机模型信息），源码菜单行为未接。

### 消息区

- 用户气泡：`#fcc8a6 → #f49d70` 暖珊瑚渐变、深色字、22/8 连续角、白边 + 阴影。
- 助手：直接排在内容层（无气泡），26px 圆头像 + 白色正文；hover 才出现「复制」。
- 系统提示：低对比胶囊。
- 空会话：月亮/暖光图标 + 「云熙在。」。
- 顶部滚动淡出：文字滑到胶囊下方时渐隐，不用实色栏遮住。

## 文件

- `native/macos/chat-swiftui/LiquidBackdrop.swift`（新）
- `native/macos/chat-swiftui/Resources/water-texture.jpg`（新，来自 Suraj 组件）
- `native/macos/chat-swiftui/Theme.swift`、`ChatView.swift`、`ComposerView.swift`
- `native/macos/chat-swiftui/Info.plist`（0.4.0 / build 4）
- `scripts/build-macos-chat-swiftui.sh`（打包 Resources；新增 `LiquidBackdrop.swift`）

## 验收

- `bash scripts/build-macos-chat-swiftui.sh` 通过，0 warning。
- 真实窗口截图：水纹背景、系统 `glassEffect` 的侧栏/顶部胶囊/composer、Ember 气泡、打字 placeholder 都可见。
- `cargo build --release` / `cargo test`（Rust 后端）见本轮收尾记录。

## 没做 / 下一步

- 只做了深色；浅色需另配 scrim / glass 变量。
- 没有用源码的 SVG displacement filter（`filter: url(#glass-distortion)`）逐像素复刻；macOS 26+ 使用原生 Liquid Glass（`glassEffect`），更接近系统材质，且自动响应 Reduce Transparency / Increase Contrast。
- 附件、模型切换菜单、记忆/工具面板仍是后续；当前 `--chat-only` 只有聊天。
