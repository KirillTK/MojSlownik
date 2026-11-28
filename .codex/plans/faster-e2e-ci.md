# Faster E2E in CI and an opt-out label

Mode: full. Base: `ed0cdb2` on `feature/onboarding-plan` (clean). CI-only change: no Swift,
project.yml, fixture or test-target code changes. Revision 2 addresses critic findings F1–F8
(see "Revision log" at the end).

## Goal

Cut PR CI wall time, now set by the ~40 min `E2E (dictionary)` job, to roughly 22–26 min.
Three changes do it: build the E2E products once, split the dictionary shard into three
shards balanced by run time, and boot the simulator while other setup runs. Also let a PR
skip E2E on purpose with the `skip-e2e` label, and skip E2E automatically for docs-only PRs.
`ci-passed` must still fail closed in every other case.

## Constraints

User instructions, verbatim (Russian):

> просмотри пайплайны e2e - грузиться очень долго шард dictionary - 30 минут! исследуй проблему и надо сделать бысрее - какие есть варинты как бысрее прогонять e2e - и также не хвавает возможности скипать e2e в отдельных ПР - скажем через лейблы - тк не всегда это целесообразно

### Decisions (user)

1. Speed-up scope:
   (a) More shards. Split `dictionary` into about 3 shards balanced by run time, and keep a
   catch-all shard so new classes always run. That is practice + 3 = 4 E2E shards. With the
   build job it makes 5 macOS jobs, the free-plan concurrency limit.
   (b) Build once. A single `build-for-testing` produces the app, the UI-test runner and the
   `.xctestrun`, uploaded as an artifact. Shards run
   `xcodebuild test-without-building -xctestrun …`.
   (c) Boot the simulator in the background while other work runs, not one step after another.
   **Not in scope:** test speedups inside the app (animations, query helpers). No Swift changes.
2. Skipping E2E:
   - A PR with the `skip-e2e` label skips the E2E jobs, and `ci-passed` treats them as OK.
   - A PR that changes only documentation skips E2E automatically.
   - Push to `main` and `workflow_dispatch` always run E2E.
   - The `pull_request` trigger includes `labeled`/`unlabeled` plus the defaults, so toggling
     the label re-runs CI.
   - `ci-passed` still fails when E2E failed or was cancelled without an intended skip. It
     never accepts an E2E skip that has another cause (for example, a failed build).

### Project rules

- Actions are pinned by commit SHA with a `# vX.Y.Z` comment.
- Do not commit or push without authorization.
- Documentation changes go in `docs/architecture.md › Tests and CI`.

## Acceptance criteria

- **AC-1:** On a normal PR, CI has these jobs: `Change scope`, `Build & unit tests`,
  `E2E build`, `E2E (practice)`, `E2E (workspace)`, `E2E (study)`, `E2E (dictionary)`,
  `Backend (secrets & RLS)`, `Branch freshness`, `ci-passed`.
  - All macOS jobs use `runs-on: macos-26`, not `macos-latest`.
  - All 4 shards run with `xcodebuild test-without-building -xctestrun`. No shard runs
    `xcodegen` or compiles code.
- **AC-2 (coverage):**
  - `.github/scripts/check-e2e-shards.sh` passes in `Change scope`. Every
    `class <Name>: E2ETestCase` in `MojSlownikUITests/` is either a named shard's
    `-only-testing` class or runs in the catch-all.
  - The set of named-shard `-only-testing` classes equals `dictionary`'s `-skip-testing` set.
  - Every listed class exists in the sources.
  - Each shard's xcresult reports more than 0 executed tests, or the shard fails.
  - There are no hardcoded per-shard test counts.
- **AC-3:** The `E2E (dictionary)` job takes ≤ 20 min and the whole PR run takes ≤ 30 min on
  green runs without queueing. Target is about 25 min. Today it is about 40 min.
- **AC-4:** In each shard, the simulator boot starts before `brew install xcbeautify` and the
  artifact download. The logs show `date -u +%T` stamps at boot start and end and around
  download and unpack, so the overlap is visible.
- **AC-5:** On a PR that currently has the `skip-e2e` label, as read from the API at run
  time:
  - `E2E build` and all `E2E (…)` jobs show "skipped".
  - `ci-passed` succeeds when the other jobs succeed.
  - `Change scope` prints the notice `E2E skipped: label skip-e2e`.
- **AC-6:** Adding or removing `skip-e2e` on an open PR starts a new CI run (`labeled` /
  `unlabeled`) and cancels the in-progress run for that PR. Re-running an older run after the
  label is removed runs E2E, because labels come from the API, not the frozen event payload.
- **AC-7:** On a PR whose diff vs the merge base touches only docs paths (any `*.md`,
  `docs/**`, `.codex/plans/**`), E2E is skipped and `ci-passed` succeeds. If the PR touches
  any other path, E2E runs. A rename from a non-docs path to a docs path also runs E2E.
- **AC-8:** On push to `main` and on `workflow_dispatch`, E2E always runs. The label and the
  diff are not consulted.
