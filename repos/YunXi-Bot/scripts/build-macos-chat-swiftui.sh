#!/bin/bash
# 构建 macOS 原生聊天窗口“云熙”（SwiftUI 版）。
# 运行时由窗口拉起 target/release/yunxi-bot chat-server。
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[[ "$(uname -s)" == Darwin ]] || { echo "需要 macOS 14+" >&2; exit 2; }
APP="$ROOT/target/macos/云熙聊天.app"
SRC="$ROOT/native/macos/chat-swiftui"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$SRC/Info.plist" "$APP/Contents/Info.plist"
if [ -d "$SRC/Resources" ]; then
  cp -R "$SRC/Resources/." "$APP/Contents/Resources/"
fi
xcrun swiftc -O -parse-as-library -target "$(uname -m)-apple-macosx26.0" \
  "$SRC/YunXiChatApp.swift" \
  "$SRC/ChatModels.swift" \
  "$SRC/ChatService.swift" \
  "$SRC/Theme.swift" \
  "$SRC/LiquidBackdrop.swift" \
  "$SRC/MarkdownView.swift" \
  "$SRC/ComposerView.swift" \
  "$SRC/ChatView.swift" \
  "$SRC/CapabilityView.swift" \
  -o "$APP/Contents/MacOS/YunXiChat"
/usr/bin/codesign --force --sign - --identifier local.yunxi.bot.chat "$APP"
echo "聊天窗口已构建（SwiftUI）：$APP"
echo "打开：open \"$APP\"（或双击 target/macos/云熙聊天.app）"
