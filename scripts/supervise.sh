#!/usr/bin/env bash
# Keep bridge.py running. Restarts it if it exits or crashes.
set -u
cd "$(dirname "$0")/.."

CHILD=""
stop() {
  [ -n "$CHILD" ] && kill "$CHILD" 2>/dev/null
  exit 0
}
trap stop INT TERM

rotate() {
  f="$1"
  if [ -f "$f" ] && [ "$(stat -f%z "$f" 2>/dev/null || echo 0)" -gt 5242880 ]; then
    : > "$f"
  fi
}

while true; do
  rotate bridge.out
  rotate bridge.log
  python3 bridge.py >> bridge.out 2>&1 &
  CHILD=$!
  wait "$CHILD"
  code=$?
  echo "bridge exited (code $code); restarting in 5s" >&2
  sleep 5
done
