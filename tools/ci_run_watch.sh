#!/usr/bin/env bash
# ci_run_watch.sh — background CI-run monitor (R36: the sandbox has NO cron
# daemon; a start_process background job is the sanctioned "cron job").
#
# Usage:
#   tools/ci_run_watch.sh <run_id> [interval_seconds=30] [out_file]
#
# Polls `gh run view <run_id>` every <interval_seconds>, appends one
# timestamped status line per poll to <out_file> (default
# /tmp/ci-run-<run_id>.log) and the process log. Exits when the run settles:
#   exit 0 = success/neutral/skipped
#   exit 1 = failure/cancelled/timed_out
#   exit 2 = usage or API error
#
# Start (ALWAYS via start_process, never blocking bash — R36):
#   start_process  tools/ci_run_watch.sh <run_id>
# Read:
#   get_process_output <id>  wait_for=log  wait_pattern="watch-done"
#
# Notes:
# - /tmp is wiped between sessions, so the out_file is ephemeral by design;
#   durable results get recorded in .agents/session.md (R1/R2).
# - gh must be authenticated (it is, in this sandbox — see .agents/tools.md).

set -u
RUN_ID="${1:?usage: ci_run_watch.sh <run_id> [interval_seconds=30] [out_file]}"
INTERVAL="${2:-30}"
OUT="${3:-/tmp/ci-run-$RUN_ID.log}"
MAX_POLLS="${CI_WATCH_MAX_POLLS:-240}"   # 240 * 30s = 2h hard cap

if ! [[ "$RUN_ID" =~ ^[0-9]+$ && "$INTERVAL" =~ ^[0-9]+$ && "$INTERVAL" -ge 5 ]]; then
  echo "watch-error: bad arguments (run_id=$RUN_ID interval=$INTERVAL)"
  exit 2
fi

echo "watch-start run=$RUN_ID interval=${INTERVAL}s out=$OUT"
poll=0
while [ "$poll" -lt "$MAX_POLLS" ]; do
  poll=$((poll + 1))
  LINE=$(gh run view "$RUN_ID" --json name,status,conclusion,jobs \
    --jq '"[\(.status)/\(.conclusion)] jobs=\([.jobs[] | select(.status == "completed")] | length)/\(.jobs | length) " + .name' \
    2>/dev/null)
  if [ -z "$LINE" ]; then
    echo "$(date -u +%H:%M:%S) run=$RUN_ID poll=$poll api-error" >> "$OUT"
    sleep "$INTERVAL"
    continue
  fi
  echo "$(date -u +%H:%M:%S) run=$RUN_ID poll=$poll $LINE" >> "$OUT"
  case "$LINE" in
    *"/failure"*|*"/cancelled"*|*"/timed_out"*|*"/stale"*)
      echo "watch-done FAIL run=$RUN_ID ($LINE)"
      exit 1
      ;;
    *"/success"*|*"/neutral"*|*"/skipped"*)
      echo "watch-done OK run=$RUN_ID ($LINE)"
      exit 0
      ;;
  esac
  sleep "$INTERVAL"
done
echo "watch-done TIMEOUT run=$RUN_ID after $poll polls"
exit 1
