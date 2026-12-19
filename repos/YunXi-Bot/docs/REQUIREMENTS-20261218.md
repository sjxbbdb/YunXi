# 云熙 · 当前需求整理（2026-12-18，收工快照）

> 用途：给下一次继续做的自己 / 协作者。**区分「用户要的」「已经实现的」「只是想法还没做的」。**
> 今天先不继续实现。

## 0. 用户原话（需求源头）

- “我打算做一个 mac 上的原生应用……要有苹果的质感，像是液态玻璃那种界面……以 YunXi-Bot 为基础。”
- “**不用搞多会话列表**，我的想法就是 DeepSeek 之前发的一个论文说的那种 agent，**只有一个会话入口，沟通交流，剩下的路由到其他地方**。”
- “**不要把前端搞得太有 AI 味**。”
- “**我打算让后台 worker 走云端模型，这样前台就只负责对话以及结果展示。**”
- “今天先不做了，整理一下我的需求。”

## 1. 一句话产品

**云熙：一个常驻、陪伴优先、本地优先的通用 personal agent。**
用户始终只面对一个像人的主对话（Router），聊天、托付、看结果都在这里；
需要干活的事情由后台 Worker 去做，用户不用管理 session、模型或工作线程。

当前阶段：先做好可演示、每天愿意打开的 macOS 桌面端；不追求一次做完 Super-agent 的全部模块。

## 2. 核心架构方向（来自 DeepSeek Harness 文章）

参考：DeepSeek Harness, *Exploring Super-agent Design: Towards a More Autonomous Agent System*（2026-11-01，X 长文，不是 arXiv 论文）。
阅读笔记：[SUPER-AGENT-NOTES-20261218.md](SUPER-AGENT-NOTES-20261218.md)。

### 2.1 两层

| 层 | 职责 | 不做什么 |
|---|---|---|
| **Router / 主对话** | 唯一对人说话；接收所有输入；维持全局连续性；做路由/分派；吸收 Worker 结果后组织回复给用户 | 不亲自执行重活；不把大量执行细节塞进自己上下文 |
| **Worker** | 上下文隔离；专职一个任务；可带工具；只向 Router 汇报 | 不直接面对用户；不在主对话里刷思维链/工具日志 |

- 用户视角的“一个对话”不等于底层的“一个 session”。
- session 是系统实现细节，不应成为用户的心智负担。
- 前台只保留**主对话 + 结果展示**；不要会话列表、搜索、切换会话、手动新建等 session 管理 UI。

### 2.2 模型分工（方向，未全部落地）

- **前台 Router**：优先留在**本地 Qwen4**（陪伴、隐私、可离线；当前 mlx-serve 跑的就是它）。
  - 也保留“Router 上云”的可能，但用户尚未确认；默认建议本地。
- **后台 Worker**：走**云端模型**（用户明确提出）。
  - 现有后端默认：`ModelAdapter::work()` → **DeepSeek Flash**（`deepseek-flash`，`tools: true`）。
  - 也支持换 OpenAI 兼容云端：`YUNXI_WORK_BASE_URL` + `YUNXI_WORK_MODEL` + `secrets/openai.key`。
  - `data/secrets/deepseek.key` 已存在（不打印内容）；云端实际调用尚未在本轮验收。

### 2.3 上云边界（硬要求，来自文章 8.4 + 项目安全约定）

- Worker 只拿**任务所需的最小上下文**；默认不把完整陪伴聊天史、用户画像、人格文件、密钥发给云端。
- 凭据不能进入模型上下文；不进日志/配置/回复。
- 前台要让用户知道“这次任务会上云”（文案/标记），费用与范围可控。
- **不可逆动作必须人工批准**；审批不能因为“降级/自动”被绕过；审批卡属于对话的一部分。
- Worker 的结果可以是结构化数据，但 Worker 的推理过程/工具日志默认不直接进入 UI。

## 3. 前端体验需求

### 3.1 必须

- macOS 桌面 App（Electron/React 客户端，当前路径）。
- **单入口**：打开就是唯一的“云熙”主对话；没有侧栏/会话列表。
- 有陪伴感、有品质感；像 macOS 原生通信/写作工具，而不是 AI 控制台。
- 支持正常聊天：发送、流式回复、错误提示、自动续上当前对话、重新载入恢复。
- 前台只展示**对话 + 结果**：
  - 任务处理中/完成/需要确认/失败 的状态与结果摘要；
  - 结果附件、来源、后续操作；
  - 不显示 Worker 内部 thinking / 工具调用流水。