- **AC-9:** `ci-passed` fails in each of these cases:
  - E2E should run, `E2E build` fails, so the shards are skipped through `needs`.
  - Any shard fails or is cancelled, or executed 0 tests.
  - `Change scope` fails (script self-test, shard-coverage check, label API error or diff
    error), so `run_e2e` is missing.
  - `E2E build` or `E2E` is skipped while `run_e2e` is not exactly `false`.
- **AC-10:** `docs/architecture.md` covers:
  - the new shards, the catch-all rule and its automated check;
  - the shared build, the pinned runner image and how to bump it;
  - the `skip-e2e` label and the docs-only rule;
  - the full, current list of E2E classes.

## Changes by file

All new scripts are mode 100755 (`git update-index --chmod=+x` if needed, like
`pick-simulator.sh`). Each starts with `#!/bin/bash` and `set -euo pipefail`, and uses only
bash, grep, sed, sort and comm, so it runs the same on ubuntu and macOS.

### 1. `.github/scripts/e2e-needed.sh` (new)

```bash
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
```

(In `case`, `*` also matches `/`.)

### 2. `.github/scripts/test-e2e-needed.sh` (new)

This is a table-driven self-test. It exits non-zero on the first mismatch and prints
`expected X got Y for: <case>`. Its helper is
`check <expected> <printf-format-input>`, which runs
`printf "$input" | "$(dirname "$0")/e2e-needed.sh"`. Cases:

| Input (printf) | Expected |
|---|---|
| `README.md\ndocs/architecture.md\n.codex/plans/x.md\n.codex/plans/sub/y.txt\n` | false |
| `docs/a.md\nMojSlownik/Views/X.swift\n` | true |
| `.github/workflows/ci.yml\n` | true |
| `` (empty) | true |
| `AGENTS.md` (no trailing newline) | false |
| `MojSlownik/Views/A.swift\nMojSlownik/Views/A.md\n` (a rename as `--no-renames` lists it) | true |
| `.claude/skills/x/SKILL.md\n` | false (consistent with OD-4: `.md` anywhere is docs) |
| `.claude/hooks/guard.sh\n` | true |
| `docs/images/shot.png\n` | false (`docs/*`) |
| `Docs/readme.txt\n` | true (case-sensitive) |
| `path with space/notes.md\n` | false |

It ends with `echo "e2e-needed: all N cases passed"`.

### 3. `.github/scripts/check-e2e-shards.sh` (new)

Usage: `check-e2e-shards.sh [workflow=.github/workflows/ci.yml] [tests_dir=MojSlownikUITests]`.
It works by grepping the workflow text, with no YAML parser. Logic:

```bash
#!/bin/bash
# Verifies the E2E shard selectors in the CI workflow:
#  - exactly one catch-all "-only-testing:MojSlownikUITests" (no class suffix);
#  - the classes in named shards' -only-testing lists are unique and equal the set of
#    -skip-testing classes (the catch-all's skip list);
#  - every listed class exists as "class <Name>: E2ETestCase" in the tests directory.
# Prints the shard plan on success; exits 1 with ::error:: lines otherwise.
set -euo pipefail
WF=${1:-.github/workflows/ci.yml}
DIR=${2:-MojSlownikUITests}
fail=0
err() { echo "::error::$*"; fail=1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

catchall=$(grep -cE -- '-only-testing:MojSlownikUITests([[:space:]]|$)' "$WF" || true)
[ "$catchall" -eq 1 ] || err "expected exactly 1 catch-all -only-testing:MojSlownikUITests, found $catchall"

grep -oE -- '-only-testing:MojSlownikUITests/[A-Za-z0-9_]+' "$WF" | sed 's#.*/##' | sort > "$tmp/only"
grep -oE -- '-skip-testing:MojSlownikUITests/[A-Za-z0-9_]+' "$WF" | sed 's#.*/##' | sort > "$tmp/skip"
grep -hoE '^[[:space:]]*(final[[:space:]]+)?class[[:space:]]+[A-Za-z0-9_]+[[:space:]]*:[[:space:]]*E2ETestCase' \
  "$DIR"/*.swift | sed -E 's/.*class[[:space:]]+([A-Za-z0-9_]+).*/\1/' | sort -u > "$tmp/classes"

dups=$(uniq -d "$tmp/only"); [ -z "$dups" ] || err "classes in more than one named shard: $dups"
sort -u -o "$tmp/only" "$tmp/only"; sort -u -o "$tmp/skip" "$tmp/skip"
missing_skip=$(comm -23 "$tmp/only" "$tmp/skip"); [ -z "$missing_skip" ] || err "named-shard classes not skipped by the catch-all: $missing_skip"
extra_skip=$(comm -13 "$tmp/only" "$tmp/skip");   [ -z "$extra_skip" ]   || err "catch-all skips classes no named shard runs: $extra_skip"
unknown=$(comm -23 <(sort -u "$tmp/only" "$tmp/skip") "$tmp/classes"); [ -z "$unknown" ] || err "listed classes not found in $DIR: $unknown"
[ -s "$tmp/classes" ] || err "no E2ETestCase classes found in $DIR"

[ "$fail" -eq 0 ] || exit 1
echo "Named shards: $(tr '\n' ' ' < "$tmp/only")"
echo "Catch-all runs: $(comm -23 "$tmp/classes" "$tmp/only" | tr '\n' ' ')"
```

