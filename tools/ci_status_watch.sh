#!/usr/bin/env bash
# ci_status_watch.sh — the STANDING CI status monitor (owner directive
# 2026-12-04: "ein Script, der immer status im Hintergrund hält").
#
# Polls every <interval> seconds (default 30, minimum 10 — the owner's
# "schaue möglichst 30 sec") and keeps a fresh status visible WITHOUT
# ever blocking the agent (R36/R38):
#
#   - appends one compact timestamped line per poll to <out_file>
#     (default /tmp/ci-status.log),
#   - OVERWRITES <latest_file> (default /tmp/ci-status-latest.md) with
#     the current status block — the agent reads that file (or
#     get_process_output on the process) instead of blocking.
#
# What it watches, per poll:
#   1. the latest main run of each repo workflow (the post-merge
#      evidence the phase acceptances need),
#   2. the latest run on the CURRENT git branch (PR feedback),
#   3. the open PRs of the repo (state at a glance).
#
# Usage:
#   tools/ci_status_watch.sh [interval_seconds=30] [out_file] [latest_file]
#
# Run it via start_process ONCE per session segment (it is the standing
# cron job — the sandbox has no crond, R36); stop_process at session
# end. It only exits on its safety cap (CI_WATCH_MAX_POLLS, default
# 8640 polls ≈ 24 h at 30 s) or SIGTERM.
#
# Division of labour with tools/ci_run_watch.sh: this script is the
# ambient monitor (many things, low resolution, always on);
# ci_run_watch.sh is the single-run deadline monitor (one run, exits
# when it settles, used for phase-acceptance evidence).
set -u
INTERVAL="${1:-30}"
OUT="${2:-/tmp/ci-status.log}"
LATEST="${3:-/tmp/ci-status-latest.md}"
MAX_POLLS="${CI_WATCH_MAX_POLLS:-8640}"
REPO="JONIMONI09/Hydra-stone"

if ! [[ "$INTERVAL" =~ ^[0-9]+$ && "$INTERVAL" -ge 10 ]]; then
  echo "usage: ci_status_watch.sh [interval_seconds>=10] [out_file] [latest_file]"
  exit 2
fi

BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"

main_runs() {
  # NOTE: the runs API returns {total_count, workflow_runs: [...]} -
  # the LIST is .workflow_runs, not the top level (the first version
  # of this script iterated the wrapper object and died on the
  # total_count number - found 2026-12-04 in the standing monitor).
  # per_page=30: dependabot "Graph Update" dynamic runs otherwise
  # crowd out the real workflow runs. List items carry .id (not
  # .databaseId, which only the single-run GET exposes).
  gh api "repos/$REPO/actions/runs?branch=main&per_page=30" --jq '
    [ .workflow_runs[]
      | select(.name | IN("CI", "Lint & Security", "Release", "VibeWorks Repo-Check"))
    ] | group_by(.name) | map(.[0])
    | map("[\(.status)/\(.conclusion // "-")] \(.name) #\(.id) (\(.head_sha[0:7])) \(.created_at)")
    | .[]' 2>/dev/null
}

branch_run() {
  gh api "repos/$REPO/actions/runs?branch=$BRANCH&per_page=10" --jq '
    [ .workflow_runs[]
      | select(.name | IN("CI", "Lint & Security", "Release", "VibeWorks Repo-Check"))
    ] | .[0:2] | map("[\(.status)/\(.conclusion // "-")] \(.name) #\(.id) (\(.head_sha[0:7]))")
    | if length == 0 then "(no CI/Lint/Release run on this branch yet)" else join("  |  ") end' 2>/dev/null
}

open_prs() {
  gh api "repos/$REPO/pulls?state=open&per_page=3" --jq '
    [ .[] | "#\(.number) (\(.head.ref)): \(.title[0:60])" ]
    | if length == 0 then "(no open PRs)" else join("  |  ") end' 2>/dev/null
}

poll() {
  local ts m b p
  ts="$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  m="$(main_runs)";  b="$(branch_run)";  p="$(open_prs)"
  {
    echo "## CI status — $ts (interval ${INTERVAL}s, branch $BRANCH)"
    echo ""
    echo "### Latest main runs"
    if [ -n "$m" ]; then echo "$m"; else echo "(api error)"; fi
    echo ""
    echo "### Latest run on branch $BRANCH"
    echo "${b:-(api error)}"
    echo ""
    echo "### Open PRs"
    echo "${p:-(api error)}"
  } > "$LATEST"
  echo "$ts | main: $(echo "${m:-(err)}" | tr '\n' ' ' | tr -s ' ') | branch($BRANCH): ${b:-(err)}" >> "$OUT"
}

echo "ci_status_watch-start interval=${INTERVAL}s out=$OUT latest=$LATEST branch=$BRANCH"
poll
n=0
while [ "$n" -lt "$MAX_POLLS" ]; do
  n=$((n + 1))
  sleep "$INTERVAL"
  poll
done
echo "ci_status_watch-done (safety cap after $n polls)"