- 视觉上继续沿用本轮定下的方向：浅纸色 + 海玻璃 + 墨绿；系统 SF Pro / 苹方；轻玻璃；助理信纸正文 + 用户墨绿气泡。
- 开源可复制的前端基座：**coss ui（MIT，原 Origin UI）Chat + Composer**，不依赖付费组件源。

### 3.2 明确不要

- ❌ 多会话列表 / 历史会话侧栏 / 搜索会话 / 手动切 session / “新对话”按钮（当前已移除）。
- ❌ 紫色渐变、霓虹 glow、星芒/Sparkles、机器人头像、AI 光球、“How can I help”大横幅、“AI 助手”文案。
- ❌ 把 Worker 的推理、工具调用日志直接刷在主对话里。
- ❌ 为了“看起来像 Agent”而做假的任务面板/假的 Worker 状态；后端没有的不要先长 UI。
- ❌ 为某个人格改写通用提示词/边界（沿用 YunXi-Bot AGENTS.md）。

### 3.3 可做但暂缓

- 结果卡片 / 任务状态条 / “需要你决定”轻量收件箱。
- 审批卡（有真实工具动作时必需）。
- 深色模式、Markdown/代码块渲染。
- 右侧/顶部“仅需人处理”的轻面板（不是会话列表）。

## 4. 后端现状：已有 vs 缺什么

### 4.1 已经存在（这轮读代码确认，不代表已启用）

- `ModelAdapter::companion()`：本地 Qwen4（`qwen4-uncensored`）；`ModelAdapter::work()`：云端 DeepSeek Flash（工具 true）。
- `chat_server` 本来有双代理分支：
  - `chat → companion`（本地）；
  - `task → work`（云端，独立 `data/work` 上下文，带工具/审批，独立台账）；
  - 两条都把 user/assistant 写入同一份展示会话，并输出 `route` 事件（`mode: chat | task`、`model`、`local`、`tools`）。
- Electron 侧现在启动参数是 `chat-server --resume --chat-only`，**把分类和 work 路径绕开了**。
- `data/secrets/deepseek.key` 已存在。
- 显式 `/task`、`/work`、`/chat` 前缀优先于模型分类；分类失败默认本机聊天，不会偷上云。
- work 带审批事件（`approval` / `approval_expired`）。

### 4.2 缺 / 待补

1. **自动分类器**：Laya（`laya-multilingual`）权重未恢复，17870 没监听。不传 `--chat-only` 时普通消息会默认本地聊天；只有 `/task` 等显式前缀能稳定进 work。
2. **结构化结果协议**：现在 work 的 `reply` 只是普通 assistant 文本；没有 task id / 状态 / 摘要 / 来源 / 附件等 result 事件。
3. **审批 UI**：当前 Electron preload 已撤掉 approval API；work 带工具时如果触发审批，前端接不住。
4. **结果卡/任务状态 UI**：尚未设计实现。
5. **严格 Router↔Worker 闭环**：现有 work 的回复直接回展示对话（MVP 可接受）；严格按文章应由 Router 接收 Worker 报告再对用户说。Worker 也还是单个 work handler，不是多 Worker 并发调度。
6. **Triggers / 订阅直通 / Watchdog / 计算-状态-环境分离 / 多通道**：都未实现；不要以为当前就是完整 Super-agent。

## 5. 下一步建议（未开工，待确认）

最小闭环（建议）：

1. Router 留本地 Qwen4；Worker 用 DeepSeek Flash（或用户指定云端）。
2. 先用 `/task` 把云端 work 路径跑通；同时补一个轻量自动分类（本地 Qwen4 严格分类 prompt，或恢复 Laya）。
3. 定义 `result` 事件 + 结果卡：处理中 / 完成 / 需要你确认 / 失败；摘要、来源、附件；不显示 Worker 内部日志。
4. 恢复/实现审批卡；第一版 worker 工具范围宜先只读/搜索，写文件/执行命令必须审批。
5. 上云范围最小化：只发任务 payload；不发送完整陪伴历史/画像/人格/密钥；UI 标明云端任务。
6. 之后再考虑：多 Worker 队列、任务/结果列表（不是会话列表）、Worker 状态、Triggers、Watchdog。

### 待用户拍板（下次先问）

- 云端模型：就用 **DeepSeek Flash**（已有 key），还是换其他 OpenAI 兼容云端？
- 第一类 Worker 任务：**调研/搜索+总结**，还是 **代码/文件操作**，还是通用？
- Router 模型：保持**本地 Qwen4**（建议）还是也上云？
- 自动分类：Qwen4 分类 / 恢复 Laya / 先只用 `/task`？
- 是否允许 Worker 默认带只读/搜索工具，以及哪些动作必须审批？