`E2ETestCase` itself (`class E2ETestCase: XCTestCase`) doesn't match, by design.

### 4. `.github/scripts/test-check-e2e-shards.sh` (new)

The self-test builds fixtures in `mktemp -d`: a tiny workflow file and a tests dir with
`A.swift` (`final class AFlowTests: E2ETestCase {`), `B.swift` (`final class BFlowTests:
E2ETestCase {`), `C.swift` (`class CFlowTests: E2ETestCase {`) and `Base.swift`
(`class E2ETestCase: XCTestCase {`). The workflow fixture holds selector lines in the same
format as ci.yml. Cases (expect exit 0 or 1):

1. Valid: named `-only-testing:MojSlownikUITests/AFlowTests`; catch-all
   `-only-testing:MojSlownikUITests` + `-skip-testing:MojSlownikUITests/AFlowTests` → 0.
2. Named class missing from the skip list → 1.
3. Skip list has a class no named shard runs → 1.
4. Listed class doesn't exist (`ZFlowTests` in both lists) → 1.
5. No catch-all line → 1. Two catch-all lines → 1.
6. The same class in two named shards (two `-only-testing:…/AFlowTests` lines) → 1.
7. The real repo: `check-e2e-shards.sh .github/workflows/ci.yml MojSlownikUITests` → 0.

It ends with `echo "check-e2e-shards: all cases passed"`.

### 5. `.github/workflows/ci.yml`

#### 5a. Trigger

```yaml
on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
    # labeled/unlabeled: toggling the skip-e2e label re-runs CI (see Change scope).
    types: [opened, synchronize, reopened, labeled, unlabeled]
  workflow_dispatch:
```

Leave the workflow-level `permissions: contents: read` and `concurrency` unchanged (OD-1).

#### 5b. Runner image pin (F1)

Replace `runs-on: macos-latest` with `runs-on: macos-26` in `build-and-test`, `e2e-build` and
`e2e`. On 2026-11-29, `macos-latest` maps to `macos-26` (arm64). This was checked against the
dictionary job log of run 46194632806 (`Image: macos-26-arm64`, Version 20261123.0526.1,
`Xcode_26.6.app`) and the actions/runner-images README. Add a comment above the first
`runs-on: macos-26`:

```yaml
    # Pinned image (not macos-latest) so the build and E2E jobs share an OS/Xcode family;
    # bump deliberately in all three jobs together (docs/architecture.md › Tests and CI).
```

Keep `setup-xcode latest-stable` in `build-and-test` and `e2e-build`. The shards keep using
the exact version recorded by `e2e-build`.

#### 5c. New job `changes` (first in `jobs:`)

```yaml
  # Decides whether the E2E jobs run and checks the shard layout. PRs skip E2E with the
  # skip-e2e label (read live from the API, so re-runs see the current labels) or when every
  # changed path is documentation (.github/scripts/e2e-needed.sh). Push and manual runs always
  # run E2E. Any failure here leaves run_e2e empty, which fails ci-passed.
  changes:
    name: Change scope
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: read
      pull-requests: read
    outputs:
      run_e2e: ${{ steps.scope.outputs.run_e2e }}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          fetch-depth: 0

      - name: Self-test CI scripts
        run: |
          .github/scripts/test-e2e-needed.sh
          .github/scripts/test-check-e2e-shards.sh

      - name: Check E2E shard coverage
        run: .github/scripts/check-e2e-shards.sh .github/workflows/ci.yml MojSlownikUITests

      - name: Decide whether E2E runs
        id: scope
        env:
          EVENT: ${{ github.event_name }}
          PR: ${{ github.event.pull_request.number }}
          BASE_SHA: ${{ github.event.pull_request.base.sha }}
          HEAD_SHA: ${{ github.event.pull_request.head.sha }}
          GH_TOKEN: ${{ github.token }}
        run: |
          set -euo pipefail
          if [ "$EVENT" != "pull_request" ]; then
            RUN=true; WHY="$EVENT always runs E2E"
          else
            # Current labels, not the event payload: a re-run after removing the label must run E2E.
            # API error -> step fails -> run_e2e missing -> ci-passed fails (fail closed).
            gh api "repos/$GITHUB_REPOSITORY/pulls/$PR" --jq '.labels[].name' > "$RUNNER_TEMP/labels.txt"
            echo "PR labels:"; cat "$RUNNER_TEMP/labels.txt"
            if grep -qx 'skip-e2e' "$RUNNER_TEMP/labels.txt"; then
              RUN=false; WHY="label skip-e2e"
            else
              # Written to a file first: piping straight into the script would SIGPIPE git
              # when the script exits early, and pipefail would fail the step.
              # --no-renames lists both sides of a rename (foo.swift -> foo.md is not docs-only);
              # core.quotePath=false keeps non-ASCII paths unquoted.
              git -c core.quotePath=false diff --name-only --no-renames "$BASE_SHA...$HEAD_SHA" > "$RUNNER_TEMP/changed.txt"
              echo "Changed files:"; cat "$RUNNER_TEMP/changed.txt"
              RUN=$(.github/scripts/e2e-needed.sh < "$RUNNER_TEMP/changed.txt")
              if [ "$RUN" = "false" ]; then WHY="docs-only change"; else WHY="code change"; fi
            fi
          fi
          echo "run_e2e=$RUN" >> "$GITHUB_OUTPUT"
          if [ "$RUN" = "true" ]; then echo "::notice::E2E runs: $WHY"; else echo "::notice::E2E skipped: $WHY"; fi
```

