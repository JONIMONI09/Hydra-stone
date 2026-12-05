# Master Plan — GPU, Multithreading & Format Upgrades

> **Status (round 26, 2026-12-05): P0 MERGED (PR #95 → `main` 83a3582,
> incl. the ccache 4.x-proof close-out) — P1 MERGED (PR #96 → `main`
> b859c80, commit 481b09d): `--threads` P1.1, row-parallel matvec P1.2,
> expert cache P1.5, parity tests P1.6, MoE `--bench` P1.7, P1.9 text-out
> fix; local `make test-run` exit 0 (hydra-moe 275/0, ASan clean),
> P1.3/P1.4 conditional-skipped with reasons, P1.8 = the main CI legs
> (green on `main`). The ccache CI saga closed in PR #98 (06a3c86,
> self-diagnosing proof step + bulletproof launcher) → `main` green
> (ed4abea, 3/3 runs 9/9 jobs). P2–P4 approved: one PR per phase, owner
> merges (R17/R18).**
> The planning protocol (§0) is complete; the owner gave the explicit GO
> for the full sequence on 2026-12-04 (answers to §9 recorded below).
> Branch: `arena/18c6ce18-bestai` (the STANDING branch — the owner's
> 2026-12-04 rule: after each merge the branch is synced locally, never
> replaced by a new one, R39) · created: 2026-12-04 · owner decisions:
> §2. Companion log: `.agents/session.md` (rounds 22–26).
> This file is the **single checkable plan**: one PR per phase (R18), the
> owner merges (R17), every phase is measured, never claimed (R32).

## How to read this file

- `- [ ]` = not started · `- [x]` = **merged into `main` with all gates
  green** (repo convention, cf. README roadmap: checkboxes ONLY for fully
  implemented + tested items — never "done on a local branch").
- Each item states **exactly what has to be done** (file, function/flag,
  test, gate) so a fresh session can pick it up cold.
- Labels: **[measured]** = executed and recorded with command + output ·
  **[derived]** = arithmetic from measured inputs, not yet verified ·
  **[hypothesis]** = expectation the acceptance run must confirm.
- Every phase ends with an **Acceptance** block: the exact measurements
  that must exist before the phase's checkboxes may be ticked.

## 0. Planning protocol (the 5-step task) — DONE

- [x] **Step 1 — Mandatory reading.** Every `.md` in the repo (all
  folders: root, `docs/`, `.agents/`, `android/`, skills, ~23 000 lines),
  plus `Makefile`, `eslint.config.mjs`, `tools/gguf_to_hydra2.py` (full),
  `src/hydra_moe.c` (hot path ~1073–1487), `src/main.c` flags, the four
  workflow YAMLs (structure). Conventions extracted: gates (AGENTS.md §3),
  R17/R18/R19/R21/R25/R31/R32/R33, the CI split (PR = lint-only, main =
  full build), the claim-lint scope, the checkbox convention.
- [x] **Step 2 — Web research (2026 sources, verified per R26).** Four
  searches: (a) Vulkan LLM kernel design — the llama.cpp pattern is
  build-time GLSL→SPIR-V, per-quant-type kernels, **dequant inside the
  kernel**; the dotLLM perf finding: missing Q4_0 kernels → F32 widening =
  8× bytes, 8× VRAM, ≈ 1/8 decode speed; (b) Android NDK OpenMP —
  unreliable (static-only, no dynamic libomp) → **pthreads** is the clean
  cross-platform choice; (c) ternary kernels — bitnet.cpp I2_S/TL1/TL2
  (integer-exact add/sub, LUT) as the model for TERNARY2 GPU kernels;
  (d) official SDK distribution — LunarG Vulkan SDK tarball with published
  SHA-256 (headers/libs on GitHub → sandbox compile-check possible), SDK
  does NOT ship drivers (vendor ICD needed).
- [x] **Step 3 — Local inventory + baseline.** `make clean && make
  test-run` → **exit 0**, all suites green (counts in §3, from this run).
  Hot-path reading: scalar F32 matvec, per-row Q4_0 dequant into scratch,
  ~15 mallocs/token, no SIMD/BLAS/parallelism anywhere. `[derived]`
  ≈ 3.5 GB of expert file re-reads per token ≈ matches the owner's 50.5 s
  / 16 tokens → **decode is I/O-bound, not ALU-bound** (first
  instrumented P1 run confirms or refutes).
- [x] **Step 4 — Honest feasibility check.** All requested features are
  doable without breaking the invariants (§1): the determinism contract is
  provable by construction for MT (one thread per output row, source-order
  accumulation) and for TERNARY2 GPU (integer-exact); Q4_0 GPU gets a
  documented greedy+ε contract instead of a false bit-exact promise.
  Hybrid CPU+GPU offloading assessed as a **net loss** (§5). Sandbox
  limits listed honestly (§8). The old "stop before GPU" conclusion in
  `.agents/docs/gpu-feasibility.md` applies ONLY to the ~18 ns/token v1
  demo model — not to the 1.1B MoE (~3.2 s/token), where the analysis
  flips.
