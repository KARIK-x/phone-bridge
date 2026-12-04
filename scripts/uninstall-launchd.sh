#!/usr/bin/env bash
UID_NUM="$(id -u)"
for name in com.ashim.ai-bridge com.ashim.ai-bridge-tunnel com.ashim.ai-bridge-caffeinate; do
  launchctl bootout "gui/$UID_NUM/$name" 2>/dev/null || true
  rm -f "$HOME/Library/LaunchAgents/$name.plist"
  echo "uninstalled: $name"
done
