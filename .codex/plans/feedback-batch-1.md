# Feedback batch 1 (lite)

Branch `fix/feedback-batch-1`, cut from `feature/streak-calendar` @ 184babd (that branch is not merged yet,
so rebase onto main once it merges). Leave the pre-existing changes alone: the two app-icon mockups and
`Remember/InfoPlist.xcstrings`. Use `git add <paths>`, never `commit -a`.

## Goal

Fix four bugs reported through in-app feedback (feedback form Add tile, flashcard animation, the timed
pairs board that can be gamed, the cut-off first listening audio). Also show the streak on the Today
card and run the Listening step before Spelling in the Today session. Each fix is the smallest one that
works.

## Acceptance criteria

- AC-1: In Account › Feedback the Add tile is a rounded square (`AppRadius.card`) with a dashed border. It
  sits in the first free grid cell, its leading edge lines up with the section's leading edge when there
  are no attachments, and it is the same size as an attachment thumbnail. The "+" and "Add" sit inside the
  border without overlapping it. Hit target is at least 44 pt. VoiceOver reads "Add". The id stays
  `feedbackAddAttachment`.
- AC-2a: Revealing a flashcard keeps the existing flip; the hint and grade buttons crossfade (opacity, Reduce Motion safe).
- AC-2b: After grading card N, no frame shows card N's face (front or back). The counter and the card
  content change in the same transaction: the old card disappears at once and card N+1 slides in.
- AC-3: In timed pairs, after a match the new term and its translation never end up in the same row
  (board size 5 always leaves another row free). No other tile changes value. Deck order and the
  conflict rules stay the same.
- AC-4: In the Today session the first Listening word plays in full on a device.
- AC-5: The Today hero card shows "Streak: N days" (existing string, en+ru) with a flame icon when the
  current streak is > 0, and shows nothing when it is 0. The id is `todayStreak`.
- AC-6: The Today hint copy and Done-card capsules follow the new order. The Today session order is Cards → (Quiz) → Listening → Spelling → Done. The step header numbers
  follow that order ("Step 3 of 4 · Listening", "Step 4 of 4 · Spelling").

## Changes

### 1. Feedback Add tile — `Remember/Views/Account/FeedbackView.swift`
Root cause (`:291-307`): the `PhotosPicker` has no button style; the iOS 26 default style wraps the label in its
own capsule, which insets/clips it and overlaps the text with the dashed stroke.
Fix (minimal first): add `.buttonStyle(.plain)` to the `PhotosPicker` and replace `.contentShape(Rectangle())`
with `.contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))`. Keep id
`feedbackAddAttachment`; the visible "Add" text already gives the VoiceOver label. Only if the simulator still
shows offset/overlap: add `.padding(AppSpacing.xs)` + `.lineLimit(1)` to the inner VStack. No token changes.

### 2. Flashcards — `Remember/Views/Practice/FlashcardsView.swift` (owned)
Root cause 2b (`FlashcardsView.swift:429-432` with `:159-168` and `:222-226`): `grade` sets `isFlipped = false`
outside the animation transaction. It then calls `nextCard`, which bumps `step` inside `withAnimation`.
After that it sets `frontSide` outside the transaction too. The outgoing card subtree (`.id(step)`) keeps
playing its 0.3 s `.opacity` removal, but it reads the shared `isFlipped`/`frontSide` state. So for the
length of the fade it renders card N's front, or a re-randomised side, while the counter already shows
N+1.

Fix:
- In `grade`, move `isFlipped = false` and `frontSide = Bool.random() ? …` into the `nextCard` change
  closure, so they apply in one transaction with `queue.advance()`.
- Change the removal transition at `:223-226` from `.opacity` to `.identity` (Reduce Motion branch:
  insertion `.opacity`, removal `.identity`). The outgoing card is then never drawn with the new state.
  This also covers Learn, Known and Undo, which share `nextCard`.

2a (`:212-220`): the hint ⇄ grade-button swap has no transition. Add `.transition(.opacity)` to
`gradeButtons(word:)` and the hint `Text` (the flip already uses Reduce-Motion-aware animation; opacity is RM-safe).

No store change, so no unit test (the state is view-local). No flow change, so no new E2E test. The
existing `FlashcardsFlowTests` and `GuidedSessionFlowTests` must stay green.

