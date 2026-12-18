# DeepSeek《Exploring Super-agent Design》阅读笔记（2026-12-18）

> 用户提到的“DeepSeek 之前发的那篇论文 / 那种 Agent：只有一个会话入口，沟通交流，剩下的路由到其他地方”。
> 核实结论：**不是 arXiv 论文，是 DeepSeek Harness 团队 2026-11-01 在 X 上发的架构长文**，带一轮合成实验；
> 另有配套的开源研究原型仓库。

## 原文与出处

- **文章**：*Exploring Super-agent Design: Towards a More Autonomous Agent System*
- **发布**：DeepSeek Harness（X @DeepSeekHarness），2026-11-01
- **X 帖子**：<https://x.com/DeepSeekHarness/status/2116857257245987236>
- **X 长文**：<https://x.com/i/article/2116829218935857152>
- **中文原文**：帖子里说明原文为中文，X 上读到的英文版是机器翻译；我用 reader 代理读了英文全文。
- **开源原型**：<https://github.com/deepseek-ai/dsh-superagent-prototype>（MIT；README 自己标注
  "Research prototype for reference only, not an official DeepSeek product"，是文章设计的 adapted 版，不是内部完整实现）
- **文章作者/致谢**：基于 DeepSeek Harness 团队的共同工作；Yujia Qiao 实现系统并撰写文章，Huanqi Cao 等参与讨论与审阅。
- **配套文档**：`dsh-superagent-prototype/docs/000-philosophy.md`、`001-domain.md`、`007-architecture.md` 等，
  原型是一个面向单个 GitHub 仓库的主动式 coding agent（监听 GitHub/Feishu，评估→开工单→派给 Executor Session）。

## 一句话

**Super-agent = 一个长驻的 Router 层（只和人说话、负责路由与全局协调，自己不动手） + 多个上下文隔离的 Worker 层（各自执行一个任务，只向 Router 汇报）。**
用户始终面对同一个 Agent，不用管理会话。

## 四个特征

- **Continuous**：用户可以在自己原有的入口持续和同一个 Agent 交互，不用记哪条信息在哪个 session。
- **Productive**：能同时推进多个复杂任务，且上一个任务没做完时也能接新指令。
- **Proactive**：不等逐步指令；监听环境事件，值得做的才做，其余保持安静。
- **Persistent**：常驻在线，连着真实工作环境，异常时可恢复。

## 五个模块

### 1. 两层架构（Two-Level Architecture）

- **Router 层**：长驻的全局路由层；接收来自所有入口的人类交互；所有跨任务信息与决定汇聚于此，是全局序点、协调点、记忆。
  为了不成为瓶颈，**Router 明确不执行任务**——只和人交互、分派任务，甚至可以没有 Bash 工具；不负责拆解单个任务。
  文章认为 Router 的工作通常比预期简单，轻量模型就可以。
- **Worker 层**：真正执行任务的 sessions；每个 Worker 上下文隔离、有完整工具、专职一个任务；通常用最强模型。
  **Worker 永远不直接面对人**；它的推理和工具调用日志留在内部，只把状态汇报给 Router，由 Router 统一回复用户。
  一个 Worker 内部也可以再拆 subagent / Agent Team，对 Router 透明。
- **关键判断**：让用户手工管理 session，是低级 LLM API 时代遗留的设计习惯；
  *"Sessions should be an implementation detail of the system, not a mental burden on its users."*
- 这段里还直接提到个人 assistant 场景：
  > "even though a personal agent usually offers only a single chat page. When a user discusses several topics at once in that chat, the page keeps the conversation continuous. Meanwhile, the backend can dispatch a separate Worker for each topic to work on tasks and draft replies in parallel."

这正是我们理解的产品形态：**前台只有一个主对话；后台按 topic/task 分派 Worker 并行干。**

### 2. 事件驱动 Triggers

- 输入不再只是用户逐条敲进 session 的 prompt，而是半结构化环境事件：群聊消息、邮件、日历提醒、代码评审、CI 结果等 = **Triggers**。
- **两级过滤（Fast Path / Slow Path）**：
  - 程序策略快速筛：来源、群、allowlist，配置为"只响应明确请求 / 当候选 / 忽略"；
  - 通过后才给 LLM 做语义判断（策略也可写成 prompt）。
- **订阅 + 直通（Subscription & pass-through）**：
  - Router 只为新任务冷启动 Worker；Worker 订阅对应 Thread 后，同一 PR / 群话题 / 邮件链的后续事件由代码**直通 Worker**；
  - 多对多订阅；共享同一环境的 Worker 都会收到同一事件，自己观察与协调冲突；
  - 实验里去掉 pass-through：任务完成时间几乎不变，但 Router 多约 30% 决策、总 cache-read tokens 从 23.2M → 31.8M（约 +37%）。
