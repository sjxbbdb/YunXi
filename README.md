# YunXi

云熙（YunXi）家族的统一仓库，面向同一个目标：**一个常驻、陪伴优先、本地优先的通用 personal Agent**。

主力产品代码在 [`repos/YunXi-Bot`](repos/YunXi-Bot)：macOS 上的 Rust 常驻代理，包含 CLI、原生聊天窗口、daemon、工具审批、台账和本地记忆。其余项目是它的前代、Linux 线、架构探索、语音/记忆 sidecar 与设计研究。

## 约定

- 本仓库是一个 **umbrella monorepo**：`repos/` 下每个目录都是原仓库的完整导入，保留各自的 git 历史。
- 导入使用各仓库**最新活跃分支**（见下表），不是只看默认分支。
- 每个子项目保持独立：有自己的 `README.md`、构建文件和工具链。顶层不是统一的 Cargo workspace；进入对应目录按各自 README 使用。
- 原 GitHub 仓库仍然保留，暂未归档。

## 子项目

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

## 导入快照

生成日期：2026-12-18。完整 SHA 与源分支见 [`SOURCES.json`](SOURCES.json)。

- **YunXi-Bot** — 当前主线，macOS 陪伴型常驻 Agent（Rust）
- **YunXi-Agent** — 前代 Windows Agent（Rust）
- **YunXi-Native** — Linux 自然语言控制平面（Rust）
- **yunxi-agent-miyu** — Linux 原生陪伴 Agent，Miyu fork（Rust）
- **YunXi-Next** — Cordis 插件内核架构探索（Rust）
- **YunXi-Voice-Runtime** — 本地 STT/TTS sidecar（Python）
- **YunXi-BrainMemory-Runtime** — 脑记忆/情绪/目标研究 sidecar（Python）
- **YunXi-Ember** — 仿人脑 / 火种设计研究（仅文档）

## 状态说明

- 合并只做代码与历史的聚合，不代表统一了架构、API 或构建。
- 多个源仓库存在未合并的活跃分支；导入时按单个分支取材。对比与分支说明见 `SOURCES.json` 的 `note` 字段。
- 本地 `YunXi-Bot` 有一份带未提交改动的 checkout；本仓库的导入源是 GitHub 上的 `codex/computer-core` 提交，不含那些未提交改动。
