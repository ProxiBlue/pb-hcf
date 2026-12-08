# Changelog

## [0.7.0] - 2026-12-08

### Changed

- **How-to videos and docs/tutorials are go-live steps (Lucas 2026-12-08).** "videos and docs/tutorials must always only ever come on the final steps. before go live. at this point in a plan the features can change." and "at a git merge to live (or even uat) the question must be asked: make video tutorial / video docs?". `post-plan-howto-video` no longer appends a `NNN-howto-video.md` task: it moves every video/tutorial/user-docs task out of the DAG (`_golive-NNN-*.md`) and writes `_golive.md` (checkbox list + the how-to video contract, recorded from the committed build) and a `## Go-live steps` section in `_plan.md`. `post-implementation-howto-video` no longer checks for a voiced mp4 before the commit (the build is not final): it checks the go-live list and never blocks. The mp4 checks moved to proxiblue-skills `/deploy-check` (`golive-check.py`), which asks the owner at every push to live or uat. `post-commit-build-summary` lists the open go-live steps. Origin: Craft Ready stitch-decoder plan, where mid-plan videos would have recorded a wireframe viewer, a broken schema and the wrong thinking level.

### Added

- **How-to video pair: `post-plan-howto-video` + `post-implementation-howto-video` (2026-12-03).** Owner directive (Lucas), global: "all features must get a narrated howto video that is part of its documentation". `post-plan-howto-video` (`post-plan`, order 28, after `post-plan-design-system` 25, before `post-plan-dag-check` 30 so the new task is layered) classifies the plan as feature or exempt (bug/security fixes, refactors, upgrades, copy changes, small additions, tooling/CI/tests/docs/infra; a `howto-video: skip <reason>` line in `_plan.md` overrides; unsure = feature) and, for a feature with no video task, appends a final `NNN-howto-video.md` that depends on every other task, with a `## How-to video contract`: Playwright recording of the real UI at 1920x1080 on dev/review with demo data, an assembly spec, `narration.json` in the owner's voice style, voiced through the shared self-hosted voice (fleet skill `local-voice`, `voice-local` on the host; never ElevenLabs, never silent or captions-only), source in `docs/videos/<feature>/`, rendered mp4 in gitignored `out/`, uploaded unlisted/private by the owner or the project's upload skill, and linked from the feature's doc page (`video: rendered, awaiting upload` until then). Projects with their own video pipeline (Craft Ready `scripts/video/`) keep it and its extra rules; the docs folder README points at it. Writes `_howto_video_check.md`. `post-implementation-howto-video` (`post-implementation`, order 60, after `mutation-tester` 45 and HCF's `standards-enforcer` 50, before `security-quorum` 70) checks the result: README Voice + Video lines, valid ordered `narration.json`, a recorder script, a voiced mp4 with an audio stream long enough for the last line (ffprobe, or an `hdlr`/`soun` box check when ffprobe is missing), no ElevenLabs, mp4s ignored and unstaged, and the doc-page link; PASS or PUSHBACK per missing item; exempt plans PASS with the reason. Writes `_howto_video_review.md`. Enrollable set 23 → 25 (`--enable-all` list, wire table, python/drupal/node recipes now 18 agents, README); `pipeline-audit` knows both artefacts. Fleet rule: `claude-skills-central/rules/reference/hcf-plan-orchestrate.md` § "Every feature gets a narrated how-to video".
- **Design-system gate: `post-plan-design-system` + `post-implementation-design-review` + `scripts/design-token-check.sh` (2026-11-27).** Owner directive (Lucas): when a build does design or frontend GUI work, it must use the project's design system. Origin: PdfToVec / Craft Ready had 94 distinct hard-coded colours, about 10 CSS variables and inline `<style>` in 43 of 60 pages, so every UI change improvised. `post-plan-design-system` (`post-plan`, order 25) finds the plan's UI (Rule-2) tasks and requires an approved or waived `.claude/design-system.md` (new template `templates/design-system.md`), else BLOCK (owner decision). It writes a `## Design system` section into each UI task: the tokens and components to use, no new raw values, new tokens or components go into the design system first, screenshot and token-check acceptance. New pages or big visual changes with no linked Claude Design are flagged NEEDS-DESIGN (advisory). `post-implementation-design-review` (`post-implementation`, order 35) runs the token check, screenshots the changed pages at 1440x900 and phone 390x844 with the project's Playwright, looks at them, and returns PASS or PUSHBACK. `scripts/design-token-check.sh` is deterministic and read-only: it reports added lines in changed UI files that hard-code a colour (hex, rgb, hsl or oklch in a colour property, or Tailwind arbitrary), a font family or a font size, exempting the tokens files and globs named in `.claude/design-system.md`. Exit 0 clean / 1 raw values / 2 could not check. Tests: `scripts/design-token-check.test.sh` (16 cases, gawk and mawk). Enrollable set 21 → 23 (`--enable-all` list, wire table, recipes, README); `pipeline-audit` knows both artefacts. Fleet rule: `claude-skills-central/rules/reference/design-system.md`.
- **`pre-commit-composer-drift` + `scripts/composer-drift-check.sh` — composer drift is a deterministic pre-commit gate, not a plan task (2026-11-16).** Origin: pvcpipesupplies #351 (2026-08-05). `pre-plan-graphiti-recall` surfaced a composer-prune incident, plan-create wrote it into the plan as a standalone "composer integrity audit" task, the task went to a `tdd-worker`, and the worker improvised a `git stash` + `stash drop` that wiped three finished tasks' uncommitted work. The script is read-only: `composer.lock` in the working tree vs a ref (default `HEAD` = what this run changed; a merge-base or `COMPOSER_DRIFT_BASE` covers the whole branch) → packages removed/added/re-versioned, plus `composer install --dry-run` to prove `vendor/` matches the lock and the lock is not stale. Exit 0 clean / 1 drift / 2 could not check (never a silent pass). The agent (`pre-commit`, order 5, before `pre-commit-adversarial-pass`) runs it once and only decides whether the plan declared the change: PASS, BLOCK (owner decision) or SKIPPED. No-op without `composer.json`. `pre-plan-graphiti-recall` now marks composer-drift findings "covered by pre-commit-composer-drift" and ends its block with a planner note: no read-only audit/verify/gate tasks from recall findings. Enrollable set 20 → 21 (`--enable-all` list, wire table, README). Tests: `scripts/composer-drift-check.test.sh` (19 cases).
- **`drupal` stack.** Wire `--stack=drupal`; auto-detect `composer.json` + (`web/core/lib/Drupal.php` | `core/lib/Drupal.php` | `"drupal/core` in composer.json), checked after magento. Playbooks = python allow-list (graphiti, security, bugsink, logs, prod-shape) + constitution; codegraph/xhgui/visual/bricklayer skipped with no `wires.json` rows. Drupal fence text + recipe row (same 16-agent set as python). Agents: `security-defensive-auditor` "Drupal controls" catalogue (routing access, CSRF tokens, Twig/render-array XSS, DB placeholders, accessCheck, File API, secrets out of config/sync, flood); `security-static-analyst` Drupal sinks; `pre-commit-adversarial-pass` runs the rector step with Drupal-wiring judgment (services/routing YAML, hooks, plugins); `issue-sentinel` drupal fallback = `drush watchdog:show`; `mutation-tester` drupal default pathspec `web/modules/custom`; `post-plan-playwright-bucket-split` / `post-plan-manual-test-plan` Drupal Rule-2 files + spec dir `tests/`. `scripts/rector-check.sh` auto-scopes to `web/modules/custom` + `web/themes/custom` when there is no `app/code` (override: `RECTOR_PATHSPEC`). First consumer: ittools/ihop (2026-10-21).
- **`node` stack (TypeScript/Node.js).** Wire `--stack=node`; auto-detect `package.json` with no `composer.json`/`pyproject.toml`/`requirements.txt`, checked after magento → drupal → python (Magento/Hyvä + Drupal repos have a `package.json` too). Playbooks = python allow-list + constitution; codegraph/xhgui/visual/bricklayer skipped with no `wires.json` rows. Node fence (security wording: route/input validation, injection, XSS, SSRF, secrets; `@tsconfig.json` type-check/lint line instead of rector) + recipe row (same 16-agent set). Agents: `mutation-tester` Stryker path (`node_modules/.bin/stryker`, `--mutate` scoped to changed src/lib TS/JS, scores from `reports/mutation/mutation.json`, PASS-with-note + install hint when absent); `pre-commit-adversarial-pass` node Step 4 = `tsc --noEmit` + biome/eslint on staged files via the lockfile's package manager, judges behaviour-changing findings; `security-defensive-auditor` "Node / TypeScript controls"; `security-static-analyst` Node sinks (Kysely/Knex/Prisma/Drizzle raw SQL, `child_process`, `fs` traversal, `fetch` SSRF, `dangerouslySetInnerHTML`, prototype pollution, `VITE_*`/`NEXT_PUBLIC_*` secrets, LLM prompt injection); `security-adversarial-tester` Node surfaces/payloads + `pnpm audit`/`yarn npm audit`; `issue-sentinel` node fallback = `logs/*.log` + `.ddev/*.log`; `post-plan-playwright-bucket-split` / `post-plan-manual-test-plan` / `post-batch-playwright-churn` Node Rule-2 files, vitest/jest fast bucket, spec dir `playwright.config` `testDir` → `e2e/`. `security.md` playbook gains a Node section; `/pb-hcf:modernization-sweep` refuses on node. No new scripts.
- **`logs` playbook** (`templates/playbooks/logs.md`) — uat/prod server + app logs via the fleet `logs-uat`/`logs-prod` MCP servers (VictoriaLogs, read-only, tenant forced by token). Sits beside `bugsink`: Bugsink for the exception, logs for the traffic/log lines around it; replaces SSH log reads. Verified LogsQL recipes (status mix, 5xx, slow backend, Magento file+level, ±2m around a Bugsink event). Wire probe = token present + one 5m query; on both stacks (python allow-list extended). Magento fence also gains the missing `bugsink` pointer line. First installed by hand on pvcpipesupplies 2026-10-13.

