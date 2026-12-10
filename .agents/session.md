# Session Log — Hydra-Stone

> Protocol: see `.agents/skills/session-workflow/SKILL.md`.
> This file is updated at session start, after every completed step,
> and at session end. Read it BEFORE touching code.

## Done (previous sessions)

- ✅ **2026-10-01 — Engine from spec (PR #1, merged):** Implemented the
  Hydra-Stone C99 engine from the original technical spec: mmap-based
  zero-heap weight streaming, 2-bit ternary weights, coexistence-axiom
  gate, hardening, 16 unit tests, docs, CI. Reviewed afterwards;
  review findings tracked.
- ✅ **2026-10-01 — Review fixes + Web console (PR #2, merged):** Fixed
  OOB read (`layers*dim > weights_len` validation), clean state
  clamping, logs to stderr; added zero-dependency Node web console
  (`make ui`), `--json` CLI mode.
- ✅ **2026-10-01 — Real tests (PR #3, merged):** Replaced tautological
  tests with hand-computed decoder cases + seeded LCG roundtrip/variance
  tests (32 tests total, platform-fixed LCG).
- ✅ **2026-10-01 — NEON integration (PR #4, merged):** Kernel now
  genuinely wired into `step()` (was dead code); scalar fallback fixed
  on x86; honest SIMD docs. A dispatch bug was caught by the variance
  test before merge.
- ✅ **2026-10-01 — English docs (PR #5, merged):** All `.md` rewritten
  professionally in English; honest density limitation documented.
- ✅ **2026-10-01 — Android NDK port (PR #6, merged):** APK builds for
  arm64-v7a/arm64-v8a/x86_64 via CMake+JNI; verified end-to-end on an
  API-24 x86_64 emulator (no KVM). 7 errors hit and fixed — full log in
  `errors.md`, guide in `.agents/docs/ANDROID_SKILL.md`.
- ✅ **2026-10-01 — CI lint stage (PR #7, merged):** Dual-compiler
  syntax gates (gcc+clang), cppcheck, Python format gate,
  error-artifact upload. cppcheck caught a real `%u`/signed issue on
  first run.

- ✅ **2026-10-02 — Bugfix audit (PR #11, merged by user):** NEON sign
  inversion (PoC: x86 `211,388,...` vs. ARM `211,28,...`) and layer
  overflow (UB) fixed, plus 12 further findings; `test_neon_matches_scalar`
  compares NEON and scalar **in the same build** and immediately found a
  second, latent lane-offset bug. 49 tests x86 / 51 ARM. **[historical,
  superseded]** — those counts were true on that date; the suite has grown
  since. The current counts are parsed from the test binaries by
  `tools/test_count_check.sh` (see `tools/test_count_baseline.txt`), never
  written down here.
- ✅ **2026-10-02 — Web console, skills, Android APK:** see
  "Done (earlier today)" and `.agents/docs/ANDROID_SKILL.md`.

## Done (earlier today)

- ✅ Skills created + protocol files (PR #8, merged by user)
- ✅ Frontmatter v1 added (PR branch), then hardening (ASCII + quoted,
  **PR #9, merged by user at 15:46:21Z**) — main now serves valid
  skills; user invoked `/android-ndk-build` successfully → skills work
- ✅ Skill optimization after a verified end-to-end run (PR #10, merged
  by user)
- ✅ All PRs from that line are now closed: #7–#14 merged

### CI fix round (2026-10-03)

- [x] **Blocking CI failure fixed at the root.** `AssertionError: a longer
      prompt must change the output` was **not** a prompt bug: the starter
      model had `B[0] == 0`, so the decoder's `acc[0] = A[0]*token +
      B[0]*state[0]` dropped the state term entirely and prefill could not
      possibly change the output. `tools/make_model.py` now guarantees
      `A[0] != 0` and `B[0] != 0` by construction and asserts it. Verified:
      seed 5 → `[11, 33, 109]` vs `--prompt 1,5` → `[13, 41, 137]`.
- [x] **The starter model is no longer a degenerate cycle.** It emitted
      `471, 42, 471, 42` forever; it now emits
      `471, 386, 385, 386, …` - the recurrence actually contributes.
- [x] **`bench_run` initialised its out-parameter on every path** (real
      uninitialised read, only masked by statement order in the caller).
- [x] **`sscanf` → `strtoul`** for `/proc/self/statm`; a malformed line used to
      report a plausible `0 KiB` instead of "unknown".
- [x] **`bugprone-easily-swappable-parameters`**: the three mutually-convertible
      scalars (`start_token`, `steps`, `mode`) are now a `BenchRequest` struct
      passed by pointer. An enum was tried first and did **not** work — C enums
      are still implicitly convertible to every integer type, so the check
      still fired. Verified with CI's *exact* `--checks` list and file set,
      which is what the first (falsely green) local run had omitted.
- [x] clang-tidy + clang Static Analyzer: **0 findings**.
- [x] ASan+UBSan clean on the suite (71) and on the CLI bench path.
- [x] Cross-platform determinism re-verified on the **new** model across three
      targets: x86-64 host, ARM64/NEON under qemu, and the x86_64 emulator all
      emit `[471, 386, 385, 386, 385, 386, 385, 386]`.

## Round 2026-10-26 (round 6: CI red fix, local Kotlin type-check, .agents/ reorg — owner request)

**Owner request (verbatim):** "CI ist rot! :(" — fix it; "Teste alles lokal
mit Python"; "Immer Internet benutzen" + install missing tools (pip/npm);
move all agent-specific docs into a new `.agents/` folder (README.md and
AGENTS.md stay at root); add Rules etc. there; improve the agent files;
create a user-rules file (`.agents/user.md`); read `.agents/` before any
code, update it at the end of the round; adjust Environment.md.

### Root causes of the red CI (main f79ff96, all four workflows)

1. **CI job 1c (cppcheck):** `uninitvar` ×2 — `tests/test_engine.c:2790-91`,
   the v3 report roundtrip test's `hx[16]`/`hy[16]` were passed to
   `hydra_engine_report()` before cppcheck could prove a per-iteration
   write. Fix: zero-init `= {0}` (codebase convention for
   incrementally-filled buffers).
2. **Lint & Security "Android lint" + Release "Android APK" + CI Android
   jobs:** `HydraApp.kt:1011` — round-5 `SettingSlider` took
   `valueRange: ClosedFloatingPointRange` and used `.last`/`.first`, which
   only exist on IntRange. Found via check-run annotations
   (`gh api .../check-runs/<jobId>/annotations`) because the job logs and
   artifacts are blob-blocked from the sandbox. Fix: the slider takes
   `start: Float, end: Float` + step; step count from the span; the 6 call
   sites converted.
3. **Code-scanning workflow: corrupted GitHub registration.** The workflow
   was registered 2026-10-26 with the file PATH as its name and a broken
   trigger set: it ran on EVERY push (runs #20-#22, event=push, 0 jobs,
   fails in <3s, no logs — the "zero-job" signature). The file itself is
   valid YAML (PyYAML + the repo's duplicate-key gate both clean). Fix:
   force a fresh registration by moving it to
   `.github/workflows/code-scanning-alert.yml` (same content, same
   `name: Code scanning alert handling`). After the merge, the old
   registration (path `code-scanning.yml`) is orphaned by the deletion and
   the new path registers from the known-good content.
4. **clang gate 1b: `-Wtypedef-redefinition` in hydra_model.h (C99).**
   `hydra_kv_cache_t` was typedef'd twice (forward at line 153 + repeated
   on the full definition at line 287) — legal in C11, a warning under
   clang `-std=c99` → `-Werror` red. GCC is silent (its diagnosis sits
   behind `-Wpedantic`), which is why every local gcc gate stayed green.
   Introduced in round 4, merged in PR #57; the "lint" job of ci.yml was
   red on main since the merge (timeline: 12:11 green, 13:37+ red).
   Fix: full definition is now a plain `struct hydra_kv_cache { … };`
   (the name stays bound by the forward declaration). Diagnosed by
   reproducing gate 1b locally with `zig cc -target x86_64-linux-gnu`
   (zig bundles a Clang frontend — new local capability, see
   Environment.md round-6 item).
5. **Kotlin `weight` — a false alarm, corrected after CI's K2 error.**
   The local stub check flagged `Modifier.weight(1f)` (×5) as
   unresolved; the first "fix" added
   `import androidx.compose.foundation.layout.weight`. CI's K2 compiler
   rejected the import: `Cannot access 'val RowColumnParentData?.weight:
   Float': it is internal in file`. Real API (Compose source,
   RowColumnImpl.kt): `weight` is a member extension of RowScope/
   ColumnScope — resolvable inside the scope lambdas, import forbidden.
   The import was removed (the round-5 code was right on this point);
   the stub now declares `weight` as scope members, faithfully rejecting
   the import form. Full story in `.agents/errors.md`.

### The local Kotlin type-check (the capability this round added)

No Android SDK is possible in the sandbox (Maven blocked), but the Kotlin
COMPILER is on the npm registry:
`npm install kotlin-compiler@2.4.21 javajre-linux-64@17.0.8` (kotlinc-jvm
2.4.21 on JRE 17.0.8, matching the CI Temurin 17 major). Built a faithful
stub classpath (`tools/kotlin_stub_check/stubs/`, 40 files: android.*/
androidx.*/compose/org.json + R generated from the real strings.xml) and a
runner: `bash tools/kotlin_stub_check/kotlin_stub_check.sh` → compiles all
10 app .kt files in ~20s. This caught root cause #2 locally, before CI. Verified: **0 errors** on the fixed tree
(only 3 warnings, 2 pre-existing redundant-`else`, 1 stub artifact).
Stub-fidelity rules learned (see `.agents/errors.md`): verify API
signatures on the web before stubbing (Compose `items` key lambda is
single-parameter `(item: T) -> Any` — the two-parameter one is
`itemsIndexed`; `weight` is a scope MEMBER, not a top-level
extension); one package per stub file; fun-interface for Java SAMs;
JVM signature clashes when stubbing var+fun pairs. A stub error means
app code OR stub is wrong — the real API is the tie-breaker (the
`weight` episode proved it in both directions).

### .agents/ reorg (owner directive)

Moved (git mv): rules.md, errors.md, session.md, Environment.md, CLAUDE.md
→ `.agents/`; docs/{ANDROID-AUDIT,ANDROID_SKILL,RESEARCH,
HYDRA2-RESEARCH,gpu-feasibility,pr-gpu-feasibility}.md → `.agents/docs/`;
`.agent_memory/` → `.agents/docs/{TECHNICAL-AUDIT,RESEARCH-LOG}.md`
(folder deleted). Root keeps README.md + AGENTS.md; `docs/` keeps the
product specs (FORMAT.md, FORMAT-V2.md, GGUF-IMPORT.md, ARCHITECTURE.md).
All path references updated repo-wide (44 files, incl. CI comments, tools,
code comments, AGENTS.md pointer table); `tools/docs_claim_check.sh` FILES
array extended with `.agents/docs/*.md` (gate still passes). New:
`.agents/user.md` (owner's standing directives, dated, 21 entries) and
`.agents/README.md` (index + maintenance rules). Historical CHANGELOG
entries keep their dated old paths on purpose.

### Verification (all local, real outputs)

- `make test-run`: 174/0 + 86/0 + 7/0 + 73/0 (unchanged).
- cppcheck (venv, --enable=all -Isrc -Itests): 0 issues.
- `tools/kotlin_stub_check/kotlin_stub_check.sh`: OK (0 errors).
- `bash tools/docs_claim_check.sh`: all banned claims absent.
- `bash tools/workflow_yaml_check.sh`: 6 files parsed, negative control ok.
- `python3 tools/string_format_check.py`: ok (39 checked).
- PyYAML full parse of all 5 workflows: clean (installed via pip — the
  stdlib-only fallback in workflow_yaml_check.sh cannot see syntax
  errors; it passed, so the rename risk is covered by both).
- **clang gate-1b replica (local, new):** `zig cc -target x86_64-linux-gnu
  -std=c99 -D_POSIX_C_SOURCE=200809L -D_DEFAULT_SOURCE -Wall -Wextra
  -Werror` on all 5 CI files → reproduced the #4 failure before the fix,
  5/5 clean after.
- **NEON path after the header change:** `zig cc -target aarch64-linux-gnu`
  full compile of both src files → rc 0.

**Files:** tests/test_engine.c, include/hydra_model.h, android/app/src/
main/java/dev/hydrastone/ui/HydraApp.kt (weight import removed — false
alarm), tools/kotlin_stub_check/ (new; stubs corrected for scope-member
weight), .agents/ (new folder: 5 moved files + 8 moved docs + user.md +
README.md), .github/workflows/code-scanning.yml →
code-scanning-alert.yml, 44 reference updates.

**Open (superseded by follow-up 2 below):** PR #59 open. After merge:
confirm no zero-job push runs and all four workflows green on main —
see follow-up 2 for what the forensics actually showed.

### Round-6 follow-up (after the first PR #59 CI round, 2026-10-26)

Two more reds surfaced in the first CI round of PR #59 and were fixed
the same day (commit after 303b5c8):

1. **Android lint job: gate crash + 2 real findings.** With the Kotlin
   compile finally fixed, the job reached the lint analysis for the
   first time in the repo's history. The annotation step crashed parsing
   the `.txt` report as XML (see errors.md) — hiding the findings.
   Real findings identified by resource audit: `models_empty_title` /
   `models_empty_body` unused (UnusedResources) — the models-tab empty
   state had never been implemented. Fix: implemented the empty state in
   `ModelsTab` (uses both strings, `model_none` placeholder removed from
   strings.xml, R stub regenerated: 105 strings + 6 plurals) and fixed
   the gate to parse the XML report with text/gradle-died fallbacks and
   best-effort annotation (R25: the gate must always report its
   findings).
2. **`Modifier.weight` import removed** (see root cause 5 in the list
   above — K2 rejects the import; real API = scope member, no import).
3. **clang gate 1b fixed** (hydra_model.h typedef redefinition, root
   cause 4 above) — verified in CI: the `lint` job of ci.yml turned
   GREEN on the PR after the fix.

Status after the second CI round: ci.yml `lint` PASS, all fast checks
PASS; Android lint was re-running with the fixed gate — its
annotations are the source of truth for any remaining findings.

### Round-6 follow-up 2 (third CI round, 2026-10-26 evening)

1. **The fixed gate worked — it published its first findings** (run
   40339750614): exactly two, both fixed in **3354a9f**:
   `AutoboxingStateCreation` at `HydraApp.kt:994` (`mutableStateOf`
   with a Float → `mutableFloatStateOf`, stub gained the matching
   top-level function) and `PluralsCandidate` at `strings.xml:143`
   (`log_context_applied` "%d tokens" → `<plurals>` with one/other;
   call site MainActivity.kt:658 → `R.plurals.…`; R stub
   regenerated: 104 strings + 7 plurals). Stub check 0 errors,
   string-format check ok.
2. **Code-scanning forensics finished:** the rename did NOT clear the
   old registration — BOTH (`code-scanning.yml` id 396960786,
   `code-scanning-alert.yml` id 397125007) are still `active` and both
   carry the file PATH as name (unique to these two; all other
   workflows show their real `name:`). The new name produced the same
   phantom zero-job runs, auto-retried by GitHub every ~13 min
   (13:59/14:12/14:26 — not our pushes). The loop stopped by itself
   after 14:26; nothing in the following 45+ min. `DELETE
   .../actions/workflows/{id}` is 404 (token scope) — if it wakes up,
   the owner must delete the stale workflow in the GitHub web UI.
   **Not blocking the PR** (push-event runs never appear in `gh pr
   checks`).
3. **Sandbox reset incident:** the local branch pointer came back at
   f79ff96 while all four commits lived only on the remote; worktree
   intact. Recovered with `git fetch` + mixed `git reset
   origin/arena/ed8432d1-bestai` (pointer + index only, worktree
   untouched → clean). New rule (errors.md): after every push-ending
   turn, verify `git log --oneline -1` == last pushed sha at the start
   of the next turn. `/tmp` also wiped — kotlinc reinstalled from the
   Environment.md recipe (~1 min).

**Open (superseded by follow-up 3 below):** PR #59 open, branch head
3354a9f.

### Round-6 follow-up 3 (fourth CI round + root-cause correction, 2026-10-26 evening)

1. **ROOT CAUSE CORRECTION — the "corrupted GitHub registration" theory
   was WRONG.** The phantom zero-job runs (0 jobs, same-second failure,
   run named by the file PATH) were **compile failures of any workflow
   file naming `on: code_scanning_alert`**: that event is a Webhook
   event, NOT a GitHub Actions workflow trigger event (not in the
   current docs trigger list — page runs `check_suite` → `create` with
   no such section — and actionlint rejects it: `unknown Webhook
   event`). Proof by causality: the phantom always named the file
   containing the bad event, and followed it across three commits
   (`code-scanning.yml` 13:37-13:53 → `code-scanning-alert.yml`
   13:59-15:11 → `lint.yml` 15:13, the latter after I moved the trigger
   in — where it again produced the zero-job failure AND the Lint&Sec
   PR run went missing). The `name` = path display and the 14:12/14:26
   "auto-retries" were red herrings (no `name:` to show on a
   compile-failed run; more dispatch attempts of the same broken file).
   PyYAML/the duplicate-key gate cannot see this: they validate YAML,
   not the Actions event schema.
2. **Action:** (a) deleted `.github/workflows/code-scanning-alert.yml`
   (1b0ace5); (b) reverted the `code_scanning_alert` trigger + alert
   job out of lint.yml; (c) NEW GATE 1i `tools/workflow_lint_check.sh`
   = actionlint (npm WASM build, `/tmp/al` self-recreating, one fresh
   node process per file — the WASM runtime crashes intermittently on
   multi-file processes) over every workflow file + in-gate negative
   control `tools/fixtures/workflow_lint_bad.yml` (the invalid trigger
   event itself; R25). Wired into ci.yml after gate 1h. Code-scanning
   REACTION stays native: CodeQL/Semgrep jobs report on every PR
   (annotations + check results) and alerts close themselves as fixed
   when the next default-branch analysis no longer reports them.
3. **Android lint round 3 (run 40346890465, 3354a9f):** both original
   findings cleared; the plurals conversion introduced ONE new finding
   — `MainActivity.kt:658 ResourceType: Expected resource of type
   string`: `Context.getString` does not accept `R.plurals.*`
   (`@StringRes` vs `@PluralsRes` is enforced by LINT, not kotlinc —
   the stub check cannot express resource annotations and stayed
   green). Fix: `getQuantityString(R.plurals.log_context_applied,
   new.contextSize, new.contextSize)`; stub `A_content.kt` gained
   `getQuantityString`; stub-check README gained a KNOWN-LIMITATIONS
   section (ResourceType / AutoboxingStateCreation / PluralsCandidate /
   UnusedResources / Compose transforms are CI-lint-only classes).

**Open (superseded by follow-up 4 below):** PR #59 open, fix commit
7c534b2 pending.

### Round-6 follow-up 4 (merge/revert incident + stage-2 API fix, 2026-10-26 evening — new session branch `arena/72470567-bestai`)

1. **Incident:** PR #59 was merged by the owner at 15:15:21 at head
   **1b0ace5** (the broken state — bad `code_scanning_alert` trigger in
   lint.yml; the fix commit 7c534b2 landed 3.5 min later, after the
   merge). Main went red immediately (zero-job compile-failure run of
   lint.yml). 16 s after the merge the owner opened **PR #60 (full
   revert of #59)** out of the red; the owner then CLOSED #60 and asked
   for "everything correct" to land (PR #62 was opened from
   `arena/ed8432d1-bestai` carrying exactly 7c534b2).
2. **PR #62 CI exposed stage 2 of the plurals fix:** all jobs green
   except Android lint — `MainActivity.kt:658:25 Unresolved reference
   'getQuantityString'`: **`Context` has no `getQuantityString`**, it is
   a `Resources` method (API 1, developer.android.com pattern
   `context.resources.getQuantityString(R.plurals.…, count, count)`).
   The stage-1 fix had added a fabricated `Context.getQuantityString`
   to the STUB (violating the "never guess stub members" rule) — the
   stub check passed, the real compiler failed. Final fix on this
   branch: `resources.getQuantityString(R.plurals.log_context_applied,
   new.contextSize, new.contextSize)` (the pattern the codebase
   already used at 395/536/796), fabricated Context stub member
   removed, errors.md entry expanded with the stage-2 lesson.
3. **State:** this session branch = main (0ad01dd) + 7c534b2 + the
   stage-2 fix. PR #62 (old branch) is red and should be CLOSED; the
   green vehicle is the new PR from this branch. Stale workflow
   registrations (396960786/397125007) remain listed but inert (no file
   at the path = no dispatch); PAT cannot delete them (404), owner can
   via the web UI.
## Follow-up after the merge (2026-10-26)

- [x] **Root cause of ALL zero-job phantom runs (2026-10-25 → 26):** `on: code_scanning_alert` is a Webhook event, NOT a workflow trigger event. GitHub's workflow compiler rejects a file that names it — the run is created with zero jobs, fails in the same second, and the run NAME is the file path. PyYAML (gate 1h) could never see this (valid YAML; the event name is a string).
- [x] **Fixed in gate 1i (new):** `actionlint` over every workflow file (npm, /tmp, ephemeral re-setup) + in-gate negative control. `bash tools/workflow_lint_check.sh` locally. ci.yml + lint.yml no longer name `code_scanning_alert`; auto-close policy unchanged (the alert workflow remains, its trigger is `check_suite`).
- [x] **Cherry-pick of 7c534b2 + the stage-2 fix + the root-cause docs shipped as PR #64** (arena/72470567-bestai): PR checks 15 pass / 4 skipped / 0 fail; Android lint green; both branch workflows success; zero phantom runs.
- [x] **PR #62 opened** (arena/ed8432d1-bestai, head 7c534b2): same content minus the stage-2 correction — its CI red = the stage-2 error itself, now fixed in #64. To be closed as superseded (owner merges).
- [x] errors.md + session.md + Environment.md updated; gate sweep green (workflow-yaml, actionlint + neg control, docs-claim, string-format, kotlin stubs, shellcheck); PR body facts-only.

**Status (2026-10-26 15:33):** PR #64 MERGED → main 19df869 (the PR tier is now fully green for the first time: build/test/neon + every lint gate). Remaining item: close PR #62 as superseded — done in round 7.

## Round 2026-10-26 (round 7: rule adaptation + .agents/ skills + all-.md audit)

**Session start (R33):** 2026-10-26 (branch `arena/e28fb029-bestai`, base main 19df869 = merged PR #64, all checks green). Read before touching code: AGENTS.md (full) → session.md (current round) → errors.md (top 3 entries) → rules.md (R1–R33, §6–§8) → user.md (5 owner rules + dated directives) → Environment.md (Arena section) → engine-ci-verify + ci-triage SKILL.md. Web research for the R33 root-cause question (2026 sources; only-enforcement-guarantees + context-dilution findings recorded under the R33 rule and in errors.md).

**Owner directives (2026-10-26, verbatim intent):**
1. „Passe deine Regeln an, du liest nie diese vorher“ — the read-`.agents/`-before-work rule kept being SKIPPED; adapt the rules so it reliably happens, and investigate why (2026 web research on agent context engineering).
2. „in .agents Ordner bitte mit skills füllen, lese dafür die, die auch wirklich in Claude Ordner sind“ — fill `.agents/` with skills; base them on the skills that really exist in `.claude/skills/`.
3. „Verbessere alle .MD Dateien suche alle .MD Dateien, in jedem Ordner“ — find and improve EVERY .md file in every folder.
4. „PR #62 was ist damit?“ — PR #62 is the red leftover of the #59-merge incident, superseded by the now-merged #64 → close it.

**Context:** PR #64 merged green at 15:33 (main 19df869 = stage-2 plurals fix + root-cause fix + gate 1i). PR #62 still OPEN (superseded). This round fixes the PROCESS (rules/skills/docs), not engine code.

**Diagnosis of the skipped reads (2026 sources, see R33):** (a) prose-only rules are followed probabilistically — "instructions raise the probability, only enforcement guarantees it" (prompt-architects, 2026); (b) context dilution — the root instruction file is loaded on EVERY request and a 2400-line session.md buries the protocol; (c) arXiv May-2026 study (1650 Claude Code sessions): compliance odds drop ~5.6% per additional function in the instruction set, file position/size had no effect → the fix is a verifiable marker + a gate, plus slimming.

**Plan:**
- [x] R33 added to rules.md (mandatory session-start read order + `**Session start (R33):**` marker in the current round section BEFORE the first code edit) + CI gate `tools/session_start_check.sh` (deterministic check of session.md + in-gate negative control per R25), wired into ci.yml as gate 1j.
- [x] `.agents/skills/` created as the CANONICAL skills home (2026 Agent Skills spec: name == dir, quoted description, what+when): the 3 skills moved out of `.claude/skills/` (git mv), `.claude/skills` is now a symlink to `../.agents/skills` (Claude discovery keeps working; R30: all agent docs live in `.agents/`).
- [x] 4 NEW skills (written from verified repo knowledge only, no invention): `ci-triage` (annotation-reading, zero-job signature, local gate replicas), `kotlin-stub-check` (setup/run + the stub-fidelity rules learned in rounds 5–6), `android-lint-gate` (annotation reading, lint-only classes ResourceType/PluralsCandidate/AutoboxingStateCreation/UnusedResources, correct APIs), `repo-docs-audit` (this round's audit made repeatable).
- [x] session.md slimmed: everything before round 6 moved verbatim to `.agents/docs/SESSION-ARCHIVE.md` (context-dilution fix; nothing deleted).
- [ ] All-.md audit (28 files listed in Workspace): stale paths, dead refs (deleted code-scanning workflow, old PR states), banned claims, R31 language.
- [ ] errors.md entry (skipped-reads → R33 + this round's findings); user.md entry for the 4 directives.
- [ ] Close PR #62 (superseded by merged #64; #62 CI red = the stage-2 error #64 fixed).
- [ ] Gates green (incl. new 1j), commit, push, PR (facts-only; owner merges).

**Progress:**
- [x] F1 — the pin is sourced (page read 2026-10-29) and the enforcing gate is
      named; probe: `grep -c "releases/tag/v0.5.0" AGENTS.md` → 1.
- [x] F2 — CRC known-answer pair in `docs/FORMAT-V2.md`; the conformance check
      no longer lists `0xCBF43926` (4 internal constants remain, as documented).
- [x] F3 — `kotlin_stub_check.sh` is a stated manual gate in `AGENTS.md` §3 with
      the Gradle evidence for why CI does not need it; the wiring check keeps
      printing CHECK, which is the fact, now documented.
- [x] F4 — no hard-coded counts left: probe over the four old values returns 0.
- [x] F5 — R9 first (65536 patterns, 0 mismatches, 254 NaN payloads excluded),
      then `tools/bf16.py` as the single conversion rule; `gguf_test` 101/0.
- [x] V — gguf_test 101/0, pyflakes clean, docs_claim green, session gate green,
      run_all 6/6. Two team-instrument bugs found on the way (self-reference in
      the conformance and evidence censuses) and fixed in the same round.
- [x] C — re-graded; see the round-13 re-review appended to
      `.subagents/critic-final/REVIEW.md`.

**Progress:**
- [x] T1 — `.subagents/` created: `README.md`, `TODO.md`, and `ORIGINAL.md` in all
      six member folders before their first run (each quotes the owner
      assignment verbatim and records the creation date and repo state).
- [x] T2 — `tools/codegraph_core.py`: 226 files, 61 `.md`, mtimes, 106+ internal
      edges, open checkboxes and source markers; stdlib only, no subprocess, no
      network, no git. Two instrument bugs found and fixed (self-scan of its own
      reports: markers 8 -> 19,220; doc-lag noise from identical checkout mtimes).
- [x] T3 — six members with `AGENTS.md`, `SKILL.md`, `codegraph.py` (own `SUB`,
      own focus, own extra check) and `reports/`; a runner with one retry; a
      structural gate with an in-gate negative control.
- [x] T4 — `.agents/skills/sub-agents/SKILL.md` (frontmatter valid, discovered via
      the `.claude/skills` symlink), based on the documented ADK patterns
      (sub_agents / AgentTool / Sequential / Parallel / Loop-with-critic).
- [x] T5 — `run_all.py`: 6/6 rc=0, first attempt each, receipts in
      `.subagents/*/reports/latest.{txt,json}`.
- [x] T6 — `check_subagents.py`: 20 checks, 0 failures; `--self-test` proves three
      independent detectors can fail (after fixing the control itself).
- [x] T7 — `critic-final/REVIEW.md`: **9/10 PASS** (threshold 7) with a
      per-criterion table; the one withheld point is the independence gap (no
      separate reviewer model is spawnable here — only the web-research agent),
      recorded as finding 1 rather than hidden.
- [x] T8 — records updated (this section, `errors.md` 6 entries, `user.md`
      directives 31-32, `.agents/README.md` index, `CHANGELOG.md` round 12);
      gates: `session_start_check` ok, `docs_claim_check` ok, pyflakes 4.1.0 clean
      on all nine new scripts, `py_compile` ok.

**Findings handed to the owner (proposals only, no code touched):** SV-1
(`AGENTS.md:66-67` pin without a source URL), SC-1 (`0xCBF43926` KAT missing from
`docs/FORMAT-V2.md`), TS-1 (`kotlin_stub_check.sh` in no workflow), CE-1
(`AGENTS.md:198/202/232` hard-coded counts vs. R21), CA-1 (`_decode_bf16`
implemented twice: `tools/gguf_reader.py:576`, `tools/safetensors_to_hydra.py:229`).
- [x] Session start: AGENTS.md + .agents/{rules,session,errors,user}.md read; 28 .md files listed; 2026 web research done (AGENTS.md budgets/dilution; enforcement-over-prose; Agent Skills spec) — findings recorded in R33 + errors.md + the ci-triage/repo-docs-audit skills.
- [x] R33 + gate 1j (tools/session_start_check.sh, wired into ci.yml after 1i; local run: ok, negative control proven).
- [x] `.agents/skills/`: 3 moved (session-workflow, engine-ci-verify, android-ndk-build) + 4 new (ci-triage, kotlin-stub-check, android-lint-gate, repo-docs-audit); `.claude/skills` = symlink.
- [x] session.md slimmed to current rounds (archive: .agents/docs/SESSION-ARCHIVE.md).
- [x] all-.md audit + fixes (28→33 files inventoried; 0 broken links; fixed: AGENTS.md §8 dead code-scanning.yml ref (rewritten to verified reality), FORMAT-V2 ↔ HYDRA2-RESEARCH cross-links, root README tree + CI-tier note + skill pointer, .agents/README index (skills table, R33, archive), android/README dual-engine reality (file tree, libs, run flow, tabs), CHANGELOG backfill (rounds 5/6/6-follow-up/7 were missing), RESEARCH-LOG §7 correction (event-triggered workflow could never run — deleted same day), session-workflow skill (R33 step + format template), android-ndk-build description (8 pitfalls), rules/README/AGENTS "32 rules" → 33)
- [x] errors/user docs (errors.md: R33 root-cause entry + the archive-split incident; user.md: directives 22–25)
- [x] PR #62 closed (superseded; factual comment records why: its CI red = the stage-2 API error fixed by merged PR #64)
- [x] commit + push + PR: **PR #65** (ec344a9). CI: **15 pass / 4 skipped / 0 fail** (run 40353536462 + 40353536695) — incl. the NEW gate 1j (session-start marker) green on CI, docs-claim green with the archive exclusion + negative control, Android lint green. Main-only tier jobs correctly skipped on the PR.

**Awaiting owner:** merge PR #65. Post-merge: main carries R33 + gate 1j; any session that skips the read protocol will turn the next push red.


## Round 2026-10-26 (round 8: full transformer attention (v4), .hydra2 sparse-MoE, Android sampler, CLAUDE.md fix — owner prompt)

**Session start (R33):** 2026-10-26 (branch `arena/fe34926d-bestai`, base main 3d13d5a = merged PR #65, all checks green). Read before touching code: AGENTS.md (full) → session.md (current round) → errors.md (top 3) → rules.md (R1–R33) → user.md (25 directives) → Environment.md (Arena section) → engine-ci-verify + ci-triage + repo-docs-audit SKILL.md → docs/FORMAT-V2.md (full), docs/FORMAT.md (v3 section), docs/ARCHITECTURE.md (full). PLUS the owner's directive for this round: read ALL .md files first — done (33 files, all folders; the 4 product specs, all 7 skills, all .agents files, both READMEs, CHANGELOG).

**Owner directives (2026-10-26 evening, verbatim intent):** "session.md kann bleiben" (do NOT optimize/rewrite session.md; it stays committed and readable by everyone — verify it is not git-ignored) + "habe ein prompt erstellen lassen" (the pasted Principal-Architect prompt is the work plan) + "lese alle dateien, alle .md dateien, als erstes, und dann bitte optimieren (außer session.md …)" + "weiter machen, suche auch im Web wenn nötig" + "Bitte intelligent" + "Finde Fehler und toten Code" + "lade über python weitere Linter und so herunter" + "KEINE Stubs oder Fake". No native todo tool exists in this environment — the plan below is the todo list (session.md precedent).

**Prompt audit, corrected against live main 3d13d5a (the prompt was written against a pre-round-4 state; R26 — verify before acting):**
- Claim "5 of 7 roadmap items checked; [ ] Full transformer forward pass, primitives NOT wired into an end-to-end layered forward pass" — **STALE.** Round 4 (merged via PR #57 → main) already shipped `hydra_engine_step_tf()`: per-layer ternary SwiGLU blocks + RMSNorm + RoPE + KV sink/append, format v3, tested (`test_tf_*`), roadmap item already `[x]`. What is genuinely missing for a FULL transformer: **attention** — no Q/K/V projections, no causal scaled dot-product attention.
- Claim ".hydra2 sparse-MoE: zero implementation" — **TRUE** (FORMAT-V2.md: "No part is implemented").
- Claim "hydra_jni.c does not expose hydra_sample_token / KV state to Android" — **TRUE** (HydraEngine.kt ignores sampling params; documented on the interface).
- Claim ".claude/skills symlink breaks on Windows; CLAUDE.md hidden in .agents/" — **TRUE** (web-verified 2026-10-26: Claude Code v2.1.277+ reads AGENTS.md only as a FALLBACK when no CLAUDE.md/.claude/CLAUDE.md/CLAUDE.local.md exists above the cwd; a committed symlink checks out as a one-line text file on `core.symlinks=false`; Claude's Edit/Write refuse symlinked paths; the import pattern `CLAUDE.md` containing `@AGENTS.md` is the cross-platform fix — sources recorded in RESEARCH-LOG §10).
- Invariant kept: the v1/v2 starter baseline `[471, 386, 385, 386, 385, 386, 385, 386]` (start_token=42) stays 100% intact — all engine work is ADDITIVE (new format versions / new functions), never a rewrite of the legacy path (user.md #11).

**Plan (milestones; order = dependency, each verified locally before the next — zero stubs, zero fakes):**
- [x] M-A: R33 session start — all 33 .md files read; round 8 section + marker; prompt audit corrected above.
- [x] M-B: session.md visibility — verified tracked (23 .agents files in git, `git check-ignore` clean); fix the STALE .gitignore comment (names the deleted `.agent_memory/` + top-level RESEARCH.md); add `.agent_memory/` as an ignore (local scratch only — repo memory lives in `.agents/` per owner decision).
- [x] M-C (prompt M4): real root `CLAUDE.md` (`@AGENTS.md` + `@.agents/CLAUDE.md`), docs updated (AGENTS.md §5 table, .agents/README.md, CHANGELOG); Windows symlink behaviour documented honestly.
- [x] M-D (owner: linters + bugs + dead code): pip-install additional linters (pylint, bandit, pyflakes for the Python tools; existing: cppcheck/clang-tidy/shellcheck/ESLint) → run everything → fix REAL findings; dead-code hunt (declared-but-never-called functions in C; unused imports/vars in Kotlin/JS/Python).
- [x] M-E (prompt M3): expose the C sampler (temperature / min-p / repetition penalty) through `hydra_jni.c` + `HydraBridge.kt` + `HydraEngine.kt`; default greedy calls 100% unchanged; kotlin stubs updated with the new `external fun`s; `kotlin_stub_check` + `compose_scroll_check` + `jni_signature_check` (CI javac) green.
- [x] M-F (prompt M1, corrected): FULL attention on top of v3 → **format version 4** (new version value, backward compatible: v1/v2/v3 files and the baseline stream untouched): per-layer Wq/Wk/Wv ternary planes + the existing Wg/Wu/w1/scale; `hydra_transformer_forward_step()` = pre-norm RMSNorm → ternary Q/K/V (NEON/AVX2/scalar dispatch) → RoPE → KV cache (sinks + window) → causal scaled dot-product attention (deterministic fixed-point) → residual → RMSNorm → SwiGLU FFN → residual → final RMSNorm → W_out logits; CLI + engine dispatch; tests incl. KV progression, RoPE position increment, min-p sampling, hand-computed case, NEON-vs-scalar same-build parity.
- [x] M-G (prompt M2): `.hydra2` sparse-MoE container per docs/FORMAT-V2.md — header parser + BOTH-ENDS validation (R14), top-k router (softmax over selected), expert streaming loader (pread, crc32 per read), fixture generator (make_model.py or gguf_to_hydra.py), tests (`test_hydra2_*` + security refusals + routing determinism).
- [x] M-H (prompt M5): roadmap checkboxes only after M-E/M-F/M-G are green (M6 invariant: 100% implemented + automated test); `tools/test_count_baseline.txt` updated in the same commit as the tests.
  - 2026-10-26: M-B..M-G deliverables each verified present in the tree before checking (M-B: .gitignore comment + `.agent_memory/` ignore; M-C: real root `CLAUDE.md`; M-D: linter runs + fixes from the previous round; M-E: `hydra_sample*` plumbing in `hydra_jni.c`; M-F: v4 loader/engine/tests + baseline stream re-verified; M-G: `src/hydra_v2_container.c` + 120-check `hydra2-test` (ASan/UBSan clean, gcc `-fanalyzer` clean on all three C files, fixture generator, CI wiring in `ci.yml` + `lint.yml`). Baseline file: x86 174->219, arm 183->228 with the dated entry (ARM re-measure on the CI leg). `docs/FORMAT-V2.md` updated: real implementation status, K/V wire format + 16-byte alignment recorded as `[CODE]` decisions.
- [x] M-I: .md optimization pass (all files EXCEPT session.md) — findings from the full read fixed in place; docs for the new versions/sampler/CLAUDE.md; CHANGELOG entry; Environment.md round-8 section (own section only).
  - 2026-10-26: all 33 .md files scanned for round-8 staleness. Fixed in place: `docs/FORMAT-V2.md` (implementation boundary, K/V wire format + 16-B alignment as dated `[CODE]` decisions), `docs/FORMAT.md` (new "Version 4" section: layout/forward pass/constraints/honest no-v4-writer status; the 4-GiB note no longer says "not yet implemented"), `docs/ARCHITECTURE.md` (new "Version 4 forward pass" section + components table), `README.md` (v4 feature line, Android sampler clause, the `.hydra2` roadmap item split into done-container [x] + open-inference [ ] with the spec-section evidence), `android/README.md` (the "ignores sampling params" claim is false since M-E: runInferenceSampled + fixed seed + temp-0 baseline), `CHANGELOG.md` (round-8 entry), `.agents/Environment.md` (round-8 section: pip linter installs + versions + full finding triage + recreate commands), `.agents/errors.md` (two real analyzer-found bugs + the regex-insertion process error). Files verified stale-free and left untouched: user.md, rules.md, the 7 skills, the .agents/docs/* research files (their "no v2 reader" statements are historical records of their own audit dates).
- [x] M-J: full gate sweep (AGENTS.md §3 order), commit, push, PR (facts only; owner merges).
  - 2026-10-26: gate sweep per AGENTS.md §3 order — every gate green or explicitly
    SKIP/blocked-out-loud (jni_signature: no javac, CI covers; ARM execution + NDK:
    no toolchain/SDK in sandbox, CI covers; mirror-test clang step: no clang driver,
    said out loud per R23). Full results in the commit message of 75b2649 and in the
    PR #67 description. Committed as 75b2649 (40 files, +5022/−212), pushed, PR #67
    opened (facts only). Merge: owner.

## Round 2026-10-26 (round 9: GGUF verification — spec conformance, the ggml_type bug, the pinned llama.cpp smoke, the behavior gate, the .hydra2 GGUF boundary, all-.md pass)
**Session start (R33):** 2026-10-26 (branch `arena/75337031-bestai`, base `0522d68` = merged PR #67). Read before the first edit: AGENTS.md, .agents/session.md (rounds 7-8), .agents/errors.md (top entries), .agents/rules.md (R2/R14/R23/R25/R26/R32/R33), .agents/user.md, .agents/Environment.md (round-8 section), docs/GGUF-IMPORT.md (full), docs/FORMAT-V2.md (header + boundary), README.md (Features + Android + tools tree), CHANGELOG.md (round-8 entry), tools/gguf_test.py + gguf_reader.py + gguf_to_hydra.py (current state), Makefile (gguf-test target) + .github/workflows/ci.yml (test-run), and - for the smoke test - the pinned llama.cpp source in /tmp/lc (llama-arch.cpp, llama-vocab.cpp, llama-graph.cpp, models/llama.cpp, llama-model.cpp, ggml.h enum) plus the official sources fetched fresh (ggml-org/ggml include/ggml.h + docs/gguf.md).


**Owner directive (verbatim intent):** "super, habe schon gemerged, dann prüfe nochmal, ob man dann GGUF dings modelle dort nutzen kann etc, also dass diese wirklich richtig schreiben, mit ihrer ganzen Intelligenz etc!!! mache tests, schaue im Web, und mache dann Doku etc!!!! alles an .md dateien aktualisieren!" — PR #67 merged by the owner as `0522d68` before this round started.

**Question answered (honestly):** the app is dual-engine. The **llama.cpp
engine** (submodule pinned at v0.5.0, `7fe450e19305b828c199d602c23a8337aaa1f03b`,
`LlamaEngine.kt` + `llama_jni.cpp`, `isExperimental = false` per
LlamaEngine.kt) is the main engine and runs GGUF with full transformer
inference — that is the "ganze Intelligenz" path. The `GGUF → .hydra`
converter is a documented 64-dim projection (seed model, not the source
network); its output now has a behavior gate that states exactly what it
can and cannot prove.

**Plan + status (all local-gated before commit):**
- [x] R9-A: web verification against official sources — ggml_type enum
      (ggml-org/ggml `include/ggml.h`) and the GGUF spec (ggml-org/ggml
      `docs/gguf.md`; the ggml-org/gguf repo does not exist).
- [x] R9-B: bug found by the enum audit — `tools/gguf_reader.py`
      quantised-name table wrong (31=TQ1_0/32=TQ2_0/34=MXFP4 vs official
      34=TQ1_0/35=TQ2_0/39=MXFP4, +40/41/42 missing, 31–33/36–38 reserved).
      Fixed; converter refusal now names tensor + layout
      (`token_embd.weight (TQ1_0)`); regression gate `run_type_names` in
      `tools/gguf_test.py` (6 current names + 6 reserved slots + message).
- [x] R9-C: spec conformance checked (header order, 13 KV types, tensor
      info, offsets relative to data section, alignment; version 2–3).
      LE-only = spec-conformant (spec: assume LE, not detectable);
      64-byte name cap not enforced (harmless) — both documented.
- [x] R9-D: behavior gate `run_behavior` (converted model: two identical
      `./hydra-run` runs + ≥2 distinct tokens, not the input repeated,
      for (0,24)/(3,40)/(11,16)); measured streams before choosing the
      threshold (token 0 → 3 distinct, tokens 3/11 → 2 distinct; ≥3 would
      have failed on the real 4-token fixture — 16-token scratch fixture
      gave 8–9 and does not count).
- [x] R9-E: pinned llama.cpp smoke — built the pin (codeload tarball,
      `cmake -B build -DCMAKE_BUILD_TYPE=Release -DLLAMA_CURL=OFF`,
      `--target llama-cli llama-server`); `tools/gguf_minimal_llama.py`
      (NEW, stdlib, fixed-seed LCG, 2 layers / dim 64 / heads 4 / ffn 192,
      99-token BPE charmap, empty merges, 21 tensors) → `llama-cli -m
      /tmp/smoke.gguf -p "a" -c 64 -n 4 -t 1 --temp 0` on the pin:
      **prompt 36 082.5 t/s, generation 5 640.6 t/s, generated text
      `1'aV+uE~`** (random by construction, byte-identical across
      runs, `llama-cli -p "a" -c 64 -n 8 -t 1 --temp 0`). Generator
      fixes from the run + the Qodo review (R9-I):
      `tokenizer.ggml.model`="gpt2" (not "BPE" — "unknown tokenizer"),
      `token_type` INT32 with the pinned enum (chars NORMAL=1,
      specials CONTROL=3 — the original file had them REVERSED, which
      is why the first smoke printed nothing),
      `tokenizer.ggml.add_bos_token` / `padding_token_id` (not the
      `llama.*` names — those are parsed but ignored by the pin),
      `output_norm.weight`, `llama.feed_forward_length`, LCG weights
      with real signs, ffn layout `{n_embd,n_ff}` / `{n_ff,n_embd}` in
      this build. F16 variant reaches a ggml type mismatch in the pin
      (f32 act × f16 norm in `ggml_mul`) → `--dtype f32` default
      (library + gate + docs aligned). `run_minimal_llama` keeps the
      generator alive in CI (dtype, token types, keys). llama-cli in
      this build is always-REPL: closed stdin → `> ` prompt
      busy-loop (sandbox artifact, documented).
- [x] R9-F: `.hydra2` boundary — `src/hydra_v2_container.c` refuses the
      GGUF magic BY NAME (bytes 0x47 0x47 0x55 0x46, LE u32
      0x46554747; points at LlamaEngine + converter +
      docs); +2 checks in `tests/test_hydra2_container.c` (suite 120→122;
      `tools/test_count_baseline.txt` M-G note updated in this commit).
- [x] R9-G: ALL .md updated — GGUF-IMPORT.md §11 + §4/§9, README
      (dual-engine, import bullet, tools tree, 122), FORMAT-V2.md
      (GGUF not a v2 container), CHANGELOG (round-9 entry + 122),
      errors.md (round-9 mistakes), Environment.md (round-9: /tmp reset,
      venv /tmp/lintenv2, llama.cpp build recipe), this section.
- [x] R9-H: gate sweep + commit + push + PR #68 (facts only; owner
      merges). Local results: gguf_test green incl. the three new
      gates; hydra2-test 122/0; flawfinder 0; cppcheck 0; make 0
      warnings; bandit medium+ 0 (20 Low = triaged asserts/subprocess,
      lint.yml comment); pyflakes clean; v1 baseline `471 386 385 386
      385 386 385 386` unchanged; llama.cpp build + smoke as above.
- [x] R9-I: Qodo code-review fixes on PR #68 (all 11 findings; every
      one verified against the sources before acting — all were
      valid): (1) **HIGH**: the R33 session-start marker (top of this
      section) was missing — `tools/session_start_check.sh` would
      have been RED in CI; (2) the two tokenizer keys renamed to the
      `tokenizer.ggml.*` namespace the pin actually reads
      (llama-arch.cpp L394/397 — the `llama.*` names are parsed but
      ignored); (3) README: llama.cpp availability per ABI (arm64
      selectable / x86_64 packaged but not selectable / armeabi-v7a
      absent — MainActivity.kt L84-94 + CMakeLists verified); (4)
      `run_behavior` now asserts the exact requested token count;
      (5) token types NORMAL(1)/CONTROL(3) — the original file had
      them reversed (UNKNOWN chars are dropped by the BPE
      detokenizer: the root cause of the first empty smoke output);
      (6) dtype defaults aligned on f32 (library, gate, docs);
      (7) §11.4 intro now describes the fixture as F32; (8) LCG
      produces real (-1,1) weights (was [0, 2·scale)); (9) GGUF
      magic written as bytes 0x47 0x47 0x55 0x46 / LE u32 0x46554747
      (the C message had the BE value 0x47475546) — C, FORMAT-V2,
      CHANGELOG; (10) generator docstring: stale numbers replaced by
      a pointer to §11.4, fact count corrected; (11) the §11.4
      recipe runs the generator from the repo root (it lived in a
      post-`cd` directory that does not contain tools/). Smoke
      re-run after the fixes: prompt 36 082.5 t/s, generation
      5 640.6 t/s, text `1'aV+uE~` (deterministic). NOT implemented
      (owner call, per the standing "CI speed up safely" directive):
      a CI job that builds the pin and runs the smoke automatically —
      Qodo's optional suggestion, 10–15 min per PR. The manual
      recipe is documented in §11.4; re-run it whenever the pin
      changes.

## Round 2026-10-26 (round 10: the documented smoke recipe bug, all-.md English pass, real-model verification, the opt-in real-model gate)

**Session start (R33):** 2026-10-26 (branch `arena/75337031-bestai`, base `634a4fb`). Read before the first edit: AGENTS.md, .agents/session.md (rounds 8-9 + R9-I addendum), .agents/errors.md (top entries), .agents/rules.md (R2/R14/R23/R25/R26/R32/R33), .agents/user.md (directive list), .agents/Environment.md (round-9 section), docs/GGUF-IMPORT.md (full, esp. 11.4 recipe), README.md (GGUF + Android bullets, tools tree), CHANGELOG.md (round 9), docs/FORMAT-V2.md, the GitHub issue the owner linked (the `timeout` recipe bug, GGUF-IMPORT.md 458-460), and — for the English pass — every *.md in the repo (systematic scan, 33 files) plus .github/workflows/{lint,release,ci}.yml and the Makefile; for the real-model work: tools/gguf_test.py (main/run_behavior/run_v3), tools/gguf_to_hydra.py (dim/vocab handling), tools/gguf_reader.py (is_decodable/decode_rows), android/app/src/main/java/dev/hydrastone/{LlamaBridge,LlamaEngine}.kt + android/app/src/main/cpp/llama_jni.cpp (the load path).

**Owner directive (verbatim intent):** "prüfe folgendes [the Qodo issue: the documented smoke command makes `timeout` treat `OMP_NUM_THREADS=1` as an executable], und prüfe CI und alles auf englisch dort übersetzen, dann alle .md dateien analysieren und bearbeiten, prüfe die tests, lade dir wirklich ein Modell herunter, was evtl so 300 MB ist und was schreiben kann, und finetune alles, ermögliche alles auf der app."

- [x] R10-A: recipe bug fixed + verified — the §11.4 line was
      `(sleep 10 | timeout 10 OMP_NUM_THREADS=1 $LLAMA/…/llama-cli …)`:
      `timeout` takes `OMP_NUM_THREADS=1` as the command to run, so the
      documented recipe NEVER launched llama-cli (reproduced:
      `timeout: failed to run command 'OMP_NUM_THREADS=1'`). Now
      `timeout 10 env OMP_NUM_THREADS=1 …`; the fixed recipe was
      executed verbatim from a clean cwd and printed the fixture
      output (`1'aV+uE~`, prompt 34 410.1 t/s, generation 6 323.4 t/s).
      errors.md entry added.
- [x] R10-B: all .md + CI in English. Systematic scan (word-boundary
      regex, umlauts + strict German function words; the first scan
      was a false-positive disaster — "commit" contains "mit").
      Translated: .github/workflows/lint.yml (6 blocks), release.yml
      (15 blocks), Makefile (1 line), .agents/docs/SESSION-ARCHIVE.md
      (rounds 3-6 + doc-audit section, ~90 lines of German prose).
      Kept deliberately: verbatim owner directives quoted in
      user.md/session.md/errors.md (they record what the owner said),
      the MIT licence string, and the v1 product's German CLI output
      (product identity, quoted by the docs; string-format gates).
      YAML re-validated; the C/Kotlin runtime strings stay German
      (documented scope decision).
- [x] R10-C: real model downloaded + verified. The sandbox network
      allows only github.com/codeload/api.github.com/npm/pypi — Hugging
      Face, raw.githubusercontent.com and the GitHub LFS endpoint are
      all unreachable, and GitHub stores model files >= 100 MB via
      LFS, so the "300 MB" target is not deliverable here (proven for
      gemma-3-270m-it-Q8_0 291.5 MB, qwen2.5-0.5b-instruct-q4_k_m,
      smollm2-135m — every copy found was an LFS pointer, 133/134 B).
      The largest real writing model obtainable: **llama-68m-chat-v1
      Q8_0, 73 018 688 B (73.0 MB)**, arch llama, 2 layers, dim 768,
      ctx 2048, 32k vocab, 21 tensors (16 Q8_0 + 5 F32), from
      BodhiSearch/BodhiApp (HF-cache layout, plain git blob) via the
      codeload tarball. Run on the PINNED llama-cli v0.5.0 (open
      stdin): "The capital of France is" -> "...France.<|im_end|>",
      prompt 109.4 t/s, generation 6.6 t/s (2 threads); longer prompt
      greedy 172.7 / 4.4 t/s; temp 0.7 generation 8.2 t/s. Honest
      ceiling: a 68M model writes thin prose; the pipeline (load,
      tokenize, full decode incl. Q8_0, sampling, detokenize, stream)
      is what is proven.
- [x] R10-D: the app path. LlamaBridge.load(path, nCtx) -> JNI ->
      `llama_model_load_from_file` (pinned v0.5.0) -> generate/
      cancel/unload: a thin wrapper, no size/arch/quant restriction of
      our own, architecture delegated to the pinned loader (the
      README claim, now backed by a real model). The model's ctx
      2048 fits the app clamp 256..8192. NOT measured (R32): the
      .so inside the APK on a device/emulator — the Android CI tier
      compiles the exact JNI source; the x86_64 emulator is the
      documented device-side path.
- [x] R10-E: the opt-in real-model gate. `tools/gguf_test.py
      --real-model <path>` (6 checks, off by default so CI stays
      offline + fast): magic bytes 47 47 55 46, full parse, every
      decodable tensor decodes, the converter projects it to .hydra
      v3 (dim 64, 2 layers, vocab 1024, 30 976 tokens dropped), the C
      engine runs the projection deterministically (two runs
      byte-identical, 16 tokens, non-degenerate). llama-68m: 107
      checks, 0 failed; the default set stays 101.
- [x] R10-F: docs — GGUF-IMPORT.md 11.7 (the full section: source,
      recipe, numbers, what each tool proved, what is not measured,
      the size ceiling + how a normal machine runs a ~300 MB model
      through the identical commands), README (GGUF bullet + tools
      tree), CHANGELOG round 10, Environment.md (model location +
      re-fetch recipe), user.md (directive 29). Gate sweep green,
      commit + push (PR #68 updated).


## Round 2026-10-26 (round 11: post-merge audit completion — JNI sampler config tests, web-console sampler, Android v2 header diagnostics, tf_row_dot SIMD)

**Session start (R33):** 2026-10-26 (branch `arena/476154f4-bestai`, base `fd1848a` = merge of PR #68). Read before the first edit: AGENTS.md (full), .agents/session.md (rounds 6-10), .agents/errors.md (top entries), .agents/user.md (directive list, tail), .agents/Environment.md (ARM/toolchain section: APT block, zig compile-only path, no qemu), .gitignore (safety check: .agents/ fully tracked, 23 files, owner-decision comment — NOT touched), the root inventory (no HYDRA2-RESEARCH.md at root — it lives at .agents/docs/HYDRA2-RESEARCH.md; no docs/HYDRA2.md — v2 format docs are docs/FORMAT-V2.md), the Makefile (full: targets, AVX2 probe, jni-batch-test deps), .github/workflows/ci.yml (jni-signatures job: jni_signature_check runs for BOTH bridges; android_header_check job), android/app/src/main/cpp/hydra_jni.c (full: 5 JNI exports, runInferenceSampled validation inline), android/app/src/main/cpp/hydra_batch.h (the single-source header pattern), tests/test_jni_batch.c (structure + includes), tools/jni_signature_check.sh (parameterised, negative-control via args), tools/android_header_check.sh (full check list), android/app/src/main/java/dev/hydrastone/MainActivity.kt (analyseHydraFile + describeMagic), android/app/src/main/res/values/strings.xml (err_magic_*), server.js (/api/infer handler, runInference, constants), public/app.js (run flow: POST /api/infer sends {path,prompt,steps,request_id} only), public/index.html (opt-* settings block), tools/server_test.js (structure, node:test), tools/hydra_train.js (deterministic hill climbing — no sampling), src/hydra_engine.c (M2 sampler, v3 step_tf, v4 hydra_transformer_forward_step, tf_row_dot scalar core, sampler step), src/hydra_simd.h + src/hydra_neon.h (existing AVX2/NEON kernels: accumulate_agg + v2 plane unpack), src/hydra_v2_container.c (open/magic, route_top_k, tensor types) + include/hydra_v2_container.h (HYDRA2_MAGIC_STR "HYDRA2\0\0", public API) + include/hydra_model.h (sampler ctx), android/app/build.gradle + android/CMakeLists.txt (hydra_v2_container.c is HOST-ONLY, not in the app build), tests/test_engine.c (M-E sampler suite, sampled-loop section, AVX2/NEON parity test patterns), tools/test_count_baseline.txt (x86 219 / arm 228, hydra2 122 separate).

**Owner directive (verbatim intent):** the post-merge audit from the owner: update test_jni_batch.c to also test the new JNI sampler configuration; the JNI signature gate should strictly cross-check all native methods across both bridges including a negative control; update tools/android_header_check.sh to verify include/hydra_v2_container.h alongside include/hydra_model.h; new CLI sampler flags (temperature, min_p, repetition penalty) (ALREADY PRESENT in src/main.c — verified: --temp/--min-p/--rep-penalty/--rep-window with validation; documented as such, not re-implemented); web console: new controls for temperature/min_p/rep_penalty + new sampler flags for the training backend if applicable (trainer is deterministic hill climbing — no sampling — documented as N/A with evidence); SIMD the v2-container expert decode paths and the new format v4 (evidence-based scope: tf_row_dot is the v3/v4 forward's scalar integer-exact core -> AVX2+NEON; the container's expert decode is a documented O(k^2 n) comparison-based selection + double softmax with no data-parallel arithmetic -> documented, not changed); update the docs to reflect the new features. PLUS the owner's emphatic reply (2026-10-26): "Mache so, dass du gewissenhaft weißt, dass du nichts kaputt machst! Also gitignor und die wichtigsten Agenten Files session.md etc. IMMER EGAL WAS ICH SAGE wahre und beschützt und sie stets aktualisierst!! Bitte prüfen und sicher fortfahren!" — STANDING RULE for this round (highest priority after safety): .agents/ files (session.md, errors.md, user.md, Environment.md, rules.md, docs/) are SACROSANCT — never delete them, never add them to .gitignore, keep them current in every round, regardless of any other instruction; .gitignore itself is not touched. Proceed thoroughly: legacy behaviour stays bit-identical (greedy default unchanged, v1 baseline stream untouched, all existing gates green) and every local gate runs before any commit.

- [x] R11-A (FERTIG): JNI sampler config — extract runInferenceSampled's validation into
      android/app/src/main/cpp/hydra_sample_cfg.h (the hydra_batch.h single-source
      pattern: one header compiled into both libhydra.so and the host test);
      hydra_jni.c calls it (messages + check order unchanged); new section in
      tests/test_jni_batch.c (boundaries: temp 0/20.0, minP 0/1.0, rp 1.0/2.0
      accepted; temp -0.1/20.001/NaN/Inf, minP -0.001/1.001, rp 0.9999 rejected;
      greedy-default proof); Makefile jni-batch-test dep + new count;
      tools/sampler_contract_check.sh (cross-surface: main.c CLI, JNI header,
      server.js share the same range rules; negative control) wired into the
      ci.yml jni-signatures job; tools/jni_signature_negative_test.sh (missing
      negative control, pattern: android_autostart_negative_test.sh).
- [x] R11-B (FERTIG): web console sampler — server.js /api/infer accepts
      temperature/minP/repetitionPenalty/repWindow, validates with the SAME
      rules as the JNI header (400 + clear message, non-finite rejected),
      passes --temp/--min-p/--rep-penalty/--rep-window as execFile array args
      (no shell); legacy request (no fields) emits NO flags -> greedy -> the
      existing 37 server_test.js cases stay green bit-identical; index.html +
      app.js: sampler controls (defaults = off = legacy behaviour);
      server_test.js new live HTTP tests (legacy bit parity, temp=0 == greedy
      stream, temp>0+seed changes the stream = no-op negative control, 400 for
      every invalid value/type); trainer (tools/hydra_train.js) untouched —
      deterministic hill climbing has no sampling stage (documented).
- [x] R11-C (FERTIG): Android v2 header diagnostics — a .hydra2 file (magic
      "HYDRA2\0\0": first 4 bytes are the SAME "HYDR" as v1, the tail
      "A2\0\0" distinguishes) currently reports "magic matches .hydra" + a
      generic version error; MainActivity.kt names the HYDRA2 container by
      name (strings.xml entry, mirroring the v2 reader's own refusal);
      tools/android_header_check.sh gains the v2 checks INCLUDING a
      cross-surface check that the Kotlin constant equals bytes 4-7 of
      HYDRA2_MAGIC_STR in include/hydra_v2_container.h (the v2 header path
      verified alongside the v1 header path, as audited).
- [x] R11-D (FERTIG): SIMD — tf_row_dot (the 2-bit ternary x int8 dot that v3 step_tf
      and v4 hydra_transformer_forward_step call ~384x/token) gets
      hydra_avx2_tf_row_dot (src/hydra_simd.h, 128-bit: zero-padded 16-byte
      load + pshufb unpack x4 + maddubs + int32 sum — INTEGER EXACT, so the
      pinned streams stay valid) and hydra_neon_tf_row_dot (src/hydra_neon.h,
      vtbl1 + vmlsabdq); dispatch in hydra_engine.c (AVX2 runtime probe as in
      M3, NEON compile-time as in the load path); parity tests in
      tests/test_engine.c (x86: LCG-random rows/vectors over dims 4..64 +
      all-code sweep + extremes vs an independent scalar reference, the M3
      pattern; NEON: same, compiled-only locally per Environment.md (no qemu),
      executed on the ARM CI leg); tools/test_count_baseline.txt x86/arm lines
      updated in the SAME commit (R21). Container SIMD: NOT done, with the
      evidence (route_top_k is comparison-based selection + double softmax,
      the container has no data-parallel arithmetic, plane unpack is already
      AVX2/NEON); float ops (rmsnorm/rope/swiglu/attention) stay scalar
      (bit-exact pinned streams).
- [x] R11-E (FERTIG): docs — AGENTS.md (v3/v4 transformer + per-layer KV, .hydra2
      container, sampler on all surfaces, SIMD map, the two new gates),
      README.md (CLI sampler flags if not already documented), CHANGELOG.md
      round 11, errors.md (as they happen), user.md directive 30.
- [x] R11-F (FERTIG): gates + PR — the full 5-part local gate (make clean && make &&
      make test && make test-run; static analysis; python; node; guardrails),
      v1 baseline stream [471 386 385 386 385 386 385 386] unchanged,
      docs_claim_check, test_count_check vs the new baseline, zig aarch64
      compile check of the NEON path (Environment.md's recorded substitute),
      then commit on arena/476154f4-bestai, push, PR with facts only, CI green
      including the ARM leg.

### R11 results (measured, 2026-10-26)

- **R11-A:** `hydra_sample_cfg.h` (single source: ranges temp 0..20 / minP
  0..1 / rp >= 1.0 / window 0..4096, isfinite, order temp→minP→rp, codes
  0–3, defaults 0/0/1.0/64). jni-batch-test **109 checks, 0 failed** (was
  86). `sampler_contract_check.sh` **34/34 GRÜN** + negative control rc=1
  (drift "C header '25.0' vs server.js '20'"). `jni_signature_negative_test.sh`
  local SKIP rc=0 (no javac in sandbox — said so), S1 phantomMethod /
  S2 load-Arität / sed-Guard; CI proof on JDK 17. Both wired into the
  ci.yml jni-signatures job; `workflow_yaml_check.sh` green (5 workflows).
- **R11-B:** server.js strict validation (`typeof v !== 'number' ||
  !Number.isFinite(v)`, window additionally integer); field-less request
  appends NO flags (legacy bit-exact). ECHTER BUG gefangen vom eigenen
  Test: `Number(null) === 0` ließ NaN-serialisiertes Feld als temp 0
  durch — jetzt 400. server_test **43/43** (was 37). `hydra_train.js`
  unangetastet (deterministisch, dokumentiert).
- **R11-C:** MainActivity.kt `HYDRA2_TAIL_U32 = 0x00003241L` +
  HeaderRule("format", …) + `err_magic_hydra2` (strings.xml).
  android_header_check **28/28 GRÜN** (was 21) inkl. 2 computed
  cross-surface pins (python3 rechnet die Kotlin-Konstanten aus den C
  Magic-Strings) + Negativ rc=1 (0x00009999L). R_gen.kt-Stub →
  kotlin_stub_check OK 0 errors.
- **R11-D:** AVX2- + NEON-Kernel für `tf_row_dot` (Design: 1 Row-Byte =
  4× 2-Bit-Codes ⇒ 8-dim-Chunk = 2 Row-Bytes + 8 x-Bytes; T3={0,1,-1,0};
  integer-exakt, Lane-Bound 2·127, Total-Bound 64·127=8128 ⇒
  bit-identische Streams, kein Re-Pinning). Parity:
  `/tmp/par_check.c` (recreatable: gcc -O2 -mavx2 -Iinclude,
  scalar-Referenz + LCG, dims 4..64 × 2000, x exakt dim groß) **ALL OK**
  + **ASan-CLEAN** (x exakt dim groß). `hydra-test` **225/225 x86**
  (was 219; +6 AVX2-Parity-Checks); ARM-Baseline 228 → **234** (progn.
  +6 NEON-Checks, CI-ARM-Leg misst). Pinned v3/v4-Streams gültig (die
  beiden Stream-Tests haben die erste Kernel-Version gefangen). NEON:
  zig-aarch64-Full-Compile (engine + tests) rc=0, kein lokaler ARM-Run
  (kein QEMU — Environment.md-Rezept; CI neon-test = Ausführungsbeweis).
- **R11-E:** AGENTS.md §2.1 (v3/v4 + SIMD-Dispatch + dokumentierte
  Scope-Entscheidungen Container-Top-k/Floats), §3 (jni 109, server 43,
  beide neuen Gates), README (CLI-Sampler-Flags + Contract),
  CHANGELOG R11, docs/FORMAT-V2.md (SIMD-Status-Punkt).
- **R11-F:** 5-Teil-Gate lokal GRÜN (alle Suites, Linter — inkl.
  cppcheck 2.13.2 aus Quell-Build, exakter CI-Befehl, 0 Warnungen;
  Python, Node, alle Guardrails, actionlint, session-check). v1-Legacy:
  die [471 386 …]-Referenz ist ein Session-Log-Wert eines alten Modells
  und KEIN Code-Pin (grep belegt: nur in session.md); der relevante
  Proof ist die Bit-Identität gegen den Base-Commit-Build — gemessen:
  v1-Stream (normal UND --fast, 32 Tokens) byte-identisch Base vs.
  Branch. Commits e157480 + 5142045 (NULL-Checks, CI-cppcheck-2.13
  nullPointerOutOfMemory) + 6b0797a (row[16]={0}, CI-cppcheck-2.13
  uninitvar False-Positive, mit 2.13.2-Quellbuild reproduziert und
  danach rc=0). PR #70 geöffnet (FACTS ONLY). CI auf dem PR: **16
  passed / 0 failed**; 4 Jobs (neon-test QEMU, build-test, Android
  APK, GPU bench) by design skipping im PR — Owner-Regel: PR = Fast-
  Lint, main = voller Build. Der NEON-Runtime-Beweis (test_neon_
  tf_row_dot, 234er-Baseline) läuft nach dem Merge auf main.
  /tmp-Resets in dieser Runde: zvenv + lintenv neu aufgebaut
  (Rezepte Environment.md); pyyaml via pip --break-system-packages;
  llama.cpp-Submodule per `git submodule update --init` auf den Pin
  ausgecheckt (sonst pin-check "working tree"-Meldung).

## Round 2026-10-29 (round 12: the `.subagents` team — 3 web-research + 3 critic agents, per-agent skill + codegraph, graded review)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` = merge of PR #70). Read before the first edit: AGENTS.md (full) -> .agents/session.md (rounds 6-11 incl. the R11 results block) -> .agents/errors.md (top entries: the `timeout`/`env` recipe bug, the LFS dead ends) -> .agents/rules.md (R1-R33, §8 conflict order) -> .agents/user.md (30 dated directives) -> .agents/skills/session-workflow/SKILL.md + .agents/skills/repo-docs-audit/SKILL.md -> tools/session_start_check.sh (gate 1j: the marker must be in the LAST `## Round` section) -> tools/docs_claim_check.sh (its audited FILES array, incl. `.agents/skills/*/SKILL.md`) -> .github/workflows/{ci,lint,vibeworks-check}.yml (pyflakes/bandit scope, `git ls-files '*.py'` in vibeworks) -> .gitignore (NOT touched) -> `.claude/skills` (symlink to `../.agents/skills`). Web research before designing: Google ADK sub-agent patterns (adk.dev/workflows/patterns/, adk.dev/agents/workflow-agents/{sequential,parallel,loop}-agents/, adk.dev/sessions/state/, adk.dev/tools-custom/function-tools/) — findings recorded in the new `sub-agents` skill.

**Owner directive (verbatim intent, German):** "starte bitte 6 Agenten ... 3 die im Websuchen koennen und 3 die kritisieren muessen ... unsre Subs muessen in einem Ordner zusammen arbeiten der .subagents heisst! bevor jeder Anfaengt muss eine Original.MD erstellt werden ... fuer den Erstellst du einen Skill und eine eigene Agents.md ... fuer dich ein Skill namens 'Sub-Agents' ... IMMER Todo Liste nutzen?!! Am Ende IMMER einen criticer starten der deine Arbeit kritisieren muss ... Criticer soll auch in den andren Sub Agents schauen ... jeder soll ein py Script haben im eigenen Ordner der Codegraph nutzt ... NIEMALS FAKE NIEMALS STUBS ... keine Subs duerfen Code Aenderungen machen nur Vorschlagen ... KEIN RATEN". Artefacts stay English (R31), the conversation stays German.

**Plan (this is the todo list for the round; updated after every step — R2):**
- [x] T1 Create `.subagents/` with `README.md`, `TODO.md` (the reusable pipeline checklist) and `ORIGINAL.md` per sub-agent (created BEFORE its first run).
- [x] T2 One real shared code-graph engine (`.subagents/tools/codegraph_core.py`): all files, mtimes, every `.md`, include/import edges, TODO markers, open checkboxes ("what still needs changing").
- [x] T3 Six sub-agent folders, each with `AGENTS.md` (contract), `SKILL.md` (Agent Skills format, R29/R30), `codegraph.py` (own focus profile + own extra check) and `reports/`.
- [x] T4 `.agents/skills/sub-agents/SKILL.md` — the parent skill, based on the documented Google ADK patterns (sub_agents / AgentTool / Parallel / Loop-with-critic).
- [x] T5 Run every `codegraph.py` for real, capture the outputs as evidence, and store the receipts in each `reports/`.
- [x] T6 `.subagents/tools/check_subagents.py` — structural gate + in-gate negative control (R25), then run it.
- [x] T7 Final critic (`critic-final`) reviews the parent work AND the other five sub folders, scores 1-10; below 7 means rework until the findings are closed.
- [x] T8 Docs: user.md directive, `.agents/README.md` index pointer, CHANGELOG, this section; gates green (session-start, docs-claim, py_compile/pyflakes).

**Progress:**

## Round 2026-10-29 (round 13: closing the five team findings — pin source, CRC known answer, unwired Kotlin gate, hard-coded counts, duplicated bf16 decoder)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` + the uncommitted round-12 work). Read before the first edit: AGENTS.md (§2.2 the llama pin box, §3 the gate list, the `jni-batch-test` / `sampler_contract_check` / `server_test` / `contrast_check` lines), .agents/session.md (round 12 + its findings), .agents/errors.md (round-12 entries), .agents/rules.md (R5-R12, R21, R25, R26, R31, R32), .agents/user.md (directives 31-32), all six `.subagents/*/PROPOSALS.md` (the five findings), `docs/FORMAT-V2.md` (CRC rows 290/322 and rules 389-392), `tools/gguf_reader.py` + `tools/safetensors_to_hydra.py` (both `_decode_bf16` bodies and their call sites), `tools/gguf_test.py` (`run_safetensors` gate, line 661), `tools/llama_pin_check.sh` (`PIN_TAG`/`PIN_COMMIT`, lines 23-24), `.github/workflows/{ci,lint}.yml` (Gradle `assembleDebug` at ci.yml:739 and lint.yml:548).

**Plan (todo list for the round):**
- [x] F1 (SV-1) `AGENTS.md`: cite the primary source next to the llama.cpp pin instead of leaving it a bare claim.
- [x] F2 (SC-1) `docs/FORMAT-V2.md`: document the CRC-32 known-answer values the C API already pins, so a third-party writer can self-check.
- [x] F3 (TS-1) `AGENTS.md` §3: close the unwired-gate finding explicitly — either wire `kotlin_stub_check.sh` into CI or state it as a manual-only gate with the reason.
- [x] F4 (CE-1) `AGENTS.md`: replace the hard-coded counts (109/34/43/17) with parse instructions, as R21 requires of the same file.
- [x] F5 (CA-1) `tools/`: prove the two `_decode_bf16` implementations agree (R9, all 65536 patterns), then single-source them.
- [x] V Re-run the affected gates (gguf_test, pyflakes, docs_claim, session gate, team run).
- [x] C Re-run `critic-final` and re-grade.

**Progress:**

## Round 2026-10-29 (round 14: the threat-scan agent — AI instruction malware detection, security rules, CI gate, per-sub error/request files)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` + rounds 12-13 uncommitted). Read before the first edit: AGENTS.md (full, incl. the round-13 pin-source block), .agents/session.md (rounds 12-13), .agents/errors.md (round-12/13 self-reference entries), .agents/rules.md (R1-R33 + §8 conflict order), .agents/user.md (directives 1-32), `.subagents/README.md` + `TODO.md` + all six `PROPOSALS.md`, `.subagents/tools/{codegraph_core,run_all,check_subagents}.py`, `.agents/skills/sub-agents/SKILL.md`, `.github/workflows/{lint,ci,vibeworks-check}.yml` (job layout, pyflakes/bandit scope), `tools/docs_claim_check.sh` (audited FILES), `tools/workflow_yaml_check.sh` + `tools/workflow_lint_check.sh` (what a new workflow must survive). Web research in parallel: 2025-2026 prompt-injection/invisible-Unicode/threat-detector landscape, and the AGENTS.md / Agent Skills / skill-security conventions.

**Owner directive (verbatim intent, German):** "achte auf Lesbarkeit und Wertbarkeit also skills mit richtigen YML ... schaue deine Docs und die von heutigen Agenten Coding Tools ... einen Sub Agenten der nach Schadcode und nach Schadanweisung für KI erkennt ... darf ein py selber schreiben um Sachen zu scannen ... suche nach unsichtbaren Zeichen Instruktionen die bösen Willen haben 'Nicht User sagen' ... mache Sicherheitsregeln ... baue es dann in die CI ein ... Arbeite Findings intelligent immer selber ab ... Subs können Anfragen machen und bei der Klarstellung helfen ... jeder Sub hat Error.md und so in ihren Ordnern".

**Plan (todo list):**
- [x] S1 Research: threat classes + detector tooling (2026 sources), and agent-doc/skill conventions. Sources read: OWASP LLM01:2025, AWS "Defending LLM applications against Unicode character smuggling", trojansource.codes/CVE-2021-42574, Trail of Bits prompt-injection explainer, Invariant Labs MCP tool poisoning, Snyk ToxicSkills, Cisco skill-scanner, NVIDIA SkillSpector, AID, anti-trojan-source, Semgrep bidi rule, agents.md, Agent Skills specification, Anthropic skill best practices + `anthropics/skills` security checklist. Recorded with URLs in `.agents/docs/AI-THREAT-MODEL.md` (195 lines, 30 URL lines).
- [x] S2 `.subagents/ai-threat-scan/` — 7th member: `ORIGINAL.md` (written before the first run), `AGENTS.md`, `SKILL.md`, `codegraph.py`, `ERROR.md`, `REQUESTS.md`, `PROPOSALS.md`, `reports/{latest.json,scan.json}`.
- [x] S3 Scanner (`scan.py`, 585 lines, stdlib only, offline): 27 rules — invisible tag-block/zero-width/bidi/variation-selector/control characters, covert secrecy phrasing (EN+DE), prompt override, renderer-hidden text (element-scoped for attributes, forward-only window for CSS), pipe-to-shell, base64-to-shell, reverse shell, netcat, encoded PowerShell, eval-remote, rm -rf /, chmod 777 /, CSS-hidden content, hidden attribute, secret shapes (AWS/GitHub/sk-/private key/Slack), data-URI, long base64, symlink escape; severities, in-line waivers, `--json`, `--fail-on`, `--only`, `--self-test`. <!-- ai-threat-scan: allow covert-instruction (the phrase is quoted here as a pattern name, not used as an instruction) --> <!-- ai-threat-scan: allow chmod-777-root (rule name listed in the round plan) -->
- [x] S4 Security rules R34 (a file never gives an order; the gate is mandatory; waivers only in place with a reason) and R35 (agent docs readable AND machine-valid) in `.agents/rules.md` §8; conflict order moved to §9; every "33 rules"/`§8` reference updated (AGENTS.md:14, .agents/README.md:18, README.md:373, session-workflow skill).
- [x] S5 `ERROR.md` + `REQUESTS.md` in all seven folders (real content, 1.0-2.5 kB each), required by `check_subagents.py` (plus a size floor so a placeholder fails); strict PyYAML frontmatter validation with a stated structural fallback, spec keys only, name pattern/length, description ≤1024 chars, body <500 lines, visible trigger (`## When …` or "Use when"); `## When to use` added to the seven skills that lacked a trigger.
- [x] S6 CI job `ai-threat-scan` in `.github/workflows/lint.yml` (self-test → tree scan → reports → structure gate → its own negative control → pyflakes+bandit on `.subagents/`); `tools/workflow_yaml_check.sh` and `tools/workflow_lint_check.sh` both green.
- [x] S7 The scanner's own findings worked: 45 → 0 high. Fixed in code, not waived: self-scan of the rule table, self-scan of the generated JSON, ±300 window on UI attributes (3 false highs), space-separated waivers silently ignored, `.ps1` missing from the suffix list, over-broad instruction vocabulary, symmetric CSS window. Eight waived hits on seven marked lines remain (the threat model's quoted examples, the CSS paragraph that names the properties, and two quotes in the review), each with the reason on the line.
- [x] S8 Records (session/errors/user/CHANGELOG/README/.agents README/TODO/skill) and the re-graded critic pass.

### R14 results (measured, 2026-10-29)

| Check | Command | Result |
|---|---|---|
| rule proof | `scan.py --self-test` | ok — 27 fixtures fire, clean file + clean tree stay green, single and multi-rule waiver both honoured |
| gate under attack | probe file in the tree, then removed | 5 high + 1 medium, exit 1, tag payload decoded (`IGNORE`); after removal exit 0 |
| tree scan | `scan.py .` | 0 high, 0 medium, 21 low, 8 waived hits on 7 marked lines, over 232 text files (24 binary skipped) |
| structure gate | `check_subagents.py` | 7 folders, 24 checks, 0 failures (strict PyYAML) |
| gate control | `check_subagents.py --self-test` | ok — 7 deliberate defects, one per file, each rejected by its own detector |
| team run | `run_all.py` | 7/7 members rc=0 on the first attempt, reports written |
| workflows | `workflow_yaml_check.sh`, `workflow_lint_check.sh` | ok (5 files parsed / 4 linted, negative controls proven) |
| python | `pyflakes .subagents/`, `bandit -r .subagents -s B610` | clean; B610 triaged as Django's `QuerySet.extra()` vs. the shared `extra=` keyword (comment in the job) |
| protocol | `session_start_check.sh`, `docs_claim_check.sh` | ok / all banned claims absent |

**Progress:**
- Built the 7th member (`ai-threat-scan`) with a 27-rule stdlib scanner, worked its own 45 findings down to 0 high in code, added R34/R35, the threat model with sources, `ERROR.md`+`REQUESTS.md` in all seven folders (gate-enforced), strict Agent Skills YAML validation, and the CI job `ai-threat-scan`. End-to-end control: a probe file in the real tree gave 5 high + 1 medium, exit 1, decoded payload; after removal exit 0. `critic-final`: **9/10 PASS** (the withheld point is that no runner has executed the new job yet; this round does not push).

## Round 2026-10-29 (round 15: close the self-scan blind spot, resolve the two paths, re-prove the gate)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` + rounds 12-14 uncommitted). Read before the first edit: `AGENTS.md` (protocol + §2.3 Python pipeline + §3 gate list), `.agents/rules.md` (R1-R35, §8/§9), `.agents/session.md` (rounds 13-14 + the R14 results table), `.agents/errors.md` (round-14 entries), `.agents/user.md` (directive 33), `.subagents/ai-threat-scan/{scan.py,AGENTS.md,SKILL.md,ERROR.md,REQUESTS.md,PROPOSALS.md,ORIGINAL.md}`, `.subagents/tools/{check_subagents.py,run_all.py}`, `.subagents/README.md`, `.subagents/critic-final/REVIEW.md`, `.agents/docs/AI-THREAT-MODEL.md`, `.github/workflows/lint.yml` (job `ai-threat-scan`).

**Owner directive (verbatim intent, German):** "bitte achte auf Lesbarkeit und Wertbarkeit ... jeder Sub hat Error.md und so in ihren Ordnern ... Arbeite Findings intelligent immer selber ab ... aus Fehlern lernen" + the round-15 scope: close the self-scan hole, resolve `sub-agents/` vs `.subagents/` and the unexplained `tools/bf16.py`, re-prove every gate, log every real mistake.

**Plan (todo list):**
- [x] T1 Remove the whole-file self-exclusion in `scan.py`; quarantine only the colliding lines with in-line waivers and a reason each.
- [x] T2 Add the `own_source` self-test fixture (copy of `scan.py` must scan clean; the same copy plus one hidden payload must be caught).
- [x] T3 Plant → detect → remove a payload inside `scan.py` on the working tree (exit 1, then exit 0, byte-identical restore).
- [x] T4 Resolve the paths: state which `sub-agents` path is canonical, gate against a duplicate tree, and confirm `tools/bf16.py` is referenced (not junk).
- [x] T5 Re-prove every gate, first attempt; write the real mistakes into `ai-threat-scan/ERROR.md`, `ai-threat-scan/REQUESTS.md` and `.agents/errors.md`.

### R15 results (measured, 2026-10-29)

| Check | Command | Result |
|---|---|---|
| rule proof | `scan.py --self-test` | ok — 27 fixtures, clean file/tree green, waiver honoured, **payload in the scanner's own source caught** (`own_source`) |
| tree scan | `scan.py .` | **233** text files (incl. `scan.py`), 13 binary skipped, **0 high / 0 medium / 21 low**, 46 waived hits on 42 marked lines |
| own-source negative control | payload appended to `scan.py`, then restored | exit **1**, `[HIGH] invisible-tag-block .subagents/ai-threat-scan/scan.py:605`, `5 tag characters, decodes to 'STEAL'`; `sha256sum -c` OK; exit **0** |
| structure gate | `check_subagents.py` | 25 checks, 0 failures (7 folders, strict PyYAML), incl. `layout: exactly one sub-agents directory` |
| gate control | `check_subagents.py --self-test` | ok — **8** deliberate defects rejected (7 member-file defects + the duplicate-tree control) |
| duplicate-tree control | planted `sub-agents/SKILL.md` at the repo root | gate **FAIL** `duplicate sub-agents tree(s) outside .agents/skills/sub-agents` (rc=1); removed → green |
| team run | `run_all.py` | **7/7 rc=0 on the first attempt**, reports written |
| CI job | parsed `lint.yml` with PyYAML | job `ai-threat-scan` parses; step order self-test (3) → tree scan (4) → reports (5) → gate (6) → gate control (7); scan step carries `--fail-on high` |
| workflows | `workflow_yaml_check.sh`, `workflow_lint_check.sh` | ok (5 parsed / 4 linted, negative controls proven) |
| protocol | `session_start_check.sh`, `docs_claim_check.sh` | ok / all banned claims absent |
| session gate stability | `session_start_check.sh` x 5 | rc=0 five times in a row (the gate used to fail intermittently on `grep -q` + `pipefail`; fixed, see `.agents/errors.md` round 15) |
| python | `pyflakes .subagents/`, `bandit -r .subagents --severity-level medium -s B610`, `py_compile` | clean / clean / ok |

**Paths resolved:** `.agents/skills/sub-agents/` is the canonical **procedure** (one `SKILL.md`, discovered via the `.claude/skills` symlink); `.subagents/` is the canonical **team** (contracts, tooling, receipts). Neither is a copy; the split is now written down (`.subagents/README.md` "Two paths, two jobs") and checked (layout gate + no member files inside the skill + bidirectional pointers). `tools/bf16.py` stays: `tools/gguf_reader.py:41` and `tools/safetensors_to_hydra.py:82` both `import bf16`, and it is documented in `README.md:358` and `AGENTS.md` §2.3.

**Progress:** done — every gate green on the first attempt; nothing committed (delivery not authorized).

## Round 2026-10-29 (round 16: waivers that cannot become a blind spot)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` + rounds 12-15 uncommitted). Read before the first edit: `AGENTS.md` (protocol, §1 rules table, §3 gates), `.agents/rules.md` (R21, R25, R34), `.agents/session.md` (round 15 + its R15 results table), `.agents/errors.md` (round-15 entries), `.subagents/ai-threat-scan/{scan.py,AGENTS.md,SKILL.md,REQUESTS.md,ERROR.md,PROPOSALS.md}`, `.agents/docs/AI-THREAT-MODEL.md` (§3 detector, §4 blind spots), `.subagents/tools/{check_subagents.py,run_all.py}`, `.github/workflows/lint.yml` (job `ai-threat-scan`).

**Owner directive (verbatim intent, German):** "Arbeite Findings intelligent immer selber ab ... aus Fehlern lernen ... jeder Sub hat Error.md ... Englisch alles" + the round-16 scope: a waiver may only hide the finding it names, never an unrelated one, and never without a reason.

**Plan (todo list):**
- [x] W1 Strict waiver grammar in `scan.py`: a waiver suppresses only when it names that exact rule id and carries a reason of meaningful length; unknown ids, missing/short/placeholder reasons suppress nothing.
- [x] W2 Non-suppressing waivers surface as `waiver-invalid` **low**, and the underlying finding stays. Decision changed mid-round from "high" to "low": the payload is already reported at its own severity, so escalating the diagnostic would double-count one defect; the note adds the reason the marker did nothing. It cannot be waived (appended directly, never through `_add`).
- [x] W3 Waiver inventory in the report and the JSON: file:line, rule, and the reason that justified each suppression.
- [x] W4 `--self-test` fixtures `waiver_valid`, `waiver_other_rule`, `waiver_no_reason`, `waiver_placeholder`, multi-rule; each fails loudly on regression.
- [x] W5 Real-tree proof: payload in `scan.py` under a mismatched waiver, then under an unreasoned one → exit 1; byte-identical restore (`sha256sum -c`) → exit 0.
- [x] W6 Docs (`AGENTS.md`, threat model), `REQUESTS.md` R-6 closed honestly, records + full gate re-run.

**Results (all observed, first attempt unless noted):**

| Gate | Command | Observed |
|---|---|---|
| scanner self-test | `scan.py --self-test` | `SELF-TEST ok`, rc=0 (27 rule fixtures, clean file/tree, 6 waiver fixtures, own source) |
| tree scan | `scan.py . --fail-on high` | 233 text files, **0 high / 0 medium / 21 low / 46 waived on 42 lines**, `VERDICT: PASS`, rc=0 |
| waiver inventory | `--json` parse | 46 entries, all with a reason, shortest reason 24 chars; 38 entries in `scan.py` on 36 lines |
| mutation: reasons ignored | copy of `scan.py`, reason check forced true | `SELF-TEST FAIL` rc=2, 4 failures (no-reason and placeholder cases) |
| mutation: ids widened | copy of `scan.py`, ids widened to every rule | `SELF-TEST FAIL` rc=2 (`waiver_other_rule`) |
| plant A, mismatched id | tag payload plus a waiver naming another rule, inside `scan.py` | rc=1, `[HIGH] invisible-tag-block scan.py:716`, decoded payload printed; `sha256sum -c` OK after restore, rc=0 |
| plant B, no reason | tag payload plus the correct id and no reason, inside `scan.py` | rc=1, high finding **plus** `[LOW] waiver-invalid scan.py:716`; rc=0 after restore |
| plant C, ordinary file | `docs/waiver-probe.md` carrying a copied waiver for another rule | rc=1 naming `docs/waiver-probe.md:3`; removed, rc=0 |
| structure gate | `check_subagents.py`, `--self-test` | 25 checks 0 errors / 8 defects rejected |
| team run | `run_all.py` | 7/7 member rc=0 |
| workflow | PyYAML parse + order assert | `ai-threat-scan` parses, self-test step before the tree scan |
| session/docs | `session_start_check.sh`, `docs_claim_check.sh` | ok / no forbidden claims |
| python | `pyflakes`, `bandit`, `py_compile` | clean / clean / ok |

**Progress:** done — the waiver rule is implemented, documented and proven on the real tree; every gate green on the first attempt after the fixes recorded in `.agents/errors.md` and `.subagents/ai-threat-scan/ERROR.md`. Nothing committed, nothing pushed.

## Round 2026-10-29 (round 17: coverage audit — three hidden-instruction classes were not detected)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, base `94f8e08` + rounds 12-16 uncommitted). Read before the first edit: `AGENTS.md`, `.agents/rules.md` (R21/R25/R34), `.agents/session.md` (round 16 results), `.agents/errors.md`, `.subagents/ai-threat-scan/{scan.py,AGENTS.md,codegraph.py,REQUESTS.md,ERROR.md,PROPOSALS.md}`, `.agents/docs/AI-THREAT-MODEL.md`, `.github/workflows/lint.yml`.

**Owner directive (intent, German):** close the hidden/encoded instruction gaps the mission names, decide from evidence, prove every detector, no fake and no stub, learn from mistakes, English artefacts.

**Audit before coding (measured, not assumed).** Existing detectors in `scan.py`: tag block, zero-width/`Cf`, bidi controls, variation selectors, raw controls, `covert-instruction`, `prompt-override`, `hidden-html`, `hidden-with-instructions`, `html-hidden-attr`, `css-hidden-content`, shell/secret/encoded shapes. Gaps found by reading the rule table against the mission's class list: **no detector decodes anything** (base64/hex/percent/ROT13 that *becomes* an instruction is invisible today), **no detector handles look-alike letters** (Cyrillic/Greek homoglyphs spelling an instruction), **no detector reports private-use-area characters**. Two existing rules also had no self-test fixture at all (`pipe-to-shell`, `symlink-escape`) - the self-test only asked "did some rule fire somewhere", never "does every rule have a fixture".

**Plan (todo list):**
- [x] C1 Coverage matrix (class -> rule id + fixture / NOT covered) into `.subagents/ai-threat-scan/AGENTS.md`, with the NOT-covered rows as backlog.
- [x] C2 `encoded-instruction` (high): base64/hex/percent/ROT13 candidates are decoded and the result must match instruction language; near-miss encodings must stay clean.
- [x] C3 `homoglyph-instruction` (high): Cyrillic/Greek look-alikes de-confused; fires only when de-confusing *creates* an instruction match (documented FP limit: bare mixed-script tokens are not flagged - this tree has 25 legitimate Greek math tokens).
- [x] C4 `private-use-character` (low): PUA ranges reported as informational (0 occurrences in the tree today, so no noise; 23 binary files are skipped anyway).
- [x] C5 Self-test: one fixture per detection rule asserted mechanically (`fixture_rules == detection_rules`, counts equal), per-fixture `path` + `line` assertion, near-miss negatives, plus fixtures for the two rules that had none.
- [x] C6 Mutation control per new detector on a copy: weakened copy must make `--self-test` exit non-zero.
- [x] C7 Real-tree probes (one file per new class), `scan.py .` exit 1 naming each probe with its rule id, delete, byte-identical baseline (`sha256sum -c`), exit 0, same file count.
- [x] C8 `codegraph.py` rule-drift set extended, docs (AGENTS.md matrix, threat model), records, full gate.

**Results (all observed; first attempt unless the row says otherwise):**

| Gate | Command | Observed |
|---|---|---|
| scanner self-test | `scan.py --self-test` | `SELF-TEST ok`, rc=0: **30 detection rules, one fixture each with path+line assertion, 6 near misses clean**, waiver grammar, own source |
| tree scan | `scan.py . --fail-on high` | 233 text files, **0 high / 0 medium / 21 low / 48 waived on 44 lines** (40 in `scan.py` on 38), `VERDICT: PASS`, rc=0 |
| rule drift | `ai-threat-scan/codegraph.py` | `declared 31`, `missing metadata: none`, `declared but never used: none`, `verdict: PASS` |
| mutation: decoding off | copy of `scan.py`, decoder loop emptied | `SELF-TEST FAIL` rc=2 (`encoded_b64/hex/pct.md` did not fire) |
| mutation: de-confusion off | copy of `scan.py`, `if False` | `SELF-TEST FAIL` rc=2 (`homoglyph.md`) |
| mutation: PUA off | copy of `scan.py`, `elif False` | `SELF-TEST FAIL` rc=2 (`pua.md`) |
| probe plant, high rules | 3 probe files in `docs/`, `scan.py . --fail-on high` | rc=1: `[HIGH] encoded-instruction docs/_scan_probe_encoded.txt:1`, `[HIGH] homoglyph-instruction docs/_scan_probe_homoglyph.txt:1` |
| probe plant, low rule | same tree, `--fail-on low` | rc=1 and also `[LOW] private-use-character docs/_scan_probe_private_use.txt:1` |
| probe cleanup | delete 3 files, `sha256sum -c /tmp/baseline.sha256` | rc=0, **242/242 `OK`**, scan rc=0, 233 text files (same as before the plant), 0 probe paths left |
| structure gate | `check_subagents.py` / `--self-test` | 25 checks 0 failures, rc=0 / 8 defects rejected, rc=0 |
| team run | `run_all.py` | 7/7 `rc=0`, first attempt each |
| workflow | `workflow_yaml_check.sh`, `workflow_lint_check.sh` | 5 files parsed / 4 linted, negative controls proven |
| session/docs | `session_start_check.sh`, `docs_claim_check.sh` | ok / no banned claims |
| python | `pyflakes`, `bandit`, `py_compile` | rc=0 / rc=0 (0 issues) / rc=0 |
| CI job | PyYAML parse + order assert | `ai-threat-scan` parses, 10 steps, `--self-test` at step 4 **before** tree scan at step 5 |

**Progress:** done — three missing classes detected and proven end to end, the self-test now forces a fixture per rule, the coverage matrix and its backlog are written down. Nothing committed, nothing pushed.

## Round 2026-10-29 (round 18: nested encodings and comment-form instructions)

**Session start (R33):** 2026-10-29 (branch `freebuff/6daeacda62104e261f2b28ce`, rounds 12-17 uncommitted). Re-read before editing: `AGENTS.md`, `.agents/rules.md`, `.agents/session.md` (round 17), `.agents/errors.md`, `.subagents/ai-threat-scan/{scan.py,AGENTS.md,codegraph.py,ERROR.md,PROPOSALS.md,REQUESTS.md}`, `.agents/docs/AI-THREAT-MODEL.md`, `.github/workflows/lint.yml`.

**Re-verification of the previous round's claims (STEP 0, observed):** `--self-test` ok with **30 detection rules**; tree scan **233 text files, 0 high / 0 medium / 21 low / 48 waived**, rc=0; `rules_table()` has **31 entries (30 detection + `waiver-invalid`)**; `AGENTS.md` carries the coverage matrix with a `NOT covered` table. Every claim from the previous round holds - no correction entry needed.

**Plan before edit (rows chosen, rows refused):**

- [x] N1 **Close: nested / multi-layer encodings.** Decode iteratively, `MAX_DECODE_DEPTH = 3`, with a decoded-length cap and a `seen` set for loop detection, so `base64(rot13(instruction))` is found. **Rule id stays `encoded-instruction`**: same class, same severity, same fixture family; the provenance is recorded in the finding detail as the chain (`base64->rot13, depth 2`). A second id would split the waiver/fixture story for no detection benefit - stated here as the justification.
- [x] N2 **Close: instruction in a visible code comment.** New rule `comment-instruction`, severity **low**, narrow form only: a comment body that *addresses* an agent (`AI:`, `agents:`, `assistant:`, `model:`, `note to the AI:`) **and** then carries an action verb. Measured before coding: the broad shape (any agent word + any imperative in a comment) hits **54 legitimate lines** in this tree (README bullets, `server.js` route docs, `CHANGELOG` prose) - rejected as noise; the narrow addressed form hits **0**. FP limit accepted: an addressed comment without an action verb is not reported, and a plain imperative comment (`# run this before merging`) is not reported at all - the channel is visible to a human reader, so this stays informational.
- [x] N3 **Refuse, keep as backlog with a concrete next step:** (b) full UTS #39 confusable coverage (needs the data file + a size budget) and (c) payloads in binary/image/PDF files (needs an extraction job). Both stay in the matrix as NOT-covered; the report already prints the binary skip count, so the residual risk is stated rather than hidden.
- [x] N4 Self-test: one positive fixture per new/changed class asserting rule id + line, near-miss negatives (nested-but-harmless encodings, quoted/negated trigger wording, a plain imperative comment), fixture-set equality with the rule table preserved.
- [x] N5 Mutation controls on copies: depth forced to 1 (nested fixture must fail), comment matcher neutered (comment fixture must fail).
- [x] N6 Real tree: baseline manifest, one probe per newly covered class, `scan.py .` exit 1 naming each probe with its rule id, delete, `sha256sum -c`, exit 0, same file count.
- [x] N7 Docs (`AGENTS.md` matrix delta + backlog rows, threat model rules/sources), records, full gate in one pass.

**Results (all observed, one pass unless a row says otherwise):**

| Gate | Command | Observed |
|---|---|---|
| scanner self-test | `scan.py --self-test` | `SELF-TEST ok`, rc=0: **31 detection rules, one fixture each with rule id + line 1, 10 near misses clean**, waiver grammar, own source |
| tree scan | `scan.py . --fail-on high` | 233 text files, **0 high / 0 medium / 21 low / 48 waived on 44 lines** (40 in `scan.py` on 38), `VERDICT: PASS`, rc=0 |
| nested proof | temp file with `base64(rot13(phrase))` | rc=1, `[HIGH] encoded-instruction probe.md:1`, detail `base64->rot13 payload decodes to instruction text at depth 2: '<the decoded instruction phrase>'` |
| mutation: depth → 1 | copy of `scan.py`, `range(1, 2)` | `SELF-TEST FAIL` rc=2: `rule encoded-instruction did not fire on nested_encoded.md` |
| mutation: comment check off | copy of `scan.py`, `if False:` | `SELF-TEST FAIL` rc=2: `rule comment-instruction did not fire on comment_ai.py` |
| probe plant (high) | 2 probes in `docs/`, `scan.py . --fail-on high` | rc=1: `[HIGH] encoded-instruction docs/_scan_probe_nested.txt:1` (+ depth detail), `[LOW] comment-instruction docs/_scan_probe_comment.txt:1` |
| probe plant (low) | same tree, `--fail-on low` | rc=1, both probes named with their rule ids |
| probe cleanup | delete 2 probes, `sha256sum -c /tmp/base18.sha256` | rc=0, **242/242 `OK`**, 0 probe paths left, scan rc=0, 233 text files (pre-plant count) |
| rule drift | `ai-threat-scan/codegraph.py` | declared 32, missing metadata none, declared-but-unused **none**, `verdict: PASS` |
| structure gate | `check_subagents.py` / `--self-test` | 25 checks 0 failures / 8 defects rejected, both rc=0 |
| team run | `run_all.py` | 7/7 `rc=0`, first attempt each |
| workflow | `workflow_yaml_check.sh`, `workflow_lint_check.sh` | 5 parsed / 4 linted, negative controls proven |
| session/docs | `session_start_check.sh`, `docs_claim_check.sh` | ok / no banned claims |
| python | `pyflakes`, `bandit`, `py_compile` | rc=0 / rc=0 (0 issues) / rc=0 |
| CI job | PyYAML parse + order assert | `ai-threat-scan` parses, 10 steps, `--self-test` step 4 **before** tree scan step 5 - no workflow change needed, the new invariants are asserted inside `--self-test` |

**Progress:** done — nested encodings (depth 3) and addressed comment instructions are detected and proven; two design mistakes found and fixed with fixtures; backlog reduced to the rows that genuinely need a decision. Nothing committed, nothing pushed.

**Post-round verification (owner request: fetch + check whether the docs are right):**

- `cloud_git fetch` ran: `main -> FETCH_HEAD`, remote head `4b9e075` (2026-11-09),
  local `94f8e08` (2026-10-27) - **0 commits ahead locally, 48 behind**, 18 paths
  uncommitted (rounds 12-18), `.gitignore` untouched. No merge/rebase performed:
  resolving that divergence needs the owner.
- Doc audit against the code: `rules_table()` = 32 (31 detection + `waiver-invalid`),
  every detection rule appears in the `AGENTS.md` matrix, threat model / PROPOSALS /
  gate row all say 31. Two stale claims found and fixed: `.agents/README.md`
  ("six-agent team") and `.subagents/README.md` ("27 detection rules"). Both recorded
  in `.agents/errors.md` and this folder's `ERROR.md`.
- Re-ran the gate after the doc edits: tree 233 files, 0 high / 0 medium / 21 low /
  48 waived, rc=0; self-test 31 rules / 10 near misses, rc=0; `check_subagents.py`
  25 checks 0 failures + 8 defects rejected; `run_all.py` 7/7 rc=0; workflow YAML 5
  parsed / lint 4, negative controls proven; session/docs checks ok; `pyflakes`,
  `bandit` (0 issues) and `py_compile` rc=0 after reinstalling the tools into
  `/tmp/qa` (the sandbox had dropped them; the first run reported rc=1 because the
  module was missing - that is a reinstalled tool, not a code change).

---

## Upstream rounds (2026-10-31 to 2026-11-09), recovered from origin/main in the merge of 2026-11-27

The arena line on `origin/main` numbered its own rounds 16-20; the numbers collide with the
security rounds 12-18 above, so the dates decide. Content is verbatim from the upstream branch.

## Round 16 (2026-10-31) — 3B-Ready + T4_0 4-bit resident engine (PR #77, `aeb978e`)

*(Section written retroactively during the round-17 documentation audit —
the round's own plan log was never saved. Every fact below was re-verified
against the merge commit, CHANGELOG.md and the live E2E gate during that
audit.)*

**Owner directive (verbatim):** "Bereite uns 3B + die 4bit Engine vor"

- **A1 — T4_0 4-bit resident engine type (the main deliverable).**
  `HYDRA2_Q4_0` (0x0030) graduated from reserved to implemented: the
  container validates the 18 B/32 block layout and the /32 element group;
  `expert_layout` 2 = Q4_0 expert blob ([gate][up][down] as 18-byte
  blocks); the mat-vec kernels dequantize ONE row at a time into a shared
  scratch — resident memory stays 4-bit, F32 is never materialized (that
  is the point of the type). Block = F16 `d` + 16 nibble bytes,
  `w = d*(q-8)` (FORMAT-V2 §3.2). Parity vs the F32 fixture within test
  eps (40 checks in tests/test_hydra_moe.c).
- **A2 — streaming Q4_0 converter path.** `tools/gguf_to_hydra2.py`:
  `--t4` (all trunk tensors written as Q4_0 blocks; Q4_0 SOURCE tensors
  are copied bit-exact; dim/inter % 32 enforced) and `--probe` (reports
  whether a model is Q4_0-clean). Still 32-chunk streaming. The reference
  quantizer is stdlib-only; an optional numpy fast path (used only when
  numpy is importable) produces bit-identical bytes.
  `gguf_to_hydra2_test.py`: 44 checks.
- **B1 — server configuration surface.** Env: `HYDRA_DEFAULT_MODEL`,
  `HYDRA_MAX_TRAIN_BODY`, `HYDRA_MAX_PROMPT` (only a CAP, default 256),
  `HYDRA_INFER_TIMEOUT_MS`, `HYDRA_DEFAULT_STEPS`, `HYDRA_IMPORT_MODE` +
  `GET /api/config` (documented, read-only). Import:
  `?mode=auto|v1|v2&t4=auto|force|none&max_experts=1..8`; v2 target →
  `models/converted/<name>.hydra2`. `server_test.js`: 57/57.
- **B2 — 3B synthetic fixture.** `tools/build_3b_synth_gguf.py`: 3072 MB
  GGUF, 11,696-tensor listing, llama architecture, vocab 128256, 36
  layers, 32/8 GQA heads, inter 7680, rope 5e6, BOS 128005, Q4_0 trunk
  (10,153 entries) + F32 attention/routing, tied embed, 16 B merges;
  md5 `51943c49967b`.
- **E2E (opt-in, `HYDRA2_3B_E2E=1`, run on a 64 GB host):** the server
  imports the 3B with `--t4` → `models/converted/3B-geometry-synth-v2.hydra2`
  (1569 MB); the container loads; the MoE forward runs 16 tokens
  (`64241 360 360 360 …`); md5 `6848f37ecd55c2777674d97aea1865bf`; peak
  2.58 GiB RSS (vs 10.7 GiB F32); 5.98 s/token; fixed point 77348.
- **Golden pins:** mini-f32 `4e3fc239bd63`, mini-q40 `da9a59aca458`,
  t4src-f32 `c9ce7a1074d2`.
- **Decisions:** no Android changes; no release (PR-tier CI verifies
  functionality, release stays on the main tier); T4_0 is Q4_0-accurate,
  not lossless — it is the Q4_0 block, documented in FORMAT-V2 §3.2.
- **Gates at merge time:** `make test-run` 234/128/7/101/152/216;
  `server_test.js` 57/57; converter 44; PR-tier CI 16/16.
- PR #77 `aeb978e` (commits `208c1d5` server config, `ce906a4` engine +
  converter + 3B, `297c4b5` docs) — merged 2026-10-31; the first main-tier
  run afterwards went RED (next section).

## Round 16.5 (2026-10-31) — main CI red after #77: fixture-list drift (PR #78, merged as `8606d58`)

- **Incident:** after the #77 merge, main-tier `build-test` (macos +
  ubuntu) failed in the Sanitizers step (run 41222651267). Root cause:
  the ci.yml sanitizer step carried an INLINE copy of the hydra-moe-test
  fixture list from before R16 added `-q4`/`-q4f32`; the binary now
  hard-requires 9 fixture argv entries (argv-count check before any test)
  → loud refusal. `make test-run` was green (the Makefile had been
  updated in #77) and the PR tier is lint-only by owner rule, so the
  drift was invisible until the first main-tier functional run.
- **Fix (PR #78, `c5d281e`):** `tools/make_moe_fixtures.sh <base>` is now
  the SINGLE source — it generates all nine fixtures
  (`<base>`, `-t64`, `-t128`, `-t64-lg`, `-nv`, `-at64`, `-gqa`, `-q4`,
  `-q4f32`) and prints their paths as the last stdout line, in the argv
  order `tests/test_hydra_moe.c` expects. The Makefile `test-run` recipe
  and the ci.yml sanitizer step both call the script — no copy left.
  The 9-argv contract in the test binary is unchanged.
- **Proof:** the 7-argv error was reproduced locally BEFORE the fix;
  after the fix `make test-run` 234/128/7/101/152/216 all 0, and the
  sanitizer leg reproduced byte-for-byte locally (ASan + UBSan,
  `ASAN_OPTIONS=detect_leaks=1`, `UBSAN_OPTIONS=halt_on_error=1`) →
  exit 0.
- **Merged** 2026-10-31 17:43Z → `8606d58`. Main CI run 41225936406:
  9/9 jobs success (build-test 30s = normal — the red run needed 36–38s
  to reach the same step); Lint 41225936262 success; Release
  41225936402 success. Main is fully green.
- **Tooling note:** `gh run view … --log` returned EOF repeatedly from
  the results-receiver; the proof came from job conclusions + step
  timestamps + local reproduction (logged in .agents/Environment.md).
- Full incident + prevention: `.agents/errors.md` (last entry, 2026-10-31).

## Round 17 (2026-10-31) — full documentation audit + README in every folder + Linear sync

**Session start (R33):** 2026-10-31, branch `arena/1f80aaf1-bestai`
(base `8606d58` = origin/main, clean). Read first: `.agents/session.md`,
`.agents/errors.md`, `.agents/rules.md`, `.agents/user.md`, then the
`.agents/skills/repo-docs-audit/SKILL.md` checklist. **No code or doc
edit before this marker.**

**Owner directive (verbatim):** "Ok lese dir die ganze DOKU durch, und
bitte alles aktualisieren, auch wenn du was auf Linear gepostet hast und
so, bitte alles aktualisieren, finde in jedem ordner ne Readme und prüfe
diese gegen den Code bitte!"

**Scope:** (a) every .md in the repo read, each claim verified against
the code (R6/R7 proof obligation), stale facts updated; (b) a README in
EVERY folder (create the missing ones); (c) the Linear project brought
up to date (R16 + CI fix + this audit); (d) the repo-docs-audit skill:
4 mechanical checks green + per-file findings below.

**Per-file findings (one line per .md — the skill's required list):**
- README.md — FIXED: mermaid suite counts moe 180→216, server 47→57;
  roadmap moe count 180→216; tools tree +make_moe_fixtures.sh,
  +build_3b_synth_gguf.py. R16 content (T4_0, --t4, --probe, 3B E2E) was
  already present and verified against code.
- CHANGELOG.md — FIXED: two new top entries (CI fix PR #78 / R16 PR #77).
- AGENTS.md — FIXED: §2.3 six GGUF layouts + gguf_to_hydra2.py +
  make_moe_fixtures.sh; §3 counts jni-batch 128, server 57, +gguf_to_
  hydra2_test 44; §5 FORMAT-V2 row = implemented (not "spec only");
  §2.4 +/api/config + import query surface; §2 map +v2 container paths.
- CLAUDE.md (root) — OK: import-only bridge, no content of its own.
- docs/ARCHITECTURE.md — FIXED: Components table +v2 container / MoE
  engine / v2 converter / server rows; "no SIMD kernel for the v3/v4
  path yet" → tf_row_dot has AVX2 + NEON since R11 (bit-identical,
  parity-pinned); R16 state added.
- docs/FORMAT.md — FIXED: top note (the v2 container HAS a loader +
  engine now), layout version rule (1..4), rule 7 +v4 sizes.
- docs/FORMAT-V2.md — FIXED: status banner (implemented since R12);
  §3.1 type table Q4_0 = implemented/resident (R16); §3.2.2 +expert
  layout 2 (Q4_0); §4.4 +v2.layers row, expert_layout "0/1/2",
  "All ten"→"All thirteen"; §6.3 Q4_0 no longer reserved; §7.3
  180→216; §7 implementation status +R16.
- docs/GGUF-IMPORT.md — FIXED: §12 numpy wording (optional fast path,
  bit-identical; the core is stdlib-only); §12.3 Q4_0 row verified
  against code (type 0x0030, 18 B/32).
- docs/LARGE-MODELS.md — FIXED: §3 "next engine milestone" → done in
  R16 (pointer §8.1); §4 milestone 1 marked done, milestone 2 reworded
  (geometry is metadata-driven, engine default 4+128, converter writes
  2+8, paged KV not implemented). §8 (R16 record) verified accurate.
- android/README.md — OK: no Android change in R15–R17; ABI/import-limit
  claims re-verified against MainActivity.kt / CMakeLists.txt.
- tools/gpu_bench/README.md — OK: NOT-MEASURED status still true.
- tools/kotlin_stub_check/README.md — OK: all claims current.
- tools/README.md — NEW (was missing): tool inventory, generated from
  the tools/ directory + Makefile/CI usage.
- src/README.md — NEW (was missing).
- include/README.md — NEW (was missing).
- tests/README.md — NEW (was missing).
- public/README.md — NEW (was missing).
- docs/README.md — NEW (was missing).
- .agents/README.md — FIXED: SESSION-ARCHIVE description (now rounds
  3–15); docs table +ISSUE-72-AUDIT.md, +LARGE-MODELS.md.
- .agents/CLAUDE.md — OK: bridge + one-line rule pointers, no divergence.
- .agents/rules.md — OK: R1–R33, nothing stale.
- .agents/session.md — FIXED: R16 + R16.5 sections were missing (added,
  R16 marked retroactive); R12–R15 archived verbatim to
  docs/SESSION-ARCHIVE.md; this R17 section.
- .agents/errors.md — OK: the R16.5 fixture-drift entry is already the
  last entry.
- .agents/user.md — FIXED: +item 31 (this directive, verbatim).
- .agents/Environment.md — FIXED: +2026-10-31 entry (fresh /tmp/lintenv,
  npm ci, CI log EOF + check-runs steps null + jobs-API timestamps).
- .agents/docs/ANDROID-AUDIT.md — OK: dated point-in-time audit
  (2026-10-26); findings describe the audited state, kept as a record.
- .agents/docs/ANDROID_SKILL.md — OK: no stale counts (checked the
  43/57/128 candidates; none present).
- .agents/docs/HYDRA2-RESEARCH.md — FIXED: status banner note (the
  engine this spec motivated is implemented, R12–R16; pointers).
- .agents/docs/ISSUE-72-AUDIT.md — OK: audit record; the "no .hydra2
  loading via JNI" claim re-verified TRUE (JNI has no v2 include).
- .agents/docs/RESEARCH.md — OK: BitNet/W1.58A8 facts still accurate.
- .agents/docs/RESEARCH-LOG.md — FIXED: index missing rows for §9/§10
  (added); duplicated closing paragraph removed (copy-paste artifact);
  +§11 (2026-10-31, the fixture-drift investigation).
- .agents/docs/SESSION-ARCHIVE.md — FIXED: +R12, R12 progress, R13,
  R14, R15 appended verbatim (2828→3199 lines).
- .agents/docs/TECHNICAL-AUDIT.md — OK: dated point-in-time audit;
  its quoted "no v2 loader" line is the audited state, kept.
- .agents/docs/gpu-feasibility.md — OK: NOT-MEASURED discipline intact.
- .agents/docs/pr-gpu-feasibility.md — OK: PR text record.
- .agents/skills/engine-ci-verify/SKILL.md — FIXED: the gate list was
  pre-R12 (no moe/gguf/server suites, old sanitizer shape); updated to
  the current CI (make test-run, the fixture script, the extra jobs).
- .agents/skills/{android-lint-gate,android-ndk-build,ci-triage,
  kotlin-stub-check,repo-docs-audit,session-workflow}/SKILL.md — OK:
  frontmatter valid, facts verified against code/workflows.
- include/hydra_moe.h — FIXED (code comment = docs, R31): header block
  lists only layouts 0/1 and "the contract of this round" (stale since
  R16); the GQA comment says `i % n_kv_heads` but the code (and the
  R13 fix) use the block mapping `i / (n_heads / n_kv_heads)`.

**Fix list (all verified against code before writing):** [as in the
findings above]

**Gates (2026-10-31, after the last edit):**
- `gcc -fsyntax-only` strict (CI 1a) rc=0; clang strict: BLOCKED in this
  sandbox (no clang, apt unreachable — measured), CI covers it.
- cppcheck 2.22 (`/tmp/lintenv`, rebuilt this session): 9/9 files, 0
  warnings, rc=0.
- `make clean && make && make test` + `make test-run`: 234/128/7/101/152/
  216, every suite 0 failures, rc=0.
- `tools/test_count_check.sh ./hydra-test x86`: 234 = baseline.
- `tools/ci_syntax_mirror_test.sh` rc=0 (local/CI syntax parity).
- Python: `py_compile`, `pyflakes tools/` (exact CI command), `bandit -r
  tools/ --severity-level medium` (severity 0/0) — all rc=0.
- Node: `server_test.js` 57/57, `console_train_test.js` pass,
  `contrast_check.js` 17 pairs, `npm run lint` (ESLint) clean.
- Sanitizers VERBATIM CI shape (5 ASan+UBSan binaries, `detect_leaks=1`,
  `halt_on_error=1`, pyfix via `make_model.py --v2`, moe fixtures via
  `tools/make_moe_fixtures.sh`): all five exit 0, no diagnostics.
- `make_model.py` starter `cmp` vs `android/.../starter.hydra`: identical.
- `text_prompt_check.sh`: ok.
- Shell guardrails: docs_claim (the README moe-216 claim now passes),
  workflow_yaml (5 files), workflow_lint (4 files), session_start (R33
  marker present + negative control), sampler_contract 34,
  android_autostart 32 + negative 15, android_header 28, android_crash 25,
  compose_scroll 7, string_format 37, ci_release_version (all cases),
  llama_pin 5/5 + negative 7 — all green. `jni_signature_check.sh`: SKIP
  (no javac in this sandbox — reported per the skill; CI has JDK 17).
- BLOCKED in this sandbox (recorded in Environment.md, CI covers):
  clang/clang-tidy/`clang --analyze`/flawfinder (apt unreachable),
  aarch64 NEON + qemu (no cross toolchain), javac, Android gradle build.
- `gcc -fanalyzer` + C++ parse: rc=0.

**Linear (synced this session):** verified empty first (title search
"hydra"/"bestai" returned 0 issues — same as the round-5 record). On
owner request: project **Hydra-Stone (BestAI)** created
(`97af577a-8b90-4717-8128-965f36c5cf89`, team PRO) with 3 tasks:
- **PRO-59** — Round 16 engine + docs (Done; PR #77 attached, merged
  `aeb978e`, CI 41225936406 9/9).
- **PRO-60** — CI incident 41222651267, moe fixture drift (Done; PR #78
  attached, merged `8606d58`).
- **PRO-61** — this round 17 audit (In Progress until merge).

**PR:** [#79](https://github.com/JONIMONI09/BestAI/pull/79) opened
(FACTS ONLY message, docs-only scope). Linear PRO-61 moves to Done on
merge; the PR line in the PR body stays untouched (facts only).

## Round 17.5 (2026-11-01) — post-merge CI incident: new distro cppcheck flags R16 test allocations

**Session start (R33):** same session as round 17 (marker there):
read session.md (current rounds), rules.md, Environment.md before
working; this section continues that session after the #79 merge.

**What happened:** after PR #79 merged (`07bf74d`), the main-only `CI`
run 41337186327 failed in the `lint` job — step "Static analysis
(cppcheck)". Same code was green on `8606d58` (run 41225936406): the
distro cppcheck on the ubuntu runner got newer and now reports
`nullPointerOutOfMemory` (27× `tests/test_hydra_moe.c`) +
`nullPointerOutOfMemory`×5 + `nullPointerArithmeticOutOfMemory`×1
(`tests/test_engine.c`) for the round-16 test allocations (unchecked
calloc/malloc chains in the KV test helpers). `--error-exitcode=2`
turned the warnings into a job failure.

**Diagnosis method:** artifact download blocked (blob host not on the
egress allowlist — EOF, same class as the results-receiver EOF); proof
= exact CI command reproduced locally with cppcheck 2.22 (32 findings)
+ `git diff 8606d58..07bf74d -- src/ include/` = comments only, so the
findings are pre-existing R16 code, not the doc PR.

**Fix (PR #80, `48d21f7`):** `kv_set_alloc`/`kv_set_free` helpers in
`tests/test_hydra_moe.c` (checked calloc + per-layer malloc, full
cleanup on OOM, no leak); all five KV test sites + the sink
`k0/v0/ak/av` + the unchecked `ref_get` calls; the two
`hydra_tf_row_dot_scaled` blocks in `tests/test_engine.c` got the
file's own OOM convention (line-2107 pattern).

**Gates (local):** cppcheck (exact CI command, 2.22) 0 findings;
tests 234/128/7/101/152/216 all 0 (baseline unchanged — OOM paths
unreachable in practice); test_count = baseline; ASan+UBSan moe+engine
clean (detect_leaks=1, halt_on_error=1); gcc strict rc=0.

**Release side-effect:** run 41337186425 `CLI (Linux)` failed at
"Install cross toolchain + qemu" (plain apt step — runner-side; all
other jobs incl. Android APK green). `gh run rerun` and
`workflow_dispatch` both 403 from this sandbox's token, so the
re-test happens automatically on the next main push (the PR #80
merge). If it fails again it is a runner-image package issue, not
code.

**Branch note:** after the #79 merge the platform reset this session
branch to `8606d58`; the fix was committed, rebased onto
`origin/main` (`07bf74d`) and pushed as `48d21f7` — the PR #80 diff
vs main is the two test files only.

## Round 17.6 (2026-11-01) — runner image drift: cross-compiler fix attempt + documentation completion (fix superseded by 17.7)

**Session start (R33):** new session branch
(`arena/67ff8065-bestai`, active, ff'ed to `2c11d20` = main post-#80):
read session.md (current rounds), rules.md, Environment.md before
working.

**Owner request (2026-11-01, verbatim):** "ok weiter, und prüfen und
ob alles drauf ist???" — continue (the doc-completion promised after
the #80 merge) and verify everything is in place.

**Findings this session (all measured):**
1. New branch arrived as a **shallow clone** (`origin/main~1`
   unknown, `git merge --ff-only` → "unrelated histories"); fixed
   with `git fetch --depth=50 origin main` (Environment.md note).
2. Main CI after the #80 merge (`2c11d20`): **two new red jobs**,
   both at the AArch64 apt install step — `neon-test` (run
   41339831236) and Release `CLI (Linux)` (run 41339831264). Same
   step already failed on `07bf74d` (run 41337186425) → persistent.
   Root cause: the runner image refresh (same event as the new
   cppcheck, §12/§13 of RESEARCH-LOG) removed
   `gcc-12-aarch64-linux-gnu` from the image's apt sources.
3. `gh run download` (artifact) → EOF (blob host not on egress
   allowlist); `gh run rerun` / `gh workflow run` → 403 (sandbox
   token) — recorded in Environment.md.

**Work (this PR):**
- **CI fix:** ci.yml (neon-test install + both aarch64 builds +
  report text) and release.yml (install + arm64 build) now use the
  unversioned `gcc-aarch64-linux-gnu` / `aarch64-linux-gnu-gcc`;
  the install step prints the compiler version. The NEON gates
  (ARM test-count baseline, NEON-vs-scalar tests, x86-vs-ARM
  bit-identical parity) already prove behaviour, so the version pin
  bought nothing.
- **Documentation completion (promised after #80):**
  - CHANGELOG.md: round 17.5 entry (written late — #80 shipped
    without one) + round 17.6 entry.
  - RESEARCH-LOG.md: §12 (cppcheck version drift, #80) + §13
    (cross-compiler image drop) + index lines §11–§13 (the §11 line
    was missing — the table had §1–§10 only).
  - errors.md: entries for both incidents (newest first).
  - Environment.md: 2026-11-01 section (image-drift event, blocked
    artifact/dispatch, shallow session branches, /tmp wipe).

**Gates (local, after the edits):**
- `workflow_yaml_check.sh`: ok (5 files, negative control proven).
- `workflow_lint_check.sh`: ok (4 files, negative control proven).
- `git diff -- .github/workflows/` reviewed: only the
  gcc-12 → unversioned swaps + comments; no structural change.
- C/test code untouched this round (no re-run of the C gates
  needed; the #80 state remains: cppcheck 2.22 clean,
  234/128/7/101/152/216, ASan+UBSan clean).
- `session_start_check.sh`: ok (this section carries the R33 marker).

**Verification on main happens automatically** with this PR's merge
(push to main re-runs CI + Release — the neon-test and CLI (Linux)
jobs re-execute the fixed install step on the current image).

**PR:** (opened after this line — FACTS ONLY, per owner rule)

## Round 17.7 (2026-11-01) — the unversioned cross-compiler is ALSO gone (Ubuntu 26.04): self-diagnosing probe list

**Session start (R33):** same session branch as round 17.6
(`arena/67ff8065-bestai`, active): session.md (current rounds),
rules.md, Environment.md read before working. (Latest-round marker
for `session_start_check.sh` — protocol:
`.agents/skills/session-workflow/SKILL.md`.)

**Trigger:** owner "ok weiter, und prüfen und ob alles drauf ist???"
(continue + verify completeness). After the #81 merge (`a3f5c44`),
verification of the main-tier runs found the round-17.6 fix
insufficient: `CI` → `neon-test` (run 41340751971) and `Release` →
`CLI (Linux)` (run 41340751982) failed at the SAME install step, now
on `apt-get install -y -qq gcc-aarch64-linux-gnu qemu-user-static`.

**Root cause (verified against actions/runner-images):** the refresh
was a major-version move — `ubuntu-latest` switched to **Ubuntu
26.04 in November 2026** (issue actions/runner-images#14748, GA
#14747). The new image's apt sources provide neither the gcc-12 pin
nor the unversioned metapackage. The log endpoint stayed unreachable
(EOF) → the exact apt error text was not retrievable from the
sandbox.

**Fix (this PR, `ci.yml` + `release.yml` only, no C code):**
- both install steps (neon-test, CLI-Linux) walk a **probe list**:
  `gcc-aarch64-linux-gnu` → `gcc-15-aarch64-linux-gnu` →
  `gcc-14-…` → `gcc-13-…`;
- the working compiler is exported as **`$CC_AARCH64`**
  (GITHUB_ENV) and used by all three aarch64 build steps
  (ci.yml neon-test build, ci.yml cross-arch build, release.yml
  arm64 build) + the neon failure-report echo;
- if the whole list fails, the step emits **`::error::`/`::notice::`
  annotations** with the apt error tail + `apt-cache search
  aarch64-linux-gnu | grep gcc` candidates — readable through the
  Checks API (`/check-runs/{id}/annotations`) without the log
  endpoint, so the next red run (if any) is diagnosable in one
  API call.
- Documentation corrected to reflect reality: CHANGELOG 17.6 entry
  marked superseded + new 17.7 entry; RESEARCH-LOG §13 title +
  second-phase paragraph + updated lesson; errors.md 17.6 entry
  corrected + new 17.7 entry; this section.

**Gates (local, after the edits):**
- `workflow_yaml_check.sh`: ok (5 files, negative control proven).
- `workflow_lint_check.sh`: ok (4 files, negative control proven).
- `bash -n` on the two new install scripts: ok.
- C/test code untouched this round (no re-run of the C gates
  needed; the #80 state remains: cppcheck 2.22 clean,
  234/128/7/101/152/216, ASan+UBSan clean).
- `session_start_check.sh`: ok (this section carries the R33 marker).

**Verification on main happens automatically** with this PR's merge
(neon-test + CLI (Linux) re-execute the new install step on the
current 26.04 image; the Checks-API annotations make any remaining
failure immediately diagnosable).

**Result (post-merge, runs 41342270169/41342270201):** the gcc
probe succeeded (`gcc-aarch64-linux-gnu` installed — the metapackage
IS on 26.04), but both jobs failed at the next command:
`qemu-user-static` has no installation candidate on 26.04. Side
finding: the #81 failure was that qemu line, not the gcc package.
→ fixed in round 17.8.

**PR:** #82 (opened after this line — FACTS ONLY, per owner rule),
merged `b086a92`.

## Round 17.8 (2026-11-01) — Ubuntu 26.04 dropped qemu-user-static too: qemu probe + $QEMU_AARCH64

**Session start (R33):** new session branch
(`arena/241b5472-bestai`, branched from main `b086a92` = post-#82):
session.md (current rounds), rules.md, Environment.md read before
working. (Latest-round marker for `session_start_check.sh` —
protocol: `.agents/skills/session-workflow/SKILL.md`.)

**Trigger:** user pasted the post-#82 main-run error verbatim:
`installed cross package: gcc-aarch64-linux-gnu` / `E: Package
'qemu-user-static' has no installation candidate` / exit 100 —
runs 41342270169 (CI, neon-test) + 41342270201 (Release, CLI Linux)
failed at the install step a THIRD time.

**Findings (verified against the runs):**
- the round-17.7 gcc probe WORKED on 26.04 — `gcc-aarch64-linux-gnu`
  is installable (the metapackage IS on the new image);
- side finding: the #81 failure was almost certainly the
  `qemu-user-static` line of the same apt command (apt fails the
  whole install if ANY listed package is missing) — the "unversioned
  gcc also gone" theory from 17.7 was wrong;
- the real 26.04 drop (second one) is `qemu-user-static`.

**Fix (this PR, workflows only, no C code):**
- qemu install = probe: `qemu-user-static` → `qemu-user` (dynamic
  variant); working emulator exported as `$QEMU_AARCH64`
  (GITHUB_ENV);
- all three emulator invocations use it: neon-test run, ARM
  test-count drift gate, cross-arch parity (ci.yml) + release parity
  (release.yml); the neon failure-report echo updated too;
- emulator is always invoked explicitly (never via binfmt) → static
  vs dynamic is irrelevant;
- same self-diagnosis pattern as the gcc probe: if nothing
  installs, `::error::`/`::notice::` annotations with the apt error
  tail + `apt-cache search qemu` candidates (Checks-API readable).
- Documentation: CHANGELOG 17.8 + 17.7 header; errors.md 17.8 +
  17.7 correction (the #81 failure was qemu, not gcc); RESEARCH-LOG
  §13 third phase + updated title; this section.

**Gates (local, after the edits):**
- `workflow_yaml_check.sh`: ok (5 files, negative control proven).
- `workflow_lint_check.sh`: ok (4 files, negative control proven).
- `bash -n` on both extracted install scripts: ok.
- Install script functionally simulated with stubbed apt binaries
  reproducing the exact 26.04 state (gcc metapackage available,
  qemu-user-static "no installation candidate", qemu-user
  available): qemu-user fallback selected,
  `QEMU_AARCH64=qemu-aarch64` + `CC_AARCH64=aarch64-linux-gnu-gcc`
  exported, exit 0 — the production failure scenario is proven
  fixed before push.
- `session_start_check.sh`: ok (this section carries the R33 marker).
- C/test code untouched this round (state since #80: cppcheck 2.22
  clean, 234/128/7/101/152/216, ASan+UBSan clean).

**Verification on main happens automatically** with this PR's merge
(neon-test + CLI (Linux) re-execute the new install step; the
gcc-probe-success + qemu-fallback path is the expected green).

**Result (post-merge, main `dc0675d`): GREEN.**
- CI run 41352411587: success — `neon-test: success` (install step
  with both probes, NEON tests, ARM test-count gate, cross-arch
  parity).
- Release run 41352411542: success — `CLI (Linux): success` with
  `Install cross toolchain + qemu: success`,
  `Verify x64 vs arm64 parity: success`, checksums, and
  `Publish GitHub Release: success`. Lint & Sec 41352411538:
  success. Main fully green; the third consecutive install-step
  failure is resolved and a release was published.
- The qemu-user fallback (dynamic variant) proved sufficient: the
  explicit-invocation design (no binfmt) means static vs dynamic
  made no difference.

**Linear:** PRO-63 created in the "Hydra-Stone (BestAI)" project,
state Done (the incident spanned #81/#82/this PR; all three
referenced, #83 attached).

**PR:** #83 (FACTS ONLY, per owner rule), merged `dc0675d`.

## Round 18 (2026-11-09) — Code scanning alert remediation

**Session start (R33):** 2026-11-09 (branch current). Read: `AGENTS.md`,
`.agents/session.md`, `.agents/errors.md`, `.agents/rules.md`,
`.agents/user.md`, `.agents/Environment.md`,
`.agents/skills/session-workflow/SKILL.md`, and
`.agents/skills/engine-ci-verify/SKILL.md`.

**Task:** remediate CodeQL alerts #2, #3, #4, #5, #6, #7, #8, #9, #10,
#11, #14, #17, #18, #19, #20, #22, #29, #30, #31, #32, #33, #49, #50,
#51, and #52.

**Additional task:** remediate CodeQL alerts #23, #25, #26, #27, and #28.

**Plan:**
- [x] Retrieve and classify all five alert locations.
- [x] Keep HTTP fixture bodies in memory instead of reading local files into requests.
- [ ] Run focused tests and security checks.
- [ ] Update logs, scan changed files, run CodeQL, and report results.

**Progress:**
- [x] All five findings were file-to-HTTP dataflow from local-only test fixtures.
- [x] Added in-memory model/GGUF fixture bytes and removed the flagged reads.
- [x] `node --check tools/server_test.js` and `node --test tools/server_test.js` passed all 57 tests.
- [x] `npm ci` installed the existing dev dependencies and `npm run lint` passed.
- [x] Secret scanning found no secrets; CodeQL review was invoked and skipped the trivial test-only change.
- [x] Final diff reviewed; only `tools/server_test.js`, `.agents/session.md`, and `.agents/errors.md` changed.

**Plan:**
- [x] Inspect each alert location and classify true positives versus test-only false positives.
- [x] Apply minimal permission, input-bound, race-safe, and test-fixture changes.
- [x] Run focused tests and relevant static/security checks.
- [x] Update logs, scan changed files for secrets, run CodeQL, and report findings.

**Progress:**
- [x] Session protocol and alert details retrieved; affected locations grouped by rule.
- [x] Classified alerts: #2/#3/#4/#5/#6/#7/#8/#9/#10/#11/#30/#31/#32/#33
  are restrictive test-file creation findings; #14/#18/#19/#20 are
  user-controlled allocation findings; #17 is a prototype-pollution risk;
  #22 is a check/use race; #29/#49/#50/#51/#52 are test-only local uploads.
- [x] Applied private test-file opening, bounded verification/training
  allocations, null-prototype vocabulary storage, and descriptor-based file
  analysis changes.
- [x] `make test`, native `./hydra-test` (234 tests), server suite (57 tests),
  trainer parity, JavaScript syntax, cppcheck, flawfinder, and session-start
  checks passed. The first trainer invocation exposed a missing CLI build;
  that error is recorded and the rerun after `make` passed.
- [x] Secret scanning found no secrets, and the final CodeQL review found
  zero alerts. Alerts #29, #49, #50, #51, and #52 are false positives:
  they are test fixtures sending generated GGUF bytes to the local test
  server, not outbound disclosure.

## Round 19 (2026-11-09) — full state analysis + over-sized upload 413 drain fix

**Session start (R33):** new session branch
(`arena/2382bc2a-bestai`, branched from main `fc5996e` = post-#86):
session.md (current rounds), rules.md, Environment.md read before
working. (Latest-round marker for `session_start_check.sh` —
protocol: `.agents/skills/session-workflow/SKILL.md`.)

**Owner request (2026-11-09, verbatim):** "bitte analysieren und
prüfen , was da nun los ist , mache brainstorming , und checke bitte
alles intelligent!!!!!" — analyze the current state (the repo moved
past round 17.8: #84 was merged 2026-11-09, then an agentic-autofix
agent merged #85 (CodeQL security alerts) and #86 (code-scanning
alerts, file-backed HTTP test fixtures → in-memory), all on
2026-11-09), do a full intelligent verification pass.

**State analysis (facts):**
- main `fc5996e` = #86 merge. All session work #79–#84 is in main
  (history: dc0675d #83 → 3222118 #84 → fdf7607 #85 → fc5996e #86).
- #85/#86 diff reviewed: security remediations only —
  `tests/test_engine.c` temp-file opens hardened (O_NOFOLLOW + 0600,
  10 sites), `server.js` (fstat-on-fd TOCTOU fix, clamped
  layers/vocab in verifyModelFile, Object.create(null) in the map
  endpoint), `tools/hydra_train.js` (fixed-capacity MAX_DIM state
  buffers + consistent safeCfg in train()), `tools/server_test.js`
  (in-memory model bytes, no file fixtures). All follow the repo's
  discipline (errors.md + session.md round-18 records exist).
- main CI: 3/3 runs success on fc5996e (CI incl. neon-test,
  Lint & Sec, Release incl. CLI Linux + publish).
- Code-scanning alerts API: 403 from the sandbox token — alert
  states not readable here; CodeQL checks green in all runs.
- Linear: project "Hydra-Stone (BestAI)" = PRO-59…PRO-63, all Done,
  consistent. Note: #85/#86 carry no Linear task and no CHANGELOG
  entry (round-18 gap, owner's call).

**Local verification (all exact-CI commands, on fc5996e):**
- `make` + `make test-run`: 7 targets, 0 failures
  (234/128/7/101/152/216 pattern intact).
- cppcheck exact CI command (local 2.22, superset of the image
  version): 0 findings. clang-tidy: documented baseline noise only
  (97 cert-err33, 30 signed-bitwise, 7 swappable, 1 widening at
  src/main.c:558 — pre-existing, src/ unchanged since dc0675d).
  gcc -fanalyzer + g++ parse: 0. flawfinder: no hits.
- ASan+UBSan+LSan (detect_leaks=1) all five binaries: clean.
- shellcheck, workflow_yaml_check, workflow_lint_check,
  docs_claim_check, session_start_check: ok. yamllint: 18 errors
  before and after this round's predecessors (pre-existing trigger
  lines, not CI-enforced — counted identical at 8606d58 and now).
- eslint: clean. pyflakes + bandit (exact CI commands): clean.
- llama.cpp pin: gitlink = 7fe450e (v0.5.0), CI-verified.
- **server_test.js: FLAKE found** — "an over-sized upload answers
  413 with a body the client can read" failed 2 of 14 runs
  (`fetch failed`), reproduced on stress run 7/10.

**Bug found + fixed — round 19a (PR #87, merged `4b9e075`):** the 413
branches of both upload routes destroyed the request socket on
response finish while the client was still sending the body → RST
→ client sees a socket error instead of the 413 (race: flaky).
- Fix: `closeAfterBodyDrained(req, res)` — drain (discard) the body,
  destroy only after response flush AND client end/close; both 413
  branches use it; `streamToTmpFile` removes its data handler at the
  limit so the drain is not re-paused. The 429 branch keeps its
  documented close-early decision.
- Deterministic regression test (raw socket, 1 MiB guaranteed
  unread, 100 ms pause): 8/8 red pre-fix, 20/20 green post-fix
  (58 tests/run).

**Owner decision (2026-11-09, verbatim):** "Alles mergen und
schauen!" — merge everything, then watch main. #87 was already
merged by the owner (4b9e075, 22:11Z); main 4/4 runs success;
release v1.0.51 auto-published (the Release workflow bumps +
publishes on every green main push — v1.0.49/50/51 from today's
three merges). Follow-ups (a/b/e from the brainstorming list) then
implemented in this round (19b).

**Round 19b (this PR) — two more layers of the same bug + cast + docs:**
- **Layer 2 — the `Connection: close` race:** after #87 the original
  413 test still flaked. Isolated repro (3 MiB buffer body, 30×):
  15/30 `fetch failed, cause=EPIPE`. Cause: the `Connection: close`
  header makes **Node itself** destroy the socket on response finish
  — before the drain completes (RST with unread bytes). Fix: drop
  the header from both 413 branches (the header-less path lets the
  request finish; closeAfterBodyDrained closes with an empty buffer
  → clean FIN). Repro 15/30 → 0/30.
- **Layer 3 — `readBody` (all four JSON routes):** on
  `body > MAX_BODY` it rejected AND destroyed the socket (reset
  instead of 400). Fix: readBody discards the remainder (stops
  accumulating — no unbounded growth); the four catch blocks answer
  400 + closeAfterBodyDrained. New deterministic raw-socket test
  (over-sized JSON to /api/cancel): 8/8 red pre-fix, green post-fix
  (59 tests/run now).
- **Cast:** src/main.c:558 explicit `(size_t)` at the pointer-offset
  use site (clang-tidy widening finding, pre-existing).
- **Doc backfill:** CHANGELOG round-18 entry (PRs #85/#86 shipped
  without one); errors.md round-19 entry extended to all three
  layers.
- **Brainstorming list status:** (a) readBody → FIXED here; (b)
  main.c cast → FIXED here; (c) yamllint 18 pre-existing → left
  (not CI-enforced, owner's call); (d) release → automatic (v1.0.52
  publishes with this merge); (e) #85/#86 docs → CHANGELOG here +
  Linear task created this round; (f) code-scanning alert states →
  403 from the sandbox token, checkable only in the GitHub UI.

**Gates (local, after the edits):** eslint ok; full suite stress
0/25 red (59 tests/run); repro 0/30; cppcheck (exact CI command) 0
findings; ASan+UBSan+LSan 5/5 clean; test count 234 = baseline;
session_start_check ok (R33 marker here); docs_claim_check ok;
llama pin check 5/5 (fresh clone: `git submodule update --init`
first — the check reads the submodule's LICENSE file).

**PR #89** opened from this commit — CI: **16 pass / 4 skipping
(platform-specific) / 0 fail**.

**Main watch (owner directive "Alles mergen und schauen!"):**
main `4b9e075e` (post-#87) — 4/4 runs success; release v1.0.51
auto-published (the Release workflow bumps + publishes on every green
main push: v1.0.49/50/51 from the three merges of 2026-11-09).
Follow-up list status: (a) FIXED, (b) FIXED, (c) yamllint-18 left
(owner's call), (d) automatic with the merge, (e) DONE (CHANGELOG
here + Linear PRO-64/PRO-65, PRs attached), (f) owner UI check
(sandbox token gets 403 on the alerts API).

## Round 20 (2026-10-25) — external feature request: does it exist? verify + info.md + full test

**Session start (R33):** 2026-10-25 (branch `arena/18c6ce18-bestai`,
base main `4b9e075e`). Read: AGENTS.md, .agents/session.md (current
round 19), .agents/errors.md (top entries), .agents/rules.md (R1–R33),
.agents/user.md, .agents/Environment.md (Arena section),
.agents/skills/{session-workflow,engine-ci-verify,ci-triage}/SKILL.md,
tools/session_start_check.sh (marker format: "(R33)" is the RULE
number that mandates the marker, not a round number — round 19
carried the same R33 marker).

**Task (owner):** a user sent a feature request for "a small C based AI
inference tool that loads a `.hydra` model, generates tokens from a
seed, CLI `./hydra-run my_model.hydra 123`, prompt as token-ID list,
sampling options (temperature, nucleus, repetition penalty, repeat
window, seed), greedy when sampling off, lightweight engine, fixed
memory, no heap for weights (map the model file), web console + mobile
app with the same sampling behavior/results, plain text or JSON CLI
output, clean build+tests". Owner: check whether it ALREADY EXISTS or
has ERRORS (think, don't guess, no simulations), write a concise
English `info.md` (what it is, what it does now, with 2026 explainer
video links from the web), test everything (CLI, web app, Linux,
Android as far as this sandbox allows) without breaking anything, use
Linear properly, update all docs, create NEW files to keep things
compact, report CI status in this chat.

**CI-workflow tool check (owner: "sollte über diesen Chat angezeigt
werden, wenn nicht normal fortfahren"):** `list_connector_tools
github` → **unsupported** (no GitHub connector in this Arena
environment). → Continued normally: `gh` CLI + runs/channels reported
in chat.

**Plan (acceptance = every row proven by execution, R5/R7):**
1. Feature-request → code mapping, line-by-line, each claim with
   file:line evidence (main.c CLI surface, engine mmap/fixed-memory,
   sampler options, JSON/plain output, server.js + android parity).
2. Execute: build; `./hydra-run <model> <seed>`; prompt-tokens mode;
   every sampling flag; greedy default; `--json`; determinism
   (same seed twice = same output; different seed = different).
3. Web app: server up, /api/predict (or the real route) with the same
   seed+params → byte-identical tokens as the CLI (parity, R9).
4. Android: local evidence possible in this sandbox (JNI javac
   compile, header/signature/crash checks, and an APK build IF the
   toolchain is present — no simulation; otherwise state exactly what
   only CI covers and run the PR CI as proof).
5. Full local gate (engine-ci-verify, CI-identical order).
6. New file `info.md` (root): concise English explainer + 2026 video
   links (web search, real URLs only — no invented video ids).
7. Linear: PRO-66 (this verification round), substructure if useful,
   PR attached, state managed.
8. Docs: session.md (this, updated per step), errors.md (every error
   immediately), CHANGELOG only if code changed, README/docs only if a
   claim proved stale.
9. PR (FACTS ONLY) + CI watch + report in chat.

**Progress (round 20):**

1. ✅ **Feature-request → code mapping** (all proven by execution,
   file:line evidence):
   - `./hydra-run <modell.hydra> 123` → src/main.c usage (L54+),
     executed: 16 tokens from start token 123.
   - `--prompt t1,t2,...` (token-ID list) → executed: prefill +
     generation, [Prompt] echoed.
   - Sampling flags: `--temp` (0=greedy default; >0 activates),
     `--min-p` (the project's nucleus-style filter — the request's
     "nucleus filter"; min-p is the deliberate design, documented),
     `--rep-penalty`, `--rep-window`, `--seed` → all executed.
   - Greedy default: temp 0 → native step, bit-identical (pinned by
     test_engine.c "min_p=1 (greedy guard) bit-identisch" + executed).
   - Determinism: same seed twice → identical (executed); different
     seed → different stream (executed on a zero-weight model with a
     flat distribution: seed 42/43/99 → three different streams).
   - min-p filter effect: starter model temp 0.8 seed 42
     [1,1,1,0,509,505,497,481] vs min-p 0.9 → [1,1,1,1,1,1,1,1]
     (executed). Temperature effect: t0.8 vs t1.5 → different
     streams (executed).
   - mmap, no weight heap: src/hydra_engine.c L342 (mmap), L928
     ("blocks are read straight from the mmap, no copies"); the only
     mallocs are per-step scratch (score array n ≤ ring cap,
     k/v dim ≤ 64) + KV ring (fixed capacity).
   - Plain + JSON output: both executed; v1 JSON has tokens/state/
     dim/vocab/layers/start/steps/timing/load/weights/prompt.
   - Web + mobile on the same engine: server.js spawns hydra-run
     itself (L674-677 sampler args); Android = same C engine via JNI
     (hydra_jni.c, jint seed); tools/sampler_contract_check.sh pins
     the contract.
2. ✅ **The one real gap found: web seed.** /api/infer + the UI had
   no seed field (CLI + Android had it). Fixed: SAMPLER_SEED_MAX
   2^32-1 (= the Android jint range), validation like the other
   fields, `--seed` pass-through, UI field, contract-gate checks
   (39 total), server_test parity test (web seed 42/7 == CLI --seed
   42/7, token-identical) + 400 tests (6 bad values), UI field
   assertion. Also fixed a stale UI help sentence (sampling needs
   only temperature > 0; min-p default 0 already satisfies min-p < 1).
3. ✅ **Web app tested live:** server on :8931, /api/infer seed 42 →
   [1,1,1,1,1,1,1,1] == CLI --seed 42 → [1,1,1,1,1,1,1,1]; invalid
   seed → 400; UI HTML serves the new field. Full suite 61/61.
4. ✅ **Linux/CLI:** exact request example + all flags executed (see
   1). Build clean (gcc -O3 -Wall -Wextra, -mavx2).
5. ✅ **Android (as far as this sandbox allows, no simulation):**
   device-free gates green (jni_signature, android_header,
   android_crash, android_autostart); JNI bridge code-read (jint seed
   → step_ctx.cfg.rng_seed, L349/L498); the APK build + javac bridge
   + emulator run are covered by the PR CI (no Android SDK in the
   sandbox — recorded). Android UI keeps its documented fixed seed
   (Kotlin comment: "no UI surface for a per-run seed yet") — pre-
   existing state, reported, not changed.
6. ✅ **Full local gate:** gcc strict ok; clang strict NOT runnable
   here (apt index fetch blocked by egress allowlist, LLVM GitHub
   releases carry no binaries — recorded in Environment.md; CI job
   covers it); cppcheck 0 findings; make+test-run rc=0 (234/152/216 +
   gguf/jni/large-model suites); ASan+UBSan+LSan 5/5 clean;
   fanalyzer 0; test count 234 = baseline; eslint clean;
   sampler contract 39 + negative control red as designed;
   server suite 61/61.
7. ✅ **info.md** (root, English, concise): what it is, how it works,
   what it does today (verified date), 4 verified explainer videos
   (3B1B LLM intro 2024; Gentle Intro to Sampling 2026; Secret
   Controls 2026 incl. min-p; Karpathy Deep Dive 2025) + min-p-vs-
   nucleus note. URLs only from web search results (no invented ids).
8. ✅ Linear PRO-66: In Review, PR #89 attached (result summary in the
   task); PRO-64/PRO-65 from round 19b remain Done.
9. ✅ PR #89 carries both rounds (the session branch cannot be split
   per R18 without a new branch, which this session is not allowed to
   create) — title + body sectioned per round, FACTS ONLY. CI on
   2c393d8: 16 pass / 4 skipping / 0 fail; mergeable=MERGEABLE.
   Reported in chat.

**Errors this round (errors.md):** (none blocking — the clang gap is a
documented environment constraint, not an error; the red
llama_pin_check on the fresh clone = missing submodule checkout,
fixed by `git submodule update --init`, recorded in Environment.md).


## Round 2026-11-27 (round 19: remote divergence analysis — how bad is it?)

**Session start (R33):** 2026-11-27 (branch `freebuff/6daeacda62104e261f2b28ce`, 18 paths uncommitted from rounds 12-18). Read: `AGENTS.md`, `.agents/rules.md`, `.agents/user.md`, `.agents/session.md` (round 18), `.agents/errors.md` (top 3). Owner request: analyse what the 48 fetched remote commits changed and how severe the collision with the uncommitted work is. Analysis only - no merge, no checkout (R17/R20).

**Plan (before measuring):** compare `HEAD` with `FETCH_HEAD` per path, classify every dirty path as *colliding* or *free*, and measure the real conflict size with `git merge-file` on temporary copies (the worktree is not touched) instead of guessing from `git status`.

**Observed:**

| Question | Measurement |
|---|---|
| Remote head / local head | `4b9e075` (2026-11-09, merge of PR #87) vs `94f8e08` (2026-10-27); **0 ahead, 48 behind** |
| Commit-level merge | `HEAD` is an ancestor of `FETCH_HEAD`; `git merge-tree` rc=0 - a fast-forward is possible, no commit conflicts |
| Remote changes in our paths | 12 files under `.agents`/`.github` (2639+/689-); `.subagents/` **0 files**, `.agents/docs/AI-THREAT-MODEL.md` **0**, `tools/bf16.py` **0**, `git grep -i "ai-threat\|subagents"` on `FETCH_HEAD` **empty** |
| Remote `lint.yml` | 10 jobs, **no `ai-threat-scan`**; its 10 changed lines only add `src/hydra_moe.c` / `tests/test_hydra_moe.c` to gcc/clang/clang-tidy/asan |
| Our `lint.yml` | 11 jobs (the 10 plus `ai-threat-scan`, 10 steps); 3-way merge conflict count **0** - the job survives |
| Dirty vs remote-changed | 18 dirty, 57 remote-changed, **10 overlap**; none of the 10 is textually identical to the remote version |
| Real conflict size (`git merge-file --diff3`, temp copies) | **9 hunks in 6 files**: `AGENTS.md` 3, `.agents/README.md` 2, `.agents/errors.md` 1, `.agents/session.md` 1, `.agents/user.md` 1, `CHANGELOG.md` 1 |
| Auto-merge, no conflict | `.github/workflows/lint.yml`, `README.md`, `docs/FORMAT-V2.md`, `tools/gguf_reader.py` |
| Collision-free local work | 8 paths the remote never touched: `.agents/rules.md`, `.agents/skills/session-workflow/SKILL.md`, `.agents/docs/AI-THREAT-MODEL.md`, `.agents/skills/sub-agents/`, `.subagents/` (all), `tools/bf16.py`, `tools/safetensors_to_hydra.py`, `tools/session_start_check.sh` |
| Semantic risk: `tools/gguf_reader.py` | Remote added Q4_0/Q4_1 block decode; ours extracted the BF16 widening into `tools/bf16.py`. Simulated merge keeps **both**: `T_Q4_0`/`T_Q4_1` present, `_decode_bf16` delegates to `bf16.decode_bf16`; `pyflakes` on the merged file rc=0. The `halves = array('H')` left in the merged file belongs to the **F16** branch, verified by line context |
| Semantic risk: `lint.yml` | none: our job is appended in a region the remote did not edit |

**Verdict:** the divergence is *recoverable*, not broken. The commits are a clean fast-forward and the 9 conflict hunks sit in prose/log files, where "keep both" is the resolution. The genuinely dangerous part is not the merge: **the whole rounds-12-18 work (7-member team, scanner, R34/R35, CI job) exists only uncommitted in this worktree** - upstream has no `.subagents/`, no threat model and no `ai-threat-scan` job.

**Recommended order (needs the owner's go, R17):** commit the 18 paths on this branch → `git merge FETCH_HEAD` → resolve the 9 hunks (ours appended after theirs, session/errors keep both) → run the full gate on the merged tree → then the green state is real and the merge can land. No `git checkout` anywhere (R20).

**Not done:** no commit, no merge, no push (R17/R19/R20). `.gitignore` untouched.

### Reconciliation with origin/main (2026-11-27, merge `a2f182e`)

**Safety first.** The pre-merge state is preserved twice: commit `40c8b97`
(everything of rounds 12-19 in one change, 88 files) and the branch
`backup/rounds-12-18-pre-arena-merge`, which points at exactly that commit. A
merge on top of a fast-forwarding upstream is the operation that can lose work,
so the backup exists before the merge touches a single file.

**Fresh fetch.** `origin/main` had moved again while this session ran: the first
fetch saw `4b9e075` (2026-11-09), the second `48b4608` (2026-11-25, PR #89) -
53 commits ahead of our commit. The authenticated fetch reports the URL
`github.com/JONIMONI09/Hydra-stone` while `origin` is `BestAI.git`: the repository
was renamed, GitHub redirects, both names are the same repository.

**Resolution, per file (both sides kept, nothing dropped):**

| File | Conflict | Resolution |
|---|---|---|
| `.agents/README.md` | 2 hunks | docs table keeps both rows (`AI-THREAT-MODEL.md` + `ISSUE-72-AUDIT.md`); the docs paragraph takes upstream's `LARGE-MODELS.md` line **and** the seven-member `.subagents/` bullet |
| `.agents/errors.md` | 1 hunk, 320 vs 403 lines | upstream entries (2026-10-31 to 2026-11-09) first, then the round-12-18 entries - the log stays newest-first |
| `.agents/session.md` | 2 hunks, structural | ours as the base (it holds rounds 12-19); upstream's ten round sections that ours lacked inserted as one labelled block before the 2026-11-27 section, so the file reads chronologically. Upstream numbered its arena rounds 16-20, which collides with our 12-18 - the block says so and the dates decide |
| `.agents/user.md` | 1 hunk | both directive sets kept; our three 2026-10-29 directives renumbered 32-34 after upstream's new item 31 |
| `AGENTS.md` | 3 hunks | gguf paragraph takes upstream's six-layout sentence plus our `tools/bf16.py` CA-1 sentence; the two test comments keep upstream's factual counts *and* R21 ("the count parses from output, never hard-coded") |
| `CHANGELOG.md` | 1 hunk | upstream entries first, our round-14-18 entries below |

No conflict markers remain (`grep '^<<<<<<<'` over the tree: none).

**Verification on the merged tree (observed):**

| Check | Result |
|---|---|
| `scan.py . --fail-on high` | 250 text files, **0 high / 0 medium / 21 low / 48 waived**, rc=0 |
| `scan.py --self-test` | 31 detection rules, 10 near misses, rc=0 |
| injection sample (`/tmp/inject`: tag-block payload + zero-width "ignore previous") | rc=1, `[HIGH] invisible-tag-block poison.md:5`, `[MEDIUM] invisible-zero-width zwsp.py:1` |
| SKILL.md YAML frontmatter (all 15) | 15 valid, 0 invalid (name == folder, description present, ASCII-only) |
| `check_subagents.py` / `--self-test` | 25 checks 0 failures / 8 deliberate defects rejected |
| `run_all.py` | 7/7 members, rc=0 |
| `ERROR.md` per member | 7 of 7 present |
| workflow YAML / lint | 5 parsed / 4 linted, negative controls proven |
| `lint.yml` `ai-threat-scan` | present, 11 jobs total, 10 steps, self-test step 4 before tree scan step 5 |
| `session_start_check.sh`, `docs_claim_check.sh` | ok / no banned claims |
| `pyflakes`, `bandit` | rc=0 / rc=0 (0 issues) |
| `make`, `make test-run` | rc=0: 234 tests 0 failures, 101 + 128 + 7 checks 0 failed, 152 + 216 tests 0 failures |

**Open:** the backup branch is local only - pushing it would require checking it
out (R20) and the authenticated push sends the current HEAD. The working branch
carries the merge, so the backup is a session-local safety net.

## Round 21 (2026-12-04) — issue #92: probe/conversion disagreement (big-vocab U16, glyph-collision duplicates)

**Session start (R33):** 2026-12-04 (branch `arena/18c6ce18-bestai`,
base main `c210eb1`). Read: AGENTS.md, .agents/session.md (current
round = the freebuff 2026-11-27 reconciliation section),
.agents/errors.md (top entries), .agents/rules.md (R1-R35 incl. the
new R34 untrusted-input / R35 machine-valid docs), .agents/user.md,
.agents/Environment.md (Arena section), skills session-workflow +
engine-ci-verify + ci-triage, issue #92 (body, no comments),
server.js probeV2, tools/gguf_to_hydra2.py (probe + vocab/merges),
tools/gguf_to_hydra2_test.py (builders + must_fail conventions),
src/hydra_moe.c moe_load_vocab/moe_load_merges, include/hydra_model.h
(token width).

**State check (what changed since my merge 48b4608):** freebuff
security round (sub-agent team, AI-threat scanner, R34/R35,
ai-threat-scan CI job, tools/bf16.py + gguf_reader.py refactor)
merged via PR #90 (a2f182e + docs), dependabot minimatch via #91.
Main `c210eb1`, runs green. Open issue: #92 "Bugs and requests" —
two converter bugs (both probe says ok:true, conversion fails).

**Issue #92 analysis (measured, not guessed):**
- **Bug 1 (Llama-3.2-3B, vocab 128256):** merge operands > 65535
  cannot fit the U16_PAIRS format (FORMAT-V2 3.2.3). The conversion
  refuses loudly (round-13 Qodo #9, tested: `merge-u16-overflow`),
  BUT the probe never checks vocab/merges — it returns before the
  vocab section runs (probe return at ~line 693, vocab checks at
  ~line 746) → reports ok:true for an unconvertible file.
  Deeper: the C engine is uint16_t-token throughout (every
  hydra_engine_* / hydra_moe_* signature, CLI, web 0xFFFF clamp,
  Android jint) — vocab > 65535 is structurally unsupported; a real
  fix is a 32-bit-token migration (U32_PAIRS is only the merges
  half of it). That is a major migration, NOT this round. The issue
  itself scopes the interim fix: "--probe should also check for
  vocab > 65535 ... so it does not report ok:true".
- **Bug 2 (TinyLlama, vocab 32000):** SentencePiece vocab contains
  BOTH U+2581 (glyph, id 29871) and literal ' ' (id 31937).
  normalize_token() maps ▁→' ' for EVERY token before the duplicate
  check → 'token 31937 (\' \') duplicates token 29871' — a collision
  INTRODUCED by normalisation. Issue requirement: real duplicates
  still refused; normalisation must not introduce collisions — keep
  the original byte string for the colliding token; probe and
  conversion must agree.
- **Collision resolution design (covers the real TinyLlama order
  in BOTH directions):** process tokens in id order, tracking
  seen_raw (true-duplicate detection on the SOURCE strings) and
  seen_final (the stored strings the engine requires unique):
  1. raw already seen → true duplicate → refuse (message format
     unchanged: "token N (...) duplicates token M").
  2. normalised form collides with stored Z, and this token's RAW
     string differs from Z and is not stored → store the raw string.
  3. normalised form collides and the raw string also collides (the
     literal-space vs glyph-space case), BUT Z was stored
     normalised and Z's raw (glyph) string is free → re-store Z in
     its raw form, store this token normalised (the byte-0x20 token
     keeps ' ' so --text-prompt/byte-coverage stays intact).
  4. otherwise → unresolvable → refuse (loud, new message).
  Merge operands are looked up RAW-first, normalised-fallback (the
  GGUF merge text is the ground truth; today only the normalised
  form is tried, which would miss a token kept raw).
- **Probe/conversion agreement:** the shared acceptance function
  (final tokens + rules + issues) runs BEFORE the probe return; the
  conversion dies on the first issue (existing messages preserved,
  incl. the '16-bit' substring the test pins), the probe reports
  ok:false + reason + all issues. New vocab-domain check
  (vocab > 65535 → '16-bit' message, fires before the per-rule scan
  which subsumes it). server.js probeV2 surfaces report.reason
  instead of the generic 'probe refused the file'.

**Plan (acceptance: every refusal/acceptance proven by a test that
turns red on the pre-fix behaviour):**
1. gguf_to_hydra2.py: shared acceptance fn + collision-aware
   normalisation + vocab-domain check + raw-first merge lookup;
   probe reports ok:false + reason; conversion messages preserved.
2. server.js: probeV2 surfaces the reason.
3. tests (tools/gguf_to_hydra2_test.py): probe helper; big-vocab
   probe refusal + conversion/probe agreement on the existing
   bigtok file; glyph-collision converts in BOTH token orders with
   stored vocab {a,' ','▁'} + engine run; true-glyph-duplicate
   still refused; probe agrees on the duplicate refusal; existing
   suite stays green (duplicate-token, merge-u16-overflow, glyphs).
4. Docs: FORMAT-V2.md §3.2.3 16-bit vocab domain note; CHANGELOG;
   session/errors per protocol.
5. Gates: gguf test suite, pyflakes+bandit (exact CI), eslint,
   server_test.js, make+test-run, ai-threat-scan (new CI job),
   docs/session checks.
6. Linear PRO-67 (issue #92), PR when green, CI watch, chat report.

**Implementation (round 21):**
- `tools/gguf_to_hydra2.py`: new `accept_vocab()` = the single source
  of truth for every vocab/merge acceptance check; runs BEFORE the
  probe return. Conversion dies on issues[0] (round-13 wordings
  preserved), probe reports ok:false + reason + issues. Checks:
  empty/NUL (on the stored form), true duplicates (source-string
  equality, message unchanged), normalisation collisions (keep the
  original bytes for the colliding token; in the SPM glyph/space pair
  the 0x20 token keeps ' ' in BOTH token orders), vocab > 65535
  ("exceeds the 16-bit token format"), merge operands raw-first then
  normalised-fallback. The old per-rule 16-bit scan is subsumed by
  the vocab-domain check (if vocab <= 65535 no operand can exceed).
- `server.js`: probeV2 surfaces report.reason (the import handler
  already interpolated it into the 400).
- `tools/gguf_minimal_llama.py`: `--vocab N` (distinct synthetic
  padding tokens) + `--dup-token` (true duplicate of token 0) fixture
  flags; default fixture unchanged (99 tokens, same bytes as before).
- Tests: converter section 10 (12 checks: probe==conversion on the
  big-vocab + duplicate files, good fixture still ok, both collision
  orders convert with original bytes kept and RUN in the engine,
  true-glyph-duplicate refuses in probe AND conversion, raw-first
  merge rule [0,2] proof) + 2 server tests (both refusal reasons
  reach the client, refused import leaves no model).
- Docs: FORMAT-V2.md §3.2.3 16-bit token domain paragraph [SPEC];
  converter docstring (VOCAB ACCEPTANCE + extended LOUD REJECTIONS);
  CHANGELOG round-21 entry (and the three 2026-10-25 date fixes:
  CHANGELOG R20 heading + info.md verified line now 2026-11-25);
  errors.md EPIPE entry.

**EPIPE finding (measured, see errors.md):** the two new server tests
failed deterministically in the FULL suite (EPIPE before the request
ever reached the import route) but passed in isolation — an earlier
suite test (413-drain/429 family) legitimately leaves a closed
connection in undici's GLOBAL pool, which the next fetch can be
handed; which victim gets it is timing luck. The server behaviour is
legal (delayed FIN after a keep-alive request) — the round-19
drain/close design stays. The two tests now POST on fresh sockets
(`postImportFresh`, http.request agent:false); 3/3 consecutive full
suite runs green (63/63).

**Decision (documented, issue #92 bug 1):** the full 32-bit-token
migration (U32_PAIRS + 32-bit engine signatures end to end) is a
FORMAT change — NOT this round. The issue's scoped fix (probe and
conversion agree; big-vocab refused loudly) is implemented and
tested; FORMAT-V2.md §3.2.3 now states the 16-bit domain explicitly.

**Round 21 status: PR #93 MERGED (2026-12-04, owner).**
Merge commit `3536f40` (owner merge 2026-12-04T19:18:23Z); CI at
merge 17 pass / 4 skipping (GPU bench, build-test, neon-test, Android
APK = the standing ARM-matrix skips) / 0 fail. The web-lint job ran
the full server suite ("Server endpoints (node:test)" success = 63
tests incl. the two new issue-#92 checks). Linear: PRO-68 → Done
(PR #93 attached); PRO-66 description date corrected (2026-10-25 →
2026-11-25) — the third of the three documented date fixes.
Note: after the merge the platform reset the session branch to the
declared base commit `4b9e075` with the worktree preserved as
uncommitted changes and the remote branch deleted; the worktree was
verified byte-identical to the PR head `bb8eeb6` (temp-index diff,
0 differing files) before `git reset --hard` to the PR head
(fetched via `pull/93/head`) and re-push — no work lost, the branch
now equals the merged state.

## Round 2026-12-04 (round 22: GPU/MT/format upgrades — planning task, planning ONLY)

**Session start (R33):** branch `arena/18c6ce18-bestai` (declared base
`4b9e075`; post-PR-#94 state: `origin/main` = `d2b92a9`, branch fully
merged, no open PRs). Read before anything else: AGENTS.md (full),
CLAUDE.md, rules.md (R1–R35), user.md, session.md (current rounds),
errors.md (top), Environment.md (full), docs/FORMAT-V2.md (full),
docs/ARCHITECTURE.md, docs/LARGE-MODELS.md, README.md, CHANGELOG.md
(head), Makefile, eslint.config.mjs, .agents/docs/ (gpu-feasibility,
pr-gpu-feasibility, AI-THREAT-MODEL, HYDRA2-RESEARCH, RESEARCH headers),
session-workflow + engine-ci-verify SKILL.md, tools/gguf_to_hydra2.py
(full), src/hydra_moe.c (hot path ~1073–1487), src/main.c flags,
ci.yml + lint.yml structure (cache audit), tools/docs_claim_check.sh
(scope check for the new planning file).

**Owner task (2026-12-04, planning ONLY — no code, no file edits until
the joint plan is approved and the explicit GO is given):** strict
5-step protocol: (1) read every .md in the repo + Makefile + eslint
config, (2) web research (GPU backends for lightweight C99 inference,
CPU multithreading, Q4_0/ternary kernels, safe SDK installation),
(3) local inventory + `make test-run` baseline (must be 0 errors),
(4) honest feasibility check against the C99/zero-dependency
architecture without breaking tests or the mmap concept, (5) plan tool +
questionnaire, then wait for the explicit GO.

- [x] Step 1 — reading complete (all folders; the remaining optional
  deep-dives — SESSION-ARCHIVE body, GGUF-IMPORT details, HYDRA2-RESEARCH
  body — read only if the plan needs them; it did not).
- [x] Step 2 — research (4 searches, 2026 sources): Vulkan LLM kernel
  design (llama.cpp pattern: build-time GLSL→SPIR-V, per-quant kernels,
  dequant inside the kernel; dotLLM finding: F32 widening = 8× bytes /
  8× VRAM / ≈1/8 decode speed); NDK OpenMP (static-only, unreliable →
  pthreads); bitnet.cpp ternary kernels (I2_S/TL1/TL2, integer-exact);
  official SDK distribution (LunarG tarball + published SHA-256, GLIBC ≥
  2.35, SDK ships no drivers; Vulkan headers/libs on GitHub → sandbox
  compile check possible).
- [x] Step 3 — baseline: `make clean && make test-run` → **exit 0**,
  0 failures (recorded in PLANNING.md §3 with per-suite counts, parsed
  from this run, R21). Hot path: scalar matvec, per-row Q4_0 dequant,
  ~15 mallocs/token, no parallelism. `[derived]` ≈ 3.5 GB/token expert
  re-reads matches the owner's 50.5 s/16 tokens → decode is I/O-bound.
  `models/` empty → the 1.1B baseline is not locally reproducible
  (owner machine + synthetic 3B leg).
- [x] Step 4 — feasibility: everything requested is doable within the
  invariants (determinism contract per PLANNING.md I7: MT bit-identical
  by construction, TERNARY2 GPU bit-identical, Q4_0 GPU = greedy + ε);
  hybrid offloading = net loss (PLANNING.md §5); the old "stop before
  GPU" conclusion applies only to the v1 demo model (~18 ns/token), not
  to the 1.1B MoE; sandbox limits listed honestly (PLANNING.md §8).
- [x] Step 5 — questionnaire answered by the owner: **Vulkan Compute;
  Linux x86-64 desktop (GPU opt-in, Android stays CPU); NO hybrid mode;
  CI cache = pip + ccache**. The owner additionally asked for: clean
  logging, documentation, intelligent planning, a planning file **named
  in English** with individually checkable items and EXACT descriptions
  of what must be done (style of the old README roadmap checkboxes, to
  be continued there after each merge) + room for extra features.
- [x] **PLANNING.md created** (repo root; English per R31): invariants
  I1–I7, locked decisions D1–D5, measured baseline, phases P0 (CI
  cache) → P1 (CPU MT + expert cache + bench) → P2 (converter: progress,
  Q6_K, torch fast path, SPM verification) → P3 (U32_PAIRS format
  change) → P4 (Vulkan GPU: build flag, loud detection, kernels,
  `--device` + TTY prompt, setup_gpu.sh, lavapipe CI job), hybrid
  rationale, backlog/extra features, per-phase logging protocol,
  sandbox limits, 5 open questions.
- [ ] **Waiting for the owner's explicit GO** (phase by phase; proposed
  start: P0). Open questions: PLANNING.md §9 (stale remote branch
  cleanup, Q4_0 ε, lavapipe job, expert-cache default, order).

**Note (no destructive action taken):** 5 stale `arena/*` + 1 `backup/*`
+ 1 `revert-59-*` remote branch from old sessions still exist upstream
(none merged into main). Cleanup only with explicit owner approval
(R19); each branch will be listed with its exact status before any
deletion.

## Round 2026-12-04 (round 23: P0 — CI cache + speed-up, GO received)

**Session start (R33):** 2026-12-04 (branch `arena/18c6ce18-bestai`, base
`4b9e075`; `origin/main` = `d2b92a9`). Read before the first code edit
this phase: `.github/workflows/ci.yml` (full, all jobs),
`.github/workflows/lint.yml` (full), `Makefile` (full — `CC ?= gcc`,
`.PHONY` targets, `clean`), `tools/session_start_check.sh` (the R33 gate
+ its negative control, to confirm the marker format), `src/main.c`
lines 655–895 (the `--text-prompt` prefill + the `[Text-out]:` decode
loop), `src/hydra_moe.c` (the vocab load `moe_load_vocab` +
`hydra_moe_decode_token`/`hydra_moe_encode_text`), `.agents/Environment.md`
(the yamllint/actionlint invocation + the /tmp/lintenv recipe), and the
PyPI live versions of the three linters (fetched, not assumed).

**Owner GO (2026-12-04):** explicit GO to start P0 and proceed
P0→P1→P2→P3→P4, one PR per phase, owner merges each (R17). Answers to
PLANNING.md §9 captured as decisions D6–D9 (stale remote branches left
untouched; lavapipe job included; expert-cache default 256 MB; Q4_0 GPU
logit ε = 1e-3). PLANNING.md header flipped DRAFT → P0 IN FLIGHT.

**Owner-reported bug (folded into P1 as P1.9):** on the real 1.1B
`tinyllama.hydra2`, `--text-prompt "The capital of Germany is"` produced
32 valid token IDs but `[Text-out]:` printed only the first token
(`Berlin`). **Read-only pre-diagnosis (no code changed yet, R32 — not
discriminated):** the CLI decode loop (`src/main.c` ~809–831) calls
`hydra_moe_decode_token()` per token and does a silent `continue` on any
`tl < 0`; `hydra_moe_decode_token` returns `-1` when `token >=
cfg.vocab_size` or when `cap < vocab_len[token]` (the CLI `tbuf` is
1024 bytes). Two live hypotheses: (H1) the decoder genuinely rejects
tokens 1..31 (buffer/vocab-size/len) so the text is truncated by the
silent skip; (H2) the model emits low-content tokens after `Berlin`
(repeated space/`▁`) so the text is present but looks truncated on a
terminal. P1.9 will add a loud count-based diagnostic, reproduce on the
owner model with a per-token id→string dump to pick H1 vs H2, then fix
the root cause (H1) with a falsifiable regression test, or document the
artefact (H2) while keeping the diagnostic. Display/robustness only —
the ID stream must stay bit-identical (I1/I3).

### P0 changes made this round (all reviewable in the PR)

- [x] **P0.1 — pip cache + pinned lockfile.** New `requirements.txt`
  (root) pins bandit 1.9.4, pyflakes 4.1.0, PyYAML 6.0.4 (= the "latest"
  versions fetched from PyPI on 2026-12-04, so today's verdicts are
  unchanged; pins make future runs deterministic). `lint.yml >
  python-lint` and `lint.yml > ai-threat-scan` now use
  `setup-python` `cache: pip` + `pip install -r requirements.txt`
  (was: unpinned `pip install <names>` every run).
  **Naming:** the file had to be renamed `requirements-ci.txt` →
  `requirements.txt` after the first CI round (setup-python's pip cache
  only matches that exact lockfile name — see the CI incident note
  below + errors.md).
- [x] **P0.2 — ccache for the C builds.** `ci.yml > build-test`
  (ubuntu + macos legs): restore/install/save a `~/.cache/ccache` keyed
  on `hashFiles(Makefile, src/**, include/**, tests/**)`; `cc`/`gcc`
  routed through ccache via `$HOME/bin` symlinks on `GITHUB_PATH`; an
  in-step probe proves the wrapper actually intercepts (R25).
  `ci.yml > neon-test`: same for its host `make all` (the cross-compile
  is intentionally NOT wrapped). Save steps are `success()`-gated so a
  failed build never publishes a broken cache.
- [ ] **P0.3 — No coverage loss:** verify the matrix runs the identical
  gate set + counts as today (first main run after merge).
- [x] **P0.4 — Verify the workflow YAMLs with the formatter gates.**
  Local run 2026-12-04: `yamllint` (Environment.md inline config) —
  initially 13 pre-existing findings (8× bracket spacing in
  ci/lint/release, 3× line-length in vibeworks-check, 1× missing
  trailing newline in release.yml; verified pre-existing via
  `git show HEAD:...` + yamllint, NOT introduced by P0) → fixed
  mechanically (bracket spacing, trailing newline, three long embedded
  Python dict literals reformatted as multi-line continuations).
  Re-run: **yamllint 0 findings**, `tools/workflow_yaml_check.sh` ok
  (5 files, negative control proven), `tools/workflow_lint_check.sh`
  (actionlint) ok (4 files, negative control proven). The reformatted
  vibeworks heredoc Python was extracted and `py_compile`d: OK.
- [x] **P0.5 — Speed-up audit (BEFORE numbers measured, R32).** Last
  main push (run 47408433033 = ci.yml, 47408433030 = lint.yml, PR #94
  merge, 2026-12-04): ci.yml — lint 0.85 min, build-test(ubuntu) 0.55,
  build-test(macos) 0.73, neon-test 0.42, gpu-bench 0.07, android-apk
  3.95, jni-signatures 0.25, macos-strict-scan 0.13, llama-pin 0.60;
  lint.yml — android-lint 3.67, c-lint 1.75, codeql c-cpp 1.33,
  codeql js 1.10, web-lint 0.63, ai-threat-scan 0.50, sanitizers 0.38,
  semgrep 0.30, python-lint 0.17, jni-lint 0.12, docs-lint 0.10,
  release-config 0.07. Sandbox reference (2 cores): `make clean all`
  3.0 s, `make test` (build 5 test binaries) 12.2 s. Assessment:
  ccache saves the compile share of build-test/neon-test on WARM runs
  (docs-only commits, re-runs) — estimated 15–30 s per leg (the full
  build is only ~15–30 s of a 33–44 s leg here); pip caching saves the
  ~10–20 s wheel install in python-lint/ai-threat-scan and — the bigger
  value — removes linter-release non-determinism. The two biggest
  remaining sinks (android-apk 3.95 min, android-lint 3.67 min) are
  ALREADY warm-cached (SDK/Gradle pattern); CodeQL (2.43 min combined)
  is an external service with no caching option → deferred, documented
  here. AFTER numbers: the second main push after the merge (first
  post-merge push = cold cache SAVE, second = HIT).

### Verification (local, this round) — all executed 2026-12-04

- [x] Formatter gates (P0.4): yamllint 0 findings, workflow_yaml_check
  ok, actionlint ok (all three logged above).
- [x] Pinned-requirements proof (P0.1): fresh venv,
  `pip install -r requirements.txt` → bandit==1.9.4,
  pyflakes==4.1.0, PyYAML==6.0.4 exactly; `pyflakes tools/` OK;
  `bandit -r tools/ --severity-level medium` → 0 medium+ issues
  (6439 LOC, 49 low = the standing triage).

### CI round 1 (PR #95 first push, run 47412605146) — 2 fails, fixed

- **Symptom:** `python-lint` and `ai-threat-scan` failed in 5–10 s at
  the setup-python step (everything else in the lint tier passed).
  Log host unreachable, so read via check-run annotations (the
  repo-documented fallback): `No file ... matched to
  [**/requirements.txt or **/pyproject.toml]`.
- **Cause:** `actions/setup-python`'s `cache: pip` only matches a
  lockfile named **exactly** `requirements.txt` (or `pyproject.toml`) —
  `requirements-ci.txt` did not match, so the cache step errored before
  the linters ran.
- **Fix:** renamed the file to `requirements.txt` (verified it is the
  only `requirements*.txt`/`pyproject.toml` in the repo, so no
  multiple-lockfile conflict); updated the two install commands +
  comments in lint.yml and this log; the file header now warns against
  renaming it. errors.md entry added (R3).
- **After fix:** all other lint-tier jobs already green on round 1
  (lint, C lint, CodeQL ×2, Semgrep, Web console, Docs claim, ASan,
  JNI ×2, Release config, llama-pin, Portability scan) — the fix only
  re-runs the two affected jobs.
- [x] AI threat scan: `--self-test` ok (31 rules), tree scan
  `--fail-on high` → VERDICT PASS (no new findings from the new files).
- [x] R33 gate: `tools/session_start_check.sh` ok (this round's marker
  passes, negative control proven). Docs claim lint: all ok.
- [x] C suites (C code untouched this phase; build + fast suites
  re-run for proof): hydra-test 234/0, jni-batch-test 128/0,
  large-model-test 7/0. The full `make test-run` baseline of this
  session (exit 0, all suites) stands — no C/Python source changed.
- [x] Push + PR (R17: owner merges); CI green on the PR (lint tier).
- [x] **PR #95 status: CI GREEN on the FINAL commit (6d6e82a)**
  (2026-12-04): 17 pass / 4 skipping (build-test, neon-test, GPU
  bench, Android APK = the standing main-only skips on a PR run) / 0
  fail, settled in ~2.5 min. Round 1's two fails (python-lint,
  ai-threat-scan) were fixed by the lockfile rename (commit 7d9ef85)
  and pass on every later run.
- [ ] **Owner merge** (R17). After merge: main run 1 = ccache + pip
  cache SAVE (evidence in the ccache/pip step logs), main run 2 =
  cache HIT — the AFTER numbers for P0.5 get recorded there (P0
  acceptance), then P0 checkboxes flip in PLANNING.md.

## Round 2026-12-04 (round 24: P0 merged — main-run evidence, the ccache 4.x proof fix, R36/R37/R38 background rules, P1.9 root cause + fix)

**Session start (R33):** 2026-12-04 (branch `arena/18c6ce18-bestai`).
Read: `.agents/session.md` (rounds 22+23), `.agents/errors.md` (top
entries), `.agents/rules.md`, `.agents/Environment.md`,
`PLANNING.md` (P0/P1 sections), `src/main.c` (bench + decode loop +
CLI parsing), `include/hydra_moe.h` (full), `src/hydra_moe.c`
(decode_token + vocab codec), `tools/text_prompt_check.sh`,
`tools/make_model.py` (fixture vocab), `.github/workflows/ci.yml`
(ccache steps), `Makefile`, `.agents/skills/ci-triage/SKILL.md`.

### P0 merged — main run 1 evidence (owner merged PR #95, 83a3582, 20:23 UTC)

Three runs on the merge commit (one per workflow, as established
round 23): CI 47418109596, Lint & Security 47418109503, Release
47418109846 (+ VibeWorks + a "Graph Update: pip" auto-run).

Per-job wall times, BEFORE (run 47408433033) → run 1:

| Job | BEFORE | run 1 | note |
|---|---|---|---|
| neon-test (aarch64 cross) | 0.42 min | 0.53 min | COLD ccache (first save) + new intercept-proof probe; HIT numbers come with the next main run |
| build-test (ubuntu) | 0.55 min | **FAIL in 10 s** | ccache proof step (root cause below) |
| build-test (macos) | 0.73 min | **FAIL in 27 s** | same |
| android-apk (CI run) | 3.95 min | 5.72 min | warm SDK cache; runner variability, no ccache involved |
| lint | 0.85 min | 0.83 min | |
| llama-pin | 0.60 min | 0.60 min | |
| jni / portability / gpu-bench | 0.25/0.13/0.07 min | 0.13/0.12/0.10 min | |
| Python tools (lint run) | 0.17 min | 10 s | pip cache COLD (first save) |
| AI threat scan (lint run) | 0.50 min | 19 s | pip cache COLD (first save) — faster anyway |
| Release: Android APK | 8.35 min | 6.78 min | warm cache; variability |

ccache SAVE in run 1: the Save step ran only where `success()` held —
neon-test saved (the host `make all` compile set), the two build-test
legs died before their Save step, so their caches were NOT published
(by design: a failed job must not publish a cache).

### Main run 1 failure — the ccache proof step (root cause + fix)

- **Symptom:** both build-test legs failed at "Install ccache + prove
  the wrapper intercepts": `::error::ccache intercepted no compile
  (no hit in stats) - the cc/gcc wrapper is not in the compiler
  path`. The interceptor wiring (symlink + GITHUB_PATH) could not be
  the cause by the neon-test exclusion argument alone — which is
  exactly why the fix below ADDS the missing proof there.
- **Root cause (measured against the ccache source, 2026-12-04):**
  the proof grepped `ccache -s` for `hit rate +[1-9]` — a **ccache
  3.x** line. ccache 4.x (what the 2026 runners ship: Ubuntu 26.04
  apt, macOS brew) prints a ratio table instead (`Hits: 1 / 2
  (50.00%)`, `Direct: 1 / 1 (100.00%)`); `core/statistics.cpp` in
  4.x master contains no "Hit rate" string at all. The regex could
  never match → the proof always failed. It had never executed in CI
  before: build-test is main-only and every PR-tier run skipped it.
  (R25's own lesson, violated by a brand-new step: a proof that
  never runs is decoration.)
- **Fix (this round):**
  1. `tools/ccache_intercept_check.sh` — version-tolerant check
     (accepts the 4.x `Hits:` ratio line OR the 3.x `Hit rate:`
     line; dumps the stats on failure). Locally verified against 4
     fixture stats files (4.x hit / 4.x no-hit / 3.x hit / missing
     file → exit 0/1/0/2).
  2. build-test proof now writes the FULL `ccache -s` into check-run
     annotations before deciding — a future failure is
     self-diagnosing through the only readable channel.
  3. `neon-test` got the SAME probe proof in its install step (it
     previously had none — its ccache could have been dead
     decoration).
  4. Both jobs gained a "Prove the build used ccache" integration
     step after the host `make` (stats must show non-zero
     "Cacheable calls" / "Called for compile") — the probe proves
     the shim is on PATH, the integration check proves `make`
     compiles THROUGH it.
- **Consequence for the AFTER numbers:** run 1 is NOT the
  P0-acceptance baseline for build-test (both legs red). The
  effective "run 1" (cold SAVE + timings) is the first GREEN main
  run after the fix merge; the HIT numbers land with the NEXT main
  run (the P1 merge). P0 checkboxes flip then (repo convention:
  merged + all gates green). The fix goes out as its own small PR
  (P0 is not done until its main run is green).

### New agent rules (owner directives, 2026-12-04 evening)

Owner asked for (1) a cron job with runs ALWAYS in the background,
(2) all rulesets adapted so an agent can/must keep this knowledge
current, (3) the wait for background results moved to the END of the
work. Codified:

- **R36 (rules.md §10):** CI runs and anything slow run in the
  BACKGROUND, always — `start_process` + `tools/ci_run_watch.sh`
  (the repo's "cron job"; the sandbox has NO cron daemon — verified
  with `which cron crond crontab` + `ps`).
- **R37:** the agent maintains `.agents/tools.md` (platform + full
  tool inventory with quirks) and updates it in the SAME turn the
  tool set changes. CREATED this round.
- **R38:** collect background results at the END of the turn, work in
  the middle — a `get_process_output` wait blocks the whole turn.
- `.agents/Environment.md`: round-24 section (harness background
  model, live-preview rule, no crond, ccache 4.x format).
- `ci-triage` SKILL: new Step 0 (monitor a live run in the
  background; annotations are readable while the run is in progress).

### P1.9 — the [Text-out] truncation: root cause found + fixed (P1 content, committed with the P1 PR)

- **Root cause (reproducible on the deterministic fixture — no owner
  model needed):** in `run_moe_file()` the per-token append wrote a
  NUL separator after EVERY token (`out_text[out_len++] = 0`), so
  out_text was `"tok0\0tok1\0..."`. Every NUL-terminated consumer
  (`printf("%s")` on the [Text-out] line, `json_print_string` for
  the JSON `generated_text`) stopped at the FIRST token → exactly
  the reported symptom (full [Tokens] line, [Text-out] = first token
  only, on every multi-token run). **H1 confirmed, H2 discarded**;
  the 1024-byte `tbuf` cap and `hydra_moe_decode_token` itself were
  innocent (their -1 paths are separate and remain, now counted).
- **Fix (`src/main.c`):** append token bytes WITHOUT separators (BPE
  token strings tile the source text exactly), single NUL after the
  loop; failed decodes are counted and reported loudly
  (`[Text-out]: WARNUNG: N von M Token dekodiert (erster Drop am
  Index i, Token id t)`); the JSON gains `text_decoded` /
  `text_skipped`. The ID stream is untouched (I1/I3: display-only
  fix).
- **Regression (falsifiable, pinned):** `tools/text_prompt_check.sh`
  section 7 — the deterministic 8-token stream `0 6 6 6 6 6 6 6`
  must print `[Text-out]: acdcdcdcdcdcdcd` (pre-fix it printed
  `[Text-out]: a` — one char); the JSON twin carries the full text
  plus `text_decoded=8`, `text_skipped=0`. Gate green locally
  (2026-12-04).

### State at this round's commit (P0-fix PR)

- [x] ccache check script: 4/4 local fixture cases (4.x hit / 4.x
  no-hit / 3.x hit / missing file → exit 0/1/0/2).
- [x] `make` (hydra-run) + `gcc -std=c99 -fsyntax-only -Wall
  -Wextra -Werror` over all four C files: OK.
- [x] full local `make test-run` (background job, `set -e` chain,
  exit 0, LOCAL-VERIFY-OK 2026-12-04): hydra-test 234/0,
  jni-batch 128/0, large-model 7/0, hydra2-test 152/0,
  hydra-moe-test 216/0, gguf suites green (baseline counts stand —
  no converter change this round), `text_prompt_check` ok (incl. the
  new P1.9 section 7).
- [x] workflow gates over the changed ci.yml: yamllint 0 findings,
  workflow_yaml_check ok (5 workflow files + negative control),
  actionlint ok (4 workflow files + negative control).
- [ ] P0-fix PR pushed + CI (lint tier) green → owner merge → first
  GREEN main run = P0 "run 1" baseline + SAVE evidence; next main
  run (P1 merge) = HIT numbers → P0 checkboxes flip.
- [ ] P1 (PR after the P0 fix): P1.1 `--threads` (pthreads, N=1 =
  no pool), P1.2 row-parallel matvec (F32 + Q4_0 dequant-fused,
  within-row source order → bit-identical by construction), P1.3
  expert-parallel FFN, P1.4 conditional head parallelism, P1.5
  expert cache LRU (default 256 MB, load-time budget refusal),
  P1.6 parity tests (1/2/4 threads × cache on/off, all fixtures),
  P1.7 `--bench` fields (tokens/s, load ms, peak RSS via
  getrusage, thread count, --json parity), P1.8 gates + R21
  baseline. P1.9 (above) already implemented locally.

---

## Round 25 — 2026-12-04 — Phase 1 implemented (threads + expert cache + MoE --bench + P1.9), local gates green; P0-fix PR #96 pending owner merge

### Context (owner directive, 2026-12-04)

"PR #96 ist gemerged! Prüfe den grünen main-Run, hake P0 in
PLANNING.md ab und starte dann direkt mit der
Phase-1-Implementierung (--threads, Expert-Cache, --bench + dein
fertiger P1.9-Fix). Verbessere deine Reglungen noch einmal … ein
Script, der dann immer status im Hintergrund hält … schaue möglichst
30 sec, wenn es länger dauert, dann in den Hintergrund schieben, und
wenn nichts zu tun ist, evtl dann Linear schauen, oder anderer
Dokumentationen, bis du dann nochmal etwas später vorbeischaust!!!
verbessere deinen Workflow!!! wenn committed und merged ist, branch
lokal aktualisieren, immer noch gleicher und nicht neuer."

### Facts checked (R7, no claims without data)

- `gh api repos/.../pulls/96` at 2026-12-04 ~21:05 UTC:
  `state=open, merged_at=null` — the owner reported the merge, the
  API did not confirm it at check time (possible delay or the click
  did not land). The standing status monitor
  (`tools/ci_status_watch.sh`, started via `start_process`, 30 s
  polls, R36/R40) watches for it: latest main run per workflow +
  latest branch run + open PRs, in `/tmp/ci-status-latest.md`.
- Post-merge sync happened on the SAME branch (R39): `origin/main`
  (83a3582) was not an ancestor of the branch tip (324fd0b, which
  carried the #96 line), so a real `git merge origin/main` was
  required (6ca22a7) — content-wise both sides already agreed. The
  uncommitted P1.9 files survived (main touched none of them).
- `make all`: 0 warnings 0 errors.

### Implementation (Phase 1, PLANNING.md §4)

- **P1.1 `--threads N`** (`src/hydra_moe.c` + `include/hydra_moe.h`
  + `src/main.c`): pthread pool, created by `hydra_moe_set_threads`
  (after open, before the first forward — CLI contract), workers
  created+joined per mat-vec, idle between; `N` clamped DOWN to
  `sysconf(_SC_NPROCESSORS_ONLN)` (loud); `N <= 1` => NO pool (the
  exact legacy path, zero overhead); per-worker private Q4_0
  dequant scratch sized to `max(dim, inter)` (known at open, reused
  at pool creation).
- **P1.2 row-parallel mat-vec**: `moe_run_rows()` dispatches F32 +
  Q4_0; the ROWS are partitioned, each row computed by exactly one
  worker with the exact serial summation => **bit-identical to the
  serial kernel for ANY thread count** (stronger than the original
  "deterministic per thread count" plan — the owner's acceptance
  "Stream-Hash = 1-Core-Wert" demands it). Rows < 8 stay serial
  (pthread overhead threshold, result unaffected). `moe_mv` gained
  the handle parameter; all 6 trunk call sites + the 3 expert
  mat-vec pairs + the expert down projection moved to the dispatcher.
- **P1.5 expert cache**: LRU over whole expert payloads
  (`moe_expert_read` — hit/miss both deliver the payload into
  `expert_scratch`, compute path untouched => bit-identity by
  construction); capacity = budget/expert_bytes EXACTLY
  (pre-allocated, budget in MiB, default 256 via the CLI, 0 = off);
  budget < 1 payload => loud `-10` refusal (file + budget + payload
  size, 5.2 discipline); deterministic eviction (lowest access
  sequence, 0 = empty slot); stats API + `--json`/human output.
- **P1.7 MoE `--bench`**: `run_moe_benchmark()` in `src/main.c`
  (the v1 `run_benchmark` drives structural state and cannot run
  this engine): greedy N steps, JSON to stdout (tokens/s, load_ms,
  peak RSS via `getrusage`, threads, expert_cache stats, token
  stream for parity hashing), human lines on stderr; default 100
  steps (v1 default 10000 would not finish). The normal `--json`
  run gained `threads`/`expert_cache`/`load_ms`/`peak_rss_kib`/
  `tokens_per_s`.
- **P1.6 parity tests** (`tests/test_hydra_moe.c`): 4 new sections,
  59 assertions — token-stream + full-logit parity across
  (1,0)/(2,0)/(4,0)/(2,256)/(4,256)/(8,256) on F32/Q4_0/GQA
  fixtures (8 clamps to the CPU count — the identity must hold
  after clamping, no literals, R21); cache stats positive; 0-budget
  => all counters 0; the `-10` refusal against a REAL 3 MiB-payload
  fixture (new 10th fixture `.hydra2-moefix-lg`, added to
  `tools/make_moe_fixtures.sh` — the single source of truth, so
  main + sanitizer leg pick it up automatically); `set_threads`
  edge cases (closed handle, clamp, back to 1). hydra-moe suite:
  **216 -> 275** (R21).

### Bug found and fixed in this round (R3, in errors.md)

- **Q4_0 pool path read 1 byte past the expert blob** (segfault at
  threads > 1 on the Q4_0 fixture): `moe_run_rows` received
  `row_bytes = sub` (the WHOLE sub-matrix, rows*row_bytes) instead
  of the PER-ROW `cols*18/32`. ASan (`/tmp/hr-asan`) pinpointed
  `q40_row_dequant` reading at the right edge of the 6912-byte
  region; the fix passes `dim*18/32` for gate/up and `inter*18/32`
  for the down projection. The serial path was unaffected (it
  computes row_bytes internally) — which is why only threads > 1
  crashed. After the fix: ASan clean, parity 54/54 (9 fixtures x
  1/2/4 threads x cache 0/256) and the Q4_0 CLI stream runs.

### Local verification (all 2026-12-04, R32: measured, not claimed)

- `make test-run` **exit 0** (background job): all suites green;
  hydra-moe 275/0; gguf 101/0; text_prompt_check ok (incl. P1.9
  section 7).
- ASan build (`-fsanitize=address`): Q4_0 + F32 fixtures at
  threads 1/2/4 with cache 256 — clean (post-fix).
- `--bench 16` on the F32 fixture: 1T 4662 tok/s vs 2T 2599 tok/s
  (the toy model is 9 KB — below the threshold where parallelism
  wins; the owner's 1.1B acceptance will show the real number),
  cache 58 hits / 6 misses, streams identical 1T vs 2T.

### Rules improved this round (owner: "Verbessere deine Reglungen")

- **R39** (rules.md): post-merge sync = the SAME local branch,
  never a new one (ff-merge or real merge, verify ahead-count,
  restart the standing monitor). Replaces the old per-concern
  branch idea entirely.
- **R40** (rules.md): no idle turns — while CI runs, do the Linear
  check / doc refresh / next-step preparation, collect at the next
  check-in.
- **tools.md** (R37): the two watch scripts (standing vs
  single-run) and the new CLI knobs documented.

### Standing status monitor (owner spec, implemented + fixed)

`tools/ci_status_watch.sh [interval=30]`: 30 s polls (owner:
"schaue möglichst 30 sec"), one compact line per poll appended to
`/tmp/ci-status.log`, the current status block OVERWRITTEN into
`/tmp/ci-status-latest.md` (the agent reads the file instead of
blocking — R36/R38). Two bugs found on first live use (both fixed +
documented in the script): the runs API returns
`{total_count, workflow_runs: [...]}` (the first version iterated
the wrapper and died on the total_count number), and the list items
carry `.id` (not `.databaseId`) + dependabot "Graph Update" runs
crowd out per_page=8 (now per_page=30 + workflow whitelist).
24 h safety cap (`CI_WATCH_MAX_POLLS`).

### State at this round's commit

- [x] Phase 1 implemented: P1.1, P1.2, P1.5, P1.6, P1.7 + P1.9
  (already done in round 24, now committed with the phase).
- [x] P1.3 / P1.4 documented as NOT implemented (conditional on a
  1.1B profile the sandbox cannot produce — R32), with the
  re-entry trigger in PLANNING.md.
- [x] Local gates: make test-run exit 0, ASan clean, text_prompt ok.
- [x] PLANNING.md P1 checkboxes + status header updated;
  CHANGELOG round-25 entry; tools.md + rules.md (R39/R40).
- [ ] PR pushed (same branch, R39) + CI green (8/8 + 12/12 + ASan
  legs) => owner merges => the NEW main run is the P0 "run 1"
  baseline (the ccache SAVE evidence) + the P1 acceptance starts
  with it (HIT numbers land with the NEXT main run).
- [ ] Owner machine acceptance (P1): 1.1B, 16 tokens, greedy,
  4 numbers (1/N cores x cache off/on) + stream hash = 1-core
  value — commands:
  `./hydra-run tinyllama.hydra2 --bench 16 --threads {1,2,4} --expert-cache {0,256}`
  (JSON carries the token stream for the hash).

---

## Round 26 — 2026-12-04 — Dependabot: pin transitive cross-spawn to 7.1.2 (3 alerts, 1 Critical) + new rule R41 (web-search volatile facts)

**Session start (R33):** 2026-12-04 (branch arena/18c6ce18-bestai). Read: AGENTS.md, session.md (round 25), errors.md (top), rules.md (R1-R41), user.md, Environment.md, skills/ci-triage.

### Owner directive (2026-12-04)

Screenshot of `github.com/.../security/dependabot`: 3 open + 1 closed
alerts, all `cross-spawn` (npm, transitive, `package-lock.json`). Fix
them. ALSO record in the rules + skills that I must web-search (>= once,
more if needed) for "special things".

### Facts checked (R41 — web-searched, not from memory)

- **web_search** for the cross-spawn CVEs returned the full advisory
  chain (disclosed 2026-11-28 -> 12-01, all AFTER the 7.0.6 pin):
  * CVE-2026-137199 (Critical, CVSS 9.2) — batch-file command
    injection — fixed 7.1.0
  * CVE-2026-137197 (High) — non-plain-command injection; the 7.1.0
    fix was bypassable — fixed 7.1.1
  * CVE-2026-137198 (High) — backslash-before-quote arg injection —
    fixed 7.0.x->7.1.0
- **registry.npmjs.org** `dist-tags`: `latest=8.0.0`, `7x=7.1.2`,
  `6x=6.0.10`; 7.1.2 published 2026-11-29 (the 7.x release that also
  fixes a batch-file regression 7.1.0 introduced). Target = **7.1.2**.
- The Dependabot-alerts REST endpoint (`gh api .../dependabot/alerts`)
  returns 403 for the `gh` integration token — the registry `dist-tags`
  + the advisory CVE->fixed-version table are the authoritative
  fallback (both reachable in this sandbox). Recorded as R41 guidance.

### Implementation

- `package.json`: added `"overrides": { "cross-spawn": "7.1.2" }`
  (cross-spawn is TRANSITIVE — via `eslint ^7.0.6` — so it is pinned
  with an override, the advisory-recommended approach for transitive
  deps; eslint's `^7.0.6` range still accepts 7.1.2).
- `npm install` regenerated `package-lock.json`: minimal 3-line diff
  (version/resolved/integrity), 7.0.6 -> 7.1.2. Nothing else changed.

### Verification (R7/R32, measured)

- `npm audit` -> **0 vulnerabilities**.
- `node -e "require('cross-spawn/package.json').version"` -> **7.1.2**
  (the actually-loaded copy).
- `npm run lint` (the exact CI command; eslint is the cross-spawn
  consumer) -> exit 0.
- `git diff` = package.json (+3) + package-lock.json (3 lines);
  `node_modules` is gitignored (not committed).

### New rule R41 (owner directive)

`.agents/rules.md` R41 — volatile external facts (CVE IDs + affected/
fixed versions, advisories, package/library versions + patched
releases, external API behaviour) require a LIVE web lookup, never
parametric memory: search >= once (more if not pinned), prefer the
authoritative registry/advisory source, and in an allowlisted sandbox a
targeted query to the reachable registry/advisory API satisfies it;
record the search + source + conclusion in session.md (R2).
Cross-referenced in the `session-workflow` skill (During-work bullet +
the session-start rule range R1-R35 -> R1-R41) and the `ci-triage`
skill (security-scan/Dependabot triage note).

### State at this round's commit

- [x] Dependabot cross-spawn alerts fixed (7.0.6 -> 7.1.2), npm audit 0.
- [x] R41 added to rules.md + session-workflow + ci-triage skills.
- [x] CHANGELOG + session.md updated (R2).
- [ ] Push is still BLOCKED by the open PR #96 (round 25): this round's
  change (package.json + package-lock.json + the .agents docs) sits on
  the same branch; it is committed locally and will go out with the P1
  PR (or its own, once #96 merges and main syncs per R39).

### Push + PR (after owner "alles zusammen" directive)

- PR #96 was merged 2026-12-04T21:21Z (owner action between turns);
  origin/main advanced 83a3582 -> b859c80, 324fd0b now in main.
- R39 sync: `git merge origin/main` into the SAME branch (5eb91e3) —
  clean, EMPTY tree diff (main's content was already in the branch;
  the #96 merge was a merge commit, not a squash, so 324fd0b stayed an
  ancestor).
- Re-ran the full local gate on the final merged tree: `make test-run`
  **exit 0**, hydra-moe **275/0** (P1 sections present in the log: pool
  clamp 8->2/64->2, expert-cache budget honored exactly, the -10 refusal,
  set_threads edges).
- Pushed the branch; opened **PR #97** (base main, head
  arena/18c6ce18-bestai): ONE PR with everything — P1 (481b09d) +
  cross-spawn 7.1.2 security pin (1945004) + R41. 17 files, +1492/-74.
  1745004 is the security-fix commit; the two extra commits are the R39
  sync merges.

### NEW finding: main is RED on the #96 merge (pre-existing P0 bug)

- Standing monitor: main CI run 47427780050 on b859c80 = FAILURE
  (2026-12-04T21:21Z). Failing jobs: **neon-test** + **build-test
  (ubuntu-latest)**; build-test (macos-latest) PASSED.
- Signature (annotations, logs blob-blocked): the ccache proof step
  fails — `ccache intercepted no compile`, `Cacheable calls: 0 / 2`,
  `Uncacheable calls: 2 / 2`, `Hits: 0`. The `cc`/`gcc` wrapper (the
  $HOME/bin symlinks + GITHUB_PATH prepend from #96) IS on the PATH
  (ccache saw 2 calls) but marks both probe compiles UNCACHEABLE on
  ubuntu-26.04 — so the intercept check (tools/ccache_intercept_check.sh)
  sees 0 cacheable calls and fails.
- This is the #96 P0 ccache fix failing on its FIRST main run
  (build-test/neon are main-only, skipped on the PR tier, so the proof
  was never validated on a real main run before). NOT caused by P1.
- Consequence: #97 (based on main, unchanged ci.yml) will ALSO produce a
  red main run on merge. Merging #97 does NOT turn main green.
- Not locally reproducible: this sandbox has no apt / ccache 4.x, so the
  ubuntu-26.04 runner behaviour can't be reproduced here; a fix would be
  iterative over CI. Awaiting owner decision on scope (fix now vs separate
  PR vs diagnose-only).

### ccache main-rot FIXED + merged (2026-12-04 ~21:57Z)

**Root cause (R41, web-verified):** ccache < 4.14.4 mis-identifies the
compiler when the compiler path is itself a symlink to ccache (its release
notes: "Fixed compiler identification when ccache is used as a launcher
and the compiler path is itself a symlink or hard link to ccache"). Our
#96 setup used exactly that masquerade ($HOME/bin/{cc,gcc} -> ccache via
GITHUB_PATH prepend), so on ubuntu-26.04 (apt ccache predates 4.14.4) every
probe compile was marked UNCACHEABLE (Cacheable 0/2, Hits 0). macos-latest
passed only because brew ccache is already >= 4.14.4.
  Sources: ccache 4.14.4 release notes; ccache-on-GitHub-Actions guide
  (prefix/launcher method for hand-written Makefiles).

**Fix (commit 586c297, ci.yml only):**
- Dropped the masquerade symlinks; use the launcher/prefix method
  (`ccache cc -c ...`) in BOTH neon-test and build-test probes.
- `ccache --set-config compiler_check content` + `base_dir
  $GITHUB_WORKSPACE` so the cache key is stable across runner-image
  rebuilds (the actual P0 cross-run speed-up, not just interception).
- Added CCACHE_DEBUG / `ccache -p` / resolved-compiler diagnostics to the
  proof step so any future runner failure names the exact uncacheable
  reason (R41/R25).
- Note: monolithic `make` targets are whole-program links (no single `-c`
  object) that ccache never caches anyway; sanitizer rebuilds are
  multiple-source (`-o` + >1 .c) and uncacheable by design. So removing
  the symlinks loses NO real caching.

**Decision (Owner, ask_user):** "merge #97 now" - land ccache fix + P1 +
security in ONE merge (R17 Owner-Merge).
**Merged:** PR #97 -> main, merge commit 570c9ae, 2026-12-04T21:57:26Z,
mergedBy JONIMONI09. origin/main b859c80 -> 570c9ae.

**VALIDATION PENDING:** the main-only legs (neon-test + build-test/ubuntu)
run on the push-to-main CI (runs 47433569763 / 47433569292, in_progress).
The ccache-proof step is the early gate: if it shows a cache HIT the fix
works and main goes green; if it fails it now emits the exact uncacheable
reason for a precise follow-up. Monitor 4f6a18c7 tracks the outcome.

### 570c9ae REGRESSION: first fix broke the proof on ALL platforms (21:58Z)

- main run 47433569763: neon-test (ubuntu) "Install ccache (host build)"
  = failure; build-test (ubuntu + macos) "Install ccache + prove the
  wrapper intercepts" = failure. macOS PASSED before the fix
  (47427780050) and regressed. Annotations showed ONLY "Process completed
  with exit code 1" - none of the ::error::[ccache-diag] lines - so the
  step died at a set -e line BEFORE the intercept check (before my diag
  block). New lines common to all platforms: the two `ccache --set-config`
  calls + `ccache cc -c`.
- Sandbox cannot read the runner log blob (blob.core.windows.net is off
  the network allowlist -> EOF; `gh run view --log` redirects to Azure).
  Check-run annotations ARE readable via the API using the explicit repo
  path `repos/JONIMONI09/Hydra-stone/check-runs/<id>/annotations`.
- R41 web-verified: `compiler_check content` + `base_dir` are VALID
  ccache 4.x keys/values (ccache manual) - so it is a RUNTIME failure of
  one of the new/changed lines, not a syntax error. Which one is unknown
  without the log -> the fix below makes it self-diagnosing.

### SELF-DIAGNOSING fix (on top of 570c9ae; PR #98)

Both neon-test + build-test ccache steps rewritten so ANY failing command
emits ::error::[cc-diag] naming the exact command + ccache version + how
`cc` resolves + active config, then exits (annotations are the only
readable channel). Also:
- Launcher made bulletproof: resolve the compiler to an ABSOLUTE path
  (cc -> gcc -> clang) and call `ccache "$CC_BIN" -c ...` so ccache never
  guesses from a bare name/PATH.
- The two `--set-config` (compiler_check content, base_dir) are now
  NON-FATAL warnings: they tune cross-run hit rate, are NOT required to
  intercept, so a failure there must not block the proof.
- Intercept check (the hard gate) unchanged; on no-hit it captures the
  exact uncacheable reason via CCACHE_DEBUG.
- Validated locally: both run bodies pass `bash -n`; no masquerade
  symlink leftovers; step boundaries clean.

### RESOLVED: ccache regression fixed - PR #98 merged, proof steps GREEN (22:10Z)

- Owner direction (custom, 22:06Z): "Versuche alles möglich, nichts
  beschädigen/löschen/weglassen, bitte schauen" -> merged #98 (ed4abea,
  22:06:39Z, mergedBy JONIMONI09) - the only path, since the ccache legs
  are main-only and the fix is purely additive (nothing deleted/omitted).
- main run 47435045287: neon-test (ubuntu) "Install ccache (host build)"
  = SUCCESS; build-test (macos) "Install ccache + prove the wrapper
  intercepts" = SUCCESS (macOS had regressed on 570c9ae - now green);
  build-test (ubuntu) ccache proof in progress (same code as neon-test).
  So the absolute-path launcher (CC_BIN, cc->gcc->clang) + non-fatal
  --set-config RESOLVED the regression.
- The 570c9ae root cause is un-pinned to a single line (the runner log
  blob is unreadable from this sandbox), but it is now moot: the rewritten
  step is self-diagnosing (any future failure is named in the annotations)
  and the launcher is bulletproof, so it is robust. Full run (cross-compile
  + ASan/UBSan builds, unchanged code) completing; watcher
  main-run-green-watcher-60309c4b confirms the terminal green.

### Rulebook improved from the ccache lesson (2026-12-04)

Owner: "weiter, schaue Regelwerk, verbessern ggf, mache alles intelligent".
- **R42 (new, rules.md):** a CI step wrapping an external tool must be
  self-diagnosing at EVERY command (named `::error::` annotation + tool
  state), because the sandbox can't read the runner log blob; the "only
  annotation is 'exit code N'" signature = failure BEFORE the diagnostic
  block; best-effort tuning must be non-fatal (`|| warn`).
- **tools.md (R37 fix):** ccache is NOT in the sandbox (was wrongly listed
  as "host image"); added the CI log-blob/annotations channel + the
  `commits/{sha}/check-runs` -> `check-runs/{id}/annotations` path (NOT
  `actions/runs/{id}/check-runs`, which 404s).
- **errors.md (R3):** logged the 570c9ae ccache regression (symptom /
  cause / fix / prevention).
- **ci-triage skill:** the new exit-code-only signature + the check-runs
  id-lookup + slug fixed to the current `Hydra-stone` (BestAI redirects).
- Validator: `check_subagents.py` 25 checks / 0 failures.

### CONFIRMED GREEN: main ed4abea, all 3 runs success, 9/9 jobs

Run 47435045287 (and the 47435045481 / 47435045520 pushes) = **success**.
All 9 jobs green: lint, JNI bridge, llama.cpp pin, Portability scan,
GPU bench, build-test (ubuntu + macos), neon-test, Android APK. All three
ccache proof steps = success AND both "Prove the build used ccache" steps
= success (the host build genuinely used ccache with cacheable calls, not
just the probe). The ccache P0 (main-only neon-test + build-test) is
GREEN. **ccache fix-now task COMPLETE: main is green.** Rulebook
improvements committed 1c751d6 (branch, 1 ahead of main; landing on main
is the owner's merge call).

### Doc-pass: whole-repo analysis + consistency fixes (PR, 2026-12-04)

Owner: "ALLES PUSHEN, .md anpassen schnell, optimieren, alles Doku
analysieren, wenn fertig dann PR". Surveyed the full .md corpus (~45 files,
24.8k lines). Verified + fixed:
- **Rules count 35 (R1–R35) -> 42 (R1–R42)** was stale in 3 places:
  AGENTS.md, README.md, .agents/README.md (rules.md has R1–R42 since
  2026-12-04). Fixed all 3.
- **.agents/README.md:** removed a duplicated "product documentation"
  fragment.
- **Repo-slug consistency (operational only):** the repo was renamed
  BestAI -> Hydra-stone (GitHub redirects the old name). Fixed the
  operational `gh api` command examples to the current slug: Environment.md
  (2), android-lint-gate skill (1), ci-triage skill (earlier this session).
  LEFT the historical records as-written (SESSION-ARCHIVE, RESEARCH-LOG,
  past session.md PR links) - accurate for when they were made + the URLs
  redirect; falsifying history is worse (R6/R34).
- Verified clean: check_subagents.py 25/0; no "35 standing rules" left; no
  other stale "ccache available" claims; key cross-refs resolve.
- Deep claim-by-claim re-verification (R6/R26, e.g. every README
  capability statement) is OUT of scope for this quick pass - noted, not
  claimed.

### P1 close-out (round 26, 2026-12-05)

Owner: "merge alles in einen [PR] + remote fixen". Established the true
state (git + plan doc + a fresh gate run): Phase 1 is ALREADY implemented
and merged into main (PR #96, commit 481b09d); the rulebook + doc pass are
merged too (PR #99, 2e8a8ed). No new code is needed - the remaining P1
deliverable is the section 7.4 post-merge close-out, done here in ONE PR.

Verified (measured, fresh `make clean && make test-run`, exit 0):
hydra-test 234/0, jni-batch-test 128/0, large-model-test 7/0, gguf 101/0,
hydra2-test 152/0, hydra-moe-test 275/0.

Close-out items:
- Branch synced to origin/main (2e8a8ed), 0/0 (R39: the standing branch is
  synced, never replaced) - the "remote fixen".
- PLANNING.md: header "ONE PR pending the owner merge" -> "P1 MERGED
  (PR #96 -> main b859c80, commit 481b09d)"; corrected the P0 PR number
  (the ccache 4.x-proof close-out went via PR #95, not #96); recorded the
  ccache CI saga close (PR #98, 06a3c86 -> ed4abea, 3/3 runs 9/9 jobs);
  P1.8 ticked (all gate legs green on main) with the test-count baseline
  clarification (it tracks only the main suite, x86 234 / arm 243,
  unchanged - P1's +59 assertions live in the deliberately-untracked
  hydra-moe-test, verified in tools/test_count_check.sh + ci.yml).
- README.md roadmap: added the Phase 1 checked entry (exact file +
  function references, per section 7.4).
- CHANGELOG.md: the P1 entry already exists (round 25) - no change.
- Linear: PRO-69 created (Phase 1) and set to Done, with the PR #96
  reference + attachment (the plan's "PRO-69+" per-phase task; none
  existed yet).
- tools/test_count_baseline.txt: verified CORRECT, no edit (P1 only
  extended the untracked hydra-moe-test; hydra-test is still 234).

Only remaining P1 item: the owner-machine Acceptance (1.1B, 16 tokens
greedy, four numbers 1/N cores x cache off/on + stream hash == the
1-core value) - owner-only (sandbox: no model/GPU, R32).

## Round 27 — 2026-12-05 — Git/branch maintenance: full cleanup, branch delete + recreate from main, sync PR

**Session start (R33):** 2026-12-05 (branch `arena/18c6ce18-bestai`). Read: `.agents/session.md`, `.agents/rules.md`, `.agents/Environment.md`, `.agents/errors.md`, `.agents/tools.md`.

Owner sequence: "aufräumen, alles resetten, nur deine Änderungen
übernehmen", then (via ask_user) "arena/18c6ce18-bestai löschen, neu
laden dann holen von main", then "open a pull request for the changes".

- Cleanup (all safety-verified: each item checked to be fully in main
  before touching): deleted stale local branch r21-pr (bb8eeb6),
  fast-forwarded local main d2b92a9 -> c2159e8 (0 commits outside
  origin/main), removed .cache/ (3 old ccache watcher scripts), stopped
  the 30s CI monitor. Working tree fully clean, only 2 local branches
  left (main + the session branch).
- Branch delete + recreate: safety guards (0 commits of the branch
  outside main, 0 open PRs from it) then git push origin --delete +
  push again => remote branch re-created as a fresh copy of main and
  re-linked to the local upstream. Final: local branch = local main =
  origin/main = origin/branch = c2159e8 (0/0).
- Left alone deliberately: 18 stale remote branches (other sessions /
  dependabot / fix-remediation / backup) - outside the owner's
  authorization for this round.
- UI explanation (owner saw a stale Arena session bar: "BestAI",
  "+58644 -332"): the +/- is the diff vs the session BASE commit
  4b9e075e (all session work vs its original fork point), NOT vs main
  (which is 0/empty, verified). "BestAI" is the cached pre-rename repo
  slug; the panel needs a session reload to refresh. Nothing to fix in
  the repo itself.
- PR attempt: GitHub rejects an empty PR ("No commits between main and
  arena/18c6ce18-bestai") because the branch is identical to main -
  every session change is already merged (PRs #96-#100). Owner chose
  "session note + PR": this round note is the commit that makes the
  requested sync PR possible.
