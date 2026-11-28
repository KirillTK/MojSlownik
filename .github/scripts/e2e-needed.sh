#!/bin/bash
# Reads changed file paths (one per line) on stdin and prints "true" when E2E must run,
# "false" when every path is documentation. Empty input prints "true" (fail safe).
# Docs paths: any *.md file (at any depth, e.g. .claude/skills/x/SKILL.md), anything under
# docs/ or .codex/plans/. Used by CI's "Change scope" job; reusable locally:
#   git -c core.quotePath=false diff --name-only --no-renames origin/main...HEAD | .github/scripts/e2e-needed.sh
set -euo pipefail
any=false
while IFS= read -r path || [ -n "$path" ]; do
  [ -z "$path" ] && continue
  any=true
  case "$path" in
    *.md | docs/* | .codex/plans/*) ;;
    *) echo true; exit 0 ;;
  esac
done
if $any; then echo false; else echo true; fi
