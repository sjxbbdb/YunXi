# 云熙主模式

给 DSH 加一个默认的「云熙」入口：用户只面对一封连续的主对话；工作/工具任务路由给 **DSH 自己的 subagent**，能力全部来自 DSH。

## 当前版本（0.1.0，2026-12-19 跑通）

- **Client**：注册 `main` 页 `yunxi`（启动自动进入、收起侧栏）与侧栏「云熙」入口（order -10）。右上角 `DSH` 可展开/收起 DSH 原生导航。
- **Host**：
  - `/yunxi-bridge/*` 同源状态/发送/接口。
  - 聊天：`chat-server --resume --chat-only`（本地 Qwen4）。
  - 工作/工具：`ctx.subagents.startActivation`（`provider: "spawn"`, `agentPreset: "standard"`, `parent: 当前 DSH 会话 Agent`, `delivery: "caller"`）→ 等 `activation.result` → 取 `output` 文本作为结果卡；DSH 子代理含 `cua_run_code` 原生电脑操控、文件、终端、engram、session 等 DSH 工具。
- **路由**：`/task`、`/work` 显式走 DSH；`/chat` 强制本地；保守工作意图词自动走 DSH；其余本地聊天。不是语义分类器。
- **已验收**：`/task` 文本任务；自然语言“帮我查一下当前开着哪些应用…”→ DSH Worker 经 `cua_run_code` 返回结果；DSH Worker 使用 `deepseek-account/deepseek-flash`；Host 日志记录 child/parent。
- **未做/限制**：
  - Worker 继承 DSH 当前 `danger-full-access` + `approval never`；`never` 在 DSH 里是“不询问、需审批的调用自动拒绝”，不是自动放行。**人工审批卡尚未接入云熙**；不可逆动作当前不会被自动允许，但也不能由用户在此批准。
  - Worker 结果卡只在 Host 内存；重载/重新进入后消失（DSH 子会话日志保留在 `~/.dsh/sessions/…`）。
  - 视觉/截图验收未做（DSH 窗口 CUA 授权超时）；侧栏收起未视觉确认。
  - 路由关键词可能漏/误判；下一步接本地 Router 分类或显式“交给 DSH”入口。
  - 页面用云熙自有配色，尚未映射 DSH 主题 token。
