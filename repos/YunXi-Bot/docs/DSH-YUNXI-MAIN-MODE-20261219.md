# 云熙 · DSH 主模式（2026-12-19）

> 用户最新方向：
> “默认进入到 yunxi，涉及到工作或者工具调用的时候，将任务请求路由到 dsh。”
> “不是指咱们再去搭一套，还有，你要先跑通，我在 yunxi 说一句任务，任务请求可以路由到 dsh，所有 worker 的能力都是 dsh 的能力。”
> “我说的电脑原生操控，指的是 dsh 的原生操控。”

已按这个方向落地第一版可运行主模式。**不另搭 worker 栈**：Worker 就是 DSH 自己的 subagent（standard preset，带 DSH `cua_run_code`、文件/终端等 DSH 工具），模型/审批/权限都继承 DSH 当前会话。云熙前台只负责：对话、任务状态、结果。

## 1. 现在怎么工作

```text
DSH 桌面（desktop profile）
  └─ @local/dsh-yunxi bundle（本仓库 native/dsh-yunxi/）
       ├─ Client：main 页 key "yunxi"（默认进入）+ 侧栏「云熙」入口（order -10）
       │    · 纸感/海玻璃单入口：消息、流式、回答方式、任务状态、结果卡片
       │    · 自动 selectPanel("yunxi") + toggleSidebar() 收起 DSH 侧栏
       │    · 右上角 DSH 按钮可重新展开 DSH 原生导航
       ├─ Host：同源 /yunxi-bridge/{state,send,effort,restart}（匿名本地路由）
       │    ├─ 本地陪伴：spawn 现有 yunxi-bot chat-server --resume --chat-only（本地 Qwen4）
       │    └─ 工作/工具：ctx.subagents.startActivation({
       │           provider: "spawn", parent: 当前 DSH 主会话 Agent,
       │           agentPreset: "standard", delivery: "caller", prompt: 任务 })
       │         → 等 DSH 子代理完成
       │         → 取 SubagentResult.output 的 text（只回最终结果）
       │         → 作为 role="worker" 的“DSH 工作结果”卡片显示
       │         → Worker 的 thinking / tool 调用流水不进主对话
       └─ Worker：DSH standard subagent（当前：deepseek-account/deepseek-flash，77 个 DSH 工具，含 cua_run_code）
```

### 路由（第一版启发式）

- 显式 `/task …` 或 `/work …` → DSH Worker（前缀从展示文本中去掉）。
- 显式 `/chat …` → 强制本地聊天（去掉前缀）。
- 自然语言包含保守工作意图词（如“帮我查/帮我打开/帮我操作/查一下/打开浏览器/操作电脑/文件/终端/截图/提醒我/发邮件…”）→ DSH Worker。
- 其他 → 本地 Qwen4 陪伴聊天。
- 当前 **不是** 可靠的语义分类器；词表可能漏/误判。下一步可接本地 Router 分类（Qwen4 / Laya）或 UI 上“交给 DSH”的显式入口。

## 2. 已验证（本机，2026-12-19）