## [0.6.0] — 2026-10-08

### Added — stack awareness (`python` | `magento`); Magento behaviour unchanged

- **Wire `--stack=python|magento`.** Auto-detect: `composer.json` + (`app/etc` or `bin/magento`) → magento; `pyproject.toml`/`requirements.txt` without `composer.json` → python; anything else → magento (pre-0.6.0 behaviour). Recorded as `"stack"` in `.claude/wires.json` (missing key = magento). Python installs `graphiti`, `security`, `bugsink`, `prod-shape` + constitution only; `codegraph`, `xhgui`, `visual`, `bricklayer` are skipped with **no** `wires.json` rows. Python fence text has no "Magento wiring" / `rector.php`; points at `[tool.ruff]` + `scripts/ruff-check.sh`. New recipe row: `--stack=python --enable=<16-agent python set>`. Warns when `codegraph-reviewer` is enrolled on python.
- **`pre-flight-check`** — probes only `wires.json` rows (stated explicitly; python wires never BLOCK on codegraph). Protected branches read from `.claude/constitution.md` (`protected_branches: a, b` line, or the `**Protected branches**` bullet with `e.g.` removed); else default live/uat/main/master.
- **`mutation-tester`** — runner abstraction: `vendor/bin/infection` → existing path unchanged; else mutmut (`.venv/bin/mutmut` / `uv run mutmut`) on changed src `.py` (excl. tests/, conftest.py, scripts/, migrations), kill rate + covered kill rate computed with Infection semantics, same PASS/PUSHBACK/PASS-with-note contract + `_mutation_tester.md`. `.claude/testing.md` may declare `mutation_paths`, `mutation_min_msi`, `mutation_min_covered_msi` (mutmut floors; Infection keeps `infection.json5`).
- **`codegraph-reviewer`** — coverage parser accepts Cobertura (coverage.py) as well as Clover; path `var/coverage.xml` → `coverage_xml:` in testing.md → `coverage.xml`. SKIP path unchanged.
- **Security trio** — `security-defensive-auditor` gains a "Python / FastAPI controls" catalogue (Depends auth on every router, CSRF for cookie-session forms, argon2/bcrypt, cookie flags, CORS, httpx redirects + SSRF, Jinja autoescape, rate limiting, pydantic-settings secrets never logged, Stripe/Pin webhook signature verification), chosen by stack. `security-static-analyst` gains FastAPI/Python sinks. `security-adversarial-tester` runs audits from `$(git rev-parse --show-toplevel)` (was hard-coded `/var/www/html`) and gains a `uv.lock`/`requirements.txt` pip-audit path. All three + `security-quorum` skip the codegraph probe when no codegraph row is wired.
- **`issue-sentinel`** — log fallback paths from `log_paths` (testing.md or wires.json) if declared; python default `.ddev/uvicorn.log` (journald is prod-only, skipped). Bricklayer triage remains wires.json-gated.
- **`post-plan-manual-test-plan` / `post-plan-playwright-bucket-split` / `post-batch-playwright-churn`** — stack-neutral wording; e2e spec dir from `e2e_spec_dir:` in testing.md (fallback magento path / `tests/e2e`); python fast bucket = pytest + `httpx.ASGITransport`; `gh-comment-hidden.sh` resolved by checking container then host path.
- **`pre-commit-adversarial-pass`** — python: ruff-diff judgment replaces the rector step; FastAPI auth-path hints. New `scripts/ruff-check.sh` mirrors `rector-check.sh` (exit 0 when ruff absent/clean, 1 + diff when fixes proposed).
- **Templates** — `templates/sentry-python/README.md` (`sentry-sdk[fastapi]` init keyed on `<PREFIX>_SENTRY_DSN`, environment tag, `traces_sample_rate=0`, `send_default_pii=False`, one Bugsink project per environment); `templates/mutmut/README.md` (`[tool.mutmut]` example, current + legacy key names). Playbooks `security.md`, `bugsink.md`, `graphiti.md` gain Python notes (Magento content kept).
- **`/pb-hcf:modernization-sweep`** — refuses on python stack, pointing to `ruff check --select UP --fix`.

