#!/usr/bin/env bash
# Keep a Cloudflare quick tunnel running and keep the Meta webhook pointed at it.
# Quick tunnels are ephemeral, so this restarts them and re-syncs the webhook URL.
set -u
cd "$(dirname "$0")/.."

LOG="${TUNNEL_LOG:-tunnel.log}"
CHILD=""

stop() {
  [ -n "$CHILD" ] && kill "$CHILD" 2>/dev/null
  exit 0
}
trap stop INT TERM

while true; do
  : > "$LOG"
  cloudflared tunnel --url http://localhost:3000 --no-autoupdate >>"$LOG" 2>&1 &
  CHILD=$!
  URL=""
  for _ in $(seq 1 45); do
    sleep 1
    URL=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOG" | head -1)
    if [ -n "$URL" ] && grep -q "Registered tunnel connection" "$LOG"; then
      break
    fi
  done
  if [ -n "$URL" ]; then
    echo "$URL" > .public_url
    python3 scripts/sync-webhook.py "$URL" || true
  else
    echo "tunnel URL not found; retrying" >&2
  fi
  wait "$CHILD" 2>/dev/null
  echo "tunnel exited; restarting in 5s" >&2
  sleep 5
done
