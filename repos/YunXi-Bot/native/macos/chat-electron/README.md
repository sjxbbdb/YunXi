# 云熙 · macOS Electron 客户端（单入口主对话）

用 **Electron + React 19 + coss ui** 做的聊天前端。它替代了手写 SwiftUI 外壳，目的很直接：
用现成的开源 React 源码，把界面做得像一个**安静的 macOS 通信/写作工具**，而不是“AI 聊天机器人”。

**当前是单入口版本**：整扇窗口只有一封连续的主对话，没有会话列表 / 搜索 / 新对话 / 切换会话。
这是按 DeepSeek Harness 的文章 *Exploring Super-agent Design: Towards a More Autonomous Agent System* 改的：
用户只面对一个像人的主对话（Router），真正的任务由后台路由给 Worker，session 是系统实现细节。
阅读笔记见 [`../../../docs/SUPER-AGENT-NOTES-20261218.md`](../../../docs/SUPER-AGENT-NOTES-20261218.md)，
改版记录见 [`../../../docs/ELECTRON-SINGLE-ENTRY-20261218.md`](../../../docs/ELECTRON-SINGLE-ENTRY-20261218.md)。

![云熙单入口空态](docs/screenshot.jpg)

## 它长什么样

- **浅纸色 + 海玻璃 + 墨绿**：低透明度水纹 + 晨雾渐变环境；顶部身份条、composer、菜单是轻玻璃。
- **单入口**：没有侧栏、没有会话行；顶部一枚居中的 `熙 · 云熙 / 主对话 · 在线 · 本机` 玻璃身份条，
  右上角 `…` 只有回答方式、打开数据目录。
- **没有 AI 味**：没有紫渐变、霓虹光、星芒、机器人头像、大号 “How can I help”；
  助理不套气泡，直接信纸正文；用户气泡是深墨绿。
- **macOS 细节**：系统 SF Pro / 苹方字体、原生红绿灯、隐藏标题栏、可拖动窗口、
  `Enter` 发送 / `Shift+Enter` 换行、细滚动条、减少动态效果支持。
- **完整聊天**：流式回复、错误提示、回答方式（自动 / 思考 / 不思考）、启动自动续上当前会话。

## 现在是什么 / 不是什么

**是**：一个可用的单入口聊天客户端，接现有 Rust `chat-server --resume --chat-only`；聊天记录仍由后端读写；
`session` 仍在后端，但不再作为 UI 概念暴露。

**还不是**：文章里的完整 Super-agent。具体尚未实现：

- Router / Worker 两层：现在只有一个 `chat-server` 会话，不会把 topic 路由给多个 Worker；
- Triggers / 两级过滤 / 订阅直通 / Watchdog / 跨设备执行环境；
- 任务面板或“需要人工决定”的收件箱；为避免假 UI，暂时不做；
- 多通道入口（IM / 邮件 / GitHub / 日历）。

等后端具备真实的 Router/Worker 与任务状态后，再在单入口旁加“只显示需要人的事”的轻量面板——而不是把 session 列表搬回来。

## 开源基座

