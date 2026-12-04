---
name: ci-triage
description: "Triage a red GitHub Actions run of the Hydra-Stone repo: read check-run annotations when logs and artifacts are blob-blocked, recognize the zero-job compile-failure signature, and reproduce the failing gate locally. Use when CI is red, a run has no jobs, or a job failed without a readable log."
---

# CI Triage — Hydra-Stone

How to find the REAL cause of a red CI run in this repo, without
guessing. All techniques below were verified on live runs
(2026-10-25/26); see `.agents/errors.md` for the incident log.

## When to use

- Any job of `CI`, `Lint & Security`, `Release` fails on a PR or on main.
- A run was created with **0 jobs** and failed in the same second.
- You need the error text but the job log / artifact download is
  blocked (this sandbox cannot fetch them: `gh api .../logs` and
  artifact zip downloads die with a token/EOF error).

**Security-scan / Dependabot findings (red "Lint & Security", a
Dependabot alert, a CodeQL alert): research the exact version before
fixing (R41).** A "bump the dep" is a volatile external fact — web-search
the CVE/advisory (at least once, more if unambiguous) and the package
registry to pin the *exact* fixed version, then verify locally
(`npm audit` / `pip audit` → 0, the lock diff is minimal, the consumer
still runs). The Dependabot-alerts REST endpoint may 403 for the `gh`
integration token — the registry `dist-tags`/version list + the vendor
advisory page are the authoritative fallback. (→ cross-spawn 7.0.6 →
7.1.2, three CVEs, 2026-12-04, `session.md` round 26.)

## Step 0 — A RUNNING run: monitor in the background, collect at the end (R36/R38)

Never block the turn on a live run. The repo's CI "cron job" (the
sandbox has no cron daemon — `start_process` is the mechanism):

```bash
# start via start_process, NEVER a blocking bash command:
bash tools/ci_run_watch.sh <run_id> [interval=30] [/tmp/ci-run-<run_id>.log]
```

It polls `gh run view <run_id>`, appends one timestamped status line
per poll to the out_file, and exits 0 (success/neutral) or 1
(failure/cancelled/timed out) when the run settles. Per R38: start it
FIRST, do all independent work in between, and collect it with
`get_process_output` (`wait_for: log`, `wait_pattern: "watch-done"`)
in the LAST step of the turn. A monitor that outlives the turn keeps
running — collect it next turn. In-progress runs already publish
annotations as steps emit them, so Step 2 works while the run is still
live. After the run settles, record the durable numbers (job wall
times, cache evidence) in `.agents/session.md` — the out_file is
ephemeral (`/tmp`).

## Step 1 — Map the run before reading anything

```bash
# repo renamed BestAI -> Hydra-stone; the old name still redirects, but
# use the current slug (it matches `git remote get-url origin`):
gh api "repos/JONIMONI09/Hydra-stone/actions/runs?branch=<branch>&per_page=5" \
  --jq '.workflow_runs[] | {id, name, event, status, conclusion, created_at}'
gh api repos/JONIMONI09/Hydra-stone/actions/runs/<run_id>/jobs --jq \
  '.jobs[] | select(.conclusion != "success" and .conclusion != "skipped") | {name, conclusion}'
```

Know which tier you are on: **PR tier runs CHECKS only**
(build-test/neon/apk/gpu skip by design on PRs); the main-only tier
jobs only run on pushes to main. A skipped job is not a failure.

## Step 2 — Read the check-run ANNOTATIONS (the log alternative)

Job logs and artifact downloads are blob-blocked from this sandbox,
but annotations are readable:

```bash
# 1) find the job's check-run <id> from the COMMIT (NOT
#    `actions/runs/<run_id>/check-runs` — that endpoint 404s; check-runs
#    hang off the commit, not the run):
gh api repos/JONIMONI09/Hydra-stone/commits/<sha>/check-runs --jq \
  '.check_runs[] | select(.name == "<job>") | {name, id, conclusion}'
# 2) read that check-run's annotations:
gh api repos/JONIMONI09/Hydra-stone/check-runs/<id>/annotations --jq \
  '.[] | .annotation_level + " | " + (.path // "n/a") + ":" + (.start_line|tostring) + " | " + (.message[:300])'
```