## 6. 今天已经完成的（落到仓库/本机）

### 已实现并验证

- **Electron/React 单入口聊天客户端**：`native/macos/chat-electron/`
  - Electron 44.9.3 + React 19 + Vite + Tailwind 4 + coss ui Chat/Composer（MIT 源码）
  - 单入口主对话；顶部轻玻璃身份条 `云熙 / 主对话 · 在线 · 本机`；无侧栏、无会话列表、无搜索、无新对话/切换会话
  - 纸感/海玻璃/墨绿视觉；助理信纸正文；用户墨绿气泡；系统字体；无 AI 套话/图标
  - 主进程 `electron/main.cjs` spawn `yunxi-bot chat-server --resume --chat-only`；stdio JSONL ↔ IPC；重载时重启 `--resume` 子进程
  - 前端只负责：聊天、流式、错误 notice、回答方式、打开数据目录
- **打包/启动**
  - `bash scripts/build-macos-chat-electron.sh` → `target/macos/云熙.app`（~290 MB，arm64，ad-hoc signed）
  - 仓库根 `启动云熙聊天.command`：按需拉起 mlx-serve → 直接 exec 打包 app（避开 Desktop TCC 卡子进程）；旧 SwiftUI `云熙聊天.app` 仍为 fallback
- **验证**（临时数据目录，不写真实记录）：单入口启动；无 aside/搜索框；发送“在吗？” rows 20→22；重新载入 rows 22 恢复；流式/回复正常；空态正常
- **文档**
  - [SUPER-AGENT-NOTES-20261218.md](SUPER-AGENT-NOTES-20261218.md)：文章阅读笔记与原文/原型链接
  - [ELECTRON-SINGLE-ENTRY-20261218.md](ELECTRON-SINGLE-ENTRY-20261218.md)：当前单入口改版记录
  - [ELECTRON-CHAT-UI-20261218.md](ELECTRON-CHAT-UI-20261218.md)：前一轮多会话/视觉首版（历史）
  - [LIQUID-GLASS-UI-20261218.md](LIQUID-GLASS-UI-20261218.md)：更早 SwiftUI Liquid Glass 版（历史）
  - `native/macos/chat-electron/README.md`、`THIRD_PARTY_NOTICES.md`

### 提交

- `340e251b` refactor(chat): 按 Super-agent 思路改为单入口主对话，撤掉多会话列表 ← 当前 main
- `b3acc468` feat(chat): 用 Electron + coss ui 重做聊天前端，纸感海玻璃与墨绿气泡（多会话首版）
- `8baf1f7c` feat(chat): 按 21st 源码复刻 Liquid Glass 外壳（SwiftUI）
- 后端仍为已有 Rust 代码；本轮未改 Rust、未重跑 `cargo test`；上一轮基线 1312 passed。

### 当前机器状态

- `云熙.app` 正在运行（单入口真实数据），`chat-server --resume --chat-only` 在跑；`mlx-serve` 在跑（占内存约 35GB）。
- 旧的多会话侧栏 UI 已撤掉；旧 SwiftUI app 仍在磁盘做 fallback。
- 临时测试数据目录已清理；真实聊天记录没有写入测试消息。

## 7. 明确不是当前需求的

- 不是要一个多会话 AI 聊天客户端 / ChatGPT 克隆。
- 不是要把每个 Worker 做成一个可见聊天会话。
- 不是要在今天完成完整自主 Agent 系统；今天需求是：定方向、收单入口、记清云 Worker 的边界。

## 8. 快速链接

- 当前 App 源码：`native/macos/chat-electron/`
- 单入口改版记录：`docs/ELECTRON-SINGLE-ENTRY-20261218.md`
- 文章阅读笔记：`docs/SUPER-AGENT-NOTES-20261218.md`
- 云 Worker 现有实现线索：`crates/yunxi-bot-cli/src/model_adapter.rs`（`work()` / `cloud_openai_compatible`）、
  `crates/yunxi-bot-cli/src/chat_server.rs`（companion/work 双代理、`--chat-only`）、
  `crates/yunxi-bot-cli/src/task_classifier.rs`（`/task`、`/work`、`/chat` 与 Laya 分类）、
  `crates/yunxi-bot-core/src/think/router.rs`（`DEEPSEEK_FLASH`）
