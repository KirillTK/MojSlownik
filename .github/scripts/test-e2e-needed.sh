#!/bin/bash
# Self-test for e2e-needed.sh. Exits non-zero on the first mismatch.
set -euo pipefail
SCRIPT="$(dirname "$0")/e2e-needed.sh"
n=0
check() {
  local expected=$1 input=$2 got
  got=$(printf "$input" | "$SCRIPT")
  n=$((n + 1))
  if [ "$got" != "$expected" ]; then
    echo "expected $expected got $got for: $input"
    exit 1
  fi
}

check false 'README.md\ndocs/architecture.md\n.codex/plans/x.md\n.codex/plans/sub/y.txt\n'
check true  'docs/a.md\nMojSlownik/Views/X.swift\n'
check true  '.github/workflows/ci.yml\n'
check true  ''
check false 'AGENTS.md'
check true  'MojSlownik/Views/A.swift\nMojSlownik/Views/A.md\n'
check false '.claude/skills/x/SKILL.md\n'
check true  '.claude/hooks/guard.sh\n'
check false 'docs/images/shot.png\n'
check true  'Docs/readme.txt\n'
check false 'path with space/notes.md\n'

echo "e2e-needed: all $n cases passed"