主聊天 UI 来自 **[coss ui](https://coss.com/ui)**（原 Origin UI，MIT，`cosscom/ui`）：

- `src/components/chat/` — ChatConversation / ChatMessage / ChatTypingIndicator / 滚动 hook 等（源码复制）
- `src/components/ui/composer.tsx` — 自适应高度输入框、Enter 提交、可访问的提交按钮
- `src/components/ui/*` — `@coss/style` 初始化时安装的 coss 组件集（当前只用其中一部分）
- `src/app.css` — 云熙自己的视觉覆盖（不是 coss 默认样式）

其他依赖与素材见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。

## 架构

```text
React renderer (src/App.tsx)  ——  单入口主对话
   │  window.yunxi: start / send / setEffort / openDataDir / getInfo / onEvent
   ▼  contextBridge（electron/preload.cjs）— 白名单 IPC，无 Node 暴露
Electron main (electron/main.cjs)
   │  spawn: target/release/yunxi-bot chat-server --resume --chat-only
   ▼  stdin/stdout 逐行 JSON
Rust chat-server  ──►  Qwen4 AD-4bit（本机 mlx-serve :11234）
   └──►  data/sessions（实现细节，不在 UI 展示）
```

- 主进程不解析聊天业务，只做进程生命周期、stdio 行缓冲、事件转发和少量 app 能力。
- renderer 事件：`history` / `ready` / `delta` / `reply` / `effort` / `error` / `__starting` / `__error` / `__exit`；
  `sessions` / `session` / `opened` 即便后端发来也不会变成 UI 列表。
- **重新载入**时主进程先停旧子进程再启动新的 `--resume`，新 renderer 可重新拿到 history/ready。
- 临时调试可设 `YUNXI_DEBUG_PORT`（如 `9333`）打开 Chromium CDP；日常启动不暴露调试端口。

## 跑起来

### 开发 / 直接跑

```bash
cd "$(git rev-parse --show-toplevel)/repos/YunXi-Bot/native/macos/chat-electron"

# 首次：装依赖，并确保 Electron binary 已解压（npm 11 可能跳过 postinstall）
npm ci
node node_modules/electron/install.js

# 构建 renderer，然后接真实后端启动
npm run build
env -u ELECTRON_RUN_AS_NODE \
  YUNXI_REPO_ROOT="$(cd ../../.. && pwd)" \
  ./node_modules/.bin/electron .
```

`YUNXI_REPO_ROOT` 不设时，主进程从自身路径向上寻找 `target/release/yunxi-bot`；
需要先有 `cargo build --release` 产出的后端，以及 `data/`（通常是本机旧 checkout 的软链）。

### 打包成 .app 并一键启动

```bash
cd "$(git rev-parse --show-toplevel)/repos/YunXi-Bot"
bash scripts/build-macos-chat-electron.sh
# 产物：target/macos/云熙.app（ad-hoc 签名，仅本机使用）
# 然后（任选其一）：
bash ../../启动云熙聊天.command         # 仓库根的一键脚本（按需拉起 mlx-serve）
# 或者只启动 app 二进制（已有 mlx-serve 时）：
env -u ELECTRON_RUN_AS_NODE YUNXI_REPO_ROOT="$PWD" \
  "target/macos/云熙.app/Contents/MacOS/云熙"
```

仓库根的 `启动云熙聊天.command` 会按需拉起 `mlx-serve`，并优先启动 `target/macos/云熙.app`；
旧 SwiftUI 版 `云熙聊天.app` 是 fallback。

> 为什么 `.command` 不用 `open`：打包版位于 `~/Documents/...`（`target` 是指向 `~/Desktop/YunXi bot` 的软链）。
> 经 LaunchServices 启动的新 bundle id 会触发“访问桌面文件夹”的 TCC 授权，未点允许前 chat-server 子进程会卡在 dyld open。
> `.command` 直接 exec app 二进制，继承 Terminal 已有权限，不会卡住。直接双击 `.app` 时若系统询问，选择允许即可。

### 临时数据目录验收

不想污染真实聊天记录时，可把 `data/`（排除 `models` 或把 models 做只读软链）复制到临时目录：

```bash
YUNXI_BOT_HOME=/tmp/yunxi-single-testdata \
  YUNXI_REPO_ROOT="$BOT" YUNXI_DEBUG_PORT=9333 \
  env -u ELECTRON_RUN_AS_NODE ./node_modules/.bin/electron .
```

这轮用临时 home 验收了：单入口启动、无侧栏/搜索框、发送“在吗？”（rows 20→22）、重新载入恢复 rows 22。
真实聊天记录没有写入测试消息。

## 文件地图

| 路径 | 作用 |
|---|---|
| `electron/main.cjs` | 窗口、菜单、单实例、spawn chat-server、stdio 解析、IPC、生命周期 |
| `electron/preload.cjs` | `window.yunxi` 最小白名单（无会话列表/切换 API） |
| `src/App.tsx` | 单入口状态机：主对话、事件处理、流式、菜单、空态、composer |
| `src/app.css` | 云熙视觉：纸感环境、玻璃身份条/composer/菜单、墨绿气泡、纸面正文 |
| `src/index.css` | coss ui 初始化生成的 tokens / Tailwind 入口 |
| `src/components/chat/` | coss ui Chat 源码（MIT） |
| `src/components/ui/` | coss ui 组件源码（MIT） |
| `src/lib/bridge.ts` | Electron 桥类型 |
| `src/assets/water-texture.jpg` | Suraj Gaud 的水纹素材（低透明度环境底纹） |

## 已知边界 / 下一步

- **chat-only**：不接工具调用、审批卡片、电脑操作、记忆面板。
- 不显示 markdown 富文本 / 代码块，正文按纯文本保留换行。
- 还没有深色模式；当前只有这一套“清晨纸面”浅色主题。
- 当前只呈现一个主对话；数据目录里仍有多条旧 session，但 UI 不提供切换。
- 暂时没有 Worker 路由、任务面板、多通道入口、Watchdog —— 这些属于 Super-agent 的系统层，等后端做了再上对应界面。
- `.app` 是 arm64 ad-hoc 签名，仅本机自用；没有公证/自动更新。
- `mlx-serve` 的启动仍由 `启动云熙聊天.command` 负责；单独直接双击 `.app` 时只连接后端，不会自动拉起模型。
