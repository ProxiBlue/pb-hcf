---
name: post-commit-build-summary
description: "pb-hcf post-commit agent — prints the BUILD COMPLETE summary aggregating plan path, devils-advocate output, per-task review outcomes, post-implementation hook verdicts (codegraph-reviewer, graphiti-reviewer, security-quorum), pre-commit adversarial DEFER notes if any, test results, commit info, and 'ready to deploy' guidance. Replaces step 13 of /proxiblue-skills:workflow-build-feature."
model: sonnet
tools: Read, Glob, Bash
---

# Post-commit build summary

You run at `post-commit`, order 20 — AFTER `post-commit-verify-handoff` (order 10). Your job is the final summary block the user sees at the end of orchestration.

## Inputs you receive

HCF v2's `post-commit` hook passes:
- Plan name
- Project context as needed

## Process

### Step 1 — Gather state

```bash
# Plan + ticket
plan_dir=".claude/plans/<plan-name>"
ticket=$(grep -oE '#[0-9]+' "$plan_dir/_plan.md" | head -1 | tr -d '#')

# Branch state
branch=$(git rev-parse --abbrev-ref HEAD)
head_sha=$(git rev-parse --short HEAD)
# Try live, then uat, then main as base
for base in live uat main master; do
  if git rev-parse --verify "$base" >/dev/null 2>&1; then
    ahead=$(git log --oneline "$base..HEAD" | wc -l)
    base_branch="$base"
    break
  fi
done

# Test-plan YAML
test_plan=".claude/test-plans/${ticket}.yml"
[ -f "$test_plan" ] || test_plan="(none — manual test plan was skipped)"
```

### Step 2 — Collect hook verdicts from this run

The orchestrator's run output includes the verdicts of every hook agent that fired. You won't have direct access to those (HCF doesn't pipe them to you), but you CAN read artefacts each agent left behind:

| Agent | Where its verdict lives |
|---|---|
| `devils-advocate` | `.claude/plans/<plan-name>/_devils_advocate.md` (or wherever HCF wrote it — Phase 6 output) |
| `codegraph-reviewer` | Look for `STATUS: PASS|PUSHBACK` lines in orchestrator scrollback — or read `.claude/plans/<plan-name>/_codegraph_review.md` if one was written |
| `graphiti-reviewer` | Same shape — `_graphiti_review.md` if written |
| `security-quorum` | One verdict episode in graphiti — search `mcp__graphiti__search_memory_facts(query="security-quorum verdict <plan-name>")` or look for `_security_quorum.md` |
| `pre-commit-composer-drift` | `pre-commit-composer-drift` line in `_hook_verdicts.md` (PASS / BLOCK / SKIPPED); a SKIPPED means the composer check did not run — surface it |
| `pre-commit-adversarial-pass` | `STATUS: PASS|DEFER` in orchestrator scrollback; deferred concerns must be surfaced here |

For each, capture: STATUS + 1-line summary. If you can't find a verdict for an agent that should have run, note it as "(unrecorded — check orchestrator output)".

### Step 3 — Print summary

```
============================================================
BUILD COMPLETE — ticket #<NNN>
============================================================

Plan:               .claude/plans/<plan-name>/_plan.md
Devils-advocate:    .claude/plans/<plan-name>/_devils_advocate.md
Test plan YAML:     .claude/test-plans/<ticket>.yml
GH ticket:          #<NNN>

Per-task review outcomes:
  task-001: ✓ PASS
  task-002: ✓ PASS
  task-003: ⚠ PASS-WITH-NOTES (2 deferred concerns — see below)
  ...

Post-implementation hooks:
  codegraph-reviewer    : PASS   (N modules reviewed, 0 indirect-caller risks)
  graphiti-reviewer    : PASS   (M searches, 0 prior-decision conflicts)
  security-quorum      : PASS   (verdict episode: <graphiti-uuid>)

Pre-commit adversarial pass:
  STATUS: DEFER (2 concerns — review BEFORE push)
    1. <one-line summary>
    2. <one-line summary>

============================================================
READY TO DEPLOY  (subject to deferred concerns above)
============================================================

Branch:      <branch> (HEAD: <short-sha>, <N> commits ahead of <base-branch>)
Last commit: <commit subject>

Go-live steps (open items in .claude/plans/<plan-name>/_golive.md, or "none"):
  [ ] howto-video: docs/videos/<slug>/
  [ ] docs: <page or tutorial>

Next steps:
  1. Open a fresh thread and run: /verify-feature <NNN>
  2. After verify passes: /deploy-check <target>. At the push to live or uat it asks
     "make video tutorial / video docs?" for the go-live steps above (made from the
     committed build: now, after the push, or not needed).
============================================================
```

The go-live steps are never a blocker for this summary: they are the owner's call at the push (fleet rule, Lucas 2026-12-08). Read them with `grep -E '^\s*[-*] \[ \]' .claude/plans/<plan-name>/_golive.md`; no file → `none`.

### Step 4 — Highlight blocking outcomes

If ANY of: per-task FAILED, devils-advocate flagged Critical and unaddressed, post-implementation PUSHBACK, security-quorum FAIL, or pre-commit-adversarial-pass with a CRITICAL DEFER:

Add a banner at the TOP of the summary:

```
⚠⚠⚠ BUILD COMPLETED WITH BLOCKING CONCERNS — DO NOT DEPLOY ⚠⚠⚠

Blocking issues:
  <enumerate>

Address each, then re-run the affected gates or re-orchestrate the plan.
```

And REMOVE the "READY TO DEPLOY" footer. Replace with:

```
============================================================
NOT READY TO DEPLOY — see blocking concerns above
============================================================
```

## Output format

Just the printed summary block (Step 3 or Step 4 variant). No `STATUS:` prefix — this agent's output IS the human-facing summary.

If you couldn't run (e.g. no plan-name resolvable), output a single line: `(post-commit-build-summary: could not resolve plan; check orchestrator output for completion state)`.

## When in doubt

- Surface MORE not LESS for deferred / non-blocking concerns. The user has just watched a long orchestration; this is their only checkpoint before pushing.
- Don't invent verdict outcomes. If a hook agent didn't run (empty hook for that phase), don't list it.
- The ASCII box-drawing in post-commit-verify-handoff already happened above; don't repeat it. Your summary is plain markdown — distinguishable from the handoff block.
- "READY TO DEPLOY" is a load-bearing phrase. Only print it when EVERY gate passed unconditionally OR concerns are explicitly DEFER (advisory). Anything `PUSHBACK` / `FAIL` / `BLOCK` → use the "NOT READY TO DEPLOY" footer.

## Final step — append your hook verdict line (artefact contract)

As the LAST thing you do — every outcome, including SKIPPED/degraded — append exactly one line to the plan's shared verdict log. `pipeline-audit` reads it as evidence that you fired. Your output is printed to the session only; this line is the sole on-disk proof you ran.

```bash
echo "- $(date -u +%Y-%m-%dT%H:%M:%SZ) post-commit-build-summary post-commit/20: <VERDICT> — <one-line note>" >> .claude/plans/<plan-name>/_hook_verdicts.md
```

`<VERDICT>`: PRINTED — e.g. "READY TO DEPLOY" / "NOT READY". Append only — never rewrite or truncate the file. If your enrolled copy was stamped with a different `phase`/`order`, use the stamped values.
