#!/bin/bash
# 一键启动「云熙」macOS 聊天窗口：
#   1) 如果本机 mlx-serve 没在跑，就按已验证的 512K + kv-quant 8 配置拉起 Qwen4 AD-4bit
#   2) 等模型 ready 后打开 Electron/React 版云熙 App（找不到时退回 SwiftUI 旧版）
# 先 cd 到脚本所在目录的父目录写法不依赖启动位置。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BOT="$ROOT/repos/YunXi-Bot"
BIN="${MLX_SERVE_BIN:-$HOME/Applications/mlx-serve/mlx-serve}"
MODEL="$BOT/data/models/Qwen4-35B-A3B-Uncensored-MLX-AD-4bit"
APP_ELECTRON="$BOT/target/macos/云熙.app"
APP_SWIFTUI="$BOT/target/macos/云熙聊天.app"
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
if [[ -d "$APP_ELECTRON" ]]; then
  APP="$APP_ELECTRON"
  UI_LABEL="Electron/React"
elif [[ -d "$APP_SWIFTUI" ]]; then
  APP="$APP_SWIFTUI"
  UI_LABEL="SwiftUI"
else
  echo "找不到云熙 App。" >&2
  echo "先构建：cd \"$BOT\" && cargo build --release && bash scripts/build-macos-chat-electron.sh" >&2
  echo "（SwiftUI 旧版：bash scripts/build-macos-chat-swiftui.sh）" >&2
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

APP_EXECUTABLE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist" 2>/dev/null || true)"
APP_BIN="$APP/Contents/MacOS/${APP_EXECUTABLE:-$(basename "$APP" .app)}"
if [[ ! -x "$APP_BIN" ]]; then
  echo "找不到 app 可执行文件：$APP_BIN" >&2
  exit 1
fi

echo "打开「云熙」窗口（${UI_LABEL}）…"
# 直接 exec app 二进制，而不是经 LaunchServices 的 `open`：
# 打包版放在 Desktop（TCC 受保护目录）时，`open` 会触发“访问桌面文件夹”授权，
# 未点允许前子进程会卡在 dyld；直接启动继承当前 Terminal 的权限，不会卡。
# 同时清掉 ELECTRON_RUN_AS_NODE，避免调用环境把它误当成 Node 运行。
APP_LOG="$LOG_DIR/chat-app.log"
mkdir -p "$LOG_DIR"
nohup env -u ELECTRON_RUN_AS_NODE YUNXI_REPO_ROOT="$BOT" "$APP_BIN" >>"$APP_LOG" 2>&1 &
disown 2>/dev/null || true