Notes:

- The job uses `pulls/{n}`, whose `labels` field needs only `pull-requests: read`. The
  finding's `issues/{n}/labels` is equivalent, but under fine-grained token rules it may need
  `issues: read`.
- Job-level `permissions` replace the workflow-level block for this job only.
- `gh` is preinstalled on ubuntu runners.
- On fork PRs the token is read-only, which is enough because the repo is public.

#### 5d. `build-and-test`

Only `runs-on: macos-26` changes (5b). The steps stay as they are. It doesn't depend on
`changes`.

#### 5e. New job `e2e-build` (between `build-and-test` and `e2e`)

```yaml
  # Builds the app, the UI-test runner and the .xctestrun once; the shards download them and
  # run test-without-building. Separate from build-and-test so the shards start without
  # waiting for the unit tests (a needs dependency waits for the whole job).
  e2e-build:
    name: E2E build
    needs: changes
    if: needs.changes.outputs.run_e2e == 'true'
    runs-on: macos-26
    timeout-minutes: 25
    outputs:
      xcode: ${{ steps.xcode.outputs.version }}
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1

      - name: Select latest stable Xcode
        uses: maxim-lobanov/setup-xcode@ed7a3b1fda3918c0306d1b724322adc0b8cc0a90 # v1.7.0
        with:
          xcode-version: latest-stable

      # The shards select this exact version: products built by one Xcode are run by the same one.
      - name: Record Xcode version
        id: xcode
        run: |
          V=$(xcodebuild -version | awk 'NR==1 {print $2}')
          echo "Xcode $V"
          echo "version=$V" >> "$GITHUB_OUTPUT"

      - name: Install XcodeGen and xcbeautify
        run: brew install xcodegen xcbeautify

      - name: Generate Xcode project
        run: xcodegen generate

      - name: Pick iPhone simulator
        id: sim
        run: echo "destination=$(.github/scripts/pick-simulator.sh)" >> "$GITHUB_OUTPUT"

      # No CODE_SIGNING_ALLOWED=NO here: UI-test runners need default ad-hoc simulator signing.
      - name: Build E2E products
        run: |
          set -o pipefail
          xcodebuild build-for-testing \
            -project MojSlownik.xcodeproj -scheme MojSlownikE2E \
            -destination '${{ steps.sim.outputs.destination }}' \
            -derivedDataPath DerivedData \
            -onlyUsePackageVersionsFromResolvedFile \
            | xcbeautify --renderer github-actions

      # tar keeps executable bits and bundle structure (upload-artifact's zip drops permissions).
      - name: Package E2E products
        run: |
          set -euo pipefail
          cd DerivedData/Build/Products
          set -- MojSlownikE2E_*.xctestrun
          [ "$#" -eq 1 ] && [ -f "$1" ] || { echo "::error::Expected one MojSlownikE2E xctestrun, got: $*"; exit 1; }
          tar -czf "$GITHUB_WORKSPACE/e2e-products.tgz" \
            "$1" Debug-iphonesimulator/MojSlownik.app Debug-iphonesimulator/MojSlownikUITests-Runner.app
          ls -lh "$GITHUB_WORKSPACE/e2e-products.tgz"

      - name: Upload E2E products
        uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: e2e-products
          path: e2e-products.tgz
          retention-days: 1
          compression-level: 0
          if-no-files-found: error
          overwrite: true
```

Why a separate job and not more steps in `build-and-test`:

- `needs:` waits for a whole job, so shards waiting on `build-and-test` would also wait
  through about 4–5 min of unit tests.
- `build-and-test` builds with `CODE_SIGNING_ALLOWED=NO`, which the UI-test runner can't use.
- The cost is one extra compile of about 4 min on a parallel runner. Minutes are free because
  the repo is public.

Why the tar holds only the two `.app` bundles and the `.xctestrun`:

- The SwiftPM products link statically into `MojSlownik.app`, and resources and embedded
  frameworks live inside the `.app`.
- The `.xctest` bundle sits inside `MojSlownikUITests-Runner.app/PlugIns`.
- The xctestrun (format v2) uses `__TESTROOT__`-relative paths.

If a shard fails with a missing-product error, the fallback is to tar all of `Products`.

