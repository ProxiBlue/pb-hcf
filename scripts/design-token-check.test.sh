#!/usr/bin/env bash
# Tests for design-token-check.sh. Run: scripts/design-token-check.test.sh
# Builds throwaway git repos under a temp dir.

set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUT="$HERE/design-token-check.sh"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/design-token-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

PASS=0
FAIL=0

new_repo() { # new_repo <name> [no-ds] -> path; committed base with a tokens file and one page
  local d="$WORK/$1"
  mkdir -p "$d/static/css" "$d/.claude"
  (
    cd "$d" || exit 1
    git init -q .
    git config user.email test@example.com
    git config user.name test
    printf ':root { --ink: #1d2b24; --font-body: "Body", serif; }\n' > static/css/tokens.css
    printf '.card { color: var(--ink); }\n' > static/css/site.css
    printf '<p class="lead">Hello</p>\n' > static/index.html
    if [ "${2:-}" != "no-ds" ]; then
      cat > .claude/design-system.md <<'EOF'
# Design system — test
- **Status**: approved 2026-11-27 by Lucas
- **Tokens**: `static/css/tokens.css`
- **Token-check exempt**: `static/vendor/*`, `legacy/*.css`
EOF
    fi
    git add -A
    git commit -q -m base
  )
  echo "$d"
}

run() { # run <dir> -> sets OUT and RC
  OUT=$(cd "$1" && bash "$SUT" 2>&1)
  RC=$?
}

check() { # check <name> <expected-rc> [<grep-pattern-that-must-match>] [<pattern-that-must-not-match>]
  local name="$1" want="$2" must="${3:-}" mustnot="${4:-}" ok=1
  [ "$RC" -eq "$want" ] || ok=0
  if [ -n "$must" ] && ! grep -qE -- "$must" <<<"$OUT"; then ok=0; fi
  if [ -n "$mustnot" ] && grep -qE -- "$mustnot" <<<"$OUT"; then ok=0; fi
  if [ $ok -eq 1 ]; then
    PASS=$((PASS + 1)); echo "ok   - $name"
  else
    FAIL=$((FAIL + 1)); echo "FAIL - $name (rc=$RC, want $want)"; sed 's/^/       /' <<<"$OUT"
  fi
}

# 1. no pointer file → cannot check
d=$(new_repo no-ds no-ds); run "$d"
check "no design-system.md -> exit 2" 2 "CANNOT CHECK: no .claude/design-system.md"

# 2. not a git repo → cannot check
mkdir -p "$WORK/plain"; run "$WORK/plain"
check "not a git work tree -> exit 2" 2 "CANNOT CHECK: not a git work tree"

# 3. nothing changed → clean
d=$(new_repo clean); run "$d"
check "no changes -> clean" 0 "design-token-check: clean"

# 4. change that uses tokens → clean
d=$(new_repo tokens-ok)
printf '.btn { color: var(--ink); background: var(--paper, #fff); font-family: var(--font-body); }\n' >> "$d/static/css/site.css"
run "$d"
check "var() use and var() fallback -> clean" 0 "clean"

# 5. raw hex colour in CSS → flagged with the right line number
d=$(new_repo raw-hex)
printf '.btn {\n  color: #c0392b;\n}\n' >> "$d/static/css/site.css"
run "$d"
check "raw hex colour -> exit 1 at line 3" 1 "^RAW static/css/site.css:3: colour: color: #c0392b;"

# 6. raw values in the tokens file are exempt
d=$(new_repo tokens-exempt)
printf ':root { --accent: #ff6600; }\n' >> "$d/static/css/tokens.css"
run "$d"
check "tokens file exempt" 0 "clean" "tokens.css"

# 7. new untracked HTML with an inline raw colour → flagged
d=$(new_repo untracked)
printf '<div>\n<p style="background-color: rgb(10, 20, 30)">x</p>\n</div>\n' > "$d/static/new.html"
run "$d"
check "untracked page with rgb() inline -> flagged" 1 "^RAW static/new.html:2: colour:"

# 8. an anchor link that looks hex-ish is not a colour
d=$(new_repo anchor)
printf '<a href="#bed">Beds</a>\n<a href="#faq">FAQ</a>\n' >> "$d/static/index.html"
run "$d"
check "href=#bed is not a colour" 0 "clean"

# 9. Tailwind arbitrary colour and font size → flagged
d=$(new_repo tailwind)
printf '<button class="bg-[#ff0000] text-[13px]">Go</button>\n' > "$d/static/btn.html"
run "$d"
check "tailwind arbitrary colour -> flagged" 1 "^RAW static/btn.html:1: colour:"

d=$(new_repo tailwind-size)
printf '<span class="text-[13px]">small</span>\n' > "$d/static/small.html"
run "$d"
check "tailwind arbitrary font size -> flagged" 1 "^RAW static/small.html:1: font-size:"

# 10. raw font-family and font-size
d=$(new_repo fonts)
printf '.h { font-family: "Comic Sans MS", cursive; }\n.s { font-size: 14px; }\n.ok { font-family: inherit; }\n' >> "$d/static/css/site.css"
run "$d"
check "raw font-family flagged" 1 "^RAW static/css/site.css:2: font: "
check "raw font-size flagged" 1 "^RAW static/css/site.css:3: font-size: "
check "font-family: inherit not flagged" 1 "" "site.css:4:"

# 11. exempt glob
d=$(new_repo exempt-glob)
mkdir -p "$d/static/vendor"
printf '.x { color: #123456; }\n' > "$d/static/vendor/lib.css"
run "$d"
check "exempt glob skipped" 0 "clean" "vendor/lib.css"

# 12. non-UI files are ignored
d=$(new_repo non-ui)
printf 'COLOR = "#ff0000"\n' > "$d/settings.py"
run "$d"
check "python file ignored" 0 "clean"

# 13. a deleted line with a raw value is not reported (only added lines count)
d=$(new_repo deleted)
( cd "$d" && printf '.old { color: #abcdef; }\n' >> static/css/site.css && git commit -qam more )
( cd "$d" && sed -i '/#abcdef/d' static/css/site.css )
run "$d"
check "removed raw value not reported" 0 "clean"

echo
echo "design-token-check tests: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
