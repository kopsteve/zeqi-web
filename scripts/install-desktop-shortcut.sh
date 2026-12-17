#!/usr/bin/env bash
# 在桌面安装「择栖 Web」双击启动快捷方式（macOS/Linux 的 .command 文件）。
set -euo pipefail

WEB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DESKTOP_DIR="${ZEQI_DESKTOP_DIR:-$HOME/Desktop}"
SHORTCUT="$DESKTOP_DIR/择栖 Web.command"

mkdir -p "$DESKTOP_DIR"
cat > "$SHORTCUT" <<EOF
#!/bin/bash
exec "$WEB_DIR/scripts/launch.sh"
EOF
chmod +x "$SHORTCUT"

echo "[zeqi_web] 已创建桌面快捷方式：$SHORTCUT"
echo "[zeqi_web] 双击即可启动；首次可能提示终端/安全确认。"
