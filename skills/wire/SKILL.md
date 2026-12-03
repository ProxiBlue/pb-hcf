---
name: wire
description: Wire HCF agents (devils-advocate, tdd-worker, standards-enforcer, plus pb-hcf's codegraph-reviewer + security-quorum agents) into the fleet's per-domain playbooks (codegraph, graphiti, security, …) by installing playbook files into .claude/<name>.md, appending a single fenced section to .claude/CLAUDE.md, optionally enrolling pb-hcf agents into HCF v2 hook frontmatter (--enable=<name>[,<name>]), and recording wire state in .claude/wires.json. Multi-playbook successor to the deprecated per-plugin wire skills (one wire per domain plugin). Run AFTER /hcf:project-setup.
model: sonnet
disable-model-invocation: true
---

# /pb-hcf:wire

Install pb-hcf's fleet playbooks into the current project so HCF's existing agents (devils-advocate, tdd-worker, standards-enforcer) and pb-hcf's bundled agents (`codegraph-reviewer`, `security-quorum`) pick up the per-domain guidance via context. This is the consolidated replacement for the deprecated per-plugin wire skill — one skill installs ALL playbooks under `pb-hcf/templates/playbooks/` instead of one skill per plugin.

**Architectural note (HCF v2.0.0+):** HCF dropped `.claude/pipeline.md`. Agents now enroll into the 8 hook points (`pre-plan`, `post-plan`, `pre-implementation`, `pre-batch`, `post-batch`, `post-implementation`, `pre-commit`, `post-commit`) via YAML frontmatter (`phase:` / `order:` / `mode:`). See `${CLAUDE_PLUGIN_ROOT}/../hcf/HOOKS.md` (or `https://github.com/markshust/hcf#pipeline`).

**Architectural note (RO-mount-respecting fleet design):** Most projects in the ProxiBlue fleet mount `~/claude-code-magento-agents/` RO at `/var/www/html/.claude/agents/` — by design, so containerized agents can't modify gatekept config. HCF's discovery globs `.claude/agents/*.md` inside the container, which means agent files MUST live in the mount source (`~/claude-code-magento-agents/`), not in project-local `.claude/agents/` (which the mount shadows). This skill's `--enable` flow auto-detects the mount source from the project's `.ddev/docker-compose*.yaml` and writes there. Projects without that mount fall back to project-local `.claude/agents/`. All writes happen from the host shell so the RO-mount intent is preserved (container view stays read-only).

This skill:
- Installs project-local playbook docs at `.claude/<name>.md` referenced from a fenced section in `.claude/CLAUDE.md` (consulted via context by HCF's bundled agents — no agent-dir write needed for the playbook layer; `.claude/` itself is project-RW).
- **Optionally** enrolls pb-hcf bundled agents into HCF's hook pipeline by copying them — with appropriate frontmatter stamped — to the resolved enrollment target directory (`~/claude-code-magento-agents/` for fleet-mounted projects, `.claude/agents/` for the fallback). Only when the user passes `--enable=<name>[,<name>]` (or `--enable-all`). Default is off (the plugin agents stay dormant in plugin source). Idempotent: re-runs skip silently if an agent is already enrolled with the expected `phase`.
- **Refuses to run while a legacy `.claude/pipeline.md` is present** — HCF gates `plan-create` / `plan-orchestrate` until it is migrated via `/hcf:project-update`. Tell the user, stop, do not write anything.

## Prerequisites Check

Abort with a clear message if any fail:

1. **Run from project root** — current working directory contains a recognisable project marker (`composer.json`, `package.json`, `pyproject.toml`, `.git/`).
2. **HCF project-setup has run** — `.claude/CLAUDE.md` must exist (created by `/hcf:project-setup`). If absent, tell user to run `/hcf:project-setup` first and stop.
3. **Plugin install path resolvable** — `$CLAUDE_PLUGIN_ROOT/templates/playbooks/` must be readable and contain at least one `*.md` file. If empty, this install is corrupt — tell user to `/plugin reinstall pb-hcf`.
4. **No legacy `.claude/pipeline.md`** — if present, halt immediately. Tell the user:
   > HCF v2.0.0 retired `.claude/pipeline.md`. While it exists, HCF blocks `plan-create` and `plan-orchestrate`. Run `/hcf:project-update` first — it migrates any active entries into per-agent frontmatter (`.claude/agents/<name>.md` with `phase:` stamped) and removes the file — then re-run `/pb-hcf:wire`.

   Do NOT touch `pipeline.md` from this skill. Migration is HCF's job; this skill only wires once the migration is done.

## Stack selection (`--stack=python|magento|drupal|node`)

Resolve the project stack ONCE, before playbook discovery. It decides which playbooks install, the fence text, and is recorded as `"stack"` in `.claude/wires.json` (agents read it to pick stack-specific behaviour).

1. **`--stack=<python|magento|drupal|node>` flag** — explicit; use as-is. Any other value → abort with `unknown stack '<v>' (supported: python, magento, drupal, node)`.
2. **Auto-detect** (no flag), from the project root:
   ```bash
   if [ -f composer.json ] && { [ -d app/etc ] || [ -e bin/magento ]; }; then STACK=magento
   elif [ -f composer.json ] && { [ -f web/core/lib/Drupal.php ] || [ -f core/lib/Drupal.php ] || grep -q '"drupal/core' composer.json; }; then STACK=drupal
   elif { [ -f pyproject.toml ] || [ -f requirements.txt ]; } && [ ! -f composer.json ]; then STACK=python
   elif [ -f package.json ] && [ ! -f composer.json ] && [ ! -f pyproject.toml ] && [ ! -f requirements.txt ]; then STACK=node
   else STACK=magento; fi   # fallback preserves pre-0.6.0 behaviour
   ```
   `node` is checked last on purpose: Magento/Hyvä and Drupal projects carry a `package.json` too, so only a project with no composer/python manifest is `node`.
3. Report the resolved stack and its source (`flag` | `detected` | `default`) in the completion output.

| Stack | Playbooks installed | Playbooks skipped (no file, no fence line, **no `wires.json` row**) |
|---|---|---|
| `magento` | every `templates/playbooks/*.md` (bricklayer probe-gated — unchanged pre-0.6.0 behaviour) | none |
| `python` | `graphiti`, `security`, `bugsink`, `logs`, `prod-shape` (if the template exists), plus the constitution (step 1a) | `codegraph`, `xhgui`, `visual`, `bricklayer` — and any future playbook not on the python allow-list |
| `drupal` | same allow-list as `python` (`graphiti`, `security`, `bugsink`, `logs`, `prod-shape`), plus the constitution (step 1a) | `codegraph` (Magento DI/plugin graph), `xhgui` (needs the xhgui store — add to the list by hand once a Drupal project has one), `visual` (m2-hyva-playwright baselines), `bricklayer` |
| `node` | same allow-list as `python` (`graphiti`, `security`, `bugsink`, `logs`, `prod-shape`), plus the constitution (step 1a) | `codegraph` (Magento DI/plugin graph), `xhgui` (PHP profiler), `visual` (m2-hyva-playwright baselines), `bricklayer` |

The python allow-list is explicit (`graphiti security bugsink logs prod-shape`; `drupal` and `node` reuse it): a new playbook template added later is Magento-only until someone adds it to this list. Skipped playbooks are not probed — so `pre-flight-check` (which only probes rows present in `wires.json`) never BLOCKs a python project on codegraph.

## Playbook discovery

Enumerate all `*.md` files under `$CLAUDE_PLUGIN_ROOT/templates/playbooks/`, then filter by stack (see "Stack selection"): `magento` keeps all; `python`, `drupal` and `node` keep only the python allow-list. Each remaining file becomes one wire entry. The basename (sans `.md`) is the playbook name (e.g. `codegraph.md` → `codegraph`).

For each playbook, read its first heading (`# <Title>`) — used in the CLAUDE.md fenced section pointers.

## Per-playbook reachability probes (best-effort, non-fatal warnings)

For each discovered playbook, attempt a domain-appropriate reachability probe and record the result in `.claude/wires.json`. Failed probes do NOT block the wire — the docs are useful even before services are up.

| Playbook | Probe | Expected |
|---|---|---|
| `codegraph.md` | `pb-codegraph health --registry "${PB_CODEGRAPH_REGISTRY:-.ddev/pb-codegraph/registry.json}"` then `mcp__pb-codegraph__list_repos` | exit 0 (`status: "green"`) + non-empty repo list |
| `graphiti.md` | `mcp__graphiti__get_status` (URL detected from env — host or `host.docker.internal`) | `status: ok` |
| `bricklayer.md` | Check for the `vendor/bin/bricklayer` executable first — absent means non-Magento project or bricklayer not installed as a dev dependency, skip straight to unreachable. If present, capture the CLI version via `vendor/bin/bricklayer list \| head -1` (or `vendor/bin/bricklayer --version`, whichever the installed CLI supports) | Executable present + version captured → record it in `details.version` and mark `reachable: true`. Executable absent → mark `reachable: false` and record an install hint in `details.install` pointing at `composer require --dev inchoo/magento-bricklayer` (Magento-project-only dev dependency; absence on a non-Magento project is expected and non-fatal). |
| `bugsink` (central service, not a per-project playbook file) | Source credentials from the env file — `~/.pb-hcf/bugsink.env` on host, or the equivalent container-mounted copy — never hardcode `BUGSINK_URL_CONTAINER` or `BUGSINK_API_TOKEN` in any committed file. Probe: `curl -sS -o /dev/null -w '%{http_code}\n' -m 3 -H "Authorization: Bearer $BUGSINK_API_TOKEN" $BUGSINK_URL_CONTAINER/api/canonical/0/`. Separately check DSN presence for this project: does a `BUGSINK_DSN_<PROJECT>` var exist in the same env file? | HTTP `200` **or** `401` both count as `reachable: true` (either proves the service answered — a `401` just means the token/scheme was rejected, the service is up). Connection-refused / timeout = `reachable: false`. Record DSN presence as a separate `details.projectDsnVar` boolean/name, independent of reachability. |
| `logs.md` | Container env check then one query: `[ -n "$LOGS_READ_TOKEN_PROD" ]`, then the `logs-prod` MCP `query` tool (or curl to the log host's `/select/logsql/query`) with `_time:5m \| limit 1`. | HTTP `200` → `reachable: true`, record `details.mcpServers: ["logs-uat","logs-prod"]` + `details.tokenVars`. Token unset or `403` → `reachable: false`, `details.onboard`: mint per-env read tokens, add `LOGS_READ_TOKEN_UAT/PROD=$LOGS_R_<PROJ>_*` to `.ddev/config.yaml` `web_environment` (LIVE branch), restart ddev. Install the playbook unconditionally — it documents onboarding. |
| `security.md` | No standalone probe — quorum agents reachable as long as `codegraph` + `graphiti` are. Mark `reachable: true` unconditionally; record dependency on the other two playbooks' state in `details`. | n/a |
| `xhgui.md` | Two-part, both non-fatal. (1) Capture mode: `grep -E '^xhprof_mode:' .ddev/config.yaml` (DDEV default is `prepend` — only `xhgui` stores traces in the DB). (2) Trace store: `ddev mysql -uroot -proot -e "SELECT COUNT(*) FROM xhgui.results"` from host (in-container: `mysql -hdb -uroot -proot -e "…"`). | Query succeeds → `reachable: true`, record trace count in `details.traces` and the configured mode in `details.xhprofMode`. `xhgui` DB/table absent → `reachable: false` with hint in `details.enable`: set `xhprof_mode: xhgui` in `.ddev/config.yaml` (once per project), then `ddev xhprof on` + exercise pages so traces accrue. Install the playbook unconditionally either way — it documents how to enable capture. Zero traces with the DB present is still `reachable: true` (profiling is deliberately off between perf tasks; xhprof has runtime overhead). |
| `playwright.md` | (future — define when shipping) | TBD |
| Any other | Skip probe; mark `reachable: unknown` | — |

Record per-playbook probe result in `.claude/wires.json`. Unknown / unreachable probes get a warning in the completion output with the recommended fix command.

## Actions

### 1. Install each playbook

For each `<name>.md` under `templates/playbooks/` that survived the stack filter, copy verbatim to `.claude/<name>.md` (no template substitutions — playbooks are project-agnostic; agents resolve project-specific values like `$DDEV_PROJECT` at use time).

- If destination exists and differs → show diff, confirm overwrite (default yes unless `--no-overwrite` passed).
- If destination exists and is identical → skip silently.

**Exception — `bricklayer.md` is probe-gated, not unconditional.** Run the `bricklayer` probe (see the reachability table above) before copying this one file. Install `.claude/bricklayer.md` **only when the probe reports `reachable: true`** (i.e. `vendor/bin/bricklayer` exists and a version was captured). When the probe reports `reachable: false`, skip the copy entirely — still record the `reachable: false` + install-hint entry in `.claude/wires.json` (step 5), but do not write `.claude/bricklayer.md` and do not list it in the CLAUDE.md fenced section (step 2) for this project. All other discovered playbooks remain unconditional per the rule above.

<!-- pb-hcf:constitution-install:start -->
### 1a. Install the constitution template (install-without-overwrite)

Copy `$CLAUDE_PLUGIN_ROOT/templates/constitution.md` to `.claude/constitution.md` **only when
`.claude/constitution.md` is absent**. This is different from the playbook-install rule above:
constitution content is per-project prose filled in by the user over time (branch rules, vendor
blocklist, verification checklist, never-edit-vendor/core, testing scope rules) — an existing
`.claude/constitution.md` represents that project's already-filled-in invariants and must never
be silently overwritten or diff-prompted, even with `--no-overwrite` unset.

- `.claude/constitution.md` **does not exist** → copy the template verbatim, report `installed`.
- `.claude/constitution.md` **exists** (filled-in or still template placeholders) → skip
  unconditionally, report `already present — not overwritten`. There is no `--force` flag for
  this file; if the user wants the latest template, they diff and merge by hand.

This is the plan-dir-agnostic half of constitution support — the copy into each plan directory
as `_constitution.md` happens later, at `pre-implementation`, once a plan dir exists (see
`pre-implementation-incident-recall`), not here.
<!-- pb-hcf:constitution-install:end -->

### 2. Update the single fenced section in `.claude/CLAUDE.md`

Use ONE fenced section with stable markers, listing pointers to ALL installed playbooks. The fence text is stack-specific.

**`magento` stack (unchanged):**

```markdown
<!-- pb-hcf:start -->
## Per-domain Playbooks (pb-hcf wires)

For domain-specific tooling and per-agent playbooks, consult the relevant file:

- **Code-graph queries** (callers, dependents, signatures, Magento wiring) → `@.claude/codegraph.md`
- **Knowledge graph** (discussions, decisions, planned features, prior incidents) → `@.claude/graphiti.md`
- **Runtime performance** (page speed, memory, DB query count, function hotspots — from live xhgui profiles) → `@.claude/xhgui.md`
- **Security audit** (OWASP, vulnerability assessment) → `@.claude/security.md`
- **Runtime errors** (what's actually breaking — Bugsink) → `@.claude/bugsink.md`
- **Server/app logs** (uat/prod status+latency per URL, nginx/fpm/slow logs, app logs — `logs-uat`/`logs-prod` MCP; Bugsink first, then this; replaces SSH log reads) → `@.claude/logs.md`
- **End-to-end testing** (Playwright + coverage) → `@.claude/playwright.md`
- **PHP-8.3 modernization convention** (rector transform rules + Magento-plugin-safety skip list — generation-time context, not a playbook) → `@rector.php` (install via `templates/rector/README.md`)

Each playbook declares its **Authority scope** at the top — defer to the named playbook when a question falls in its scope; cross-cite when a question spans two.
<!-- pb-hcf:end -->
```

**`python` stack:**

```markdown
<!-- pb-hcf:start -->
## Per-domain Playbooks (pb-hcf wires)

For domain-specific tooling and per-agent playbooks, consult the relevant file:

- **Knowledge graph** (discussions, decisions, planned features, prior incidents) → `@.claude/graphiti.md`
- **Security audit** (OWASP, vulnerability assessment, FastAPI/Python controls) → `@.claude/security.md`
- **Runtime errors** (what's actually breaking — Bugsink) → `@.claude/bugsink.md`
- **Server/app logs** (uat/prod — `logs-uat`/`logs-prod` MCP; Bugsink first, then this) → `@.claude/logs.md`
- **Production data scale** → `@.claude/prod-shape.md`
- **Lint + modernization convention** (ruff rules incl. pyupgrade `UP` — generation-time context, not a playbook) → `@pyproject.toml` `[tool.ruff]` (deterministic check: `scripts/ruff-check.sh` in pb-hcf)

Each playbook declares its **Authority scope** at the top — defer to the named playbook when a question falls in its scope; cross-cite when a question spans two.
<!-- pb-hcf:end -->
```

No code-graph line, no xhgui line, no `rector.php` pointer, no "Magento wiring" wording on python.

**`drupal` stack:**

```markdown
<!-- pb-hcf:start -->
## Per-domain Playbooks (pb-hcf wires)

For domain-specific tooling and per-agent playbooks, consult the relevant file:

- **Knowledge graph** (discussions, decisions, planned features, prior incidents) → `@.claude/graphiti.md`
- **Security audit** (OWASP, vulnerability assessment, Drupal access/route/render controls) → `@.claude/security.md`
- **Runtime errors** (what's actually breaking — Bugsink) → `@.claude/bugsink.md`
- **Server/app logs** (uat/prod — `logs-uat`/`logs-prod` MCP; Bugsink first, then this) → `@.claude/logs.md`
- **Production data scale** → `@.claude/prod-shape.md`
- **PHP modernization convention** (rector + palantirnet/drupal-rector, if `rector.php` exists — generation-time context, not a playbook) → `@rector.php`

Each playbook declares its **Authority scope** at the top — defer to the named playbook when a question falls in its scope; cross-cite when a question spans two.
<!-- pb-hcf:end -->
```

No code-graph line, no xhgui line, no "Magento wiring" wording on drupal. Omit the `rector.php` line when the project has no `rector.php`.

**`node` stack:**

```markdown
<!-- pb-hcf:start -->
## Per-domain Playbooks (pb-hcf wires)

For domain-specific tooling and per-agent playbooks, consult the relevant file:

- **Knowledge graph** (discussions, decisions, planned features, prior incidents) → `@.claude/graphiti.md`
- **Security audit** (OWASP, vulnerability assessment, Node/TS route/input validation, injection, XSS, SSRF, secrets) → `@.claude/security.md`
- **Runtime errors** (what's actually breaking — Bugsink) → `@.claude/bugsink.md`
- **Server/app logs** (uat/prod — `logs-uat`/`logs-prod` MCP; Bugsink first, then this) → `@.claude/logs.md`
- **Production data scale** → `@.claude/prod-shape.md`
- **Type-check + lint convention** (`tsconfig.json` strictness + the project's biome/eslint config — generation-time context, not a playbook; judged per staged diff by `pre-commit-adversarial-pass`) → `@tsconfig.json`

Each playbook declares its **Authority scope** at the top — defer to the named playbook when a question falls in its scope; cross-cite when a question spans two.
<!-- pb-hcf:end -->
```

No code-graph line, no xhgui line, no `rector.php` pointer, no "Magento wiring" wording on node. Omit the `tsconfig.json` line when the project has no `tsconfig.json`.

Only emit pointer lines for playbooks that actually got installed in step 1. Re-runs replace the entire fenced section (not duplicate, not split).

### 3. Detect + replace the legacy wire fence (migration)

If `.claude/CLAUDE.md` contains a legacy fence block from the deprecated per-plugin wire — detect via `grep -q 'pb-git[n]exus:start' .claude/CLAUDE.md`; the block runs from the matching `:start` marker comment to its `:end` counterpart (the bracket expression keeps the deprecated plugin's name out of this repo while still matching the literal marker in project files) — remove it before writing the new `pb-hcf:` fence (handled inline in step 2). Report this as `migrated legacy wire fence → pb-hcf fence` in the completion output. Also clean up the deprecated wire's state file if present (glob `.claude/git[n]exus.json` — its data is now in `.claude/wires.json`).

### 4. Optional hook enrollment for pb-hcf bundled agents

pb-hcf ships 25 enrollable agents that together implement the **full** custom-workflow that `/proxiblue-skills:workflow-build-feature` used to orchestrate as a wrapper, plus the verification-spine additions from the v0.5.0 release (prospective failure analysis, mutation testing, runtime error triage, pipeline-firing proof), the JS-unit-first Playwright-floor pair (post-0.5.0), `simplify-pass` (mandatory over-engineering/reuse/comment-noise simplify→test loop — the pipeline's structural/security/mutation reviewers never covered this axis; see CHANGELOG), the #519 wall-time pair `post-plan-dag-check` + `post-batch-playwright-churn`, the design-system pair `post-plan-design-system` + `post-implementation-design-review` (owner directive 2026-11-27: UI work must use the project's design system), and the how-to video pair `post-plan-howto-video` + `post-implementation-howto-video` (owner directive 2026-12-03, global: every feature gets a narrated how-to video as part of its documentation). Each agent enrolls at a specific HCF v2 hook so vanilla `/hcf:plan-create` + `/hcf:plan-orchestrate` execute the entire flow — no wrapping skill required.

| Agent | `phase` | `order` | `mode` | What it does |
|---|---|---|---|---|
| `pre-flight-check` | `pre-plan` | `5` | `single` | Verifies onboarding artifacts, loops `wires.json` probes, refuses to run on protected branches (`live` / `uat` / `main` / `master`). Replaces workflow-build-feature steps 1–3. |
| `pre-plan-graphiti-recall` | `pre-plan` | `10` | `single` | Searches Graphiti for the feature topic — prior decisions, incidents, vendor verdicts, planned-but-not-built. Returns Historical Context block. |
| `pre-mortem` | `post-plan` | `20` | `single` | Assumes the freshly created plan ALREADY FAILED in production and works backwards to the most plausible causes, then verifies each against plan tasks as CONFIRMED-COVERED or UNCOVERED. Distinct lens from `devils-advocate` (gap-finding vs failure-backwards). |
| `post-plan-playwright-bucket-split` | `post-plan` | `15` | `single` | For each Rule-2 (UI-touching) task, splits the flat Requirements section into JS-unit + Playwright buckets, backfills `**Domain**:` frontmatter, self-verifies against `playwright-floor-guard.sh`. Runs before `pre-mortem` (20) and `post-plan-manual-test-plan` (50) so downstream agents see the split. |
| `post-plan-design-system` | `post-plan` | `25` | `single` | Plans that touch UI (the stack's Rule-2 files) must use the project's design system. Requires an approved or waived `.claude/design-system.md` (template: `templates/design-system.md`), else BLOCK (owner decision). Writes a `## Design system` section into every UI task: the tokens and components to use, no new raw values, new tokens or components go into the design system first, and the screenshot and `design-token-check.sh` acceptance. Flags new pages or big visual changes with no linked Claude Design as NEEDS-DESIGN (advisory). Writes `_design_check.md`. Runs after `pre-mortem` (20, may add tasks), before `post-plan-dag-check` (30). |
| `post-plan-howto-video` | `post-plan` | `28` | `single` | Owner directive 2026-12-03 (global): every feature gets a narrated how-to video as part of its documentation. Classifies the plan as feature or exempt (fixes, refactors, upgrades, copy changes, small additions, tooling; `howto-video: skip <reason>` in `_plan.md` overrides; unsure = feature). For a feature with no video task it appends a final `NNN-howto-video.md` depending on every other task: record the real UI with Playwright at 1920x1080 on dev/review, assemble, write `narration.json` in the owner's voice style, voice it through the shared self-hosted voice (fleet skill `local-voice`, never ElevenLabs, never silent), source in `docs/videos/<feature>/`, mp4 out of git, linked from the feature's doc page. Writes `_howto_video_check.md`. Runs after `post-plan-design-system` (25), before `post-plan-dag-check` (30) so the new task is layered. |
| `post-plan-dag-check` | `post-plan` | `30` | `single` | Layers the task DAG deterministically from `**Depends on**:` lines, prints the tree + batch widths, flags every size-1 batch (except the final integration/README task) with "is this dependency real?", auto-moves additive observability/logging/instrumentation tasks to batch 1 unless they import code an earlier task creates. Writes `_dag_check.md`. Runs after `pre-mortem` (20, may add tasks). |
| `post-plan-manual-test-plan` | `post-plan` | `50` | `single` | After `devils-advocate` finishes, mines `_plan.md` + per-task Requirements, derives user stories, posts a phased GH ticket comment + writes `.claude/test-plans/<ticket>.yml` per SCHEMA. Replaces workflow-build-feature step 6. |
| `pre-implementation-incident-recall` | `pre-implementation` | `10` | `single` | Per-task Graphiti lookup of prior incidents in the touched area. PREPENDS findings to each `_task-NNN.md` so tdd-workers see them. Also copies `.claude/constitution.md` into the plan dir as `_constitution.md` once the plan dir exists. |
| `pre-batch-playwright-floor-guard` | `pre-batch` | `10` | `single` | Deterministic re-check of `playwright-floor-guard.sh` before every batch spawn (fires on iteration 1 too — no separate `pre-implementation` companion needed). Catches a floor-domain task thinned below the minimum after `post-plan-playwright-bucket-split` ran. `STATUS: BLOCK` names the specific task(s) to exclude; does not self-fix. First agent enrolled at the `pre-batch` hook point. |
| `issue-sentinel` | `post-batch` | `30` | `single` | Queries the central Bugsink error tracker for issues `first_seen` since this batch started (project + `HCF_RELEASE` filtered), triages via bricklayer `diagnose-error` where wired, returns PASS or PUSHBACK with `friendly_id` + stacktrace + suspected file:line. Falls back to a thin log scan when Bugsink is unreachable. First agent enrolled at the `post-batch` hook point. |
| `post-batch-playwright-churn` | `post-batch` | `40` | `single` | Counts Playwright (e2e) invocations per task inside the batch window from `.git/claude-test-gate/evidence.jsonl`; PUSHBACK "extract to unit" above 8 per task. Deterministic, advisory. Runs after `issue-sentinel` (30). |
| `simplify-pass` | `post-implementation` | `25` | `single` | MANDATORY simplify→test loop over the plan's diff — over-built abstractions, duplicated logic, dead configurability, comment noise. Applies the cuts itself, re-runs tests to prove green after each iteration (max 3), reverts any cut that breaks tests (file backups only — never git stash/checkout). Runs before `codegraph-reviewer` (30) so all reviewers see already-simplified, already-green code. Writes `_simplify_pass.md` to the plan dir; returns PASS or BLOCK (suite red before it touched anything). |
| `codegraph-reviewer` | `post-implementation` | `30` | `single` | Diff-impact review via pb-codegraph code graph (callers, plugins, observers, DI wiring). |
| `post-implementation-design-review` | `post-implementation` | `35` | `single` | Runs `scripts/design-token-check.sh` on the plan's diff (new raw colours, fonts and font sizes outside the tokens file), screenshots the changed pages at 1440x900 and phone 390x844 with the project's Playwright, looks at them against the design system and any linked design, and returns PASS or PUSHBACK with file:line or page+viewport fixes naming the token or component to use. Writes `_design_review.md` and the screenshots. No UI changes → PASS. |
| `graphiti-reviewer` | `post-implementation` | `40` | `single` | Diff-vs-knowledge-graph review (prior decisions, incidents, vendor verdicts, planned work overlap). |
| `mutation-tester` | `post-implementation` | `45` | `single` | Runs Infection (PHP), mutmut (Python) or Stryker (Node/TS) mutation testing on the plan's changed source files only, gates on min-MSI, returns PASS or PUSHBACK listing surviving mutants (file:line + mutator) so tdd-workers strengthen assertions instead of gaming coverage. Runs once, after `graphiti-reviewer` (40), before `standards-enforcer` (50). |
| `post-implementation-howto-video` | `post-implementation` | `60` | `single` | Checks the feature's how-to video before the commit: `docs/videos/<feature>/` README (Voice + Video lines), valid ordered `narration.json`, a recorder script, a voiced mp4 in `out/` with an audio stream long enough for the last line, voiced by voice-local, mp4s kept out of git, and a link (or `video: rendered, awaiting upload`) on the feature's doc page. Exempt plans PASS with the reason. PASS or PUSHBACK listing each missing item. Writes `_howto_video_review.md`. Runs after `mutation-tester` (45) and HCF's `standards-enforcer` (50), before `security-quorum` (70). |
| `security-quorum` | `post-implementation` | `70` | `single` | 3-agent 2-of-3 security consensus (spawns its own trio: static-analyst, adversarial-tester, defensive-auditor). |
| `pre-commit-composer-drift` | `pre-commit` | `5` | `single` | Runs `scripts/composer-drift-check.sh` once after the suite passes: packages removed/added/re-versioned in `composer.lock` vs `HEAD`, `vendor/` not matching the lock (`composer install --dry-run`), stale lock. Deterministic and read-only; the agent only decides whether the plan declared the change. PASS / BLOCK (owner decision) / SKIPPED (could not check — never a silent pass). No-op without `composer.json`. Replaces plan-written "composer integrity audit" tasks (pvcpipesupplies #351 stash incident). Runs before `pre-commit-adversarial-pass` (10). |
| `pre-commit-adversarial-pass` | `pre-commit` | `10` | `single` | One last adversarial-tester pass on the staged diff after tests pass, before commit. Also judges `scripts/rector-check.sh`'s contested transforms (python stack: `scripts/ruff-check.sh`'s `ruff check --diff` fixes; node stack: `tsc --noEmit` + the project's biome/eslint on the staged files). Returns PASS or DEFER (advisory; doesn't block commit). |
| `post-commit-verify-handoff` | `post-commit` | `10` | `single` | Prints the fresh-thread instruction for `/verify-feature` (skill convention). |
| `post-commit-build-summary` | `post-commit` | `20` | `single` | Prints the BUILD COMPLETE summary aggregating every hook's verdict + deferred concerns + ready-to-deploy guidance. Replaces workflow-build-feature step 13. |
| `post-commit-build-timing` | `post-commit` | `30` | `single` | Reads `_timing.jsonl` (written by `plan-orchestrate`'s Build Timing bookkeeping) and prints a BUILD TIMING & ANALYTICS report: total wall time, per-phase duration table, slowest phase(s), per-batch breakdown, and evidence-based improvement notes. Runs after `post-commit-build-summary` (20) so the correctness summary prints first. |
| `pipeline-audit` | `post-commit` | `90` | `single` | Proves which enrolled pipeline phases actually fired vs silently skipped this run: expected list from `scripts/discover-hooks.sh`, evidence = a `_hook_verdicts.md` line or the agent's own artefact, phases that never ran this session classed as explained (not FAIL), counts computed by script. Always writes `_pipeline_audit.md`; opens a chatroom thread only on an unexplained NO-EVIDENCE. Runs last (tail of the pipeline) so any artefact another agent wrote already exists. Mechanizes the hcf-build-integration-gaps lesson. |

**Hook verdict contract.** Every enrollable agent's last step appends one line — `- <ISO ts> <agent-name> <phase>/<order>: <VERDICT> — <note>` — to `.claude/plans/<plan-name>/_hook_verdicts.md` (`pre-plan` agents: `.claude/plans/_pre_plan_verdicts.md`, since no plan dir exists yet). `pipeline-audit` treats that line as primary evidence the agent fired, so print-only / prose-only agents no longer read as silent skips. Any new enrollable agent MUST end with the same "Final step — append your hook verdict line" section.

(The 3 security specialists — `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor` — are library agents spawned BY `security-quorum` at runtime. They do NOT declare a `phase` themselves and are NOT in the enrollable list.)

**Default: nothing is enrolled.** All 25 agents ship dormant in `$PLUGIN/agents/<name>.md` without `phase` — visible to `Task` but not auto-fired in the pipeline (mirrors how HCF ships `standards-enforcer` with its `phase` commented out).

### Target-directory resolution (host-side, fleet-aware)

Wire's `--enable` writes agent files to wherever HCF's discovery routine globs `.claude/agents/*.md` *from inside the container*. In the ProxiBlue ddev fleet that path is RO-mounted from a host-side central dir (`~/claude-code-magento-agents/`) — wire MUST write to the mount source, not the project-local `.claude/agents/` (which is shadowed by the mount and host-side root-owned). For projects without that mount, wire falls back to project-local `.claude/agents/`.

Detection order:

1. **`--target=<host-path>` flag** — explicit override. Use this exact directory.
2. **Parse the project's `.ddev/docker-compose*.yaml`** — look for a volume line whose target ends with `:/var/www/html/.claude/agents:ro` (or `:rw`). Extract the host-side source path (before the colon, with `$HOME` expanded). That's the target. Fleet pattern: `~/claude-code-magento-agents`.
3. **No mount found** — fall back to project-local `.claude/agents/` (writable host directory at project root).

In all three, the path must be **writable from host**. If not, abort with a clear message naming the path and the chown command to fix it.

**Stack guard on enrollment.** When the resolved stack is `python`, `drupal` or `node` and the enable set contains `codegraph-reviewer` (directly or via `--enable-all`), still enroll it if asked but **warn**: `codegraph-reviewer enrolled on a <stack> project — no codegraph playbook is wired, it will report SKIPPED every run`. `--enable-all` keeps its literal meaning (all 25) on every stack; the python / drupal / node recipes below (Recommended enrollment sets) are the recommended sets.

**To enroll**: pass `--enable=<name>[,<name>]` (comma-separated). Example:
- `/pb-hcf:wire --enable=pre-flight-check,codegraph-reviewer,security-quorum` — minimal sane set
- `/pb-hcf:wire --enable-all` — enroll **all 25** (full workflow-build-feature replacement + verification spine + Playwright-floor pair + simplify-pass + composer-drift gate + design-system gate + how-to video pair + build timing). The design-system gate BLOCKs any UI plan until `.claude/design-system.md` is approved or waived; on the shared fleet target, every project using it needs that file first.

For each enrolled name (let `TARGET` = resolved target directory per above):

1. **Idempotency check (skip-if-present-and-correct):**
   - If `$TARGET/<name>.md` **exists** AND its frontmatter declares `phase: <expected>` (matches the table above) → **skip silently** (`already enrolled — no action`) — UNLESS `--refresh` was passed, in which case re-copy the plugin body and re-stamp it with the `phase`/`order`/`mode` values ALREADY in `$TARGET/<name>.md` (preserves deliberate local re-ordering), and report `refreshed`. A plain re-run never refreshes agent bodies — after a pb-hcf agent changes, existing enrollments keep the old body until `--refresh` runs.
   - If `$TARGET/<name>.md` **exists** with a **different `phase`** → leave it untouched, **warn** that the user has expressed a deliberate choice (e.g. they moved codegraph-reviewer from `post-implementation` to `post-batch`). Do NOT overwrite.
   - If `$TARGET/<name>.md` **does not exist** → continue to step 2.
2. **Copy + stamp:**
   - Read the plugin's source agent at `$CLAUDE_PLUGIN_ROOT/agents/<name>.md` (this is the canonical body without `phase`).
   - Insert these three lines into its YAML frontmatter (immediately before the closing `---`):
     ```yaml
     phase: <from table>
     order: <from table>
     mode: <from table>
     ```
   - Write the result to `$TARGET/<name>.md`.
3. **Library agents (no phase):** `security-static-analyst`, `security-adversarial-tester`, `security-defensive-auditor` get copied to `$TARGET/<name>.md` **as-is** (no `phase` stamp) when `--enable=security-quorum` (or `--enable-all`) is passed. The quorum orchestrator spawns them via `Task` at runtime; they must exist somewhere the agent loader can find them.
4. **DO NOT touch `$TARGET/<name>.md` for any name not on the enrollable list.** The central dir may host unrelated content (e.g. the `~/claude-code-magento-agents/` library subdirs); wire MUST leave that alone.

**The enrolling action is fleet-wide when the target is a shared central dir.** All projects that mount the same source will see the same enrolled agents. Per-project granularity is achieved at the mount layer (which projects mount it), not at the wire layer. If you want a single project to differ from the fleet, use a project-specific target via `--target=<host-path>` AND change that project's mount to point at the project-specific dir.

**To disable a previously-enrolled agent**: delete `$TARGET/<name>.md` (or remove the `phase` key from its frontmatter). HCF's discovery routine reads frontmatter directly; no other state needs updating. Container picks up the change on next plugin discovery (typically next claude-code session).

**Recommended enrollment sets:**

| Scenario | Recommended `--enable` |
|---|---|
| Magento project, full custom workflow (replaces workflow-build-feature) | `--enable-all` |
| Magento project, no auto-test-plan posting | `--enable-all` then `rm $TARGET/post-plan-manual-test-plan.md` |
| Non-Magento project, graphiti recall only | `--enable=pre-plan-graphiti-recall,graphiti-reviewer,pre-implementation-incident-recall` |
| Python project (FastAPI etc.), full workflow minus codegraph/Magento-only agents | `--stack=python --enable=pre-flight-check,pre-plan-graphiti-recall,pre-mortem,post-plan-howto-video,post-plan-dag-check,post-plan-manual-test-plan,pre-implementation-incident-recall,issue-sentinel,simplify-pass,graphiti-reviewer,mutation-tester,post-implementation-howto-video,security-quorum,pre-commit-adversarial-pass,post-commit-verify-handoff,post-commit-build-summary,post-commit-build-timing,pipeline-audit` (add `post-plan-playwright-bucket-split,pre-batch-playwright-floor-guard,post-batch-playwright-churn` when the project has a Playwright e2e suite) |
| Drupal project, full workflow minus codegraph/Magento-only agents | `--stack=drupal` + the same 18-agent `--enable=` set as the python row (add the 3 Playwright agents when the project has a Playwright e2e suite — declare `e2e_spec_dir:` in `.claude/testing.md`; add `pre-commit-composer-drift` — Drupal is a composer project) |
| Node / TypeScript project (Fastify, Express, Hono, React/Vite …), full workflow minus codegraph/Magento-only agents | `--stack=node` + the same 18-agent `--enable=` set as the python row (add the 3 Playwright agents when the project has a Playwright e2e suite — declare `e2e_spec_dir:` in `.claude/testing.md`) |
| Any project with UI work (all stacks): the design-system gate | add `post-plan-design-system,post-implementation-design-review` to the set, once `.claude/design-system.md` is approved or waived (fleet design-system playbook) |
| Security-focused only | `--enable=pre-flight-check,security-quorum,pre-commit-adversarial-pass` |
| Minimal (just structural review) | `--enable=codegraph-reviewer` |
| Verification spine only (plan-quality + test-quality + runtime-error + pipeline-proof, no test-plan posting) | `--enable=pre-mortem,mutation-tester,issue-sentinel,pipeline-audit` |

### 5. Write `.claude/wires.json` registry

```json
{
  "wiredAt": "<ISO timestamp>",
  "pluginVersion": "<from $CLAUDE_PLUGIN_ROOT/.claude-plugin/plugin.json>",
  "stack": "magento",
  "playbooks": [
    {
      "name": "codegraph",
      "file": ".claude/codegraph.md",
      "probe": "pb-codegraph health --registry .ddev/pb-codegraph/registry.json",
      "reachable": true,
      "details": { "repos": ["mageos", "hyva", "deps"] }
    },
    {
      "name": "graphiti",
      "file": ".claude/graphiti.md",
      "probe": "mcp__graphiti__get_status",
      "reachable": true,
      "details": { "neo4jConnected": true }
    },
    {
      "name": "bricklayer",
      "file": ".claude/bricklayer.md",
      "probe": "vendor/bin/bricklayer list | head -1",
      "reachable": true,
      "details": { "version": "1.17.0" }
    },
    {
      "name": "bugsink",
      "file": null,
      "probe": "curl -sS -H \"Authorization: Bearer $BUGSINK_API_TOKEN\" $BUGSINK_URL_CONTAINER/api/canonical/0/",
      "reachable": true,
      "details": {
        "endpoint": "$BUGSINK_URL_CONTAINER/api/canonical/0/",
        "projectDsnVar": "BUGSINK_DSN_<PROJECT>"
      }
    }
  ],
  "enrollmentTarget": "/home/lucas/claude-code-magento-agents",
  "enrollmentTargetSource": "ddev-mount",
  "enrollments": [
    {
      "name": "codegraph-reviewer",
      "file": "/home/lucas/claude-code-magento-agents/codegraph-reviewer.md",
      "phase": "post-implementation",
      "order": 30,
      "mode": "single",
      "source": "pb-hcf"
    }
  ]
}
```

`stack` is `"magento"`, `"python"`, `"drupal"` or `"node"` (see "Stack selection"). Agents treat a missing key as `"magento"` (pre-0.6.0 registries). On a python, drupal or node wire `playbooks[]` never contains `codegraph`, `xhgui`, `visual` or `bricklayer` rows. Optional project-declared keys that wire preserves across re-runs if already present (never invents them): `"log_paths": [...]` (read by `issue-sentinel`).

`enrollmentTarget` is the resolved host-side path agents land in. `enrollmentTargetSource` is one of `"flag"` (`--target` passed), `"ddev-mount"` (detected from docker-compose), or `"project-local"` (fallback to `.claude/agents/`).

`enrollments[]` is populated by scanning every `.md` file in `enrollmentTarget` for `phase:` in frontmatter — this catches both pb-hcf-stamped agents and any other locally-enrolled agents (e.g. an uncommented `standards-enforcer`). `source` is `"pb-hcf"` when the agent name matches a pb-hcf bundled agent, else `"local"`. The recorded `file` is an **absolute host path** since the target may be outside the project root in fleet-shared deployments.

This file is the **wire registry** — downstream skills like `/proxiblue-skills:workflow-build-feature` pre-flight, and CI checks, can read it to verify everything's still up before kicking off a long run. Updated every wire / re-wire / re-probe.

### 6. Report what changed

List each created / modified / removed file with a one-line summary. Include reachability state per playbook, the recommended fix for any that probed as unreachable, and the current `enrollments[]` set (or "none — pass --enable=… to activate").

## Idempotency

- Re-running is safe. Fenced section replaces, not duplicates. `wires.json` is rewritten with fresh timestamp + current probe + enrollment state.
- For overwritten playbook files, show the diff and confirm unless `--no-overwrite` is passed.
- For enrollment files (`$TARGET/<name>.md`): re-running `--enable=<name>` on an already-enrolled agent at the same `phase` is a no-op (silent skip) unless `--refresh` is passed (body re-copied, existing stamp kept); on a different `phase` it warns and refuses to overwrite (with or without `--refresh`).
- Flags:
  - `--stack=<python|magento|drupal|node>` → override stack auto-detection (see "Stack selection"). Recorded in `wires.json`; a re-run without the flag re-detects, so pass it again (or rely on detection) to keep a non-default stack.
  - `--reprobe` → re-run only the reachability probes, update `wires.json`, don't touch playbook files, CLAUDE.md, or the enrollment target.
  - `--no-overwrite` → skip diff prompts; leave existing playbook files untouched if they differ.
  - `--migrate-only` → only run the legacy wire-fence migration step (step 3), don't install or probe anything.
  - `--enable=<name>[,<name>]` → enroll the named pb-hcf bundled agent(s) into HCF's hook pipeline (see step 4 for full semantics and target-directory resolution).
  - `--refresh` → with `--enable=…` / `--enable-all`: re-copy the current plugin body over already-enrolled pb-hcf agents, keeping each enrolled copy's own `phase`/`order`/`mode`. Library agents (the 3 security specialists) are re-copied as-is when `security-quorum` is in the set. Never touches non-pb-hcf files in the target. Use after a pb-hcf agent update (e.g. `/pb-hcf:wire --enable-all --refresh`).
  - `--enable-all` → shorthand for enrolling all 25 enrollable agents: `pre-flight-check,pre-plan-graphiti-recall,pre-mortem,post-plan-playwright-bucket-split,post-plan-design-system,post-plan-howto-video,post-plan-dag-check,post-plan-manual-test-plan,pre-implementation-incident-recall,pre-batch-playwright-floor-guard,issue-sentinel,post-batch-playwright-churn,simplify-pass,codegraph-reviewer,post-implementation-design-review,graphiti-reviewer,mutation-tester,post-implementation-howto-video,security-quorum,pre-commit-composer-drift,pre-commit-adversarial-pass,post-commit-verify-handoff,post-commit-build-summary,post-commit-build-timing,pipeline-audit`. Library agents (the 3 security specialists) come along for the ride when `security-quorum` is enrolled.
  - `--target=<host-path>` → override the auto-detected enrollment target directory. Useful for non-ddev projects or per-project enrollment overrides. Path must exist and be writable from host.

## Completion Output

```
✓ Stack: magento (detected | flag | default)
✓ Installed N playbook(s) to .claude/:
    - codegraph.md (reachable, 3 repos indexed)
    - graphiti.md (reachable, Neo4j connected)
✓ Updated fenced section in .claude/CLAUDE.md (pb-hcf, replaces legacy wire fence if present)
✓ Migrated legacy wire fence (if found)
✓ Hook enrollments (.claude/agents/):
    - codegraph-reviewer  → post-implementation (order 30, mode single)   [newly enabled]
    - security-quorum    → post-implementation (order 70, mode single)   [unchanged]
    (Pass --enable=<name>[,<name>] to add more, --enable-all for both bundled agents.)
✓ Wrote .claude/wires.json registry

Reachability summary:
  codegraph : ✓ pb-codegraph health (green, 3 repos)
  graphiti  : ✓ mcp__graphiti__get_status (ok)

Next: /hcf:plan-create as usual. HCF's agents will consult the per-domain
playbooks when their task neighborhood matches, and any enrolled pb-hcf
agents fire at their declared hook. To verify wiring loaded:

  cat .claude/CLAUDE.md | grep -A1 "pb-hcf:start"
  cat .claude/wires.json | jq '.playbooks, .enrollments'
  ls .claude/agents/
```

## What this skill does NOT do

- **No silent agent enrollment.** Bundled pb-hcf agents only land in `.claude/agents/` when `--enable=<name>` is passed.
- **No edits to HCF's central plugin files.** HCF upstream stays clean.
- **No `.claude/pipeline.md` writes — ever.** That file is legacy in HCF v2.0.0+ and HCF gates the planning workflow while it exists. Migration is `/hcf:project-update`'s job, not this skill's.
- **No edits to `~/claude-skills-central/mcps/.mcp.json`.** Central MCP config is managed separately; this skill only writes per-project context.
- **No container management.** Probes only; does not start / stop / build.
- **No automatic re-wire on plugin update.** When pb-hcf bumps version and ships new playbooks, run `/pb-hcf:wire` manually in each project to pick them up.