- [x] **Step 5 — Plan + questionnaire.** This file (English per R31,
  checkable) + owner decisions captured (§2) + open questions (§9).
  **Now waiting for the explicit GO — no phase has started.**

## 1. Invariants (must hold after every phase, verified in CI)

| # | Invariant |
|---|-----------|
| I1 | CPU path stays 100 % functional; **default build & default flags (`--threads 1`, no `--device`) produce bit-identical results to today** — every pinned greedy stream stays green. |
| I2 | The `mmap` concept, `O_NOFOLLOW`, CRC-32 checks, loud refusals (FORMAT-V2.md §5.2: field + value + limit named), and zero-heap weight residency stay untouched. |
| I3 | All suites keep 0 failures: `hydra-test`, `jni-batch-test`, `large-model-test`, `hydra2-test`, `hydra-moe-test`, `gguf_test.py`, `gguf_to_hydra2_test.py`, server suite. Counts are parsed from output (R21), never hard-coded. |
| I4 | New gates/lints carry a negative control (R25). `-Wall -Wextra` clean on gcc + clang. ASan/UBSan clean everywhere they run today. |
| I5 | Android/JNI untouched (`HYDRA_JNI_BATCH=16`, APK build green, batching policy unchanged). |
| I6 | The pure C99 CPU build **without any GPU SDK** compiles and passes every gate (GPU code behind a build flag + runtime detection). |
| I7 | **Determinism contract** (documented in the spec once implemented): CPU-serial ≡ CPU-N-threads **bit-identical by construction** (one thread per output row, source-order accumulation, no cross-thread reduction); GPU TERNARY2 ≡ CPU bit-identical (integer-exact kernels, no atomics); GPU Q4_0 (F32): **greedy stream identical + max-abs logit diff < ε** (ε fixed in the spec; exact F32 equality across devices is deliberately NOT claimed). |

## 2. Locked owner decisions (2026-12-04, via questionnaire + GO)

**GO given 2026-12-04:** start with P0, proceed P0 → P1 → P2 → P3 → P4,
one PR per phase, each merged by the owner before the next starts.

| # | Question | Decision |
|---|----------|----------|
| D1 | GPU backend | **Vulkan Compute** (single portable backend; SPIR-V at build time) |
| D2 | Target platforms | **Linux x86-64 desktop**, GPU opt-in; Android/JNI stays CPU (status quo); macOS out of scope this round |
| D3 | Hybrid CPU+GPU (layer offloading / expert streaming) | **Not implemented** (rationale: §5) |
| D4 | CI caching | **pip (python-lint job) + ccache (C builds)** |
| D5 | Order | P0 → P1 → P2 → P3 → P4, one PR per phase, each merged by the owner before the next starts (owner may reorder at any time — this file stays the single source) |
| D6 | Stale remote branches (5× `arena/*`, `backup/…`, `revert-59-…`) | **Leave untouched** — no deletion without a separate explicit approval per branch (R19) |
| D7 | lavapipe CI job (P4.8, software Vulkan, main-only) | **Yes, include it** (first automated GPU execution, ever) |
| D8 | Expert-cache default (P1.5) | **256 MB** (`--expert-cache MB`) |
| D9 | Q4_0 GPU logit tolerance (I7/P4.6) | **ε = 1e-3** max-abs (the greedy stream must still be identical) |

## 3. Measured baseline (dated record, 2026-12-04)

**[measured]** `make clean && make test-run`, sandbox (x86-64, gcc 12,
`-O3 -mavx2`) → **exit 0**, all suites green:

| Suite | Result |
|---|---|
| `hydra-test` | 234 tests, 0 failures |
| `jni-batch-test` | 128 checks, 0 failed |
| `large-model-test` (5 GiB sparse) | 7 checks, 0 failed |
| `gguf_test.py` | 101 checks, 0 failed |
| `hydra2-test` | 152 tests, 0 failures |
| `hydra-moe-test` (9 fixtures) | 216 tests, 0 failures |

**[measured, owner machine]** 1.1B `tinyllama.hydra2` (1000 MB):
**≈ 50.5 s per 16 tokens on 1 CPU core** (≈ 3.2 s/token).

