#!/bin/sh
# Turns on PoW mining + reward auto-claim once the node is Online, and keeps asking
# until the node reports both on. The node starts its PoW service only when the
# chain turns Online and drops requests sent before it is ready, and a resync can
# keep it bootstrapping for well over an hour, so there is no deadline.
# NODE_API and POLL_SECS can be overridden (tests).
API="${NODE_API:-http://127.0.0.1:8080}"
POLL="${POLL_SECS:-10}"

until curl -s -m3 "$API/cryptarchia/info" 2>/dev/null | grep -q '"state":"Online"'; do
  sleep "$POLL"
done

n=0
while :; do
  curl -s -X PUT -m5 "$API/pow/mining/start"     >/dev/null 2>&1 || true
  curl -s -X PUT -m5 "$API/pow/auto-claim/start" >/dev/null 2>&1 || true
  sleep "$POLL"
  status="$(curl -s -m20 "$API/pow/status" 2>/dev/null || true)"
  if printf '%s' "$status" | grep -q '"is_mining":true' \
     && printf '%s' "$status" | grep -q '"is_armed":true'; then
    echo "[logos-node] PoW mining + auto-claim on"
    exit 0
  fi
  n=$((n + 1))
  [ "$n" -eq 1 ] && echo "[logos-node] PoW service not ready yet; retrying mining start"
done