| 项 | 证据 |
|---|---|
| bundle 安装 | `plugin_manager install_bundle` → `@local/dsh-yunxi 0.1.0`，`application: applied`，`warnings: []`；profile：`desktop` |
| main 页注册 | `Slots.listSubTree("main")` → `yunxi` occupant active |
| 侧栏入口 | `Slots.listSubTree("sidebar.panellist")` → `id: "yunxi"`, `order: -10`, active（排在 plugins/schedules/… 之前） |
| 默认进入主模式 | 客户端 HMR + AUTO_ENTER 后，Host 记录到 DSH WebView UA 的首次 `/state` 轮询；页面在真实运行 |
| 本地聊天（经 DSH 页面 Host bridge） | 发“测试一下云熙主模式。”→ 进入 `busy`，本地 Qwen4 流式回复完成；state 28→30 条，`busy:false`；回复文本确认主模式/人格/记忆仍在。该测试消息写入了当前真实聊天记录（此前的 Electron 验收用临时数据；这次是真实会话） |
| Worker 文本任务 | `/task 用一句话说明什么是幂等性。` → DSH subagent child `be7fa2e1-…`，parent `session-054f…`（当前云熙主对话）；约 0.7s 返回 41 字结果并显示为“DSH 工作结果” |
| 自然语言任务路由 | “帮我查一下现在电脑上开着哪些应用，只回应用名，最多五个；用 DSH 原生电脑操控去看。”→ 自动走 DSH Worker（没有 `/task`） |
| DSH 原生电脑操控 | 该 Worker 的 child session `26fa8865-…`：`agentPreset: standard`，`request/header` 含 77 个工具（含 `cua_run_code`）；实际 `tool/call`：`skill(computer-use)` → `cua_run_code(getCapabilities/listApps)` → `cua_run_code(getApp/getWindows)`；`turn/end: completed`；返回 5 个应用名 |
| 扩展自然语言 + CUA 应用授权 | “帮我看看现在屏幕上开着哪些应用，只回应用名，最多三个。”→ 自动走 DSH Worker（child `e57c85b2-…`，约 88s）。Worker 内部又派了一个 DSH 子代理用 CUA 读窗口；只有 Edge 已授权，其他应用 `APP_APPROVAL_UNAVAILABLE`。根会话未代为批准（应用授权需用户在 Computer Use 权限页确认）；子代理按运行列表回退，最终返回 `iKuuuVPN、活动监视器、Microsoft Edge`。这说明 Worker 也能用 DSH 的 Agent Teams / subagent，但 CUA 的 app 级授权仍受 DSH/用户控制 |
| Worker 模型/权限 | child session：`model/selection = deepseek-account/deepseek-flash (max)`；`sandbox/mode = danger-full-access`、`approval/policy = never`，均为 `source: delegation`（继承主会话）。DSH 文档：`never` = 不询问任何人，所有 ask 确定性返回 `rejected`（不是自动放行） |
| 结果不污染聊天 | Worker 的 `user`/`worker` 消息只在 Host state；未写入 chat-server 的聊天记录；页面以独立结果卡展示 |
| 失败可见 | 调试过程中曾出现 DSH worker transport 失败；最终改用 DSH 官方 `subagents.startActivation` 后成功。若 Worker 失败，Host 会显示失败卡（`diagnostic` / stopReason）；不会再伪装成功 |

### 未验证 / 限制（必须知道）

- **没有截图/视觉验收**：尝试通过 CUA 获取 DSH 窗口时应用授权超时（`APP_ACCESS_TIMED_OUT`）；按 DSH 验证规范未另起浏览器/伪造截图。视觉与卡片样式请以你眼前的 DSH 窗口为准。
- **侧栏收起**：代码在 `selectPanel("yunxi")` 后调用 `ctx.layout.toggleSidebar()`；缺少视觉确认。若侧栏没收起，右上角 `DSH` 按钮可展开/收起。
- **审批**：Worker 继承 DSH 当前主会话的 `danger-full-access / approval never`。按 DSH 语义 `never` = **不询问、所有 ask 确定性 `rejected`**（不是自动放行）；所以需审批的调用不会绕过审批，但当前也不会弹出人工批准卡，而是直接被拒绝（刚才的只读 CUA 查询不触发 ask，所以能跑）。**“不可逆动作可以让人批准”尚未在云熙主模式里实现**；下一步需要 worker-scoped `ask` 策略并把 DSH 审批卡带回云熙，或保持 `never` 的自动拒绝。沙箱是 `danger-full-access`（继承主会话）；项目 AGENTS 的“不把进程内策略包装成沙箱”边界仍然要守住：这里是 DSH 自己的权限/沙箱字段，不声称额外隔离。
- **CUA 应用授权**：DSH CUA 是应用级授权；当前此机器上仅 Microsoft Edge 已授权，其他应用的 `getApp/窗口读取` 返回 `APP_APPROVAL_UNAVAILABLE`（需你在 Computer Use 权限页批准）。`cua.listApps()` 可读运行列表。本次 Worker 未绕过授权，已按运行列表回退。
- **路由**：目前是 `/task`、`/work`、`/chat` + 关键词启发式；不是语义 Router。普通自然语言任务若不命中关键词，会走本地聊天。
- **持久化**：Worker 结果卡只在 Host 内存 state 与 DSH 子会话日志里；重载插件/重新进入后结果卡消失（聊天记录由 chat-server 恢复）。Worker 子会话日志在 `~/.dsh/sessions/…`。
- **视觉与 DSH 主题 token**：页面使用云熙自有纸感/海玻璃配色（`--yx-*`），尚未映射/注册成 DSH 主题 token；DSH 原生侧栏展开时是 DSH 深色主题。
- 没有修改 Rust 后端；没有改 DSH 安装包；没有手工编辑 profile 的 package.json/cordis.patch.yml（安装走 `plugin_manager`）。
- DSH 验证指引建议的 UI/UX 专家评审本轮未运行（无运行中截图证据，且优先把链路跑通）。

## 3. 本轮调试记录（避免下次踩坑）