#### 5f. `e2e` job: rewritten

```yaml
  # Shards run prebuilt products from e2e-build. `dictionary` is the catch-all: everything not
  # listed in another shard, so new test classes are never left unrun. To move a class into a
  # named shard, add it to that shard's -only-testing list AND to dictionary's -skip-testing
  # list; .github/scripts/check-e2e-shards.sh (Change scope) enforces this.
  # Balanced by class run time (CI run 46194632806, Nov 2026; rebalance from the shard logs):
  # workspace = Workspace + Account + ScanAccess; study = StudyProgress + StudyPlan;
  # dictionary = Sync + Localization + AddWord + EditTranslation + Folders; practice = Flashcards + Quiz.
  e2e:
    name: E2E (${{ matrix.shard.name }})
    needs: [changes, e2e-build]
    if: needs.changes.outputs.run_e2e == 'true'
    runs-on: macos-26
    timeout-minutes: 30
    strategy:
      fail-fast: false
      matrix:
        shard:
          - name: practice
            selector: >-
              -only-testing:MojSlownikUITests/FlashcardsFlowTests
              -only-testing:MojSlownikUITests/QuizFlowTests
          - name: workspace
            selector: >-
              -only-testing:MojSlownikUITests/WorkspaceFlowTests
              -only-testing:MojSlownikUITests/AccountFlowTests
              -only-testing:MojSlownikUITests/ScanAccessFlowTests
          - name: study
            selector: >-
              -only-testing:MojSlownikUITests/StudyProgressFlowTests
              -only-testing:MojSlownikUITests/StudyPlanFlowTests
          - name: dictionary
            selector: >-
              -only-testing:MojSlownikUITests
              -skip-testing:MojSlownikUITests/FlashcardsFlowTests
              -skip-testing:MojSlownikUITests/QuizFlowTests
              -skip-testing:MojSlownikUITests/WorkspaceFlowTests
              -skip-testing:MojSlownikUITests/AccountFlowTests
              -skip-testing:MojSlownikUITests/ScanAccessFlowTests
              -skip-testing:MojSlownikUITests/StudyProgressFlowTests
              -skip-testing:MojSlownikUITests/StudyPlanFlowTests
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1

      - name: Select the Xcode that built the products
        uses: maxim-lobanov/setup-xcode@ed7a3b1fda3918c0306d1b724322adc0b8cc0a90 # v1.7.0
        with:
          xcode-version: ${{ needs.e2e-build.outputs.xcode }}

      - name: Pick iPhone simulator
        id: sim
        run: |
          DEST=$(.github/scripts/pick-simulator.sh)
          echo "destination=$DEST" >> "$GITHUB_OUTPUT"
          echo "udid=${DEST##*id=}" >> "$GITHUB_OUTPUT"

      # Boots in the background while xcbeautify installs and the products download;
      # "Wait for simulator" collects the result. The runner keeps background processes for
      # the job. The status file is written atomically (tmp + mv) so the waiter never reads
      # a partial value.
      - name: Start simulator boot
        env:
          UDID: ${{ steps.sim.outputs.udid }}
        run: |
          nohup bash -c '
            echo "boot start $(date -u +%T)"
            xcrun simctl boot "$0" || true
            xcrun simctl bootstatus "$0" -b
            rc=$?
            echo "boot end $(date -u +%T) rc=$rc"
            echo "$rc" > "$1/simboot.status.tmp" && mv "$1/simboot.status.tmp" "$1/simboot.status"
          ' "$UDID" "$RUNNER_TEMP" > "$RUNNER_TEMP/simboot.log" 2>&1 &

      - name: Install xcbeautify
        run: brew install xcbeautify

      - name: Mark download start
        run: echo "download start $(date -u +%T)"

      - name: Download E2E products
        uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2
        with:
          name: e2e-products

      - name: Unpack E2E products
        id: products
        run: |
          set -euo pipefail
          echo "unpack start $(date -u +%T)"
          mkdir -p DerivedData/Build/Products
          tar -xzf e2e-products.tgz -C DerivedData/Build/Products
          set -- "$PWD"/DerivedData/Build/Products/MojSlownikE2E_*.xctestrun
          [ "$#" -eq 1 ] && [ -f "$1" ] || { echo "::error::xctestrun missing after unpack"; exit 1; }
          echo "xctestrun=$1" >> "$GITHUB_OUTPUT"
          echo "unpack end $(date -u +%T)"

      - name: Wait for simulator
        run: |
          echo "wait start $(date -u +%T)"
          for _ in $(seq 1 300); do [ -f "$RUNNER_TEMP/simboot.status" ] && break; sleep 1; done
          cat "$RUNNER_TEMP/simboot.log" || true
          [ "$(cat "$RUNNER_TEMP/simboot.status" 2>/dev/null)" = "0" ] \
            || { echo "::error::Simulator did not boot"; exit 1; }
          echo "wait end $(date -u +%T)"

      - name: Run E2E shard
        run: |
          set -o pipefail
          xcodebuild test-without-building \
            -xctestrun '${{ steps.products.outputs.xctestrun }}' \
            -destination '${{ steps.sim.outputs.destination }}' \
            -resultBundlePath E2E-${{ matrix.shard.name }}.xcresult \
            -parallel-testing-enabled NO \
            -test-timeouts-enabled YES -maximum-test-execution-time-allowance 300 \
            ${{ matrix.shard.selector }} \
            | xcbeautify --renderer github-actions

      # A selector that matches nothing passes xcodebuild with 0 tests; treat that as a failure.
      - name: Require executed tests
        run: |
          set -euo pipefail
          N=$(xcrun xcresulttool get test-results summary \
                --path E2E-${{ matrix.shard.name }}.xcresult --format json | jq -r '.totalTestCount // 0')
          echo "Shard ${{ matrix.shard.name }} executed $N test(s)"
          [ "$N" -gt 0 ] || { echo "::error::Shard ${{ matrix.shard.name }} executed 0 tests"; exit 1; }

      - name: Upload E2E results
        if: failure()
        uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: E2E-${{ matrix.shard.name }}
          path: E2E-${{ matrix.shard.name }}.xcresult
          retention-days: 7
```

