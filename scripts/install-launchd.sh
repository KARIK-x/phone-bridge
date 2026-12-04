#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$HOME/Library/LaunchAgents"
UID_NUM="$(id -u)"
mkdir -p "$DEST"

for name in com.ashim.ai-bridge com.ashim.ai-bridge-tunnel com.ashim.ai-bridge-caffeinate; do
  src="$ROOT/launchd/$name.plist"
  dst="$DEST/$name.plist"
  sed -e "s|__PYTHON__|$(command -v python3)|" -e "s|__BRIDGE_DIR__|$ROOT|g" "$src" > "$dst"
  launchctl bootout "gui/$UID_NUM/$name" 2>/dev/null || true
  launchctl bootstrap "gui/$UID_NUM" "$dst" 2>/dev/null || launchctl load -w "$dst"
  launchctl enable "gui/$UID_NUM/$name" 2>/dev/null || true
  echo "installed: $dst"
done
