# macOS 原生聊天 MVP（2026-12-18）

> 后续更新：默认聊天外壳是 **Electron/React + coss ui Chat**，当前为**单入口主对话**，见 [ELECTRON-SINGLE-ENTRY-20261218.md](ELECTRON-SINGLE-ENTRY-20261218.md) 与文章笔记 [SUPER-AGENT-NOTES-20261218.md](SUPER-AGENT-NOTES-20261218.md)；多会话首版记录 [ELECTRON-CHAT-UI-20261218.md](ELECTRON-CHAT-UI-20261218.md)。本文保留的是最初 SwiftUI 窗口 + Rust 后端的接线与验收记录；后端协议、Qwen4 适配和 `--chat-only` 仍然有效。

目标：以本机已有的 YunXi-Bot 为基础，先把「**有界面、能聊天**」跑通。

## 已验收链路

**SwiftUI 原生窗口 → `yunxi-bot chat-server --resume --chat-only` → mlx-serve（Qwen4 无审查 AD-4bit，512K）**

- 环境：Apple M2 Max / 64 GB，macOS 27.3，mlx-serve 26.12.4
- 模型：`Qwen4-35B-A3B-Uncensored-MLX-AD-4bit`（4bit），mlx-serve 参数 `--kv-quant 8 --ctx-size 524288`，监听 `127.0.0.1:11234`
- 后端：`cargo build --release` → `target/release/yunxi-bot`
- 窗口：`bash scripts/build-macos-chat-swiftui.sh` → `target/macos/云熙聊天.app`
- 一键启动（当时）：`启动云熙聊天.command` 按需拉起 mlx-serve；现在脚本优先启动 Electron 版 `target/macos/云熙.app`，SwiftUI 版为 fallback

## 本次改动

- `crates/yunxi-bot-cli/src/model_adapter.rs`
  - 新增 `qwen4-uncensored` / `qwen4` 适配器，并设为默认 companion；
  - 目录 `Qwen4-35B-A3B-Uncensored-MLX-AD-4bit`，`model_type: qwen4_moe`；
  - `tools: false`（MVP 只聊天，先不开工具）。
- `crates/yunxi-bot-core/src/think/router.rs`
  - 新增 `ModelSpec::LOCAL_QWEN4_UNCENSORED`：`base_url = http://127.0.0.1:11234/v1`，默认 `Thinking::Disabled`。
- `crates/yunxi-bot-core/src/think/client.rs`
  - 对 11234 的 mlx-serve，把 bot 通用的 `thinking` 字段转换成它认的 `enable_thinking`。
  - 实测 mlx-serve 会忽略 `thinking` 对象并默认进入 reasoning 模式，所以必须用 `enable_thinking: false`。
- `crates/yunxi-bot-cli/src/chat_server.rs`
  - 新增 `--chat-only`：跳过 `ensure_decider_running()` 和 Laya 分类，输入一律走本机聊天（决策模型暂时未恢复）；
  - `local_model_ready()` 改为探测 11234；
  - 本地上下文预算从 81920 改为 524288；
  - 空闲记忆整理、daemon 表达所用的本地模型 spec 改为 `LOCAL_QWEN4_UNCENSORED`。
- `native/macos/chat-swiftui/ChatService.swift`
  - 启动 `chat-server` 时传 `--chat-only`。
- `native/macos/chat-swiftui/YunXiChatApp.swift`
  - 新增仅环境变量触发的调试口：`YUNXI_SNAPSHOT_DELAY`（延迟截图）和 `YUNXI_AUTOSEND`（连上后自动发一条，仅用于端到端验收）。
- 收进了本地旧 checkout 里未提交的 SwiftUI 窗口文件、构建脚本和 qwen-natural 适配改动。

## 验证记录

- `cargo test -p yunxi-bot-cli model_adapter::tests`：5 passed。
- 直接对 `chat-server --resume --chat-only` 走 stdio：收到 `route` 事件，`model = Qwen4-35B-A3B-Uncensored-MLX-AD-4bit`、`thinking = false`、`tools = false`；返回正常回复。
- 启动 app + `YUNXI_AUTOSEND`：截图里能看到用户气泡、Qwen4 回复和侧边会话列表，证明窗口 → ChatService → chat-server → mlx-serve 全链路通。

## 当前边界（下一步）

- 只开了 chat-only：不调用 Laya 分类，输入全部当聊天；工具关闭（`tools: false`）。
- `laya-multilingual` 和 `embeddinggemma-2` 等旧辅助模型在之前的清理中删除了；记忆召回/嵌入链路没有恢复，`MemoryPipeline` 目前只是继续创建，没有做完整验收。
- `--auto-local` 仍指旧的 `sidecar/local_llm_server.py` + 17872 路线；app 不使用它，mlx-serve 由 `启动云熙聊天.command` 手动拉起，尚未做 launchd 常驻。
- 旧 Gemma / Qwen3.5 模型选项还留在表里，但权重已删，选择它们会在校验时报缺模型。
- 接下来：恢复或替换决策/嵌入 → 打开工具并验收工具调用 → 接回常驻 daemon 与开机自启 → 记忆/主动陪伴。

> 之后的 Liquid Glass 外壳重做（按 21st 源码复刻）见 [LIQUID-GLASS-UI-20261218.md](LIQUID-GLASS-UI-20261218.md)。