Notes for the implementer:

- `-only-testing` and `-skip-testing` work the same with `test-without-building`, and the
  identifiers stay `MojSlownikUITests/<Class>`.
- No `-project`, `-scheme`, `-derivedDataPath` or `-onlyUsePackageVersionsFromResolvedFile`
  flags. `-xctestrun` can't be combined with `-scheme`.
- `xcresulttool get test-results summary` (Xcode 16+) prints JSON with `totalTestCount`. `jq`
  is preinstalled on macOS images; `pick-simulator.sh` already relies on it.
- The `actions/download-artifact` SHA `9000827ccba6bdab643e8b6fd33ac0654aef8333` is the tag
  `v8.0.2` commit (checked via `gh api repos/actions/download-artifact/git/ref/tags/v8.0.2`).

#### 5g. `ci-passed`

`needs: [changes, build-and-test, e2e-build, e2e, backend-checks, branch-freshness]`, and the
script becomes:

```yaml
      - name: Require all jobs to succeed
        env:
          NEEDS: ${{ toJSON(needs) }}
          EVENT: ${{ github.event_name }}
        run: |
          echo "$NEEDS"
          # branch-freshness only runs on pull_request; elsewhere it is legitimately skipped.
          # e2e-build/e2e may be skipped only when Change scope decided so (run_e2e == "false");
          # a skip caused by a failed dependency (run_e2e "true" or missing) fails the check.
          echo "$NEEDS" | jq -e --arg event "$EVENT" '
            (.changes.outputs.run_e2e // "") as $run_e2e
            | to_entries | all(
                .value.result == "success"
                or (.key == "branch-freshness" and .value.result == "skipped" and $event != "pull_request")
                or ((.key == "e2e-build" or .key == "e2e") and .value.result == "skipped" and $run_e2e == "false"))
          ' > /dev/null || { echo "::error::A required job did not succeed"; exit 1; }
          if [ "$(echo "$NEEDS" | jq -r '.changes.outputs.run_e2e // ""')" = "false" ]; then
            echo "::notice::E2E intentionally skipped (see Change scope)"
          fi
```

`.github/rulesets/main.json` is unchanged: `ci-passed` stays the only required check.

### 6. `docs/architecture.md › Tests and CI`

**6a. Stale class list (F8), lines ~569–570.** Replace "holds XCUITest classes (AddWordFlow,
EditTranslationFlow, FlashcardsFlow, QuizFlow, FoldersFlow, AccountFlow, SyncFlow,
LocalizationFlow)" with "holds XCUITest classes (AccountFlow, AddWordFlow, EditTranslationFlow,
FlashcardsFlow, FoldersFlow, LocalizationFlow, QuizFlow, ScanAccessFlow, StudyPlanFlow,
StudyProgressFlow, SyncFlow, WorkspaceFlow)". Leave the rest of that paragraph alone.

**6b. CI paragraph (~line 577).** Replace "CI (`.github/workflows/ci.yml` … `-skip-testing`
lists." with:

> CI (`.github/workflows/ci.yml`, PRs to `main`, pushes to `main`, manual dispatch):
> `Change scope`, `Build & unit tests`, `E2E build`, E2E shards and `Branch freshness`
> (PR only; fails when the PR is more than 10 commits behind `main`).
>
> **Runner image.** macOS jobs pin `macos-26` (not `macos-latest`). Bump the image
> deliberately in all three jobs at once and confirm a green run.
>
> **Shared build.** `E2E build` runs `build-for-testing` for `MojSlownikE2E` once and uploads
> the app, the UI-test runner and the `.xctestrun`. The shards `practice` (Flashcards, Quiz),
> `workspace` (Workspace, Account, ScanAccess), `study` (StudyProgress, StudyPlan) and
> `dictionary` run them with `test-without-building` on the same Xcode version. Each shard
> boots its simulator in the background and fails if it executed 0 tests.
>
> **Catch-all.** `dictionary` runs `-only-testing:MojSlownikUITests` minus the
> `-skip-testing` classes. A class moves to a named shard only by adding it to that shard's
> `-only-testing` list and to `dictionary`'s `-skip-testing` list.
> `.github/scripts/check-e2e-shards.sh` enforces this in `Change scope`. Rebalance using the
> per-class times in the shard logs.
>
> **Skipping E2E.** On PRs, E2E is skipped when the PR currently has the `skip-e2e` label
> (read from the API) or when every changed path is documentation (`*.md` at any depth,
> `docs/**`, `.codex/plans/**`; see `.github/scripts/e2e-needed.sh`). Pushes to `main` and
> manual runs always run E2E. Toggling the label re-runs CI. The CI scripts have self-tests
> (`.github/scripts/test-*.sh`) that run in `Change scope`.

