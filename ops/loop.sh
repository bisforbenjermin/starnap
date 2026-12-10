#!/usr/bin/env bash
# Local runner loop. Usage: ops/loop.sh [tier] [runs] [pause-seconds]
#   ops/loop.sh sonnet 5 600
set -euo pipefail
TIER="${1:-sonnet}"; RUNS="${2:-1}"; PAUSE="${3:-300}"
case "$TIER" in
  haiku)  MODEL=claude-haiku-5-5;  EFFORT=medium ;;
  sonnet) MODEL=claude-sonnet-5-5; EFFORT=high ;;
  opus)   MODEL=claude-opus-5-5;   EFFORT=high ;;
  *) echo "tier must be haiku|sonnet|opus"; exit 1 ;;
esac
cd "$(git rev-parse --show-toplevel)"
for i in $(seq 1 "$RUNS"); do
  NEXT="$(python3 ops/check_tasks.py --next "$TIER")"
  if [ -z "$NEXT" ]; then echo "No ready task for tier $TIER."; exit 0; fi
  echo "== run $i/$RUNS: $NEXT on $MODEL ($EFFORT)"
  git checkout -q main && git pull -q --ff-only
  claude -p --model "$MODEL" --effort "$EFFORT" --max-turns 150 "/run-next-task tier=$TIER"
  [ "$i" -lt "$RUNS" ] && sleep "$PAUSE"
done