### Added (post-0.5.0, folded into 0.6.0)

- **Pipeline-agent fixes from pvcpipesupplies #519 (2026-10-01).**
  - **Hook verdict contract** — every enrollable agent now ends by appending `- <ts> <name> <phase>/<order>: <VERDICT> — <note>` to `<plan-dir>/_hook_verdicts.md` (`pre-plan` agents → `.claude/plans/_pre_plan_verdicts.md`; no plan dir exists yet). Print-only / prose-only agents (`post-commit-verify-handoff`, `-build-summary`, `-build-timing`, `pre-flight-check`, `pre-plan-graphiti-recall`, `post-plan-playwright-bucket-split`) are now provably fired. `pre-mortem` gains `Bash` for the append.
  - **`pipeline-audit` rewritten** — expected list from `scripts/discover-hooks.sh` (frontmatter fallback; `wires.json.enrollments` is a prose object in some projects); evidence = verdict line OR existing artefact OR commit trailer; new classes `PHASE-NOT-RUN` (no timing start marker) and `UNVERIFIABLE` (plan-create evidence checked and absent — plan predates contract) are explained, not FAIL; `PARTIAL (k/N batches)` for per-batch agents; rows built + counted by script (the audit had reported 5, then 7, then 6). Always writes `_pipeline_audit.md`; chatroom thread (REST) ONLY on an unexplained NO-EVIDENCE/PARTIAL — was every run. Fixed the incident-recall evidence glob (`task-*.md` → `[0-9]*.md`, real task file naming). Verified against pps `512-…` (18/18 evidenced from the hand-written table) and `shq-selection-enforce-519`.
  - **`post-commit-build-timing`** — jq interval model: unclosed starts reported as `UNCLOSED` (was silent), overlapping intervals reported under `Concurrent:` with wall-clock `union` (was summed past 100%), hook intervals containing another phase flagged `end marker written late`; `test-suite*` windows with no test-gate record within 5 min of the end marker and >30 min quiet are `IDLE`, excluded from test time. Writer side: hcf seed `plan-orchestrate` Build Timing gains close-before-move-on rules + a jq close-guard.
  - **New `post-plan-dag-check`** (`post-plan`, order 30) — script-layered DAG tree + batch widths, size-1 batches flagged "is this dependency real?", additive instrumentation tasks auto-moved to batch 1 unless they import earlier-task code. Writes `_dag_check.md`.
  - **New `post-batch-playwright-churn`** (`post-batch`, order 40) — counts e2e records per task in the batch window from `.git/claude-test-gate/evidence.jsonl`, PUSHBACK "extract to unit" above 8. Pairs with pb-hcf-playwright-tdd's new testing.md "Playwright run budget".
  - **Wire `--refresh`** — re-copies bodies of already-enrolled pb-hcf agents (keeps their stamp). Plain re-runs skip enrolled agents, so existing projects need `/pb-hcf:wire --enable-all --refresh`. Enrollable set 18 → 20.

- **`security-quorum` — scope = the change, out-of-scope high/critical → owner ticket (2026-09-26).** All three specialists tag each finding `in_scope` + `scope_reason` (in scope = code the change adds/modifies, or pre-existing code it newly reaches, exposes or worsens; deps only when added/bumped/newly called) and vote on in-scope findings only. Moderator Step 4b raises one deduped GitHub issue (label `security-quorum`, assignee `$PB_HCF_SECURITY_TICKET_ASSIGNEE`, default `ProxiBlue`) per unrebutted out-of-scope critical/high; out-of-scope medium/low are dropped. Report + graphiti episode list the tickets. Owner direction: quorum should care about the current plan/code/build, not the entire codebase.