Keep the following sentences (`ci-passed`, rulesets, `pick-simulator.sh`). Append to the
`ci-passed` sentence: "; it accepts skipped E2E jobs only when `Change scope` decided to skip
them".

### 7. AGENTS.md / CLAUDE.md

No change (OD-3).

## Reuse

- `.github/scripts/pick-simulator.sh` is used unchanged in `e2e-build` and the shards.
- Existing pinned actions: checkout v7.0.1, setup-xcode v1.7.0, upload-artifact v7.0.2.
  The only new action is the first-party `actions/download-artifact` v8.0.2.
- The `branch-freshness` pattern (`fetch-depth: 0`, git range) is reused for the docs diff.
  There is no third-party paths-filter action, and `gh` is used for labels.
- The xcodebuild test flags stay exactly as they are today.

## Data compatibility

Not applicable: no app, SwiftData or Supabase changes. The new artifact `e2e-products` is kept
for 1 day, and the failure xcresult artifacts are unchanged.

## Expected timing

These are loose estimates. They come from run 46194632806, and class contents have changed
since; for example, StudyPlanFlowTests now has 3 test methods.

| Job | Today | After |
|---|---|---|
| Change scope (ubuntu) | none | ~0.5 min (only E2E waits on it) |
| E2E build | none | ≈ 8 min (setup ~2.5, build ~4.5, tar/upload ~1) |
| Each of the workspace / study / dictionary shards | dictionary ≈ 40 min | ~2 min setup (boot overlaps) + ~8–12 min of tests ≈ 10–15 min |
| E2E (practice) | ~15 min | ≈ 8–13 min |
| Build & unit tests | ~10 min | unchanged, runs in parallel |
| **Critical path** | **~40 min** | **≈ 20–25 min** |

Peak macOS concurrency is 5: `Build & unit tests` plus the 4 shards. That is exactly the
free limit.

## Verification

There are no app unit or E2E tests to add, because there are no app or flow changes. The
logic here is covered by committed shell self-tests and the real CI runs.

1. `bash -n` on all four new scripts, and `git ls-files -s .github/scripts` shows 100755 for
   them.
2. `.github/scripts/test-e2e-needed.sh` and `.github/scripts/test-check-e2e-shards.sh` both
   pass locally on macOS. CI runs them on ubuntu in `Change scope`.
3. `.github/scripts/check-e2e-shards.sh` passes against the edited `ci.yml` and prints the
   catch-all set `SyncFlowTests LocalizationFlowTests AddWordFlowTests EditTranslationFlowTests
   FoldersFlowTests` (any order). Temporarily delete one `-skip-testing` line in a scratch copy
   (`$TMPDIR` / scratchpad), not in the repo, and confirm it exits 1.
4. YAML parse: `ruby -ryaml -e 'YAML.load_file(".github/workflows/ci.yml"); puts :ok'`.
5. `actionlint` if `command -v actionlint` finds it. It isn't installed now, and installing it
   needs the user's OK; otherwise report it as skipped.
6. `scripts/check-secrets.sh`.
7. No xcodebuild run: no Swift or project.yml changes. The project hook blocks local
   `test-without-building` without `-scheme`, so the CI run is the proof.
8. Real proof on the PR (the user authorizes the push). Check the normal-PR run against AC-1
   to AC-4:
   - every shard logs "executed N test(s)" with N > 0;
   - the `check-e2e-shards.sh` output lists all 12 classes;
   - the boot and download timestamps overlap.

   Record the actual durations in the PR body.

   Manual checks for the user:
   - **M1:** One-time label creation (needs authorization):
     `gh label create skip-e2e --color BFD4F2 --description "Skip E2E shards in CI"`.
   - **M2:** Add `skip-e2e`. A new run starts, the old one is cancelled, E2E is skipped and
     `ci-passed` is green. Remove the label: E2E runs. Also re-run the earlier labeled run
     from the Actions UI after removing the label; E2E must run (AC-6).
   - **M3:** A docs-only PR skips E2E (AC-7).
   - **M4:** After merge, the push run on `main` runs all shards (AC-8).
   - **M5:** Optional: a throwaway commit that breaks the build. `E2E build` fails, the shards
     are skipped and `ci-passed` is red (AC-9). Revert it.

