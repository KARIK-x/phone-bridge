#!/usr/bin/env bash
# Keep bridge.py running. Restarts it if it exits or crashes.
set -u
cd "$(dirname "$0")/.."

while true; do
  python3 bridge.py >> bridge.out 2>&1
  code=$?
  echo "bridge exited (code $code); restarting in 5s" >&2
  sleep 5
done
