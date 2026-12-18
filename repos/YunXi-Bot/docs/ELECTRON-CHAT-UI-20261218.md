# 云熙 Electron 聊天前端：纸感 / 海玻璃 / 墨绿（2026-12-18）

> **历史版本说明（22:49 更新）**：本文记录的是最初带多会话侧栏的版本（commit `b3acc468`）。用户随后明确不要多会话列表，界面已按 DeepSeek Harness 的 Super-agent 思路改成**单入口主对话**；当前版本见 [ELECTRON-SINGLE-ENTRY-20261218.md](ELECTRON-SINGLE-ENTRY-20261218.md)。本文保留作为视觉/实现过程记录。

> 对应代码：`native/macos/chat-electron/`
> 对应 App：`target/macos/云熙.app`
> 一键启动：仓库根 `启动云熙聊天.command`（Electron 版优先，SwiftUI 旧版 fallback）

## 为什么换

上一版用 SwiftUI 把 21st.dev 的三个 React 组件逐个翻译成原生代码，做到最后发现：

- 数值能对，但组件里的交互、布局细节、后续改动都要在 SwiftUI 里再抄一遍；
- 21st 的 Liquid Glass 源文件本身就是 React/Tailwind/SVG，直接跑源码最省事；
- 用户明确说：**“不要把前端搞得太有 AI 味。”**