- **`security-quorum` — FAIL / NEEDS-REVIEW is now an owner gate (2026-09-26).** Report ends with a verbatim `STOP — owner decision required` line on FAIL/NEEDS-REVIEW, and hard rule 7 frames suggested fixes as owner options, not orchestrator instructions. Paired with fleet rule `hcf-plan-orchestrate.md` § owner gate. Origin: pvcpipesupplies #462, where 3 quorum-suggested fixes were near-useless, wrong-path, or contradicted an owner decision (chatroom thread `d40cd3c8`). Existing enrollments carry the old copy in `.claude/agents/security-quorum.md` — re-run `/pb-hcf:wire --enable=security-quorum` per project to pick it up.

- **`simplify-pass` — rewritten advisory → MANDATORY simplify→test loop (2026-08-31 → 09-01).** A follow-up audit found plan runs since enrollment (e2e-final-gate in pps + lcd, 2026-08-28/30) with ZERO recorded simplify-pass verdicts anywhere — no artefact, no commit trailer — so "was the advisory PUSHBACK ever actioned" was unanswerable, and the honest answer was almost certainly "never". Rewrite (operator decision): same slot (`post-implementation`@25, before every reviewer), but the agent now (1) adds ladder rung 6 — comment noise: added comments that narrate the next line, restate the code, or talk to the reviewer get cut; a comment survives only when it states a constraint the code can't show (standards-enforcer is formatting-only, forbidden from this axis); (2) APPLIES its cuts itself (Edit added to tools), re-runs the project tests per `<testing>` after each iteration, and loops find→cut→test up to 3 times until no rung fails — so codegraph/graphiti/mutation/security reviewers always see already-simplified, already-green code; (3) reverts any test-breaking cut from its own file backups ONLY (git stash/checkout/restore/reset explicitly banned — 2026-08-05 stash-incident lesson) and downgrades it to an advisory note; (4) Writes the full applied/reverted/advisory record to `<plan-dir>/_simplify_pass.md`. PUSHBACK status removed — findings are applied, reverted-with-reason, or advisory-in-artefact; nothing rides on an unread report. BLOCK only when the suite was red before it touched anything. `pipeline-audit` updated: `_simplify_pass.md` absence is now a silent-skip signal (was: inline-only fallback). Companion deterministic gate for ad-hoc (non-plan) commits landed in `~/claude-skills-central/hooks/pre-commit-audit.sh` (blocking narration-comment scan on staged added lines).

- **`simplify-pass` — new enrollable agent, `post-implementation` order 25 (before `codegraph-reviewer`@30).** Closes a real gap found via usage telemetry: the general-purpose `/simplify` and `/code-review` skills are registered fleet-wide but showed ZERO real invocations across every session transcript ever scanned — nobody was reaching for them, and it turned out the pipeline's existing reviewers (`codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, `mutation-tester`) all explicitly disclaim the reuse/simplification/efficiency axis ("NOT a style reviewer"), and `standards-enforcer` is scoped to pure style, forbidden from touching behavior. `simplify-pass` reviews the plan's whole diff against a YAGNI→reuse→stdlib→abstraction-load-bearing ladder, returns PASS or advisory PUSHBACK (file:line + a concrete suggested cut) — never blocks the commit, never edits code itself. Wire's enrollable-agent table grows to **17 agents**; `--enable-all` now includes it. `pipeline-audit`'s inline-only-reviewer list updated to include it (no plan-dir artefact, evidenced via commit-trailer/verdict-log fallback like the other inline reviewers).