### 3. Timed pairs — `Remember/Services/Games/TimedPairsRound.swift` (owned), `RememberTests/TimedPairsRoundTests.swift`, `RememberUITests/GamesFlowTests.swift`
Root cause (`TimedPairsRound.swift:170-179`): `refill` writes the new word into exactly the two freed
slots. When the matched pair shared a row (`termSlot == translationSlot`), the new pair shares that row as
well. Only one slot per column is ever free, so "random free slot" alone cannot help. One translation
has to move.

Fix:
- Add `private var placement: SeededGenerator`. In `init`, seed it with `config.order.seed.map { $0 &+ 7 } ?? 0`,
  so it is deterministic for `.stable`/UI tests.
- In `refill` (`:172-179`), after writing both tiles, if `termSlot == translationSlot`: pick
  `k = translations.indices.filter { $0 != translationSlot }.randomElement(using: &placement)!` and
  `translations.swapAt(translationSlot, k)`. Neither tile can land next to its own term: row `translationSlot`
  holds the new term, and row `k` holds an old term that is not the new word.
- The `Outcome.match` stays reported with the original slots, so the view's flash still targets the matched
  slots. The swapped translation tile changes position without animation. That is acceptable; see Risks.
- Add `/// The new pair never shares a row; when it would, its translation swaps with a random other row.`
  to the doc comment at `:6-8` and `:168`.

Tests in `TimedPairsRoundTests` (`.stable` and `.shuffled(seed:)` pools via `GameTestSupport`):
- `testRefillNeverPutsNewPairInOneRow`: across 30 matches on a same-row pair (stable order, matched by
  word id via the existing `match` helper), the new word's term index != translation index after every
  refill.
- `testRefillOnlyMovesOneOtherTile`: the multiset of board words, apart from the matched/new word, is
  unchanged, and at most one other translation changed index.
- `testRefillPlacementIsDeterministic`: two rounds with the same seed give identical boards after the
  same matches.
- `testDifferentRowMatchKeepsSlots`: if the matched pair was in different rows, the new tiles take
  exactly those slots (no swap).

E2E: `GamesFlowTests.testTimedPairsRoundShowsResultAndPlaysAgain` (`:81-84`) taps `pairsTranslation-0` for
the second pair, and that tile now moves. Instead, find the translation by label. The matched term is
`woda`, so tap the `pairsTranslation-*` element whose label is the fixture's translation of `woda`
(`вода`), via `app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'pairsTranslation-' AND label == 'вода'")).firstMatch`.
Keep the score assertion (200).

### 4. Listening first audio — no code change
Root cause: in the Today session the typing step is the same `ListeningPracticeView` (never speaks). When it is
replaced by the listening step, its `onDisappear` (`ListeningPracticeView.swift:58-61`) runs at the end of the
0.3 s stage transition and calls the global `SpeechService.shared.stop()`, cutting word 1 of listening.
Item 6 puts listening before typing, which removes that path. Verified by item 6 + manual device check.
Follow-up only if word 1 is still cut on device: cold audio-session activation in `SpeechService.speak`.

### 5. Streak on Today — `Remember/Views/Today/TodayView.swift` (owned), `RememberUITests/TodayFlowTests.swift`
Today the streak only appears in the achievements row at the bottom (`TodayView.swift:438`), not on the
day card.

Design spec: in `todayHero` (`:170-174`), under `heroLine(progress:)` inside the same leading VStack, show
`if streak > 0 { Label { Text("Streak: \(streak) days") } icon: { Image(systemName: "flame.fill") } }`:
- `.font(.subheadline.weight(.semibold))`, foreground `secondary` (`appOnAccent` at 0.75, already used
  in the hero), `.monospacedDigit()`.
- Flame `Image` gets `.accessibilityHidden(true)` so the label equals the text exactly; `.accessibilityElement(children: .combine)`, `.accessibilityIdentifier("todayStreak")`.
- `streak = achievements.currentStreak(now: now)`. Pass `now` into `todayHero`. The existing
  `refreshDate`/`now` is already in scope at the call site (`:69`).

Strings: reuse `"Streak: %lld days"`, which already has en and ru plural forms. No new keys. Leave the
achievements row unchanged.

E2E: add `testTodayCardShowsStreak` to `TodayFlowTests`. It runs `launch(.streakHistory)` (ledger current
streak 1, `UITestFixtures.swift:71`), waits for Today and calls `waitForLabel(element("todayStreak"), equals: "Серия: 1 дн.")`.
If `streakHistory` has no words, so the hero is hidden, check `UITestFixtures` first: add one due word to
that fixture and extend its fixture unit test. Add no new fixture unless that turns out to be needed.

