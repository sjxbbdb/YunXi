#!/bin/bash
# 构建「云熙」macOS Electron/React 聊天窗口，并打包成可直接双击的 .app。
#
# 前提：
#   - 已跑过 npm ci（在 native/macos/chat-electron 下）
#   - 已 cargo build --release（target/release/yunxi-bot）
# 产物：
#   target/macos/云熙.app
#
# 这里不依赖 electron-builder：直接复制缓存好的 Electron runtime，改 Info.plist、
# 换图标，把 renderer dist + main/preload 放进 Contents/Resources/app，最后 ad-hoc 签名。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJ="$ROOT/native/macos/chat-electron"
ELECTRON_APP="$PROJ/node_modules/electron/dist/Electron.app"
OUT_DIR="$ROOT/target/macos"
OUT="$OUT_DIR/云熙.app"
ICON="$ROOT/native/macos/chat/icon/AppIcon.icns"
PLIST="$OUT/Contents/Info.plist"
PB="/usr/libexec/PlistBuddy"

if [[ ! -d "$ELECTRON_APP" ]]; then
  echo "缺少 Electron runtime：$ELECTRON_APP" >&2
  echo "先执行：cd \"$PROJ\" && npm ci && node node_modules/electron/install.js" >&2
  exit 1
fi
if [[ ! -f "$ICON" ]]; then
  echo "缺少应用图标：$ICON" >&2
  exit 1
fi

echo "1/4 构建 renderer…"
(cd "$PROJ" && npm run build)

echo "2/4 组装 .app（Electron runtime + renderer + main/preload）…"
rm -rf "$OUT"
mkdir -p "$OUT_DIR"
cp -R "$ELECTRON_APP" "$OUT"

# 可执行文件改名，Info.plist 中的 CFBundleExecutable 同步改名。
mv "$OUT/Contents/MacOS/Electron" "$OUT/Contents/MacOS/云熙"

$PB -c "Set :CFBundleDisplayName 云熙" "$PLIST"
$PB -c "Set :CFBundleName 云熙" "$PLIST"
$PB -c "Set :CFBundleExecutable 云熙" "$PLIST"
$PB -c "Set :CFBundleIdentifier local.yunxi.bot.electron" "$PLIST"
$PB -c "Set :CFBundleShortVersionString 0.1.0" "$PLIST"
$PB -c "Set :CFBundleVersion 1" "$PLIST"
$PB -c "Set :CFBundleIconFile AppIcon" "$PLIST"
$PB -c "Set :LSApplicationCategoryType public.app-category.productivity" "$PLIST"
$PB -c "Add :NSHumanReadableCopyright string 云熙 · 本地优先的陪伴型助理" "$PLIST" 2>/dev/null || \
  $PB -c "Set :NSHumanReadableCopyright 云熙 · 本地优先的陪伴型助理" "$PLIST"

# 换图标，移除默认 app 与 Electron 自带图标。
cp "$ICON" "$OUT/Contents/Resources/AppIcon.icns"
rm -f "$OUT/Contents/Resources/default_app.asar" "$OUT/Contents/Resources/electron.icns"

# Electron 会优先加载 Contents/Resources/app；只放运行时真正需要的文件。
APP_INNER="$OUT/Contents/Resources/app"
rm -rf "$APP_INNER"
mkdir -p "$APP_INNER/electron"
cp "$PROJ/package.json" "$APP_INNER/package.json"
cp "$PROJ/electron/main.cjs" "$PROJ/electron/preload.cjs" "$APP_INNER/electron/"
cp -R "$PROJ/dist" "$APP_INNER/dist"
cp "$PROJ/THIRD_PARTY_NOTICES.md" "$APP_INNER/THIRD_PARTY_NOTICES.md" 2>/dev/null || true
cp "$PROJ/README.md" "$APP_INNER/README.md" 2>/dev/null || true

echo "3/4 ad-hoc 签名…"
xattr -cr "$OUT" 2>/dev/null || true
codesign --force --deep --sign - "$OUT"
codesign --verify --deep --strict "$OUT"

echo "4/4 完成：$OUT"
echo "启动：env -u ELECTRON_RUN_AS_NODE YUNXI_REPO_ROOT=\"$ROOT\" \"$OUT/Contents/MacOS/云熙\""
