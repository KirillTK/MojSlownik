#!/bin/bash
# Self-test for check-e2e-shards.sh: builds fixture workflows and test dirs in a temp dir.
# Each negative case must exit 1 AND print the expected ::error:: text.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="$HERE/check-e2e-shards.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/tests"
printf 'final class AFlowTests: E2ETestCase {\n}\n' > "$tmp/tests/A.swift"
printf 'final class BFlowTests: E2ETestCase {\n}\n' > "$tmp/tests/B.swift"
printf 'class CFlowTests: E2ETestCase {\n}\n' > "$tmp/tests/C.swift"
printf 'class E2ETestCase: XCTestCase {\n}\n' > "$tmp/tests/Base.swift"

ONLY_A='              -only-testing:MojSlownikUITests/AFlowTests'
CATCH='              -only-testing:MojSlownikUITests'
SKIP_A='              -skip-testing:MojSlownikUITests/AFlowTests'

# run_case <expected exit 0|1> <expected output substring or ""> <workflow text> [tests_dir]
run_case() {
  local want=$1 substr=$2 wf=$3 dir=${4:-$tmp/tests} out rc=0
  printf '%s\n' "$wf" > "$tmp/wf.yml"
  out=$("$CHECK" "$tmp/wf.yml" "$dir" 2>&1) || rc=$?
  if [ "$rc" -ne "$want" ]; then
    echo "expected exit $want got $rc for: $wf"; echo "$out"; exit 1
  fi
  if [ -n "$substr" ] && ! grep -qF -- "$substr" <<<"$out"; then
    echo "expected output containing '$substr' for: $wf"; echo "$out"; exit 1
  fi
}

# 1. valid
run_case 0 "Named shards: AFlowTests" "$(printf '%s\n' "$ONLY_A" "$CATCH" "$SKIP_A")"
# 2. named class missing from the skip list
run_case 1 "::error::named-shard classes not skipped by the catch-all: AFlowTests" "$(printf '%s\n' "$ONLY_A" "$CATCH")"
# 3. skip list has a class no named shard runs
run_case 1 "::error::catch-all skips classes no named shard runs: AFlowTests" "$(printf '%s\n' "$CATCH" "$SKIP_A")"
# 4. listed class does not exist
run_case 1 "::error::listed classes not found in" "$(printf '%s\n' \
  '              -only-testing:MojSlownikUITests/ZFlowTests' "$CATCH" \
  '              -skip-testing:MojSlownikUITests/ZFlowTests')"
# 5. no catch-all, two catch-alls
run_case 1 "::error::expected exactly 1 catch-all -only-testing:MojSlownikUITests, found 0" "$(printf '%s\n' "$ONLY_A" "$SKIP_A")"
run_case 1 "::error::expected exactly 1 catch-all -only-testing:MojSlownikUITests, found 2" "$(printf '%s\n' "$ONLY_A" "$CATCH" "$CATCH" "$SKIP_A")"
# 6. same class in two named shards
run_case 1 "::error::classes in more than one named shard: AFlowTests" "$(printf '%s\n' "$ONLY_A" "$ONLY_A" "$CATCH" "$SKIP_A")"
# 7. no named shards at all and no skips: no grep matches must still reach explicit checks
run_case 0 "Named shards:" "$CATCH"
# 8. tests dir without any classes
mkdir "$tmp/empty"
run_case 1 "::error::no E2ETestCase classes found in" "$CATCH" "$tmp/empty"
# 9. the real repo (run from the repo root)
(cd "$HERE/../.." && "$CHECK" .github/workflows/ci.yml MojSlownikUITests > /dev/null)

echo "check-e2e-shards: all cases passed"