Compiler diagnostics (kotlinc "Unresolved reference …", clang
`-Werror` lines) are published as annotations; the repo's own gates
also publish `::error::`/`::warning::` annotations deliberately for
this reason (the Android lint gate prints the gradle tail into an
annotation). Read the annotations FIRST, always.

**A red step whose ONLY annotation is "Process completed with exit code N"**
(no custom message) is a distinct signature from the plain-output-gate case
below: it means the failure is at a `set -e` line BEFORE the step's own
diagnostic block, i.e. the step is not self-diagnosing (R42) — the 570c9ae
ccache-regression signature. Do NOT guess which line: rewrite the step so
every command that can fail emits a named `::error::` annotation (the
command + the tool's state: version, resolved binary, active config), keep
best-effort tuning non-fatal (`|| warn`), re-run, and read the new
annotations.

If a gate only prints PLAIN output + an exit code (e.g. cppcheck with
`--error-exitcode=2` shows nothing but "Process completed with exit
code 2"), the annotations cannot tell you WHICH check fired. Then add
a TEMPORARY diagnostic step right after the gate: same command,
`--error-exitcode=0` (or a no-op exit), `if: always()`, every output
line re-emitted as `echo "::error::[gate] $line"`. Push, read the new
annotations, fix the findings, then REMOVE the diagnostic step in the
final commit. Verified live 2026-10-30 (R12 cppcheck incident,
errors.md). Two caveats learned there: a failure annotation's
`start_line` points INSIDE the failing step's run block (locate the
step, don't trust the line), and cppcheck ABORTS at the first
error-severity finding — re-run the analysis to 100% after fixes.

## Step 3 — Recognize the zero-job signature

A run with **0 jobs**, `conclusion: failure`, `created_at ==
updated_at`, run NAME = the file PATH (not the workflow `name:`), no
check-runs, no timing = **the workflow file failed to COMPILE**
(GitHub rejected it at load time). Do not chase "server-side
corruption": diff the workflow file against the last green version and
validate locally:

```bash
bash tools/workflow_yaml_check.sh   # duplicate keys (PyYAML is too permissive alone)
bash tools/workflow_lint_check.sh   # actionlint: invalid events/actions, unknown steps
```

Incident: `on: code_scanning_alert` is a webhook event, not a workflow
trigger event — every file naming it produced this signature
(2026-10-26). The phantom run ALWAYS names the offending file.

## Step 4 — Reproduce the failing gate LOCALLY (no deferring, owner rule)

| CI gate | Local replica (all verified, see Environment.md) |
|---|---|
| gate 1a gcc strict | exact command from `.agents/skills/engine-ci-verify/SKILL.md` |
| gate 1b clang strict | `/tmp/zvenv/bin/python-zig cc -target x86_64-linux-gnu -std=c99 -D_POSIX_C_SOURCE=200809L -D_DEFAULT_SOURCE -Wall -Wextra -Werror -Iinclude -Isrc -Iandroid/app/src/main/cpp -c <file> -o /dev/null` (zig bundles a real Clang frontend; apt has no clang) |
| gate 1c cppcheck | NOT reachable in the current sandbox (2026-10-30: the proxy whitelist serves llama.cpp/cpython/git/openssl/... but 404s cppcheck/cppcheck for codeload+git+api; no root for apt; pypi only has a useless 1.5.3 wrapper). Fallback per the annotation recipe in Step 2: a temporary diagnostic step that re-emits the CI cppcheck output as annotations. Local substitute for C-code review: `gcc -fanalyzer -std=c99 -Wall -Wextra -Werror` + ASan/UBSan. |
| Kotlin compile (Android lint/APK) | `bash tools/kotlin_stub_check/kotlin_stub_check.sh` (kotlinc via npm; stub check 0 errors required) |
| workflow compile | the two workflow gates above |
| macOS portability | `python-zig cc -target arm64-apple-darwin -fsyntax-only ...` (compile only) |

If a tool's /tmp install is gone: recreate it from the exact commands
in `.agents/Environment.md` (Arena section) — do not improvise.

## Step 5 — Report the fact, not the theory

- State the exact annotation/compiler line that is red.
- State which local replica reproduced it (command + output).
- Never ship a fix "that should work" — the local replica must be
  green for the same flags (R7, R25, R32).