- 原文：<https://x.com/DeepSeekHarness/status/2116857257245987236>
- 原型：<https://github.com/deepseek-ai/dsh-superagent-prototype>

---

## 9. 2026-12-19 更新：改成 DSH 主模式（已跑通第一版）

> 用户新方向：
> “默认进入到 yunxi，涉及到工作或者工具调用的时候，将任务请求路由到 dsh。”
> “前端可以按照 dsh 的要求重构。”
> “不是指咱们再去搭一套，还有，你要先跑通，我在 yunxi 说一句任务，任务请求可以路由到 dsh，所有 worker 的能力都是 dsh 的能力。”
> “我说的电脑原生操控，指的是 dsh 的原生操控。”

### 9.1 现在的架构（取代前面“Electron 是主客户端 / 另做云 Worker”的部分）

- **DSH 桌面的主模式**：`@local/dsh-yunxi` bundle 已装进 DSH `desktop` profile；启动默认进入 main 页 `yunxi`，自动收起 DSH 侧栏；侧栏保留「云熙」入口，右上角 `DSH` 可展开原生导航。
- **前台**：仍是纸感/海玻璃单入口聊天页，但按 DSH 插件规范写（`window.__ModuleLoader__` + `slots` + `--yx-*` 自有配色；尚未映射 DSH 主题 token）。
- **本地陪伴**：Host bridge 启动现有 `yunxi-bot chat-server --resume --chat-only`（本地 Qwen4）。已验证真实发消息/流式/回复。
- **工作/工具 → DSH Worker**：**不再自建 Worker**。直接用 DSH 自己的 `ctx.subagents.startActivation`（`spawn` provider、`agentPreset: "standard"`、`parent: 当前 DSH 会话 Agent`、`delivery: "caller"`）。Worker 带 DSH 的 77 个工具（含 `cua_run_code` 原生电脑操控）与云模型 `deepseek-account/deepseek-flash`，权限/审批继承 DSH 当前会话；只把最终 `output` 文本作为“DSH 工作结果”卡带回主对话，过程不进聊天流。
- **路由**：`/task`、`/work` 显式走 DSH；`/chat` 强制本地；自然语言工作意图词（如“帮我查/打开/操作/文件/终端/截图…”）自动走 DSH；其余本地聊天。**这是启发式，不是语义分类器。**

### 9.2 本轮已验证

- `plugin_manager install_bundle` → applied、无 warnings；`main` 的 `yunxi` occupant active；`sidebar.panellist` 的 `yunxi`（order -10）active。
- 页面自动进入并轮询 Host `/state`（DSH WebView UA 已记录）。
- 本地聊天：真实发“测试一下云熙主模式。”→ 本地 Qwen4 回复；messages 28→30；状态 idle。
- DSH 文本任务：`/task 用一句话说明什么是幂等性。` → DSH subagent child `be7fa2e1-…`（parent 当前会话）→ 41 字结果 → 结果卡。
- 自然语言任务 + DSH 原生操控：“帮我查一下现在电脑上开着哪些应用…用 DSH 原生电脑操控去看。”→ 自动路由 DSH Worker child `26fa8865-…`；其 `tool/call` 实际为 `skill(computer-use)` → `cua_run_code` → `cua_run_code`；`turn/end: completed`；返回 5 个应用名。
- Worker 继承当前 DSH 的 `approval/policy: never`（DSH 语义：不询问，需审批的调用自动 rejected，**不是自动放行**）、`sandbox: danger-full-access`。因此没绕过审批，但**人工审批卡尚未接入云熙**；不可逆动作目前会被拒绝而不是可批准。

详细验收、调试踩坑与未验证项：[DSH-YUNXI-MAIN-MODE-20261219.md](DSH-YUNXI-MAIN-MODE-20261219.md)。
插件源码与说明：`native/dsh-yunxi/`。

### 9.3 下一步（按优先级）

1. **路由语义化**：用本地 Router 分类替代关键词；或加“交给 DSH”显式入口 + UI 显示此次路由。
2. **人工审批**：给 Worker `ask` 并把 DSH 审批事件/卡片接回云熙（任务“需要你确认”）；在此之前不要把它当作支持人工审批的执行器。
3. **结果持久化**：Worker 结果卡在插件重载后会消失（DSH 子会话日志仍在）。
4. **视觉验收**：本轮 CUA 拿 DSH 窗口授权超时，未截图；需在真实窗口检查默认进入/侧栏收起/结果卡，并决定是否接入 DSH 主题 token。
5. 评估旧 Electron 客户端是否留作 fallback（当前未运行；DSH 页面是主入口）。