- **`post-plan-playwright-bucket-split` + `pre-batch-playwright-floor-guard` — 2 new enrollable agents, first use of the `pre-batch` hook point (7 → 8 hooks in active use).** Land the JS-unit-first / Playwright-coverage-floor discipline from `pb-hcf-playwright-tdd` v0.4.1's `testing.md` into the actual task-file authoring and spawn-time enforcement, without touching HCF source (`hcf:plan-create`/`hcf:tdd-worker` stay untouched — confirmed against this repo's own "HCF source untouched" principle before designing these).
  - `post-plan-playwright-bucket-split` (`post-plan`, order 15 — between `devils-advocate`@10 and `pre-mortem`@20, and well before `post-plan-manual-test-plan`@50 so it mines the already-split sections). Splits each Rule-2 task's flat `## Requirements (Test Descriptions)` into `## Requirements — JS unit` + `## Requirements — Playwright` buckets by classifying each existing requirement (real browser/DOM/network/iframe/morph/session needed, or not), backfills `**Domain**:` frontmatter (checkout|payment|order|other), self-verifies via `playwright-floor-guard.sh`, and explicitly refuses to fabricate weak Playwright items just to pass the floor — under-floor tasks it can't confidently complete are surfaced under "Items for your consideration" for human authoring instead. Idempotent (skips files already split).
  - `pre-batch-playwright-floor-guard` (`pre-batch`, order 10 — first agent ever enrolled at this hook point; fires before every batch spawn including the first, so no separate `pre-implementation` companion was needed). Thin, deterministic, haiku-tier re-check of `playwright-floor-guard.sh` before each spawn — catches a task file thinned below the floor after `post-plan-playwright-bucket-split` ran (manual edit, or a prior batch's tdd-worker self-editing its own task file). Reports `STATUS: BLOCK` naming the specific task(s) to exclude from that batch's spawn; does not fix anything itself.
  - New hook script this pair depends on: `~/claude-skills-central/hooks/playwright-floor-guard.sh` (deterministic exit-code guard, same pattern as push-guard.sh/git-tree-guard.sh/test-gate.sh — landed 2026-08-06, fixed 2 integration bugs found during design: a heading-level mismatch that would have permanently blocked every floor-domain task, and a bold-markdown frontmatter-tag mismatch that would have silently let untagged floor-domain tasks bypass the floor entirely. Both caught and fixed before landing, tested against fixtures matching the real template).
  - Wire's enrollable-agent table grows to **16 agents at 8 hook points**; `--enable-all` now includes both. Not enabled by default anywhere (matches "ships dormant" convention) — opt in per project via `/pb-hcf:wire --enable=post-plan-playwright-bucket-split,pre-batch-playwright-floor-guard`.
  - Origin: host chatroom thread `480b71f6` (2026-08-06/07) — pvcpipesupplies proposal to shift Rule-2 default from Playwright-always to JS-unit-first, approved with a required deterministic coverage-floor amendment after review flagged that the original prose-only "why not JS unit" guardrail would have let checkout/payment coverage thin silently. Mid-review also surfaced and fixed an unrelated pb-chatroom MCP identity-forging bug (see `pb-chatroom` v0.4.1 changelog) on the same thread.

- **`templates/playbooks/xhgui.md` — runtime-performance playbook (AP-1 wire consolidation).**
  Absorbs the standalone `hcf-xhgui` skeleton into the multi-playbook wire. DDEV xhprof's
  `xhgui` mode stores traces in MariaDB `xhgui.results`, so the playbook is pure SQL — no MCP
  wrapper. Covers: URL wall-time/memory aggregates, trend, hotspot + SQL-query-count extraction
  from the profile JSON, before/after regression compare via `perf-compare.sh` (central skills
  `scripts/`), and the opt-in `perf-gate.sh` commit gate (`.claude/perf-gate.json`, fails
  open). Head restructured to the standard `## Authority scope` + defer-to-siblings convention
  (defers to codegraph / bricklayer / bugsink / prod-shape). Wire probe added (non-fatal,
  two-part): `xhprof_mode` in `.ddev/config.yaml` + `SELECT COUNT(*) FROM xhgui.results`;
  playbook installs unconditionally — it documents how to enable capture. pps was hand-wired
  ahead of this (fence pointer already present); its `.claude/xhgui.md` predates AP-1 Phase
  3/4 — re-run `/pb-hcf:wire` there to pick up the perf-compare/gate sections.

### Changed (post-0.5.0, unreleased)

- **Graphiti reachability probes gain backoff-retry (3 attempts, 0s/3s/6s) instead of a single unguarded `get_status` call.** Root-caused via `uptactics/m2_pvcpipesupplies#427` comment 5257349695 (2026-08-11 18:40 UTC): `pre-plan-graphiti-recall` skipped recall claiming "Neo4j backend is DOWN". Confirmed real — neo4j container logs show a deliberate `shutdown initiated by request` at 18:30:01 UTC (~18s restart window), timestamp-matched to the nightly `graphiti-backup` cron's offline-dump cycle (02:30 AWST = 18:30 UTC; heartbeat `2026-08-12T02:30:13+08:00`, `12s`), not a crash (RestartCount=0, no OOMKill). A single-shot probe landing in that ~15-20s window reads the whole stack as down even though it self-heals in seconds. Applied the same retry to all 6 places in this plugin that call `mcp__graphiti__get_status` bare: `pre-flight-check` (the BLOCK gate — most critical, was aborting plan-create outright on this blip), `pre-plan-graphiti-recall`, `pre-implementation-incident-recall`, `graphiti-reviewer`, `security-static-analyst`, `security-quorum`. Still-down-after-3-attempts behavior unchanged (fail open / SKIPPED, never hard-fails except pre-flight's existing BLOCK) — this only closes the false-negative window, doesn't change what happens on a genuine outage.

