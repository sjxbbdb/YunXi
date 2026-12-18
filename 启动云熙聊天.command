#!/bin/bash
# 一键启动「云熙」macOS 原生聊天窗口（MVP）：
#   1) 如果本机 mlx-serve 没在跑，就按已验证的 512K + kv-quant 8 配置拉起 Qwen4 AD-4bit
#   2) 等模型 ready 后打开 SwiftUI app
# 先 cd 到脚本所在目录的父目录写法不依赖启动位置。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BOT="$ROOT/repos/YunXi-Bot"
BIN="${MLX_SERVE_BIN:-$HOME/Applications/mlx-serve/mlx-serve}"
MODEL="$BOT/data/models/Qwen4-35B-A3B-Uncensored-MLX-AD-4bit"
APP="$BOT/target/macos/云熙聊天.app"
URL="http://127.0.0.1:11234"
LOG_DIR="$BOT/data/logs"
LOG="$LOG_DIR/mlx-serve.log"

if [[ ! -x "$BIN" ]]; then
  echo "找不到 mlx-serve：$BIN" >&2
  echo "可通过 MLX_SERVE_BIN=/path/to/mlx-serve 指定。" >&2
  exit 1
fi
if [[ ! -f "$MODEL/config.json" ]]; then
  echo "找不到模型：$MODEL" >&2
  echo "模型权重没有入库，需要放在 repos/YunXi-Bot/data/models/ 下。" >&2
  exit 1
fi
if [[ ! -d "$APP" ]]; then
  echo "找不到 app：$APP" >&2
  echo "先构建：cd \"$BOT\" && cargo build --release && bash scripts/build-macos-chat-swiftui.sh" >&2
  exit 1
fi

ready() {
  curl -fsS -m 2 "$URL/v1/models" 2>/dev/null | grep -q '"loaded":true'
}

if ! ready; then
  mkdir -p "$LOG_DIR"
  echo "正在启动云熙的本地模型 Qwen4 AD-4bit（512K，约 20 秒）…"
  nohup "$BIN" --model "$MODEL" --serve --host 127.0.0.1 --port 11234 \
    --kv-quant 8 --ctx-size 524288 >"$LOG" 2>&1 &
  for _ in $(seq 1 90); do
    if ready; then break; fi
    sleep 1
  done
  if ! ready; then
    echo "本地模型启动失败，请看日志：$LOG" >&2
    exit 1
  fi
fi

echo "打开「云熙」窗口…"
# app 在 monorepo 的 target 下（本机 target 是旧 checkout 的 symlink），
# 显式把 repo root 指到总仓库，避免 LaunchServices 解析到旧路径。
open --env "YUNXI_REPO_ROOT=$BOT" "$APP"
