# @local/dsh-yunxi

云熙的 DSH 主模式插件（0.1.0，2026-12-19 首版跑通）。

- **Client**：`main` 页 key `yunxi`（默认进入）+ 侧栏「云熙」入口；纸感/海玻璃单入口对话、任务状态与结果卡。
- **Host**：同源 `/yunxi-bridge/*`。
  - 聊天：启动现有 `YunXi-Bot` `chat-server --resume --chat-only`（本地 Qwen4）。
  - 工作/工具：`ctx.subagents.startActivation({ provider: "spawn", parent: 当前 DSH 会话 Agent, agentPreset: "standard", delivery: "caller" })`，即 **DSH 自己的 subagent**；带 DSH 77 个工具（含 `cua_run_code` 原生电脑操控），模型/权限/审批继承 DSH 当前会话。只把 `SubagentResult.output` 的最终文本作为“DSH 工作结果”返回，不展示 Worker 思考/工具日志。
- 路由（第一版启发式）：`/task`、`/work` 显式；`/chat` 强制本地；工作意图词自动触发；其余本地聊天。
  - 不是语义分类器；“不可逆动作人工审批”尚未接通（Worker 当前继承 `approval never` → ask 自动 rejected）。
- 详情与验收：[docs/DETAIL.md](docs/DETAIL.md)，完整记录 [../../docs/DSH-YUNXI-MAIN-MODE-20261219.md](../../docs/DSH-YUNXI-MAIN-MODE-20261219.md)。