### 6. Listening before Spelling
- `Remember/Services/Practice/GuidedSession.swift:71-79`: arrays → `[.listening, .typing, .done]` / `[.listening, .typing]`;
  comments `:4`, `:70`.
- `Remember/Views/Practice/TodaySessionView.swift:253-262`: score capsules order Quiz, Listening, Spelling; comment `:4`.
- `Remember/Views/Today/TodayView.swift:308`: copy → "Flashcards, then a quiz, listening and spelling with the same words".
  `Remember/Localizable.xcstrings:3570`: replace the old key with the new key, en = key, ru =
  "Карточки, потом викторина, «На слух» и написание с теми же словами" (remove the old entry; keep JSON valid).
- Comments/docs: `Remember/Services/UITestSupport/UITestFixtures.swift:52`, `RememberUITests/GuidedSessionFlowTests.swift:~108-110`,
  `docs/architecture.md:141`.
- `RememberTests/GuidedSessionTests.swift:91,93,97,98`: swap expected `.typing`/`.listening`; keep quiz index check `:100-101`.
- `RememberUITests/GuidedSessionFlowTests.swift`: `:42-87` (rename to `…QuizListeningAndSpelling…`): step 3 "Шаг 3 из 4 · На слух"
  (type "x", check, `listeningFeedback`, Next), step 4 "Шаг 4 из 4 · Написание" (type "kot", auto-advance to Done);
  `:120-135`: step 2 "На слух", step 3 "Написание".

## Verification

- Build with zero warnings, then
  `scripts/check-localization.sh` (one key text changed, en+ru).
- Unit tests (`RememberUITests` excluded) via `-scheme RememberUnitTests -parallel-testing-enabled NO`
  on the iOS 26 simulator. New and changed tests: `TimedPairsRoundTests` (4 new), `GuidedSessionTests` (order updated).
- E2E. Run only the affected classes locally, one simulator: `GuidedSessionFlowTests`,
  `GamesFlowTests`, `TodayFlowTests`, `FeedbackFlowTests`, `FlashcardsFlowTests`. CI runs the full shards.
  - Changed tests: guided order (×2), timed pairs translation lookup, new Today streak test.
  - Feedback: in the existing test that sees the Add tile (`FeedbackFlowTests.swift:75`), also assert
    `element("feedbackAddAttachment").isHittable` and `frame.width >= 44`.
- Simulator: confirm the Add tile is fixed by the minimal change and the flashcard flip animates; report if not.
- Manual device checks (iPhone, not simulator):
  1. Today session: the first Listening word plays in full, with no cut-off. Also check it with a quiz
     before it, and with silent mode on.
  2. Flashcard flip feel, hint/grade crossfade, and the grade → next card with no flash of the previous
     card. Repeat with Reduce Motion on.
  3. Grade haptic still fires once per grade.
  4. Feedback Add tile in light, dark and AX text sizes, on iOS 26+ (glass) and 17.
  5. Timed pairs: play 20+ matches. A new pair never shares a row, and the moved tile does not feel
     like a glitch.
  6. Today hero streak line in light, dark and AX sizes. It is hidden at streak 0.

## Risks

- Item 3: the swapped translation moves instantly while the matched slots flash (user accepted).
- Item 2: `.identity` removal makes the outgoing card vanish instantly for grade, Learn, Known, Undo (user accepted).
- Item 4: no code fix; if the cut-off persists on device, follow up on cold audio-session activation.
- Base branch unmerged: rebase after `feature/streak-calendar` lands (`streakHistory` fixture comes from it).

## Decisions

- Timed-pairs swap: instant move.
- Flashcard graded-card removal: instant (`.identity`).
- Streak 0: show nothing.

## Approval

2026-12-05: approved by user. Branch `fix/feedback-batch-1` from origin/main 5a0f535. No commit/PR until the user says so.

## Follow-up (user check, 2026-12-05)

- Timed pairs: swapping only same-row pairs was not enough (recording: new pair always at the freed slots, e.g. top-left + bottom-right). Now the new term and translation each swap to a random slot of their column, never one row. Tests rewritten; GamesFlowTests finds both tiles by label.
- Feedback Add tile: label removed, plus icon only, AX label "Add".
