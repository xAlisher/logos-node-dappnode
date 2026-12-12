#!/usr/bin/env bash
# Tests for start-mining.sh, run inside the node image against tests/mock-node.py.
#
#   tests/start-mining.sh <image>
set -euo pipefail

IMAGE="${1:?usage: $0 <image>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$(mktemp -d)"
PIDS=()
trap 'for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$WORK"' EXIT
fail=0

# case <name> <port> <bootstrap_polls> <ready_polls>
run_case() {
  local name="$1" port="$2" boot="$3" ready="$4" state="$WORK/$1.json"
  python3 "$HERE/mock-node.py" "$port" "$boot" "$ready" "$state" &
  PIDS+=($!)
  for _ in $(seq 50); do [ -s "$state" ] && break; sleep 0.1; done
  local out
  out="$(timeout 60 docker run --rm --name "dn-mining-$name" --network host -e NODE_API="http://127.0.0.1:$port" -e POLL_SECS=0.2 \
    -v "$HERE/../start-mining.sh:/start-mining.sh:ro" --entrypoint sh "$IMAGE" /start-mining.sh 2>&1)" \
    || docker kill "dn-mining-$name" >/dev/null 2>&1 || true
  if python3 -c 'import json,sys; s=json.load(open(sys.argv[1])); sys.exit(0 if s["is_mining"] and s["armed"] else 1)' "$state" \
     && grep -q "PoW mining + auto-claim on" <<<"$out"; then
    echo "PASS $name"
  else
    echo "FAIL $name: node state $(cat "$state"); script said: $out"
    fail=1
  fi
}

# The node turns Online quickly and its PoW service is ready at once.
run_case quick-ready 18601 2 0
# The PoW service is not ready when the node first reports Online (node 0.4: the
# first start request is dropped).
run_case not-ready-at-online 18602 2 3
# Bootstrap outlasts 180 polls (on a real node: more than 30 minutes).
run_case long-bootstrap 18603 200 3

exit "$fail"
