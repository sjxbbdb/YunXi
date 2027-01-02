# 云熙 · YunXi

云熙是一个长期陪伴用户的个人助理。目标是让你在同一段对话里聊天、交代任务、收到结果，也能从过去的对话中找回事情的来龙去脉。

**[主程序](repos/YunXi-Bot/) · [DSH 任务委派](repos/YunXi-Bot/native/dsh-yunxi/) · [记忆工作台](repos/YunXi-Bot/memory-lab/desk/) · [架构与开发记录](docs/architecture/README.md) · [全部子项目](#全部子项目) · [下载与试用](#下载与试用)**

**当前研发重点 · 第三阶段记忆检索降耗**

日用源码已移除输入线程的整图读取。十万条合成库最后 20 道未见题要求合并两条线索找到第三条原话，15 道首位命中、16 道进入前六。四进程预取仍为可选路径，安装版维持完整排序与核验。第四阶段暂停。

[现行检索指南](repos/YunXi-Bot/docs/立体加权图并行检索指南.md) · [三档回放和独立盲测](repos/YunXi-Bot/memory-unified/lab/parallel/convergence.md) · [开发与取舍记录](docs/architecture/history.md#跨记录查找原话) · [历史设计归档](docs/architecture/history/README.md)

## 从这里开始

| 想做什么 | 入口 | 目前能做到哪一步 |
| --- | --- | --- |
| 看一条消息怎样交给 Worker | [云熙插件](repos/YunXi-Bot/native/dsh-yunxi/README.md) · [路由与验收记录](repos/YunXi-Bot/docs/DSH-YUNXI-MAIN-MODE-20261219.md) | 插件原型用命令或关键词分流。普通聊天走本地服务，`/task` 交给 DSH 子智能体，结果回到同一页面。需要另装 DSH，人工审批流程尚未接通。 |
| 找到某天说过的原话 | [Memory Lab](repos/YunXi-Bot/memory-lab/) · [遗忘规则](repos/YunXi-Bot/memory-lab/experiments/forgetting/v4.md) | 独立实验库将类别、概括和详细记录关联起来，支持按时间或事件查找、更正、局部撤回和到期管理。此入口为独立实验库，主会话接入情况见[开发记录](docs/architecture/history.md)。 |
| 用模型管理记忆 | [Mac 工作台与模型操作说明](repos/YunXi-Bot/memory-lab/desk/README.md) | 可离线手动管理，也可选 OpenAI、DeepSeek 或已登录的 Codex。对话时会把消息和必要的候选记忆交给所选服务。 |
| 修改桌面聊天界面 | [Electron](repos/YunXi-Bot/native/macos/chat-electron/) · [SwiftUI](repos/YunXi-Bot/native/macos/chat-swiftui/) | 两套本地聊天客户端。根目录启动脚本打开独立聊天窗口，DSH 插件需在宿主中加载。 |
| 研究任务如何执行 | [命令行与服务](repos/YunXi-Bot/crates/yunxi-bot-cli/) · [核心逻辑](repos/YunXi-Bot/crates/yunxi-bot-core/) · [辅助服务](repos/YunXi-Bot/sidecar/) | Bot 自身的调度、审批和台账与 DSH Worker 各有执行边界。 |

## 全部子项目

点项目名进入总库中的源码，点右侧仓库名查看独立开发历史。各项目分别构建，进入目录后先读该项目的 README。

| 项目 | 用途与状态 | 独立仓库 |
| --- | --- | --- |
| [主程序](repos/YunXi-Bot/) | macOS 个人助理，包含 Rust 内核、命令行、后台任务和桌面聊天。总库另有 DSH 插件和独立记忆工作台。 | [YunXi-Bot](https://github.com/sjxbbdb/YunXi-Bot) |
| [前代助理](repos/YunXi-Agent/) | 面向 Windows 的 Rust 助理，保留了终端交互、人格、工具执行和多智能体协作实现。 | [YunXi-Agent](https://github.com/sjxbbdb/YunXi-Agent) |
| [Linux 系统交互](repos/YunXi-Native/) | 用自然语言操作 Linux 的实验项目，可查看终端界面、执行权限和系统打包。 | [YunXi-Native](https://github.com/sjxbbdb/YunXi-Native) |
| [Linux 陪伴助手](repos/yunxi-agent-miyu/) | 基于 Miyu 的独立分支，探索在终端里持续对话和执行任务。 | [yunxi-agent-miyu](https://github.com/sjxbbdb/yunxi-agent-miyu) |
| [插件架构](repos/YunXi-Next/) | Rust 内核和 Cordis 插件运行时原型，研究如何把可扩展能力放到独立进程。 | [YunXi-Next](https://github.com/sjxbbdb/YunXi-Next) |
| [本地语音](repos/YunXi-Voice-Runtime/) | 为前代 Agent 提供语音识别和合成的 Python 服务，附启动脚本和模拟测试。 | [YunXi-Voice-Runtime](https://github.com/sjxbbdb/YunXi-Voice-Runtime) |
| [脑记忆研究](repos/YunXi-BrainMemory-Runtime/) | 用 FastAPI 和 SQLite 探索记忆、目标与自主活动。它与 Memory Lab 分别运行，数据各自管理。 | [YunXi-BrainMemory-Runtime](https://github.com/sjxbbdb/YunXi-BrainMemory-Runtime) |
| [云熙·火种](repos/YunXi-Ember/) | 关于预测、反馈与自主学习的设计笔记和实验计划，目前只有文档。 | [YunXi-Ember](https://github.com/sjxbbdb/YunXi-Ember) |

## 下载与试用

一次克隆即可取得八个项目的源码，无需初始化子模块。模型权重、密钥和个人运行数据需自行配置。

```sh
git clone https://github.com/sjxbbdb/YunXi.git
cd YunXi
```

**试用独立记忆工作台**　Mac 需 Rust 1.88+ 和 Xcode 命令行工具。在总库根目录运行下列命令，首次下载锁定依赖。启动后可先用模拟记录测试检索，无需配置 API 密钥。

```sh
(
  cd repos/YunXi-Bot/memory-lab &&
  cargo fetch --locked &&
  ./启动记忆工作台.command
)
```

**试用桌面聊天**　以下是 2026-12-18 的本地模型方案，依赖指定权重和推理引擎。只使用记忆工作台可跳过这一节。

本地聊天路径：**Electron/React 聊天客户端（coss ui Chat）→ YunXi-Bot `chat-server` → mlx-serve（Qwen4-35B-A3B-Uncensored-MLX-AD-4bit，512K）**，只做聊天。SwiftUI 旧版保留作 fallback。

1. 权重和运行数据不随仓库提交；本机放在 `repos/YunXi-Bot/data/models/Qwen4-35B-A3B-Uncensored-MLX-AD-4bit`，引擎在 `~/Applications/mlx-serve/mlx-serve`。
2. 一键启动（如 mlx-serve 未运行，会先按 `--kv-quant 8 --ctx-size 524288` 拉起，再打开 app）：

   ```bash
   ./启动云熙聊天.command
   ```

3. 窗口里直接打字，Enter 发送，Shift+Enter 换行。关闭窗口不会停止 mlx-serve。
4. 从源码重建（Electron/React 版）：

   ```bash
   cd repos/YunXi-Bot
   cargo build --release
   (cd native/macos/chat-electron && npm ci && node node_modules/electron/install.js)
   bash scripts/build-macos-chat-electron.sh
   ```

   旧 SwiftUI 版仍可 `bash scripts/build-macos-chat-swiftui.sh` 重建（`云熙聊天.app` 是 fallback）。

这个入口只开了 chat-only MVP：默认模型已切到 Qwen4 无审查版，工具、Laya 分类、记忆/嵌入的旧依赖还没接回，详见 [`repos/YunXi-Bot/docs/MAC-CHAT-MVP-20261218.md`](repos/YunXi-Bot/docs/MAC-CHAT-MVP-20261218.md)。

**2026-12-18 深夜更新**：默认外壳是 **Electron + React 19 + [coss ui](https://coss.com/ui) Chat（MIT）**，浅纸 / 海玻璃 / 墨绿，刻意避开紫渐变、星芒、机器人头像等“AI 味”。按 DeepSeek Harness 的文章 *Exploring Super-agent Design: Towards a More Autonomous Agent System*，界面已改成**单入口主对话**：撤掉多会话列表 / 搜索 / 新对话 / 切换会话，用户只面对一个连续的“云熙”，session 留在后端作实现细节。详见 [ELECTRON-SINGLE-ENTRY-20261218.md](repos/YunXi-Bot/docs/ELECTRON-SINGLE-ENTRY-20261218.md) 与文章笔记 [SUPER-AGENT-NOTES-20261218.md](repos/YunXi-Bot/docs/SUPER-AGENT-NOTES-20261218.md)；多会话首版记录 [ELECTRON-CHAT-UI-20261218.md](repos/YunXi-Bot/docs/ELECTRON-CHAT-UI-20261218.md)；更早的 SwiftUI 版 [LIQUID-GLASS-UI-20261218.md](repos/YunXi-Bot/docs/LIQUID-GLASS-UI-20261218.md)。 当时的需求与收工快照见 [REQUIREMENTS-20261218.md](repos/YunXi-Bot/docs/REQUIREMENTS-20261218.md)。

## 自动同步

8 个子库的跟踪分支收到推送后，会通知总库启动同步。实际执行时间取决于 GitHub 排队情况。总库还每 15 分钟安排一次补查，也可手动运行。无冲突的增量单向进入总库 `main` 的 `repos/<子库名>/` 目录。发生冲突时，相关分支保留上次同步的版本，其他无冲突来源可以继续同步。

- **查看进度**　[运行记录与手动同步](https://github.com/sjxbbdb/YunXi/actions/workflows/sync.yml) · [各分支最近同步的提交](SYNC.json)
- **同步范围**　跟踪 8 个默认分支，以及下表中与默认分支不同的 5 个原始导入分支。其他开发分支合入跟踪分支后才会同步。已有的分支差异保留，从启用时的版本开始计算增量。
- **遇到冲突**　保留该来源上次成功的版本，其他来源仍可推进。查看 [维护说明](.github/sync/README.md) 了解冲突处理和分支变更。

## 版本与来源

总库保留了八个子项目首次导入时的 Git 历史。下表记录 2026-12-18 的导入版本，完整提交号与分目录导入记录见 [SOURCES.json](SOURCES.json)。

| 子目录 | 原仓库 | 导入分支 | 导入 commit |
|---|---|---|---|
| `repos/YunXi-Bot` | [YunXi-Bot](https://github.com/sjxbbdb/YunXi-Bot) | `codex/computer-core` | `625103978e` |
| `repos/YunXi-Ember` | [YunXi-Ember](https://github.com/sjxbbdb/YunXi-Ember) | `cursor/prediction-reward-decision-8a7a` | `7391f9199d` |
| `repos/YunXi-BrainMemory-Runtime` | [YunXi-BrainMemory-Runtime](https://github.com/sjxbbdb/YunXi-BrainMemory-Runtime) | `main` | `5b497ab4de` |
| `repos/YunXi-Native` | [YunXi-Native](https://github.com/sjxbbdb/YunXi-Native) | `tui/visual-redesign` | `075d8d5e34` |
| `repos/YunXi-Agent` | [YunXi-Agent](https://github.com/sjxbbdb/YunXi-Agent) | `master` | `53789520b8` |
| `repos/YunXi-Next` | [YunXi-Next](https://github.com/sjxbbdb/YunXi-Next) | `codex/complete-plugin-runtime` | `00fbc83f4b` |
| `repos/yunxi-agent-miyu` | [yunxi-agent-miyu](https://github.com/sjxbbdb/yunxi-agent-miyu) | `codex/yunxi-product-rename` | `f23a08889f` |
| `repos/YunXi-Voice-Runtime` | [YunXi-Voice-Runtime](https://github.com/sjxbbdb/YunXi-Voice-Runtime) | `master` | `1b2f96068e` |

总库在 Bot 初始版本上继续开发了桌面端和 DSH 插件。后来从 [YunXi-Bot main 的 6215bd9](https://github.com/sjxbbdb/YunXi-Bot/tree/6215bd985f6152618f79c0cbc8cf662a5c9d9ad6/memory-lab) 单独同步了 `memory-lab/`，保留了已有的聊天与任务路由实现。

各目录沿用原项目和第三方代码的许可与署名。使用或分发前请查看对应项目的授权文件，例如 [Bot 许可证](repos/YunXi-Bot/LICENSE) 和 [第三方声明](repos/YunXi-Bot/NOTICE)。