**[derived — unverified]** why ≈ 3.2 s/token: the MoE forward re-reads the
selected `top_k` expert matrices **from the file per token** (one `pread`
per expert, no caching — the FORMAT-V2.md §6.2 expert cache is specified
but not implemented). For the TinyLlama geometry (22 layers, dim 2048,
inter 5632, 8 experts, top-k 2, Q4_0 experts ≈ 5.7 MB each): ≈ **3.5 GB of
expert file reads per token** (≈ 3.5× re-read of the 1 GB file), plus the
F32 attention matrices (4 × 2048² per layer ≈ 0.14 GB/token) and
embed/lm_head mixes. 3.5 GB ÷ ≈ 1.1 GB/s effective sequential read ≈
**3.2 s/token** — matches the owner's number within error. **Conclusion:
decode is I/O-bound, not ALU-bound.** The first lever is the expert cache
+ parallel I/O/compute (P1) — not GPU compute (P4).

**[measured, code reading]** hot path (`src/hydra_moe.c` ~1073–1487):
scalar F32 matvec (no SIMD/BLAS), Q4_0 dequant per row into scratch before
the F32 dot (no fused dequant), ~15 mallocs/token, no parallelism
anywhere; attention runs only over the resident sink+ring (small).

## 4. Phases

### P0 — CI caching + speed-up (owner side request: "CI cache speichern, Beschleunigungen suchen")

**Goal:** cache what CI re-downloads/re-builds on every main run; find the
speed-ups; verify the workflow YAMLs with the repo's formatter gates.
**Why first:** smallest scope, immediately shortens every later PR's wait.

- [ ] **P0.1 — pip cache for the python-lint jobs** (`.github/workflows/lint.yml` + the `ci.yml` python legs): pyflakes/bandit install fresh on every run today. Add `actions/cache` (or `setup-python` cache) keyed on the requirements hash. A second main run must show a **cache hit in the job log** — [measured], not assumed.
- [ ] **P0.2 — ccache for the C builds** (main-only `build-test` legs: x86, macOS, sanitizer): `actions/cache` for the ccache directory, key = hash(`Makefile` + `src/**` + `include/**` + toolchain version); the sanitizer build gets its own key (different flags). Install ccache via apt on the runner image, verified by `ccache --version` output.
- [ ] **P0.3 — No coverage loss:** identical build/test commands, cache only; the existing Android/npm/Maven caches stay untouched; one full matrix run with the gate list + counts diffed against today (same checks, same results).
- [ ] **P0.4 — Verify the workflow YAMLs with the formatter gates** (owner request "mit Formatter prüfen"): `tools/workflow_yaml_check.sh` + yamllint (config per `.agents/Environment.md`) + `tools/workflow_lint_check.sh` (actionlint) over all four `.yml` files; the local run is logged with its output.
- [ ] **P0.5 — Speed-up audit (log first, patch second):** measure the current main-run wall time per job (CI Jobs API), list the top time sinks, record before/after in session.md (R32). Candidate speed-ups beyond caching (parallel test legs, reusing one build across test legs) are evaluated here and either added or explicitly deferred with a written reason.

**Acceptance (P0):** main-pipeline before/after wall time per job
[measured] with job IDs; cache hits visible in logs; every gate green;
P0.4 formatter gates green.

### P1 — CPU multithreading + expert cache + bench reporting (the biggest measured lever)

**Goal:** turn the I/O-bound single-core decode into a parallel,
cache-friendly decode — on the CPU path, with the result bytes unchanged.

