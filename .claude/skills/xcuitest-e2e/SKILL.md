---
name: xcuitest-e2e
description: Rules for writing, changing, debugging and reviewing XCUITest E2E scenarios in Remember (RememberUITests on E2ETestCase and UITEST_FIXTURE fixtures) — element queries, waits with one shared timeout, fast and non-flaky steps, shards, local runs. Use whenever E2E tests are added, changed, fixed or reviewed.
---

# XCUITest E2E (Remember)

Project rules first (AGENTS.md › Verification, docs/architecture.md › E2E); this skill adds
how to write the tests. Sources it distills are listed at the end.

## Before writing

- Read `RememberUITests/E2ETestCase.swift` and one neighbouring `*FlowTests.swift`. Reuse
  the base class helpers; extend them instead of copying wait code into tests.
- Seed state only through a named fixture (`launch(.fixture, auth:, sync:, prefill:, language:)`,
  app side Services/UITestSupport). Need new data → add a fixture plus its unit test. Never
  create data through UI steps, never depend on another test's leftovers: every test
  launches its own app and must pass alone and in any order.
- Typed input must be ASCII; Cyrillic text comes through `UITEST_PREFILL`.
- E2E tests are functional: they check that modules work together along a user flow (a word
  added in one screen shows up in practice, sync, stats; a setting changes what another screen
  does). Do not assert visual details — frame sizes, widths, positions, colors, element counts
  users never see; those are manual UI checks (listed in the plan), not E2E assertions.

## Finding elements

- Give every element a test touches an `accessibilityIdentifier` in the view; query by it.
  Localized labels change (the suite runs in Russian by default and in other languages via
  `language:`), so match visible text only when the text itself is what the test checks.
- Use the shortest stable query: `element("id")`, `app.buttons["id"]`, `app.tabBars.buttons[...]`.
  No index-based queries (`element(boundBy:)`), no long `cells.element.buttons.firstMatch` chains.
- Container views that use `.accessibilityElement(children: .ignore)` expose one element; read
  its `label`/`value`, not its children.
- Element not found → `print(app.debugDescription)` once while debugging; never commit it.

## Waiting: one API, one timeout

- Never `sleep`, `Thread.sleep` or fixed delays to "let the UI settle".
- Use the shared constant `E2ETestCase.defaultTimeout` for every wait. Do not write numeric
  timeouts (`timeout: 10`) in tests; if a case truly needs a different budget, add a named
  constant to `E2ETestCase` with a comment explaining why.
- Prefer the base class helpers: `waitForHittable`, `waitForEnabled`, `waitForLabel`,
  `waitForValue`, `waitForDictionary`, `openTab`, `openTitleMenu`, `replaceText`.
- When a test needs a direct wait, use the built-in XCTest APIs:
  - appear / state: `XCTAssertTrue(el.wait(for: \.exists, toEqual: true, timeout: E2ETestCase.defaultTimeout), "…")`,
    likewise `\.isHittable`, `\.isEnabled`, `\.label` (Xcode 26 API; CI pins Xcode 26);
  - disappear: `XCTAssertTrue(el.waitForNonExistence(withTimeout: E2ETestCase.defaultTimeout), "…")`.
  `wait(for:toEqual:)` checks immediately; `waitForExistence` and `XCTNSPredicateExpectation`
  first poll after ~1 s. `value` is `Any?` (not Equatable) → use `waitForValue`.
  `XCTNSPredicateExpectation` stays only for conditions those APIs cannot express
  (e.g. a query count).
- Every wait result is asserted with a message that names the element and the expectation.
- Do not tap right after a screen change without waiting for the target to be hittable
  (`waitForHittable`); achievement banners can cover top controls —
  `dismissAchievementBannerIfPresent()`.

## Speed budget

Measured on this suite (2026-11-29): every tap costs ≥ 2 s locally and ~4–5 s on CI
(XCTest's idle wait after the tap plus the first query on the new screen); APIs and
animation tweaks remove only ~15 %. So the number of UI steps is the test's cost.

- One behaviour per test; reach the screen under test with a fixture, not by clicking
  through setup screens.
- Repeat a step only as often as the assertion needs (two cards prove "next card", six do not).
- Assert what the scenario is about; do not re-check what other tests already cover.
- Aim for < 30 s per test locally; a longer test needs a reason in its doc comment.
- Logic that does not need the UI belongs in unit tests (RememberTests), not E2E.

## Shards and CI

- CI runs E2E in shards (`.github/workflows/ci.yml`, matrix `e2e`); `dictionary` is the
  catch-all. A new test class lands in `dictionary` automatically; to move it to another shard,
  add it to that shard's `-only-testing` list **and** to dictionary's `-skip-testing` list.
  `bash .github/scripts/check-e2e-shards.sh` checks this (CI runs it).
- Keep shards balanced: if a class grows by minutes, re-balance using the shard logs.
- Class names: `final class <Area>FlowTests: E2ETestCase`; test names describe the behaviour
  (`testHardOnNewWordsKeepsTodayCompleted`).

## Running locally

- One simulator, `-parallel-testing-enabled NO`, never two xcodebuild runs at once, only the
  affected classes: `-only-testing:RememberUITests/<Class>[/<testMethod>]` with the
  `RememberE2E` scheme (never the `Remember` app scheme). The full suite runs in CI on the PR.
- A slow or flaky test: open the xcresult activity timeline
  (`xcrun xcresulttool get test-results activities --path <.xcresult> --test-id '<Class>/<test>()'`)
  and look at which steps take the time before changing waits.
- Flaky = fix the cause (missing identifier, missing wait, shared state). Do not add retries
  (`-retry-tests-on-failure`) or longer timeouts to make a test pass.

## Review checklist

- [ ] State comes from a fixture; no UI seeding; test runs alone.
- [ ] Elements found by identifier; no index queries.
- [ ] No sleeps; waits use helpers or `wait(for:toEqual:)` / `waitForNonExistence` with
      `E2ETestCase.defaultTimeout`; no numeric timeouts; every wait asserted with a message.
- [ ] Few UI steps for what is asserted; no duplicated coverage.
- [ ] New class covered by a shard (`check-e2e-shards.sh` passes).
- [ ] Ran locally with `-only-testing` for the changed classes.

## Sources

Distilled (not copied) from, both MIT:
- Axiom `xctest-automation` and `ui-testing` skills — https://github.com/CharlesWiltgen/Axiom
- prisma-labs-dev `apple-skills/xcuitest` — https://github.com/prisma-labs-dev/apple-skills
Apple: `XCUIElement.wait(for:toEqual:timeout:)`, `waitForNonExistence(withTimeout:)` docs.
