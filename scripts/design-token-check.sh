#!/usr/bin/env bash
# design-token-check.sh — did this change add raw design values instead of using the
# project's design system tokens?
#
# Owner directive (Lucas, 2026-11-27): every UI change uses the project's design system.
# This is the deterministic half of that check. It reads `.claude/design-system.md`,
# looks only at UI files changed since a git ref (default HEAD = what this plan run
# changed; nothing is committed until pre-commit), and reports every ADDED line that
# hard-codes a value the design system should supply:
#
#   colour     a hex / rgb() / hsl() / oklch() value in a colour property
#              (color, background, border*, outline, fill, stroke, shadows, …)
#              or a Tailwind arbitrary colour (bg-[#123456], text-[rgb(…)])
#   font       a font-family declaration that is not var(--…) / inherit
#   font-size  a raw font-size (px, rem, em, pt) or a Tailwind arbitrary text-[14px]
#
# The token files named on the `- **Tokens**:` line of .claude/design-system.md define
# the raw values, so they are exempt; so is every glob on the
# `- **Token-check exempt**:` line (vendor, generated, legacy pending migration).
# A line that uses var(--…) is not flagged for colour (a var() fallback is allowed).
#
# Usage:  design-token-check.sh [base-ref]      (run from the project root)
#         DESIGN_TOKEN_BASE=<ref> design-token-check.sh
# Exit:   0 clean · 1 raw values found · 2 could not check (never a silent pass)

set -u

BASE="${1:-${DESIGN_TOKEN_BASE:-HEAD}}"
DS=".claude/design-system.md"

cannot() { echo "CANNOT CHECK: $*"; exit 2; }

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || cannot "not a git work tree ($(pwd))"
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || cannot "unknown git ref '$BASE'"
[ -f "$DS" ] || cannot "no $DS: this project has no design system pointer (fleet playbook, steps 1-5)"

# Comma-separated values after a `- **Label**:` line, backticks and surrounding spaces removed.
field() {
  grep -m1 -E "^[[:space:]]*[-*][[:space:]]+\*\*$1\*\*:" "$DS" 2>/dev/null \
    | sed -E "s/^[^:]*\*\*:[[:space:]]*//" | tr -d '`' | tr ',' '\n' \
    | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+[(—-].*$//' | grep -v '^$'
}

EXEMPT=()
while IFS= read -r p; do EXEMPT+=("$p"); done < <(field "Tokens"; field "Token-check exempt")

is_ui() {
  case "$1" in
    *.css|*.scss|*.sass|*.less|*.html|*.htm|*.phtml|*.twig|*.jinja|*.jinja2|*.j2|*.tsx|*.jsx|*.vue|*.svelte|*.astro) return 0 ;;
  esac
  return 1
}

is_exempt() {
  local f="$1" g
  for g in "${EXEMPT[@]+"${EXEMPT[@]}"}"; do
    # shellcheck disable=SC2254  # the pattern is meant to glob
    case "$f" in $g) return 0 ;; esac
  done
  return 1
}

# "<line-no>\t<text>" for every added line of a tracked file, or every line of a new one.
added_lines() {
  local f="$1"
  if git ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
    git diff -U0 --no-color "$BASE" -- "$f" | awk '
      /^@@/ { if (match($0, /\+[0-9]+/)) n = substr($0, RSTART + 1, RLENGTH - 1) + 0; next }
      /^\+\+\+/ { next }
      /^\+/ { print n "\t" substr($0, 2); n++ }'
  else
    awk '{ print NR "\t" $0 }' "$f"
  fi
}

FILES=()
while IFS= read -r f; do
  [ -n "$f" ] && [ -f "$f" ] && is_ui "$f" && ! is_exempt "$f" && FILES+=("$f")
done < <( { git diff --name-only --diff-filter=AM "$BASE" --; git ls-files --others --exclude-standard; } | sort -u)

found=0
files_hit=0
for f in "${FILES[@]+"${FILES[@]}"}"; do
  out=$(added_lines "$f" | awk -F'\t' -v file="$f" '
    {
      no = $1; text = substr($0, index($0, "\t") + 1); l = tolower(text)
      hex = "#[0-9a-f][0-9a-f][0-9a-f][0-9a-f]*([^0-9a-z_-]|$)"
      fn = "(rgba?|hsla?|oklch|oklab)\\("
      prop = "(^|[^a-z-])(color|background|background-color|background-image|border|border-[a-z-]*|outline|outline-color|fill|stroke|box-shadow|text-shadow|caret-color|accent-color|stop-color|text-decoration-color|column-rule-color)[[:space:]]*:[^;]*"
      kind = ""
      if (l !~ /var\(--/ && (l ~ (prop hex) || l ~ (prop fn))) kind = "colour"
      else if (l ~ ("\\[(" "#[0-9a-f][0-9a-f][0-9a-f]" "|" fn ")")) kind = "colour"
      else if (l ~ /font-family[[:space:]]*:/ && l !~ /font-family[[:space:]]*:[[:space:]]*(var\(--|inherit|initial|unset)/) kind = "font"
      else if (l ~ /font-size[[:space:]]*:[[:space:]]*[0-9.]+(px|rem|em|pt)/ || l ~ /text-\[[0-9.]+(px|rem|em|pt)\]/) kind = "font-size"
      if (kind != "") {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", text)
        if (length(text) > 140) text = substr(text, 1, 137) "..."
        print "RAW " file ":" no ": " kind ": " text
      }
    }')
  if [ -n "$out" ]; then
    echo "$out"
    found=$((found + $(printf '%s\n' "$out" | wc -l)))
    files_hit=$((files_hit + 1))
  fi
done

if [ "$found" -gt 0 ]; then
  echo "design-token-check: $found raw value(s) in $files_hit file(s) since $BASE — use the design system's tokens (see $DS)"
  exit 1
fi
echo "design-token-check: clean (${#FILES[@]} UI file(s) checked since $BASE)"
exit 0