- [x] **P1.1 — `--threads N`** in `src/main.c` (default `1` = today's bit-identical path). One thread pool, created on demand (`hydra_moe_set_threads`), reused for every token, joined at shutdown and verified leak-free (ASan clean). `N` clamped to the online CPU count (loud). **`--threads 1` creates NO pool at all** (zero overhead, the exact legacy code path) — `hydra_moe_set_threads(m, 1)` releases any pool and the mat-vec dispatch stays serial. *Done 2026-12-04 (round 25):* the pool is created in `hydra_moe.c` and reused per mat-vec (workers created+joined per call, idle between); the CLI passes `--threads` through `run_moe_file`/`run_moe_benchmark`.
- [x] **P1.2 — Row-parallel matvec kernels** in `src/hydra_moe.c`: F32 and Q4_0. Split = one thread per output ROW (rows are independent by definition); the accumulation **within** a row keeps source-index order → **bit-identical to the serial kernel for ANY thread count, by construction** (no re-association of the pinned F32 streams). Rows under 8 stay serial (thread overhead would dominate). *Done 2026-12-04 (round 25):* `moe_run_rows()` dispatches F32 + Q4_0 (the Q4_0 path reuses the existing per-row `q40_row_dequant` on a PRIVATE per-worker scratch, so concurrent rows are independent). Verified: 9 fixtures × 1/2/4/8 threads × cache on/off, token streams and one full logit vector bit-identical to the (1 thread, no cache) reference (275-test suite, ASan clean).
- [ ] **P1.3 — Expert-parallel FFN:** the `top_k` experts of one layer are computed in parallel (each expert = its `pread` + three matvecs + bias). The combine into the residual keeps the fixed expert order → deterministic. This parallelises both the I/O and the compute of the dominant cost (§3). *Status (round 25):* NOT implemented — superseded for now by the two orthogonal levers that already remove the dominant costs: the expert cache (P1.5) kills the per-expert `pread` I/O and the row-parallel mat-vecs (P1.2) parallelise the expert compute within each expert. Expert-level parallelism becomes relevant only if the owner's 1.1B acceptance shows the top_k loop itself as the remaining serial bottleneck — then it is a follow-up WITH that profile (R32).
- [ ] **P1.4 — Attention head parallelism:** per-head partial attention in parallel (each head needs only its own K/V slices); merge in head order. *Conditional:* only if the P1.3 profile still shows attention as a visible share — otherwise documented as skipped WITH the profile (R32). *Status (round 25):* NOT implemented — the condition was never evaluated (no 1.1B profile exists yet; the sandbox has no GPU/HF egress, R32). Stays conditional on the owner's acceptance profile.
- [x] **P1.5 — Expert cache** (FORMAT-V2.md §6.2 — specified, not implemented): LRU over expert payloads, budget `--expert-cache MB` (default 256, §9 Q4). The budget is checked at load (geometry is known) → **loud refusal** (field + value + limit, §5.2) if it cannot be honoured. A cache miss falls back to the `pread` path. The cache is a read-only optimisation: **results must be bit-identical with cache on vs. off** (P1.6). *Done 2026-12-04 (round 25):* LRU over whole expert payloads, capacity = budget/expert_bytes EXACTLY (pre-allocated, no growth); eviction = lowest access sequence (deterministic); the payload always lands in `expert_scratch` so the compute path is untouched (bit-identity by construction, proven in P1.6); a budget below ONE payload is the loud `-10` refusal (tested against a real 3 MiB-payload fixture, `--expert-cache 1` vs `4`); stats (`hits`/`misses`/`capacity`) in `--json` + human output; the CLI default is the owner's 256 MiB (`--expert-cache 0` disables — the exact pre-P1 path, no allocations).
- [x] **P1.6 — Bit-exact parity tests** (`tests/test_hydra_moe.c`): for every MoE fixture (F32, ternary S64/S128, Q4_0) the pinned greedy stream must be bit-identical for `--threads 1/2/4` (the matrix uses the online CPU count, never literals — R21) and for expert-cache on/off. New tests are falsifiable (R5); the suite count is re-parsed after (R21). *Done 2026-12-04 (round 25):* four new sections (`test_moe_p1_thread_parity`, `test_moe_p1_expert_cache`, `test_moe_p1_cache_refusal`, `test_moe_p1_threads_edges`) — 59 new assertions. `test_moe_p1_thread_parity` compares the 32-token greedy stream across 5 (threads, cache) combos **and** a full logit vector against the (1, no-cache) reference on F32/Q4_0/GQA; the matrix requests 2/4/8 (the pool clamps to the online CPU count, the identity must hold after clamping — no literals). Suite count re-parsed: hydra-moe **216 → 275** (R21).
- [x] **P1.7 — `--bench` reporting** (owner item 5): extend the existing `--bench` in `src/main.c` with tokens/s, load ms, **peak RSS** (`getrusage(RUSAGE_SELF)`), thread count, and (P4) device/VRAM. `--json` gains the same fields. The existing bench contract (README § Performance) stays a subset. *Done 2026-12-04 (round 25):* `.hydra2` files now run a dedicated MoE bench loop (`run_moe_benchmark`: greedy decode of N steps, JSON to stdout with `tokens_per_s`/`load_ms`/`peak_rss_kib`/`threads`/`expert_cache` + the token stream for parity hashing; human lines on stderr so stdout stays pure JSON; default 100 steps — a dense MoE step is orders of magnitude costlier than the v1 structural step, so the v1 default of 10000 would not finish). The v1 `--bench` is untouched. `--json` for the normal run ALSO gains `threads`/`expert_cache`/`load_ms`/`peak_rss_kib`/`tokens_per_s`. device/VRAM is P4.
- [x] **P1.8 — Full gate set:** `make test-run` 0 failures, ASan/UBSan, gcc+clang strict, cppcheck, python gates, server suite, threat scan, Android build unaffected; the test-count baseline file updated (R21). *Status (round 26):* ALL legs green — local `make test-run` exit 0 (all suites; hydra-moe 275/0, re-verified 2026-12-05) and the CI legs (ASan/UBSan, clang strict, cppcheck, server suite, threat scan, Android) ran green on `main` (ed4abea, 9/9 jobs). The test-count baseline tracks only the main suite (`hydra-test`, unchanged at x86 234 / arm 243 — P1's +59 assertions live in the deliberately-untracked `hydra-moe-test`), so it needed no edit. The Q4_0+pool path is ASan-clean after the row_bytes fix (a per-ROW vs per-SUB-MATRIX `row_bytes` off-by-rows, found by ASan); the P1.9 `text_prompt_check.sh` gate is green. The phase's Acceptance (owner-machine 1.1B numbers) is the only remaining open item (see the Acceptance block).
- [x] **P1.9 — Fix the `[Text-out]:` truncation (owner report, 2026-12-04).** Symptom: on the real 1.1B `tinyllama.hydra2`, `--text-prompt "The capital of Germany is"` generated **32 valid token IDs** (the `[Tokens]:` line is full), but `[Text-out]:` printed only the **first** decoded token (`Berlin`) and then stopped. Pre-diagnosis (read-only, 2026-12-04, in `.agents/session.md` round 23): the CLI decode loop in `src/main.c` (~809–831) calls `hydra_moe_decode_token()` per token and **silently `continue`s on any `tl < 0`** — so any token the decoder rejects (e.g. `token >= cfg.vocab_size`, or a `vocab_len[token]` larger than the 1024-byte `tbuf`) is dropped from the text with no diagnostic. Two competing hypotheses, **not yet discriminated (R32):** (H1) the decoder rejects tokens 1..31 for a data/size reason (the `[Text-out]` is genuinely truncated by the silent `continue`); (H2) the model is actually emitting low-content tokens after `Berlin` (e.g. repeated space/`▁`/punctuation) so the text is *present* but looks truncated on a terminal. **What must happen in P1:** (a) add a loud, count-based diagnostic so a dropped decode is visible (e.g. `[Text-out]: N of M tokens decoded; skipped ids: …`) — a silent `continue` must not hide a real truncation; (b) reproduce on the owner model and **dump each token id → its decoded string** to discriminate H1 vs H2 with data, not a guess; (c) if H1, fix the root cause (buffer growth / vocab-size / len handling) and add a **falsifiable regression test** (a fixture whose stream contains a token whose string is at/over the previous cap, asserting the full decoded text appears); if H2, document that the output is correct and the truncation was a model artefact, and still keep the (a) diagnostic so future silent drops are impossible. The decode path must stay bit-identical for the ID stream (this is a display/robustness fix, not a numeric change — I1/I3). *Root cause (round 24, owner's 1.1B repro, source-verified):* the CLI decode loop appended a NUL **after every token** (`out_text[out_len++] = 0`), so `out_text` was `"tok0\0tok1\0…"` and every NUL-terminated consumer (`printf("%s")`, `json_print_string`) stopped at the FIRST token — the ID stream was complete and correct; only the display serialization was broken (H1 in the sense that the text was genuinely truncated, but by the display, not the decoder). The silent `continue` on `tl < 0` was a second, real problem: any rejected token vanished with no diagnostic. *Fix (round 24):* concatenate token strings WITHOUT a separator (BPE tokens tile the source text exactly) and NUL-terminate once after the loop; a failed decode is now COUNTED and reported loudly (`[Text-out]: WARNUNG: N of M tokens decoded (erster Drop am Index k, Token id t)` + JSON `text_decoded`/`text_skipped`). *Regression (round 24):* `tools/text_prompt_check.sh` gained section 7 — a fixture stream whose decoded text exceeds the first buffer, asserting the FULL text appears and `text_decoded==steps`, `text_skipped==0`. *Status:* gate GREEN; the ID stream is bit-identical (I1/I3) — this fix touches only display/robustness.

**Acceptance (P1):**
- Owner machine (machine + core count recorded, R32): the 1.1B model, 16 tokens, greedy — four numbers: 1 core / N cores × cache off / on — plus the stream hash, which must equal the 1-core value in all four.
- Sandbox: the synthetic 3B E2E leg (opt-in large-model test) before/after.
- **[hypothesis, unmeasured]:** the dominant expert re-reads (≈ 3.5 GB/token, [derived]) become cache hits after warm-up, and the remaining per-token reads (attention + embed ≈ 0.2 GB, [derived]) are read in parallel → a several-fold token-time reduction is *expected*, but the phase only counts as done if the acceptance numbers exist.

### P2 — Converter upgrades (Python; the stdlib-first discipline stays)

- [ ] **P2.1 — Per-tensor progress** (owner item 1): every tensor reports name, MB, % and ETA. stdlib only — no new third-party dependency; `tools/` must stay importable with a bare Python.
- [ ] **P2.2 — Q6_K tensor decode** (owner item 4) in `tools/gguf_reader.py` (ggml type 22: 210 B per 256 elements — `d` f16, `dmin` f16, 16× 6-bit super-block scales, `ql` 128 B, `qh` 64 B) → F32, mirroring the existing Q4_0/Q8_0 decoders. Target: `token_embd.weight` in stock llama.cpp GGUFs (they ship Q6_K) converts without the user re-exporting F16.
- [ ] **P2.3 — Q6_K parity test:** the decoder's output compared **bit-exactly** against the pinned llama.cpp source in the submodule (the same pin the GGUF smoke test uses) on a Q6_K fixture — R9 (parallel implementations compared against each other).
- [ ] **P2.4 — Optional torch/CUDA fast path for `--t4`** (owner item 1b): follows the existing optional-import pattern (the way numpy is detected today). When torch + CUDA are present, Q4_0 quantisation runs on the GPU; the **output must be bit-identical to the numpy/python path** (Q4_0 quantisation is integer-exact — no tolerance). Without torch: automatic fallback, and the used backend is printed (loud, not silent). CI keeps running the stdlib/numpy fallback (stays green in the sandbox).
- [ ] **P2.5 — SPM normalisation verification** (owner item 3): the round-21 policy (`▁`→` ` with the collision-safe RAW-first merge, true duplicates still refused) verified against a **real** TinyLlama GGUF on the owner machine (sandbox has no HuggingFace egress — [blocked, not measured] locally); the exact command + result logged verbatim in session.md.
- [ ] **P2.6 — Gates:** python-lint (pyflakes/bandit) clean, `gguf_test.py` + `gguf_to_hydra2_test.py` green, the cross-implementation byte-parity checks (Python↔C) green.

**Acceptance (P2):** a real llama.cpp GGUF with Q6_K `token_embd` + Q4_0
rest converts cleanly; the `--t4` fast path == numpy path bit-identical
[measured on a CUDA machine]; progress output visible; P2.5 logged.

### P3 — `U32_PAIRS`: vocab > 65 535 (format change, its own PR)

**Why:** Llama-3/3.2 ship 128 256 tokens. Today the container refuses them
(16-bit domain, FORMAT-V2.md §3.2.3) while `--probe` reported `ok:true`
before the issue-#92 fix — the agreement is fixed; the **support itself**
is this phase.

- [ ] **P3.1 — Spec first** (`docs/FORMAT-V2.md` §3.2.3): new tensor type `0x0052 U32_PAIRS` (merge rules, 8 B/rule, 32-bit token ids), valid in `moe-transformer-v1` **only**; the legacy v1–v4 formats keep the 16-bit domain (their pinned streams must stay bit-identical — I1); the old-reader loud-refusal contract for the new type is specified with §5.2 wording.
- [ ] **P3.2 — Container validation** (`src/hydra_v2_container.c`): accept `U32_PAIRS` in the MoE transformer, refuse it anywhere else (new negative fixtures); the token-id width flows into the shape validation.
- [ ] **P3.3 — Engine** (`src/hydra_moe.c` + `include/`): 32-bit token ids on the `moe-transformer-v1` path (embed lookup, merge application, byte map, lm_head indexing). Legacy paths keep their 16-bit code untouched (no accidental re-association of pinned streams).
- [ ] **P3.4 — Converter + probe** (`tools/gguf_to_hydra2.py`): write `U32_PAIRS` when vocab > 65 535; `--probe` reports the required width (`u32: true`) and refuses loudly on mismatch — probe and conversion agree (the issue-#92 contract, now covering the width too).
- [ ] **P3.5 — CLI + web console:** token ids printed/displayed with the right width; the inspect view shows the vocab tensor type.
- [ ] **P3.6 — Tests:** a `--vocab 70000` round-trip fixture (probe → convert → load → run), the refusal matrix (U32 in a legacy format; 16-bit reader vs. U32 file), the full gate set.

**Acceptance (P3):** a 128 256-vocab model (Llama-3.2-3B geometry or a
synthetic equivalent) converts, probes and runs; every legacy pinned
stream stays bit-identical (I1/I3); the old-reader refusal is tested.

### P4 — GPU: Vulkan Compute (opt-in, per D1/D2)

**Goal:** real GPU inference on Linux x86-64, safely set up, honestly
reported. No GPU is required for any default build (I6).

- [ ] **P4.1 — Build flag `HYDRA_GPU=1`** (Makefile; default `0`): GPU code compiles only with the flag; the default C99 build passes every gate **without** a Vulkan SDK installed (I6 — tested in CI). For the sandbox compile check the Vulkan headers come from the official GitHub repository (egress-allowed); SPIR-V is produced at build time by glslc (the established llama.cpp pattern — build-time shaders, not runtime compilation).
- [ ] **P4.2 — Detection + loud refusals** (§5.2): at `--device auto` the engine checks, in order, and **names every failure**: no ICD → "no Vulkan driver found (install a vendor ICD, e.g. via scripts/setup_gpu.sh) — falling back to CPU"; no compute queue → same; model larger than device-local memory → "model X MB > device-local Y MB — falling back to CPU". **Never silent** (owner requirement 1): the chosen device + reason is always printed.
- [ ] **P4.3 — One-time full upload** of the model to device-local memory (no layer offloading — D3/§5): for a 1 GB model ≈ tens of ms over PCIe once; per-token PCIe traffic afterwards is zero.
- [ ] **P4.4 — Kernels** (GLSL → SPIR-V):
  - TERNARY2: integer-exact (no F32 in the reduction) → **bit-identical to the CPU by construction** (I7).
  - Q4_0: **dequant inside the kernel** (block scale applied before the dot) — never upload widened F32 (research finding: F32 widening = 8× bytes, 8× VRAM, ≈ 1/8 decode speed).
  - Reduction: one workgroup per output row, deterministic in-workgroup tree, **no atomics** → deterministic across runs.
  - The kernel set covers the MoE forward (attention + router + expert FFN + embed/lm_head); a missing kernel for a tensor type is a loud refusal with CPU fallback, never a silent scalar path.
- [ ] **P4.5 — `--device auto|cpu|vulkan` + interactive selection** (owner requirement 2): on a TTY the first run asks "Vulkan GPU detected (name, VRAM) — use it? [Y/n]"; the choice is stored in the user profile; `--device` always wins over the profile; on non-TTY/CI, `auto` runs detection without any prompt.
- [ ] **P4.6 — Parity tests** (I7): TERNARY2 fixtures — CPU vs. GPU **bit-identical** greedy stream. Q4_0 fixtures — greedy stream identical + `max |logit_cpu − logit_gpu| < ε` with **ε fixed in the spec** (proposed 1e-3; owner confirms, §9 Q2). Runs in CI on lavapipe (P4.8).
- [ ] **P4.7 — `scripts/setup_gpu.sh`** (owner requirement 3): `set -euo pipefail`; OS/arch/vendor detection; downloads **only official sources with SHA-256 verification** (LunarG Vulkan SDK tarball; vendor drivers via the distro's official packages where possible); **never sudo** (user-local prefix); verifies the ICD is actually loadable (loader probe, `vulkaninfo`-equivalent summary); idempotent (re-runs skip re-downloads); every failure names the exact missing piece + the official URL. **Not runnable in the sandbox** (egress allowlist, §8) → verified in CI (the ubuntu runner has apt) + on the owner machine (run logged verbatim).
- [ ] **P4.8 — CI: lavapipe job (main-only):** software Vulkan (Mesa lavapipe) on the ubuntu runner → the GPU path runs **in CI for the first time, ever**, without physical hardware. It mirrors the existing `gpu-bench` JSON contract (`measured: true/false + reason`) and carries the P4.6 parity tests. Slow (software) — it is a correctness gate, not a performance gate; the timing acceptance stays the owner machine.
- [ ] **P4.9 — `--bench` GPU fields:** device name, VRAM (device-local size, used after load), device tokens/s (I7-compatible).

**Acceptance (P4):** the owner machine runs the 1.1B model on the GPU —
the `--bench` table CPU-1T / CPU-N-T / GPU (tokens/s, peak RSS, VRAM)
[measured]; the stream hash equals the CPU value (ternary fixtures) / the
greedy stream is identical (Q4_0); `setup_gpu.sh` runs clean on a fresh
machine (log verbatim); the lavapipe CI job green; the default build stays
SDK-free (I6).

## 5. Hybrid CPU+GPU (layer offloading / expert streaming) — **not implemented** (D3)

The honest assessment (owner requirement 4 asked for it explicitly):

1. **Fits in VRAM** (the realistic case for a 1 GB model on a modern
   discrete GPU): upload once (≈ tens of ms), then **zero per-token PCIe
   traffic** — the plain GPU path is strictly better than any hybrid.
2. **Doesn't fit** (small iGPU, integrated mobile): the CPU-MT path (P1)
   is the right answer. Offloading layers to a slow iGPU adds a PCIe
   transfer + synchronisation per layer (≈ 5–20 ms/token [hypothesis])
   against a token time of ≈ 50–200 ms [hypothesis] → **net loss**.
3. **MoE expert streaming RAM↔VRAM** (the specific idea in the task): with
   P1.5's expert cache, the hot experts are already resident in RAM at
   DRAM/L2 latency; moving a working set through PCIe per token is the
   *opposite* of what the I/O-bound analysis (§3) says to do — it replaces
   a cache hit with a device transfer.
4. **Mobile (Android):** unified memory — the CPU/GPU distinction largely
   dissolves; out of scope this round (D2).

**Re-evaluation trigger:** after P1 + P4 are measured, if a real workload
shows a partial-VRAM-fit case where offloading beats "everything on CPU".
Until then: documented, not built (R6 — no claimed capabilities).

## 6. Backlog / extra features (NOT in this plan — candidates for later)

Each item: research + measurement first (R26/R32). Nothing here is
promised.

- [ ] **Speculative decoding** (a small draft head over the MoE) — the biggest remaining token-latency lever; needs its own research round before any promise.
- [ ] **Expert prefetch** (FORMAT-V2.md §6.4, specified, unimplemented): route layer L+1 while computing layer L — the natural P1 follow-up.
- [ ] **Metal backend** (macOS/iOS) — if macOS enters scope; Vulkan covers the D2 target set today.
- [ ] **CUDA backend** — only if an NVIDIA-only deployment becomes a hard requirement (D1 chose the portable path).
- [ ] **WebGPU in the web console** (browser inference on the small models) — the console already ships; a research spike would size it.
- [ ] **More quant types on the MoE path** (e.g. Q8_0 experts, TQ2_0) — each needs kernels + parity work; prioritise by real model need.
- [ ] **A real (not synthetic) multi-GB model in the `large-model-test` CI leg** — synthetic by necessity today (sandbox size); a main-only cached artifact could make it real (ties into P0's caching).

## 7. Logging & documentation protocol (per phase)

1. **First commit of the phase:** the R33 session-start marker + a new
   round section in `.agents/session.md` (the phase plan, verbatim from
   here); this file's phase header flips `DRAFT` → `IN FLIGHT (PR #…)`.
2. **During the phase:** session.md updated after every completed step
   (R2); every error into `errors.md` immediately (R3); measurements
   logged with command + raw output + machine (R32).
3. **PR:** one logical change (R18); body = the phase's verification
   steps + the acceptance block as definition-of-done; the owner merges
   (R17); CI fully green at the merge commit (the main jobs).
4. **After the merge (the only moment a checkbox may be ticked):**
   - this file: `- [ ]` → `- [x]` on the phase items (README convention:
     checkboxes ONLY for fully implemented + tested items);
   - `README.md` roadmap: one checked entry per phase, with exact file +
     function references, matching the existing entries' style (this is
     the "README häkchen" continuation the owner asked for);
   - `CHANGELOG.md` entry (English, R31);
   - a Linear task per phase (PRO-69+), closed with the PR reference.
5. **Missing acceptance numbers = the PR is not mergeable.** The
   acceptance block is the contract, not decoration.

## 8. Sandbox limits (honest, R32)

| Limit | Consequence | Where it is covered |
|---|---|---|
| No GPU, no SDK install (egress allowlist) | GPU path in the sandbox = **compile check only** | real runs: CI lavapipe (P4.8) + owner machine |
| No HuggingFace egress | no real TinyLlama download here | P2.5 runs on the owner machine, logged verbatim |
| `models/` is empty | the 1.1B reference cannot be reproduced locally | acceptance on the owner machine; sandbox substitute = the synthetic 3B E2E leg |
| apt blocked (PEP-668 world) | `setup_gpu.sh` not executable here | CI ubuntu runner (has apt) + the owner machine |
| 2 cores / 4 GB | sandbox MT numbers are not desktop numbers | the acceptance table is always the owner machine (machine + core count recorded) |

Nothing in this plan claims a number that was not measured; every
`[derived]` / `[hypothesis]` label marks where the arithmetic stops and
the measurement must happen.

## 9. Open questions for the owner (answer at the GO, or anytime before)

1. **Stale remote branches** (visible in the Arena UI, from old sessions):
   5× `arena/…-bestai` (none merged into `main`),
   `backup/rounds-12-18-pre-arena-merge`, `revert-59-…` — delete with
   owner approval? (R19: nothing destructive without an explicit yes.)
   I list each branch with its exact status first.
2. **Q4_0 GPU logit tolerance ε** — proposed `1e-3` max-abs (the greedy
   stream must still be identical). OK, or a tighter/looser contract?
3. **lavapipe CI job** (P4.8) — include it? Proposal: yes, main-only; it
   is the first automated GPU execution, ever, in this repo.
4. **Expert-cache default** — proposed 256 MB (`--expert-cache MB`). OK?
5. **Order confirmation** — P0 → P1 → P2 → P3 → P4 as drafted (D5), or a
   different sequence?

---
*Created 2026-12-04 by the planning session (round 22). Every phase awaits
the owner's explicit GO (R17). Baseline record: §3. Research trail (2026
sources, verified per R26): llama.cpp Vulkan backend design, LunarG SDK
distribution facts, NDK OpenMP status, bitnet.cpp ternary kernels, the
dotLLM F32-widening finding.*
