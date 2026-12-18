# 云熙 · macOS Electron 客户端

用 **Electron + React 19 + coss ui** 重做的聊天前端。它替代了手写 SwiftUI 外壳，
目的很直接：用现成的开源 React 源码，把界面做得更像一个**安静的 macOS 通信/写作工具**，
而不是“AI 聊天机器人”。

![云熙 Electron 客户端](docs/screenshot.jpg)

## 它长什么样

- **浅纸色 + 海玻璃 + 墨绿**：背景是低透明度的水纹 + 晨雾渐变；侧栏、composer、菜单是轻玻璃。
- **没有 AI 味的元素**：没有紫色渐变、霓虹光晕、星芒/魔法图标、机器人头像、巨大的
  “How can I help you today”；助理正文是直接排在纸面上的文字，不是 AI 气泡。
- **自己的身份**：暖沙色的「熙」小印章 + 深墨绿的用户气泡；标题用系统 SF Pro / 苹方。
- **macOS 细节**：原生红绿灯、隐藏式标题栏、可拖动窗口、`Enter` 发送 / `Shift+Enter` 换行、
  ⌘ 菜单、细滚动条、顶部透明遮罩淡出、减少动态效果支持。
- **完整聊天**：历史会话 / 搜索 / 新对话 / 切换会话 / 思考档位 / 流式回复 / 错误提示；
  聊天记录仍然由原来的 Rust `chat-server` 读写，UI 不拥有持久化。

## 开源基座

主聊天 UI 直接来自 **[coss ui](https://coss.com/ui)**（原 Origin UI，MIT，`cosscom/ui`）：

- `src/components/chat/` — ChatConversation / ChatMessage / ChatTypingIndicator / 滚动 hook 等（源码复制）
- `src/components/ui/composer.tsx` — 自适应高度输入框、Enter 提交、可访问的提交按钮
- `src/components/ui/*` — 用 `@coss/style` 初始化时安装的完整 coss 组件集（目前只用了其中一部分，后续可继续用）
- `src/app.css` — 我们的主题覆盖与云熙自己的视觉（不是 coss 默认样式）

其他依赖与素材见 [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md)。
选择理由和本轮设计记录见 [`../../../docs/ELECTRON-CHAT-UI-20261218.md`](../../../docs/ELECTRON-CHAT-UI-20261218.md)。

## 架构

```text
React renderer (src/App.tsx)
   │  window.yunxi: start / send / newChat / openSession / setEffort / onEvent
   ▼  contextBridge（electron/preload.cjs）— 仅白名单 IPC，无 Node 暴露
Electron main (electron/main.cjs)
   │  spawn: target/release/yunxi-bot chat-server --resume --chat-only
   ▼  stdin/stdout 逐行 JSON
Rust chat-server  ──►  Qwen4 AD-4bit（本机 mlx-serve :11234）
   └──►  data/sessions（与 CLI 完全同一份会话数据）
```

- 主进程不解析聊天业务，只做进程生命周期、stdio 行缓冲、事件转发和少量 app 能力
  （打开数据目录、退出/单实例、菜单）。
- renderer 按协议事件维护 UI 状态：`history` / `ready` / `sessions` / `session` /
  `opened` / `delta` / `reply` / `effort` / `error`。
- **重新载入**时主进程会先停掉旧子进程，再启动一个新的 `chat-server --resume`，
  新 renderer 可以重新拿到 history / ready / sessions。
- 临时调试可设 `YUNXI_DEBUG_PORT`（如 `9333`）打开 Chromium CDP；日常启动不设置，不暴露调试端口。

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

`YUNXI_REPO_ROOT` 不设时，主进程会从自身路径向上寻找 `target/release/yunxi-bot`；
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

仓库根目录的 `启动云熙聊天.command` 会：
1. 按需拉起本机 `mlx-serve`（512K / kv-quant 8）；
2. 优先启动 `target/macos/云熙.app`，旧 SwiftUI 版 `云熙聊天.app` 作为 fallback。

一键启动脚本和 `scripts/build-macos-chat-electron.sh` 都会显式清掉
`ELECTRON_RUN_AS_NODE`，避免从 DeepSeek Harness / 其他 Node 环境继承到该变量。

> 为什么 .command 不用 `open`：打包版落在 `~/Documents/...`（其 target 是
> `~/Desktop/YunXi bot` 的软链）时，经 LaunchServices 启动会让系统对新的 bundle id
> 弹“访问桌面文件夹”的 TCC 授权，未点“允许”前 chat-server 子进程会卡在 dyld open。
> `.command` 直接 exec app 二进制，继承 Terminal 已有的权限，就不会卡住。
> 直接双击 `云熙.app` 时如果系统问访问桌面文件夹，选择允许即可。

### 临时数据目录验收

不想污染真实聊天记录时，可把 `data/`（排除 models 或把 models 做只读软链）复制到临时目录，
然后：

```bash
YUNXI_BOT_HOME=/tmp/yunxi-electron-testdata \
  YUNXI_REPO_ROOT="$BOT" YUNXI_DEBUG_PORT=9333 \
  env -u ELECTRON_RUN_AS_NODE ./node_modules/.bin/electron .
```

这轮已用临时 home 验收：发送、流式逐字、新建/切换会话、重新载入恢复、思考档位切换。
真实历史没有写入。

## 文件地图

| 路径 | 作用 |
|---|---|
| `electron/main.cjs` | 窗口、菜单、单实例、spawn chat-server、stdio 行解析、IPC、生命周期 |
| `electron/preload.cjs` | `window.yunxi` 白名单 API（contextBridge） |
| `src/App.tsx` | 应用状态机 + 侧栏/顶栏/消息流/空态/菜单/composer 组合 |
| `src/app.css` | 云熙视觉：纸感环境、玻璃、墨绿气泡、纸面正文、菜单、响应式 |
| `src/index.css` | coss ui 初始化生成的 tokens / Tailwind 入口（保留，少量覆盖在 app.css） |
| `src/components/chat/` | coss ui Chat 源码（MIT） |
| `src/components/ui/` | coss ui 组件源码（MIT） |
| `src/lib/bridge.ts` | Electron 桥类型、会话规范化、数量/时间展示 |
| `src/assets/water-texture.jpg` | Suraj Gaud 的水纹素材（环境底纹，低透明度） |

## 已知边界 / 下一步

- 目前仍是 **chat-only**：不接工具调用、审批卡片、电脑操作、记忆面板。
- 不显示 markdown 富文本/代码块渲染，正文按纯文本（保留换行）呈现。
- 还没有深色模式；当前只有这一套“清晨纸面”浅色主题。
- `.app` 是 arm64 ad-hoc 签名，仅本机自用；没有公证/自动更新。
- `mlx-serve` 的启动仍由 `启动云熙聊天.command` 负责；单独直接双击 `.app` 时只连接后端，
  不会自动拉起模型。
- coss UI 的完整组件集已安装（由 `@coss/style` 初始化），目前只用 chat/composer；以后要加
  dialog、tooltip、sidebar 等可直接从 `src/components/ui` 取。