1. 裸 `ctx.agents.create` **不会继承默认模型**：必须显式 `agentOptions: { provider, model }`，否则 session `turn/end` 报 `has no provider/model`。
2. 用 `agentDefaultModel.currentSelection()` 给裸 Worker 传 `deepseek-account/deepseek-flash` 后，仍出现 `DeepSeek Messages transport failed`（多次重试）。换 `ccswitch/gpt-6-luna` 返回 401 Invalid token（该 provider 的 key 不可用）。
3. **最终正解**：Worker 必须走 DSH 自己的 subagent 运行时：
   `ctx.subagents.startActivation({ provider: "spawn", parent: 当前 Agent, agentPreset: "standard", delivery: "caller", prompt: [...] })`
   - `parent` 优先 `ctx.agents.get(process.env.DSH_SESSION_ID)`；**本机 Host 环境里该 env 为 null**，实际回退到 `ctx.agents.list()[0]`，日志确认选中当前主会话 `session-054f…`。多主会话并存时应改得更精确（这是已知弱点）。
   - 返回 `activation.result`：`output` / `diagnostic` / `stopReason`；无需再猜 `deriveMessages()`。
   - 它带有正确的父子线（`origin: subagent`, `delegationDepth: 1`）、模型继承与 DSH 工具（含 CUA）。
4. Worker 子会话文件在 `~/.dsh/sessions/--Users-mac-Documents-deepseek-harness-default-workspace--/<childId>/session.v4.jsonl.zstd`，可用 `zstd -dc` 检查 `request/header`、`tool/call`、`turn/end`。
5. 桥接日志：`YunXi/repos/YunXi-Bot/data/logs/dsh-yunxi-bridge.log`（不提交；不打印 key）。

## 3.1 黑屏事故与修复（2026-12-19 13:12–13:17）

- **现象**：用户看到 DSH 窗口完全黑屏。
- **根因**：加入 Worker 结果卡 UI 时，把 `const workerRunning = ...` 放在组件底部，却在它之前声明的 `useEffect` / `useCallback` 依赖数组里引用 → JavaScript TDZ `ReferenceError: Cannot access 'workerRunning' before initialization`；DSH Client HMR 后组件首次渲染崩溃，main 面板全黑。`node --check` 只查语法，查不出这种运行时错误；当时我仅用 curl 验证了 Host `/state`，没有确认 DSH WebView 是否仍在轮询。
- **修复**：把 `worker` / `workerRunning` 声明移到所有 hook 之前。只改 `client.js` 时 `set_plugin` 没触发 Host recompose；`touch index.js client.js` 后再 `set_plugin` 才使 Host 重载、Client HMR 重挂。
- **恢复证据**：Host 日志在 05:17:09 / 05:17:25 记录到 DSH WebView UA（Mozilla/5.0）的首次 `/state` 轮询；新增只读 `/yunxi-bridge/debug` 计数，Worker 结果卡出现前后 `statePollCount/clientPollCount`：25/25 → 42/41，证明结果卡渲染后页面仍存活。
- **以后规则**：每次改 `client.js` 后必须确认 Host 的 `clientPollCount`（或日志里的 Mozilla UA 首次轮询）持续增长，不能只看 Host curl 通、`node --check` 或 slot 注册。
- **兜底已加**：外层 `YunXiBoundary` React ErrorBoundary 已包住 main 页；渲染错误时显示浅纸色恢复卡（`重载页面` / `回到 DSH 对话`），并 `console.error` 记录，不再全黑。挂载后 `/debug` 显示 `clientPollCount: 23`（DSH WebView 轮询正常）。

## 4. 后续（按优先级）

1. **路由语义化**：不用关键词硬猜；接本地 Router 分类（Qwen4 / Laya），或至少加明显的“交给 DSH”入口并在 UI 显示当前路由。
2. **审批/不可逆动作**：Worker 现在继承 `approval never` → 需审批的调用被自动拒绝（安全但不可人工批准）。若要“不可逆动作必须人工审批”，需给 Worker 设 `ask` 并把 DSH 审批事件带回云熙主对话（任务“需要你确认”）；在此之前不可把 Worker 当作已支持人工审批的执行器。
3. **结果持久化/恢复**：重载后保留 worker result 卡片；必要时和 DSH 子会话关联（查看详情/重试）。
4. **视觉验收**：以真实 DSH 窗口检查默认进入、侧栏收起、结果卡、移动宽度；再决定是否改用 DSH `--dsw-alias-*` token 或注册自定义主题。
5. 评估旧 Electron 客户端是否保留为 fallback（当前主模式在 DSH 内；Electron/云熙.app 未运行）。