于是去搜了可免费复制源码的开源前端汇集。最后选的是 **[coss ui](https://coss.com/ui)**（原 Origin UI，MIT，`cosscom/ui`）的 **Chat + Composer** 源组件：

- 它是通信产品式的聊天（消息、回复、输入框、已读/表情等），不是“AI 舱”组件；
- Chat UI 整套源码可直接通过 shadcn registry 装进 Vite/React 项目；
- 视觉默认干净克制，有足够的 token 和 CSS 覆盖空间；
- **MIT**，可以合法复制进自己的项目并修改。

备选里：assistant-ui 很专业但更偏 AI runtime；Kokonut UI 有很漂亮的 AI prompt/agent 组件，但更“AI 产品”；Magic UI / Cult UI 更适合营销页动效；React Bits / Animate UI 是 MIT + Commons Clause（可免费用在产品，不能转卖/再分发组件本身），不是严格 OSI 开源。所以这轮主基座只用 coss ui。

## 审美决定：不做“AI 舱”

明确避开这些 AI 前端套路：

- ❌ 紫色 / 蓝紫渐变、霓虹 glow、网格背景、星芒 / Sparkles 图标
- ❌ 居中的大 “How can I help you today?” 英雄区
- ❌ 机器人头像、发光 orb、模型能力卡片、玻璃拟态 + 光斑堆满
- ❌ 每个气泡都像“AI 回复”，以及“正在思考 / Thinking…”的浮夸状态
- ❌ “AI 助手 / 你的智能伙伴 / powered by LLM”这种文案

这版换成一套更接近 **macOS 笔记 / 信息 / 手账工具** 的视觉：

| 层 | 决定 |
|---|---|
| 环境背景 | 暖纸底 + 低透明度、模糊的水纹（Suraj Gaud 素材）+ 海玻璃绿 / 暖沙色径向光；静态，不动画 |
| 侧栏 | 一整块 26px 圆角浮起的纸玻璃；品牌章、搜索、最近会话、底部本机状态 |
| 品牌 | 暖沙色「熙」小印章；与用户墨绿气泡形成冷暖对 |
| 助理消息 | 不用气泡：`云熙` + 小印章 + 直接排在纸面上的正文（15px / 1.74），像一封信 / 一条安静的留言 |
| 用户消息 | 深墨绿气泡 + 暖白字；仅此一处高对比色 |
| Composer | 单行自适应玻璃条；`layout="adaptive"`，多行自动展开；发送键是墨绿圆形箭头 |
| 菜单 | 更实的 97.5% 纸白玻璃，避免透出背后文字 |
| 字体 | macOS 系统 `-apple-system / SF Pro / 苹方`，不是默认 Inter；更有原生感 |
| 文案 | “云熙在。” / “今天想聊点什么？” / “云熙正在写…” / “和云熙说点什么…”；没有 AI 字样 |
| 动效 | 仅 coss 自带的消息入场、typing 小点、菜单 140ms；尊重 `prefers-reduced-motion` |
| 图标 | Lucide 线性图标；不用 Sparkles |

顶部消息用透明 `mask-image` 做淡出（不是纯色渐变），不会在纸纹背景上出现色带。

## 架构

```text
React 19 renderer (src/App.tsx)
   │  window.yunxi: start / send / newChat / openSession / setEffort / listSessions / onEvent
   ▼  contextBridge（electron/preload.cjs）— 最小白名单，无 Node 暴露
Electron main (electron/main.cjs)
   │  spawn: target/release/yunxi-bot chat-server --resume --chat-only
   ▼  stdin/stdout 逐行 JSON
Rust chat-server  ──►  Qwen4 AD-4bit（本机 mlx-serve :11234）
   └──►  data/sessions（与 CLI 使用的同一份数据）
```

主进程职责：

- 找 `YunXi-Bot` 根（`YUNXI_REPO_ROOT` → 从 `__dirname` / `app.getAppPath()` / `process.execPath` 向上找 `target/release/yunxi-bot`）；
- 启动 `chat-server --resume --chat-only`，设置 `YUNXI_BOT_HOME`；
- 读 stdout 行 → `webContents.send("chat:event", event)`；stderr 写入 `data/logs/electron-chat-server.log`；
- 首次启动 / 页面重新载入时重启子进程（`--resume`），旧子进程的迟到事件被 `chatChild === child` 检查丢弃；
- 菜单、单实例、`openDataDir`、退出清理。

renderer 事件映射：

| 事件 | UI |
|---|---|
| `history` | 追加用户/助理消息（按 `role` 映射） |
| `ready` | 在线、会话 id、请求 `listSessions`、滚到底 |
| `sessions` | 侧栏列表（`id / preview / turns / updated_at / has_history`） |
| `session` | 新对话：清空消息、切会话、退出 busy |
| `opened` | 打开历史：结束 loading、滚到底 |
| `delta` | 追加 / 拼接流式 assistant 文本；显示 typing 到首字 |
| `reply` | 用最终文本替换流式消息；退出 busy |
| `effort` | 更新“自动 / 思考 / 不思考” |
| `error` | 纸灰色 notice，不弹窗打断 |
| `__starting` / `__error` / `__exit` | 离线/连接中状态、离线 notice |

## 过程中踩到的坑（已修）

1. **coss 的 `ChatBubble` data-slot 被上层覆盖**：`ChatMessageBubble` 传了 `data-slot="chat-message-bubble"`，最初 CSS 写 `[data-slot="chat-bubble"]` 不生效；改为 `[data-slot="chat-message-bubble"].outgoing-bubble`。
2. **Composer 默认两行**：`layout` 默认 `stacked`（输入行 + 按钮行，96px）；改 `layout="adaptive"` 后单行 53px，多行自动在下方展开按钮。
3. **顶部色带**：`ChatConversation` 的 ScrollArea 自带 `from-popover` 淡出，和带纹理的背景不匹配；关掉该伪元素，用透明 mask 做 26px 淡出。
4. **重新载入后空白**：renderer 重新载入会再调 `chat:start`，但主进程 `chatStarted` 为 true 时原先直接返回，不会重发 history/ready；现在 `chat:start` 若已在跑先停旧子进程再 spawn，并检查旧子进程 exit 不污染新会话。
5. **ESLint 上游报错**：coss 源码和 react-hooks v7 的 refs / immutability 规则不兼容；`eslint.config.js` 把 vendored 的 coss 目录忽略，只 lint 我们自己的 `App.tsx` / `bridge.ts` / `main.tsx`。
6. **`@import "geist"` 在 Vite 下无法解析**：coss 模板自带，但我们的字体是系统字体，删掉即可。
7. **Electron postinstall 被 npm 11 allowScripts 跳过**：需要 `node node_modules/electron/install.js` 才解压缓存里的 Electron.app（README 已写）。
8. **`.app` 经 `open` 启动会卡 TCC**：打包版位于 `~/Documents/...`（`target` 是指向 `~/Desktop/YunXi bot` 的软链）。经 LaunchServices 启动的新 bundle id `local.yunxi.bot.electron` 会弹 **Desktop 文件夹访问授权**；未点允许前，spawn 的 chat-server 子进程卡在 dyld `open`。`启动云熙聊天.command` 改为直接 exec `云熙.app/Contents/MacOS/云熙`，继承 Terminal 权限，不弹也不卡；app 启动后是前台应用。

## 打包

```bash
cd repos/YunXi-Bot
bash scripts/build-macos-chat-electron.sh
# target/macos/云熙.app — 290 MB，arm64，ad-hoc signed
```

脚本直接复制缓存的 Electron runtime（不引入 electron-builder）：

- `Contents/MacOS/Electron` → `Contents/MacOS/云熙`
- `Info.plist`：`CFBundleDisplayName=云熙`、`CFBundleIdentifier=local.yunxi.bot.electron`、`CFBundleIconFile=AppIcon`、版本 0.1.0
- 图标：复用 `native/macos/chat/icon/AppIcon.icns`（酒红印章「熙」）
- `Contents/Resources/app/`：`package.json` + `electron/main.cjs` + `electron/preload.cjs` + `dist/`
- 移除 `default_app.asar`、`electron.icns`
- `codesign --force --deep --sign -` + `--verify --deep --strict`

## 验证记录（2026-12-18 22:25–22:35）

构建：

- `npm run build` ✓
- `npm run typecheck` ✓
- `npm run lint` ✓（仅云熙自己的 TS/TSX；coss vendored 源码忽略）
- `bash scripts/build-macos-chat-electron.sh` ✓（签名校验通过）

在 **临时数据目录**（不写真实聊天记录）里用 CDP 验收：

- 启动：`在线 · 本机`，历史 20 条，侧栏 10 个会话 ✓
- **重新载入**：旧 chat-server 35839 → 新 35882，history 20 条仍在，在线 ✓
- **发送**：真实输入框打字 → 点发送，rows 20→22，用户墨绿气泡 + 助手回复，composer 清空，会话列表刷新为 `11 轮 · 22:28` ✓
- **流式**（“思考”档）：typing 先出现；assistant 文本长度 7 → 55 → 77 增长后稳定，rows 22→24 ✓
- **新对话**：rows 0，空态“云熙在。/ 今天想聊点什么？” ✓
- **切换历史会话**：点“在吗？…”→ rows 144，active 正确，滚到底 ✓
- **更多菜单**：回答方式三项 + 刷新列表 + 打开数据目录；切换“不思考/自动”正常关闭并写回 `effort` ✓
- **打包版**：直接 exec `云熙.app/Contents/MacOS/云熙` 连临时 home，rows 24，在线 ✓；`open --env …` 暴露 TCC 问题后改用 .command 直接启动 ✓
- **脱敏 demo**：另建无 sessions/ledger 的 demo home，空态 + 一条受控便签对话正常，用其空态做 README 截图 ✓

未在真实聊天记录上发送测试消息；`cargo test` 本轮未改 Rust，不需要重跑（上一轮 1312 passed）。

真实数据截图与验收图保存在 `data/acceptance/electron-chat-20261218/`（git 忽略，不提交私人聊天）。

## 文件

- 前端：`native/macos/chat-electron/`（`README.md` 有运行/架构/边界）
- 构建脚本：`scripts/build-macos-chat-electron.sh`
- 启动脚本：仓库根 `启动云熙聊天.command`
- 旧 SwiftUI 版：仍保留，commit `8baf1f7c`；`云熙聊天.app` 仍是 fallback
- 第三方许可：`native/macos/chat-electron/THIRD_PARTY_NOTICES.md`

## 下一步

- 深色模式？先不急着加；当前浅色纸面是完整方向。
- 富文本 / 代码块 / 链接渲染（现在是纯文本保留换行）。
- 工具调用与审批卡片（Electron 侧可做，但 chat-only 阶段先不碰边界）。
- 把 `mlx-serve` 也交给 app 自己按需拉起（现在由 `.command` 负责）。
- 想加 coss 的 dialog/tooltip/sidebar 等，直接从 `src/components/ui` 取；想加一点点高级动效，可考虑 Magic UI / Cult UI 的单个组件（MIT），但克制使用。