## Risks

- **Xcode or image mismatch.** Mitigated by pinning `macos-26` and the exact Xcode version
  from `e2e-build`. Images still roll within `macos-26`. If the recorded Xcode is missing on a
  shard's image, setup-xcode fails loudly; re-run the failed jobs. Simulator runtimes can
  differ, which is fine for iOS 17+ arm64.
- **`macos-26` retirement.** A pinned label stops working when GitHub retires it, as
  macos-latest moves on. Bump it deliberately, as the docs describe.
- **Relocating the xctestrun and bundles.** It relies on `__TESTROOT__` paths and tar keeping
  signatures and permissions. Unpack asserts the xctestrun exists. The fallback is to tar all
  of `Build/Products`.
- **Runner signing.** Products are ad-hoc signed in `e2e-build`. Never add
  `CODE_SIGNING_ALLOWED=NO` there.
- **5-job macOS limit.** Concurrent runs queue shards. Wall time stretches but stays bounded
  by today's.
- **Label events and concurrency.** Any label change restarts CI (OD-1). The latest run for
  the SHA reports the final `ci-passed`.
- **Label API failure.** A GitHub API outage fails `Change scope`, so `ci-passed` is red;
  re-run. This is fail-closed by design.
- **xcresulttool JSON shape.** `totalTestCount` comes from the Xcode 16+ `test-results
  summary` schema. If a future Xcode renames it, the `// 0` default makes the shard fail
  (closed) rather than pass silently. Fix the jq path then.
- **Docs-only false negatives.** No `.md` file is bundled into the app (project.yml has no md
  resources). If one is ever bundled, the rule must change.
- **Check script parsing.** `check-e2e-shards.sh` greps the selector strings. Any
  `-only-testing:MojSlownikUITests/…` text in comments of `ci.yml` would be counted, so the
  job comment above `e2e` must name classes without the flag prefix (it does).
- **Background boot.** If it hangs, the wait times out after 300 s and prints the logs.
- **Artifact on re-run.** `overwrite: true` handles "Re-run all jobs". "Re-run failed jobs"
  for a shard reuses the earlier artifact (kept 1 day).

## Open decisions

- **OD-1. Unrelated label events.** Default: keep the current concurrency group, so any
  label change restarts CI. That is simple, and labels are rare. Alternative: a
  `run_id`-suffixed concurrency group for unrelated `labeled`/`unlabeled` events, so they
  don't cancel but still run full CI in parallel.
- **OD-2. Docs-only PRs and `Build & unit tests`.** Default: still run it. Alternative: gate
  it on the same output (renamed `code_changed`).
- **OD-3. One-liner in AGENTS.md › Verification about `skip-e2e`.** Default: no change;
  documented in architecture.md only.
- **OD-4. Treat `.claude/**` and `.agents/**` as docs.** Default: no, only the user's listed
  paths count. `.md` files at any depth, including `.claude/skills/x/SKILL.md`, already count
  as docs, and `test-e2e-needed.sh` pins this. Non-md files there (hooks, agent configs)
  run E2E.
- **OD-5. Later speedups, not in scope.**
  - Two parallel simulator clones per shard (3-core, 7 GB runners make it a flakiness risk).
  - Turning off animations in UI-test launches (Swift change, excluded).
  - Automated per-class timing and rebalancing.

## Revision log

Revision 2 (critic findings, orchestrator-checked):

- **F1 Pin the runner image.** Done (5b). `macos-latest` = `macos-26` arm64, from the run
  46194632806 log and the runner-images README. Applied to `build-and-test`, `e2e-build` and
  `e2e`. The bump procedure is in docs (6b). The Xcode pin is kept.
- **F2 Shard-coverage check and zero-test guard.** Done: `check-e2e-shards.sh` (3) runs in
  `changes` (5c), and the "Require executed tests" step is in 5f.
- **F3 Live labels from the API, fail-closed.** Done (5c). It uses the `pulls/{n}` endpoint
  instead of `issues/{n}/labels` for the reason given in 5c. Job permissions are
  `contents: read` and `pull-requests: read`.
- **F4 No hardcoded counts.** AC-2 now uses class coverage plus N > 0 per shard. The
  estimates are loosened, and the per-class seconds were removed from the YAML comment.
- **F5 Committed script tests.** Done: `test-e2e-needed.sh` (2) has the rename and nested
  SKILL.md cases, consistent with OD-4; `test-check-e2e-shards.sh` (4). Both run first in
  `changes`.
- **F6 Atomic status file and timestamps.** Done (5f).
- **F7 `core.quotePath=false`.** Done (5c, plus the script usage comment).
- **F8 Stale class list.** Done (6a).

## Approval

2026-11-29 — approved by user. Implementation also folds in plan-review lows: explicit ::error:: output in check-e2e-shards.sh (grep pipelines `|| true`, self-test asserts error text), tar the whole Build/Products, ci-passed keeps `if: always()` (a skipped required check counts as passing; review finding), AC-5 wording for the unexpanded skipped matrix job.