- **Inline & Spill / Chain of Recall**：把有限上下文当 cache；先给 ID + 摘要，按局部性逐步塞入；超长内容 spill 到窗口外留指针，模型需要时用工具按 ID 一截截召回。
- **异步 ReAct**：`start()` 立刻返回 "Started"，结果以后作为事件回来；前台不被长工具阻塞（full-duplex）。
- **投机执行（Speculative execution）**：根据环境信号先在后台干，结果有用才交付，否则丢弃（例如会议邀请先查冲突、起草回复）。
- **多通道输出规范**：IM 里短、克制、100 词上限；GitHub/邮件/文档里给结构化、信息密度高的输出。

### 3. 计算 / 状态 / 环境分离

- 计算可以无状态、弹性扩缩；session 状态持久化到数据库；本地设备休眠/断网不再停掉 Agent。
- 不把真实工作环境强行搬上云：在**执行环境**里放轻量 daemon，只执行命令/回传结果；Agent 按需连不同设备。
- 凭据不应进入模型上下文；要能"用但看不见"。

### 4. Watchdog

- 独立于主系统的外部控制循环，由定时消息驱动；
- 不只探测进程存活，还用模型判断 Worker 是否在实质推进、是否偏离目标；处理 API 错误、恢复失败、死循环/漂移；
- 本身也是一个有完整工具的 session，维护者可自然语言问它"为什么失败了"。

## 文章里的证据与边界

- 合成负载：约 300 条消息，其中约 20 个 work request；4 种设计各跑 5 次；代码工作用"消耗时间"的模拟工具代替，只测调度与协调。
- 结果：Super-agent 任务完成 p50/p95 = **12.4 / 15.7 min**；单 session + 中性 subagent prompt = 20.4 / 29.5 min（中性 prompt 下 5 次都没调用过 subagent）；delegation-first prompt = 13.8 / 29.0。
- 代价：Super-agent 用了更多 cache-read tokens（23.2M vs 6.1M）——用 token 换更短更稳的完成时间。
- Router batching：触发到达从 ~1/min 升到 ~40/min，平均 batch 1.0→2.8，单请求 2.5→3.9s，摊薄到每个决策的推理时间 6.4→1.6s。
- 注意：**合成 workload、简化环境、5 次重复**；作者自己说这是 preliminary experiments，不是生产验证。
- 仍有开放问题：如何扩展两层（分 sharding、长期记忆）、**如何在没有 sessions 的情况下做界面**、A2A 边界、安全隐私。

## 对我们最有用的两条

1. **UI 层：不要多会话列表。**
   文章第 8.2 节 *"How to Work with an Agent without Sessions"* 说：两层架构把多 session 管理藏到后面以后，sessions 不再是产品设计的中心；
   聊天窗口成为中心有一部分是路径依赖；界面可以保留"一个用户看到的对话"，但**一个对话不必对应一个底层 session**。
   同时它提醒：界面怎么呈现任务、如何让人在关键节点介入，还**没有标准答案**，是开放问题；原型里的 Panel 只展示"需要人"的事。
2. **系统层：Router / Worker 的职责必须由架构保证，而不是靠 prompt 求模型自觉。**
   实验里中性 prompt 下主 session 一次都没委派；必须让 Router 本身没有执行工具、Worker 上下文隔离、只向 Router 汇报。
   对云熙的后续：要真正实现"剩下的路由到其他地方"，后端需要 Router + Worker + Triggers + Watchdog 等，这不是只改前端能完成的。
   当前 Chat 后端仍是**单 chat-server 会话**；UI 先按单入口形态收口，不假装已有 Worker 调度。

## 改版决定（云熙 Electron 客户端，22:49 起）

- 删除：会话列表、搜索、新对话、切换会话、会话菜单、`refresh/refreshSessions` 等。
- 保留：一个连续的主对话（启动时 `chat-server --resume --chat-only`，自动续上当前会话）；流式回复；回答方式菜单；打开数据目录。
- 顶部：[云熙 · 主对话 · 在线 · 本机] 的一枚轻玻璃身份条；没有侧栏，正文收在 ~780px 阅读宽度里。
- 暂不做的：Worker/任务面板、人工介入队列、跨通道来源、Watchdog 状态——这些要等后端有真实数据再上，避免伪造“路由”界面。
- 参考：`SUPER-AGENT-NOTES-20261218.md`（本文）；改版记录见 `ELECTRON-SINGLE-ENTRY-20261218.md`。

## 原文里值得再回看的句子

- "It only interacts with humans and dispatches tasks, and it can run without a Bash tool at all."
- "Workers never interact with humans directly... each Worker reports its status to the Router layer, which handles all replies to the user."
- "Sessions should be an implementation detail of the system, not a mental burden on its users."
- "a personal agent usually offers only a single chat page... the backend can dispatch a separate Worker for each topic"
- "a single long-lived Router Session keeps the context continuous and is already enough for a team of our current size"