- **Code-graph backend swap: the legacy licensed code-graph tool → pb-codegraph (native).** The
  fleet code graph now runs on pb-codegraph (https://github.com/ProxiBlue/pb-codegraph). All
  references to the previous licensed tool are purged from this repo:
  - MCP tool names: `mcp__<legacy-server>__{list_repos,find_symbol,impact,context,query}` →
    `mcp__pb-codegraph__*` (same five tool names, new server id `pb-codegraph`) across every
    agent's `tools:` frontmatter and prose.
  - Agent rename: the code-graph reviewer (formerly named after the legacy tool) →
    **`codegraph-reviewer`** (frontmatter `name:`, title, all cross-references in wire SKILL,
    README, pipeline-audit, mutation-tester, post-commit-build-summary, security playbook,
    graphiti-reviewer). Enrollment semantics unchanged (`post-implementation`, order 30, mode
    single).
  - Playbook rename: the code-graph playbook template (formerly named after the legacy tool) →
    **`templates/playbooks/codegraph.md`** (installs as `.claude/codegraph.md`); authority scope
    and the bricklayer arbitration cross-reference preserved.
  - Liveness probe: the old `curl :4747` HTTP check → **`pb-codegraph health --registry
    "${PB_CODEGRAPH_REGISTRY:-.ddev/pb-codegraph/registry.json}"`** exit-0 (`status: "green"`)
    check, in `pre-flight-check`, `codegraph-reviewer`, the security agents, and wire's probe
    table / `wires.json` example.
  - NOTICE / plugin.json / marketplace.json updated to reference pb-codegraph.
  - Historical entries below were reworded in place to the new names (rename-only; no
    behavioral history rewritten).

## [0.5.0] — 2026-07-31

**Verification spine.** Four new enrollable agents, a new `post-batch` hook point, and a batch of
supporting templates/skills/docs that close plan-quality, test-quality, runtime-error, and
pipeline-proof gaps left open by v0.4.x. Wire's enrollable-agent table grows from 10 to **14
agents at 7 hook points** (`pre-plan`, `post-plan`, `pre-implementation`, `post-batch`,
`post-implementation`, `pre-commit`, `post-commit`); `--enable-all` now enrolls all 14.

### Added

- **`pre-mortem` agent** (`post-plan`, order 20, single) — prospective failure analysis. Assumes
  the freshly created plan already failed in production, works backwards to the most plausible
  causes ranked by likelihood × blast radius, then checks each against the plan's task
  requirements as CONFIRMED-COVERED or UNCOVERED. Distinct lens from `devils-advocate`
  (gap-finding forward from the plan vs failure-backwards from an assumed incident); runs after
  it (order 10) and before `post-plan-manual-test-plan` (order 50).
- **`mutation-tester` agent** (`post-implementation`, order **45**, single) + `templates/infection/`
  (`infection.json5.dist` + README) — tests-that-test-the-tests. Runs Infection mutation testing
  scoped to the plan's changed PHP files only (`app/code/**`, excluding generated/vendor/fixtures),
  gates on a min-MSI threshold, and returns PASS or PUSHBACK listing every surviving mutant
  (file:line + mutator) so tdd-workers strengthen assertions instead of gaming coverage. Runs once
  per plan, after `graphiti-reviewer` (40) and before `standards-enforcer` (50).
- **`issue-sentinel` agent** (**new `post-batch` hook point**, order 30, single) +
  `templates/sentry/README.md` — runtime-error gate. After each batch, queries the central
  Bugsink error tracker for issues `first_seen` since the batch started (project +
  `HCF_RELEASE`-filtered), triages via bricklayer `diagnose-error` where wired, and returns PASS
  or structured PUSHBACK with `friendly_id` + stacktrace excerpt + suspected file:line. Falls
  back to a thin `var/report` + cron-stderr scan when Bugsink is unreachable. Writes
  `_issue_sentinel.md` to the plan dir every batch — first agent to use pb-hcf's `post-batch`
  hook point. `templates/sentry/README.md` documents the per-project `justbetter/magento2-sentry`
  install that feeds Bugsink.
- **`pipeline-audit` agent** (`post-commit`, order 90, single) — proves which enrolled pipeline
  phases actually fired vs silently skipped this run. Mechanizes the
  hcf-build-integration-gaps lesson (built-but-never-fired integrations). Derives the
  expected-agent list from `.claude/wires.json` enrollments, maps each to a documented evidence
  artefact, and posts a PASS/FAIL verdict via chatroom MCP (else writes `_pipeline_audit.md` in
  the plan dir). Runs last, tail of `post-commit`, so any artefact another agent could have
  written already exists on disk before the audit runs.
- **`templates/playbooks/bricklayer.md`** — runtime-resolved-truth playbook for the
  `inchoo/magento-bricklayer` MCP (DI preferences, merged plugin chains, live EAV, actual DB
  schema, error triage). Probe-gated install: `/pb-hcf:wire` only copies it when
  `vendor/bin/bricklayer` is detected on the target project; unreachable projects get a
  `reachable: false` + install-hint entry in `wires.json` instead. `codegraph.md` gains a
  cross-reference: on a resolution disagreement between the static graph and the live app, trust
  bricklayer.
- **`templates/constitution.md`** — immutable project-invariants template. `/pb-hcf:wire` installs
  it once to `.claude/constitution.md` (install-without-overwrite — an existing file is never
  touched). `pre-flight-check` WARNs (does not BLOCK) when it's missing. `pre-implementation-incident-recall`
  copies it, verbatim and idempotently, into each plan dir as `_constitution.md` once the plan dir
  exists, so every tdd-worker and reviewer carries the invariants without re-deriving them.
- **`/pb-hcf:interview` skill** — pre-plan clarity-scored scope builder. Interviews the user one
  question at a time (Harper Reed pattern), scores the emerging spec across Goal / Constraints /
  Success Criteria / Context (0–5 each), and refuses handoff to `/hcf:plan-create` below threshold
  16/20. Auto-triggers on vague build asks ("flesh out scope", "spec this out", …) — no explicit
  invocation required.
- **`/pb-hcf:modernization-sweep` skill** — apply-mode rector for *existing* custom Magento code.
  Exactly one `app/code/<Vendor>/<Module>` × one ruleset per invocation off the ordered ladder
  (`UP_TO_PHP_83` → code-quality → type-declaration → dead-code), its own
  `modernize/<module>-<set>` branch, dirty-tree + protected-branch refusals, a post-apply
  idempotency dry-run, the module's unit tests, then hand-off to the standard review chain. Never
  merges itself. Designed as bounded, ralph-loop-friendly grind work; tracks progress in
  `.claude/modernization-state.json`.
- **`templates/rector/`** (`rector.php.dist` + README) — deterministic PHP 8.3 modernization
  convention for Magento custom code: code-quality + type-declaration + dead-code rector sets,
  custom-namespace `withPaths()` placeholder, and a `withSkip()` list encoding known
  Magento-plugin-breaking rules (readonly classes/properties, unused-constructor/plugin-param
  removal, dynamic-property completion) with a one-line WHY each.
- **`scripts/rector-check.sh`** — deterministic dry-run gate: rector against changed
  `app/code/**/*.php` files only, non-empty proposed-transform diff = exit 1. Documented for
  `post-batch` / `pre-commit` use.
- **`templates/otel/otel.env.dist` + `services/otel/README.md`** — Claude Code OTLP telemetry
  for the fleet: client-side env template (`CLAUDE_CODE_ENABLE_TELEMETRY`,
  `OTEL_METRICS_EXPORTER`, `OTEL_EXPORTER_OTLP_ENDPOINT`, per-project resource attributes) and a
  collector-options doc (SigNoz vs Langfuse vs plain otel-collector→file, mirror-of-bugsink
  singleton pattern, what metrics matter). Docs + env only for 0.5.0 — no collector deployment
  ships yet.
- **`docs/release-tagging.md`** — the `HCF_RELEASE=<plan-name>#<batch-n>` convention that ties
  Bugsink events and `magento2-sentry` releases to a specific plan/batch, consumed by
  `issue-sentinel`'s `first_seen`-since-batch-start query.
- **Wire — bugsink probe.** `/pb-hcf:wire` (and `--reprobe`) now probes the central Bugsink
  instance, sourcing credentials from `~/.pb-hcf/bugsink.env` (never hardcoded), treating HTTP
  `200` **or** `401` as reachable (either proves the service answered), and recording a separate
  `BUGSINK_DSN_<PROJECT>`-presence boolean in `wires.json`.
- **Wire — bricklayer probe.** `/pb-hcf:wire` detects `vendor/bin/bricklayer`, captures its CLI
  version, and records the result (or an install hint) in `wires.json`'s `playbooks[]`.

### Changed

- **`skills/wire/SKILL.md`** — enrollable-agent table grows from 10 to 14 rows (adds
  `pre-mortem`, `issue-sentinel`, `mutation-tester`, `pipeline-audit` at their intended
  `phase`/`order`/`mode`); "ships N enrollable agents" prose and `--enable-all` shorthand list
  updated to all 14 names; new "verification spine only" row added to the recommended
  enrollment-sets table.
- **`agents/pre-flight-check.md`** — new constitution check: WARN (not BLOCK) when
  `.claude/constitution.md` is missing, since adoption is gradual and this hook runs before a
  plan dir exists to copy into.
- **`agents/pre-implementation-incident-recall.md`** — new Step 0: copies
  `.claude/constitution.md` into the plan dir as `_constitution.md` once the plan dir provably
  exists, independent of graphiti reachability, idempotent on re-run.
- **`agents/pre-commit-adversarial-pass.md`** — new Step 4 (renumbering the verdict-build step to
  5): judges `scripts/rector-check.sh`'s contested transforms — public method signature changes,
  dead-code removal, and constructor changes near plugin/observer/`di.xml` wiring rector's own
  skip-list doesn't cover — citing file:line + the specific Magento mechanism at risk.
- **`templates/playbooks/codegraph.md`** — adds a defer-to-bricklayer line for "what actually
  resolves at runtime" questions, since pb-codegraph's static snapshot can't see env-specific module
  enablement.
- **`services/bugsink/README.md`** — documents the wire integration (probe semantics, DSN-presence
  check) and points at `docs/release-tagging.md` for the `HCF_RELEASE` convention.
- **`.claude-plugin/plugin.json` / `.claude-plugin/marketplace.json`** — version 0.4.9 → 0.5.0;
  descriptions updated from "10 enrollable agents at 5 hook points" to "14 enrollable agents at
  7 hook points", with `post-batch` added to the hook list and the new agents folded into the
  capability summary.
- **`README.md`** — agents table gains `pre-mortem` / `issue-sentinel` / `mutation-tester` /
  `pipeline-audit` with phase/order (mutation-tester at order 45, distinct from the reviewer pair
  at 30/40); skills table gains `/pb-hcf:interview` and `/pb-hcf:modernization-sweep`; playbook
  table gains `bricklayer.md`; new "Other templates" table covers constitution/rector/infection/
  sentry/otel/release-tagging/rector-check.sh; default-enrollment-knobs table reordered to show
  where each new agent sits relative to the existing pipeline; Status table gains a v0.5.0 row.

## [0.4.9] — 2026-07-05

Third revision on the reviewer-tier question. Reverts v0.4.8's fable pins — reviewers inherit again — but this time the rule is refined to reflect the intent: **operator-controlled review tier via `/model` swap for outcome A/B testing**.

- **→ inherit (was fable in v0.4.8):** `codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor`, `pre-commit-adversarial-pass`. Same set as v0.4.7 — `model:` line removed from frontmatter.
- **HCF-upstream (local drift):** `hcf/agents/devils-advocate.md` also unpinned (was fable in v0.4.8).

**Intent:** run session=fable for a high-stakes plan → reviews use fable. Drop session=opus for cost-sensitive iteration → reviews use opus. Drop session=sonnet to A/B test outcomes at a lower tier without any file edits. Reviewers dial with the session.

**Known caveat:** if Claude Code's Task-subagent model resolution follows immediate-caller precedence rather than top-level session (semantics not publicly documented), unpinned reviewers dispatched from `plan-orchestrate` (which has explicit `model: sonnet`) may inherit sonnet, silently downgrading review depth. Two mitigations documented in `~/claude-skills-central/rules/model-tiering.md`: (a) unpin `plan-orchestrate` too (local drift on HCF upstream), or (b) empirically verify per plan via transcript metadata and re-pin if the downgrade materialises.

## [0.4.8] — 2026-07-05

Re-pin review agents to `model: fable`. Rule refined: reviewers are non-negotiable, pin explicitly to the ceiling — do NOT rely on session-inheritance since harness precedence for Task-dispatched subagents (parent-caller vs top-level session) is not guaranteed to bubble up.

- **→ fable (7 review agents):** `codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor`, `pre-commit-adversarial-pass`. Same set as v0.4.6; reverts the v0.4.7 unpinning.
- **`~/claude-skills-central/rules/model-tiering.md`** updated: "inherit for verify/security/final-judge" clause removed; replaced with "**fable (or strongest available)**: verify / security / final-judge / review-panel stages. Pin explicitly — do NOT rely on inheritance from the calling skill or session." Reviewers get their own row; `inherit` is now reserved for orchestration + hard-design skills.
- **HCF-upstream (local drift):** `hcf/agents/devils-advocate.md` also re-pinned to `model: fable`. Will re-drift on `plugin update hcf@hcf`.

**Why the flip-flop:** v0.4.7 assumed session-model inheritance (semantics A: sub-agents fall back to top-level session tier). Operator called out the risk that Claude Code may use parent-caller inheritance (semantics B: sub-agents inherit `plan-orchestrate`'s explicit sonnet). Under B, unpinned reviewers would silently downgrade to sonnet — unacceptable for review depth. Pinning fable removes the ambiguity: reviewers always run at ceiling regardless of harness precedence rules.

## [0.4.7] — 2026-07-05

Align with the new fleet model-tiering rule: verify/security/final-judge stages **inherit** from session, no explicit override. Session ceiling controls their tier — fable when the operator is on fable, opus when on opus, etc.

- **inherit (was fable):** `codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor`, `pre-commit-adversarial-pass`. The `model:` line is removed from each frontmatter — Task dispatch inherits the parent session model.

**Why the revert:** the `~/claude-skills-central/rules/model-tiering.md` rule (added 2026-07-05, auto-loaded fleet-wide) explicitly states that verify/security/final-judge stages should NOT carry a model override — the operator's session tier is the ceiling. v0.4.6 pinned these to `fable` which zeroed that flexibility (opus-session runs would still burn fable on reviews). Per the rule, cheap writers + expensive skeptics = skeptics inherit the current expensive tier, they don't hard-code one.

**HCF-upstream (local drift, will re-drift on next `plugin update hcf@hcf`):** `hcf/agents/devils-advocate.md` — `model: fable` line removed → inherit. Recommend the operator run session on fable (or opus + effort xhigh) when a plan-critique or security-quorum fires and pay the cost from the ceiling, not the pin.

**Untouched from v0.4.6:** `skills/wire` stays at `model: sonnet` (installer, not review — explicit tier is correct there per rule's "sonnet for writing code"). Non-review agents unchanged.

## [0.4.6] — 2026-07-04

Fable-era model targeting: review agents PROMOTED to fable, non-review paths held at sonnet/haiku. Assumes the operator runs the session on fable as the main orchestrator.

- **→ fable (7 review agents):** `codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor`, `pre-commit-adversarial-pass`. Deep judgment on impact analysis, historical conflict detection, security consensus, and last-chance adversarial pass — fable's reasoning depth pays back the per-call cost when it catches issues that opus would miss.
- **`skills/wire/SKILL.md`** — explicit `model: sonnet` added so `/pb-hcf:wire` no longer inherits the session model (previously would run on fable when the operator was in fable mode — wasted spend on a playbook installer).

**HCF-upstream review agents NOT touched:** `devils-advocate` and `standards-enforcer` remain at opus. Local override would drift on the next `plugin update hcf@hcf`. Recommend upstream PR: promote `devils-advocate` to fable (post-plan critique is exactly the review depth fable is worth); leave `standards-enforcer` at opus (structured rule check, doesn't need fable).

**Non-review tiers unchanged:** `tdd-worker` (sonnet — many invocations), 4 retrieval/templated agents (sonnet), 2 mechanical agents (haiku). Ceiling read of "fable for planning + review only" would have left the review agents at opus; assignment read (this release) makes them USE fable.

## [0.4.5] — 2026-07-02

Model tier optimization across the bundled agents — sonnet/haiku where reasoning depth is not the bottleneck, opus preserved everywhere judgment matters. Cuts per-plan token spend without weakening the review/security gates.

- **→ haiku (2):** `pre-flight-check` (yes/no artefact + branch + probe check, deterministic), `post-commit-verify-handoff` (prints an ASCII box with a slash command, purely mechanical).
- **→ sonnet (4):** `pre-plan-graphiti-recall`, `post-plan-manual-test-plan`, `pre-implementation-incident-recall`, `post-commit-build-summary` — structured retrieval + templated output; sonnet handles cleanly and `pre-implementation-incident-recall` fires per-task so the cost multiplier compounds.
- **opus kept (7):** `codegraph-reviewer`, `graphiti-reviewer`, `security-quorum`, the 3 security specialists (`security-static-analyst` / `security-adversarial-tester` / `security-defensive-auditor`), `pre-commit-adversarial-pass`. All judgment-heavy — dropping tier here loses signal.

**Not touched (upstream HCF):** `devils-advocate` (opus, kept), `standards-enforcer` (opus, could drop to sonnet upstream), `tdd-worker` (sonnet, kept). HCF is `markshust/hcf`; local edits would drift on plugin update — recommend the standards-enforcer drop go via upstream PR instead.

**Not touched (skills):** `hcf:plan-create` is deliberately session-model bound — swap the session to fable before invoking, back to opus after (or use the `UserPromptSubmit` fable-reminder hook shipped in `~/claude-skills-central/hooks/` fleet-wide).

## [0.4.4] — 2026-07-01

**Requires:** HCF ≥ 2.0.0 (frontmatter-based hook enrollment; `.claude/pipeline.md` retired).

verify-feature contract wired into the post-plan agent — task files now carry the slug/test_name binding that tdd-worker honors at implementation time.

- **`agents/post-plan-manual-test-plan.md`** — new Step 4.5: after writing `.claude/test-plans/<ticket>.yml`, APPEND a `## Verify-feature contract` block to every per-task plan file (`.claude/plans/<plan-name>/NNN-*.md`) whose Requirements back a story with `spec_file` set + `manual_only: false`. Block carries the exact `story_slug` / `test_name` / `spec_file` triple plus the wrap instruction. Idempotent — re-running the agent replaces existing contract blocks rather than appending duplicates.
- **STATUS: PASS** output now reports a `Contracts:` line counting patched task files.
- **`README.md`** — new `## Requirements` section makes the HCF ≥ 2.0.0 hard dependency explicit (prior mentions were prose-only). Documents the install order: `hcf@hcf` → `/hcf:project-setup` → `pb-hcf@pb-hcf` → `/pb-hcf:wire --enable-all`.

**Why:** without this, `/proxiblue-skills:verify-feature` aborted at pre-flight because YAML story slugs never appeared as `// @story: <slug>` in any spec file — the tdd-worker had no signal at spec-authoring time that the contract existed. Pairs with `pb-hcf-playwright-tdd v0.4.0`, which teaches `testing.md` how to honor the block this agent writes.
