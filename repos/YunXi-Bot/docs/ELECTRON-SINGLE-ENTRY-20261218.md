# 云熙 Electron：单入口主对话改版（2026-12-18 22:49）

> 这是当前版本。前一轮“多会话侧栏”的界面记录在 [ELECTRON-CHAT-UI-20261218.md](ELECTRON-CHAT-UI-20261218.md)（已不作为当前界面）。
> 背景文章阅读笔记：[SUPER-AGENT-NOTES-20261218.md](SUPER-AGENT-NOTES-20261218.md)。

![云熙单入口空态](screenshot-single-entry.jpg)

## 为什么要再改

用户指出：**不要多会话列表**；想要的是 DeepSeek Harness 在 2026-11-01 的架构文章
《Exploring Super-agent Design: Towards a More Autonomous Agent System》里说的那种 Agent：
**用户只有一个会话入口，负责沟通；剩下的路由到其他地方（后台 Worker / 工具 / 执行环境）。**

那篇文章最关键的两句，正好否定了“把 sessions 摆到侧栏让用户管理”的做法：

> “Sessions should be an implementation detail of the system, not a mental burden on its users.”
>
> “a personal agent usually offers only a single chat page... the backend can dispatch a separate Worker for each topic to work on tasks and draft replies in parallel.”

所以这轮不是加功能，而是**把界面收成一个入口**。

## 当前界面

- 整扇窗口就是一封连续的主对话（不再有侧栏 / 会话列表 / 搜索 / 新对话 / 切换会话）。
- 顶部只有一枚居中的轻玻璃身份条：`熙` 印章 + `云熙` + `主对话 · 在线 · 本机`；右上角一个 `…` 菜单。
- 对话正文沿用纸感 / 海玻璃 / 墨绿：助理是信纸正文（无 AI 气泡），用户是深墨绿气泡，系统字体，环境底纹很淡。
- 底部是同样的自适应玻璃 composer；`Enter` 发送，`Shift+Enter` 换行。
- `…` 菜单只留两件事：`回答方式`（自动 / 思考 / 不思考）和 `打开数据目录`。没有"新对话/刷新会话/切换会话"。
- 启动时后端仍是 `yunxi-bot chat-server --resume --chat-only`：自动续上当前会话。**session 还在后端存着，但用户不再看见它**。
- 空态：印章 + “云熙在。” + “今天想聊点什么？”；没有 AI 英雄文案、没有多会话空列表。

## 代码上改了什么

| 位置 | 改动 |
|---|---|
| `native/macos/chat-electron/src/App.tsx` | 删除 sessions / activeSession / search / sidebarOpen / newChat / openSession / refresh 等状态与 JSX；单主对话事件处理；顶部改为居中玻璃身份条 |
| `src/app.css` | 删除侧栏、会话行、搜索框、窄轨等 ~270 行 CSS（973 → 702 行）；顶部改玻璃胶囊；正文限制为 780px 阅读宽度 |
| `src/lib/bridge.ts` | 去掉 `newChat` / `openSession` / `listSessions` / `respondApproval` / 会话数据模型；只保留 start / send / setEffort / openDataDir / getInfo / onEvent |
| `electron/preload.cjs` | 同步收窄白名单；不再暴露会话列表/切换/新建 API |
| `electron/main.cjs` | 删掉 `chat:new` / `chat:open` / `chat:listSessions` / `chat:approval` 的 IPC handler；仍保留 chat-server 协议与 `--resume` |

**没有改 Rust 后端**。`chat-server` 仍然可以处理 `new/open/list_sessions`（协议未动），只是这个 UI 不再暴露这些入口。

## 没有做什么（重要，避免误解）

- **还没有真正的 Router / Worker 两层层。** 当前后端仍是一个 `chat-server` 会话；消息不会按 topic 分派到多个 Worker。
- **没有任务/人工介入面板。** 文章说这是开放问题（8.2），原型里用“只显示需要人处理的事”的 Panel。我们打算等后端真有任务/Worker 状态再做，先不放一块假 UI。
- **没有跨通道入口**（IM / 邮件 / GitHub / 日历），没有 Triggers 两级过滤、订阅直通、Watchdog、凭据隔离等。那些是系统层后续。
- **当前只有一个长对话**：旧的多会话仍然在 `data/sessions` 里，但 UI 不再提供切换；之后若要找回旧会话，需要走 CLI/数据层，或等 Router 提供“任务/上下文”入口。
- 仍无 markdown 富文本、深色模式；`.app` 仍 arm64 ad-hoc，本地使用。

## 验收（2026-12-18 22:50–22:54，临时数据目录）

- 构建：`npm run build` ✓、`npm run typecheck` ✓、`npm run lint` ✓。
- 启动：`主对话 · 在线 · 本机`，rows = 20；页面中 `aside` 不存在、搜索框不存在、没有会话列表项 ✓。
- 发送（临时 home）：在真实输入框打“在吗？”并点击发送，rows 20 → 22；用户气泡 + 云熙回复；composer 清空 ✓。
- 重新载入：主进程 `chat:start` 重启 `--resume`，rows 22 恢复；状态仍在线 ✓。
- 空态（脱敏 demo home）：整屏纸面 + 居中玻璃身份条 + “云熙在。/ 今天想聊点什么？” + composer ✓。
- 之前已验证、这次代码路径保留的：流式 `delta` 追加、`reply` 收尾、`error` notice、菜单档位切换。
- 没有在真实聊天记录上发送过测试消息。

## 下一步（按文章的顺序）

1. **先把 UI 概念稳定**：一个始终存在的主对话入口；任务/状态以后单独做“只显示需要人的事”的轻量面板，而不是会话列表。
2. **后端 Router/Worker**：Router session 负责和人说话 + 分派（不给它执行工具）；Worker 独立上下文、工具、只向 Router 汇报；Worker 之间不直接回复用户。
3. **Triggers + Threads**：把实际入口（聊天、通知、日历、邮件、GitHub…）抽象成来源；先做程序化过滤，再语义判断。
4. **异步与 Watchdog**：后台任务不阻塞主对话；Watchdog 检查进展与漂移。
5. **再考虑跨设备与云端分离**：本机先跑通单入口 + 本地 Worker，再谈计算/状态/环境解耦。

> 参考：DeepSeek Harness, *Exploring Super-agent Design: Towards a More Autonomous Agent System*, 2026-11-01.
> 原文 <https://x.com/DeepSeekHarness/status/2116857257245987236> ·
> 原型 <https://github.com/deepseek-ai/dsh-superagent-prototype>。
