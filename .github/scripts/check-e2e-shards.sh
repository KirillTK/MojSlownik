#!/bin/bash
# Verifies the E2E shard selectors in the CI workflow:
#  - exactly one catch-all "-only-testing:MojSlownikUITests" (no class suffix);
#  - the classes in named shards' -only-testing lists are unique and equal the set of
#    -skip-testing classes (the catch-all's skip list);
#  - every listed class exists as "class <Name>: E2ETestCase" in the tests directory.
# Usage: check-e2e-shards.sh [workflow=.github/workflows/ci.yml] [tests_dir=MojSlownikUITests]
# Prints the shard plan on success; exits 1 with ::error:: lines otherwise.
set -euo pipefail
WF=${1:-.github/workflows/ci.yml}
DIR=${2:-MojSlownikUITests}
fail=0
err() { echo "::error::$*"; fail=1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# Every grep below ends in "|| true": no match is reported by the explicit checks, not by
# pipefail killing the script silently.
catchall=$(grep -cE -- '-only-testing:MojSlownikUITests([[:space:]]|$)' "$WF" || true)
[ "$catchall" -eq 1 ] || err "expected exactly 1 catch-all -only-testing:MojSlownikUITests, found $catchall"

{ grep -oE -- '-only-testing:MojSlownikUITests/[A-Za-z0-9_]+' "$WF" || true; } | sed 's#.*/##' | sort > "$tmp/only"
{ grep -oE -- '-skip-testing:MojSlownikUITests/[A-Za-z0-9_]+' "$WF" || true; } | sed 's#.*/##' | sort > "$tmp/skip"
{ grep -hoE '^[[:space:]]*(final[[:space:]]+)?class[[:space:]]+[A-Za-z0-9_]+[[:space:]]*:[[:space:]]*E2ETestCase' \
  "$DIR"/*.swift 2>/dev/null || true; } | sed -E 's/.*class[[:space:]]+([A-Za-z0-9_]+).*/\1/' | sort -u > "$tmp/classes"

dups=$(uniq -d "$tmp/only" | tr '\n' ' '); [ -z "$dups" ] || err "classes in more than one named shard: $dups"
sort -u -o "$tmp/only" "$tmp/only"; sort -u -o "$tmp/skip" "$tmp/skip"
missing_skip=$(comm -23 "$tmp/only" "$tmp/skip" | tr '\n' ' '); [ -z "$missing_skip" ] || err "named-shard classes not skipped by the catch-all: $missing_skip"
extra_skip=$(comm -13 "$tmp/only" "$tmp/skip" | tr '\n' ' ');   [ -z "$extra_skip" ]   || err "catch-all skips classes no named shard runs: $extra_skip"
sort -u "$tmp/only" "$tmp/skip" > "$tmp/listed"
unknown=$(comm -23 "$tmp/listed" "$tmp/classes" | tr '\n' ' '); [ -z "$unknown" ] || err "listed classes not found in $DIR: $unknown"
[ -s "$tmp/classes" ] || err "no E2ETestCase classes found in $DIR"

[ "$fail" -eq 0 ] || exit 1
echo "Named shards: $(tr '\n' ' ' < "$tmp/only")"
echo "Catch-all runs: $(comm -23 "$tmp/classes" "$tmp/only" | tr '\n' ' ')"
