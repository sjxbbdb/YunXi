# YunXi

云熙（YunXi）家族的统一仓库，面向同一个目标：**一个常驻、陪伴优先、本地优先的通用 personal Agent**。

主力产品代码在 [`repos/YunXi-Bot`](repos/YunXi-Bot)：macOS 上的 Rust 常驻代理，包含 CLI、原生聊天窗口、daemon、工具审批、台账和本地记忆。其余项目是它的前代、Linux 线、架构探索、语音/记忆 sidecar 与设计研究。

## 约定

- 本仓库是一个 **umbrella monorepo**：`repos/` 下每个目录都是原仓库的完整导入，保留各自的 git 历史。
- 导入使用各仓库**最新活跃分支**（见下表），不是只看默认分支。
- 每个子项目保持独立：有自己的 `README.md`、构建文件和工具链。顶层不是统一的 Cargo workspace；进入对应目录按各自 README 使用。
- 原 GitHub 仓库仍然保留，暂未归档。

## 快速开始：macOS 聊天 MVP（2026-12-18）

目前的最小闭环：**Electron/React 聊天客户端（coss ui Chat）→ YunXi-Bot `chat-server` → mlx-serve（Qwen4-35B-A3B-Uncensored-MLX-AD-4bit，512K）**，只做聊天。SwiftUI 旧版保留作 fallback。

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

当前只开了 chat-only MVP：默认模型已切到 Qwen4 无审查版，工具、Laya 分类、记忆/嵌入的旧依赖还没接回，详见 [`repos/YunXi-Bot/docs/MAC-CHAT-MVP-20261218.md`](repos/YunXi-Bot/docs/MAC-CHAT-MVP-20261218.md)。

**2026-12-18 深夜更新**：默认外壳是 **Electron + React 19 + [coss ui](https://coss.com/ui) Chat（MIT）**，浅纸 / 海玻璃 / 墨绿，刻意避开紫渐变、星芒、机器人头像等“AI 味”。按 DeepSeek Harness 的文章 *Exploring Super-agent Design: Towards a More Autonomous Agent System*，界面已改成**单入口主对话**：撤掉多会话列表 / 搜索 / 新对话 / 切换会话，用户只面对一个连续的“云熙”，session 留在后端作实现细节。详见 [ELECTRON-SINGLE-ENTRY-20261218.md](repos/YunXi-Bot/docs/ELECTRON-SINGLE-ENTRY-20261218.md) 与文章笔记 [SUPER-AGENT-NOTES-20261218.md](repos/YunXi-Bot/docs/SUPER-AGENT-NOTES-20261218.md)；多会话首版记录 [ELECTRON-CHAT-UI-20261218.md](repos/YunXi-Bot/docs/ELECTRON-CHAT-UI-20261218.md)；更早的 SwiftUI 版 [LIQUID-GLASS-UI-20261218.md](repos/YunXi-Bot/docs/LIQUID-GLASS-UI-20261218.md)。 当前需求与收工快照见 [REQUIREMENTS-20261218.md](repos/YunXi-Bot/docs/REQUIREMENTS-20261218.md)。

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
- `YunXi-Bot` 的导入源是 GitHub 的 `codex/computer-core`（`625103978e`，2026-10-25）。本地旧 checkout 中未提交的 SwiftUI 窗口 / qwen-natural 改动已收进本仓库，并继续完成了 Qwen4 接线。`main` 上的 `fec0b1e` 与这条分支分叉，未包含（旧仓库保留）。
- 旧 checkout `~/Desktop/YunXi bot` 仍在，作为 `data`、`target`、`.venv*` 的 symlink 来源；总仓库不提交这些大目录。
