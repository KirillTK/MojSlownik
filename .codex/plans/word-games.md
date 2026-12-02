# Phase 6 — Word games, first batch (FULL)

Branch `feature/word-games` (base a63796f). Mockups: `.codex/plans/word-games/mockups.html`
(user picked entry C and result R2 on 2026-12-02; section G is shared by all directions).

## Revision 2 (critic findings, all accepted)

1. Every E2E game test calls `dismissAchievementBannerIfPresent()` after the result appears.
2. The Today card is one element; E2E asserts `waitForValue(element("todayGamesCard"), …)`. The
   inner `todayGamesStatus` id is removed.
3. Feedback and replacement delays are cancellable view tasks, not the `GameClock`. The next tap
   resolves them and they never block input. E2E waits for content changes before the next tap.
4. `GameRoundView` owns `GameRoundSession` and scene-phase pause/resume. `onClose(GameAbandon)`
   uses one signature everywhere, and `abandon()` is a no-op after finish.
5. New `GameRoundSessionTests` (`ManualGameClock`, `tick(at:)` seam).
6. `GamePool` has a targets + filler split, with `isPlayable` checked on the combined pool;
   Future and tests are updated.
7. AC-9 states the scope rule: the whole workspace always leads with all misses, a folder only
   with its own. A unit test covers it.
8. `GameScreen` re-checks `isPlayable` on appear and on «Ещё раз». `makeRound` returns a typed
   `GameSetupError`. Unit tests cover it.
9. New keys `×%lld` and `%lld%%`; `Text(verbatim:)` for «=»; title lists use
   `.formatted(.list(type: .and))`.
10. `MarkerProgressBar(animated:)` is added for the timer bar; the earlier claim is corrected
    and the DESIGN row updated.
11. The local E2E list adds Flashcards, Quiz, Listening and StudyProgress flows (Today was
    already listed).
12. True/false correctness and `knownPairs` use split meaning sets; there is a unit test with
    «дом, жилище».
13. The DESIGN.md `PrimaryButtonStyle .card` row is updated for its reuse.

## Revision 6 (user decision 2026-12-02: the counter syncs)

- **OD-16 reversed.** `gameTierQuarters` and `gameTierBase` sync with the word,
  last-write-wins like the other word fields. Simultaneous play on several devices is rare and
  accepted.
- **New sync work:**
  - a new Supabase migration plus a rolled-back DB test;
  - `RemoteRecords` encode/decode and validation (out of range → defaults, never reject the
    row);
  - `SwiftDataSyncStore` push/pull mapping;
  - the UI-test sync remote.
- **OD-15 → bump.** Any game change to a synced field (tier or counter) bumps `updatedAt`,
  otherwise the counter would never push. There is one change signal per finished round.
- **Settled as recommended:** OD-12, 13, 14, 15 and 17.
- **Removed:** the "local-only" claims and the device-drift risk.

## Revision 5 (plan-reviewer findings, all accepted)

1. **One source for the result card's plan numbers.** They are the difference in
   `dayStatus.progress.completed` and `gameBeyondPlan` before and after `recordGameRound`, the
   same source as the hero. There is no plan line without a goal (`slots == nil`). The pure
   `splitGameCredit` helper is dropped.
2. **Credit completing the plan.** When the credit completes the plan while due reviews are
   still open, the hero shows «Выполнен» and «Учить ещё», which serves the remaining due
   reviews. This is stated in AC-15 and has a test.
3. **Sticky credit.** A credited word stays credited until midnight, even if it later loses
   tier 3, turns pending, or is completed in free practice, so progress never goes backwards.
   It is never counted twice (slot vs credit).
4. **Save-failure rollbacks.** The rollbacks in `recordPracticeAnswer` (DailyStudyStore.swift
   about :588) and `review` (about :669) also restore `gameTierQuarters` and `gameTierBase`.
   There is a test.

## Revision 4 (user decisions 2026-12-02)

The user answered the open decisions; see `## Decisions` below. The plan is reworked
accordingly:

- **Knowledge ring:** games now move the knowledge ring by fractions (±0.25 tier per
  counted answer) through a per-word accumulator (D3; synced since Revision 6).
- **Day plan:** words that turn green (tier 3) through games today count toward today's plan,
  with any excess shown as "beyond the plan" (D4).
- **Streak:** a finished game counts as a study day.
- **Achievement:** «Разминка» is in scope.

The FSRS schedule is still untouched: no `SRSEngine` grade, no `dueDate`/stability/interval
change, no `ReviewLogEntry`.

## Decisions

Recorded 2026-12-02 (user):

- OD-1 accepted: the whole Today card is one Button with «Выбрать игру ›» as appAccent text.
- OD-2 accepted: below the minimum the card shows «Нужно минимум 6 слов · сейчас N» and opens
  the empty state.
- OD-3 accepted: the pool is always the whole workspace.
- OD-4 (separate `gameMissedIDs` list) stands as designed.
- OD-5 accepted: Memory marks no misses. By the same reasoning, Memory also gives no knowledge
  change (D3).
- OD-6 yes: the «Разминка» achievement ships in this batch.
- OD-7 accepted: closing mid-round records nothing (no best, no misses, no knowledge, no
  streak).
- OD-8 accepted: Memory uses `rectangle.grid.3x2`.
- OD-10 accepted: misses are kept for today only.
- OD-11 accepted: the True/false window is off while VoiceOver runs.
- NEW, replaces "games don't touch knowledge":
  - each counted correct game answer is +0.25 tier and each wrong one −0.25 tier;
  - this goes through a fractional accumulator and `KnowledgeProgressService`, bounded 0…3;
  - any full ±1 change resets the accumulator.
- NEW, replaces OD-9:
  - a finished game counts as a study day for the streak;
  - words that turn green (tier 3) through games today count toward today's plan "N из M"
    while the plan is not done, and beyond it as over-fulfilment.
- Unchanged: the FSRS schedule. Games never grade a card or change `dueDate`, stability,
  difficulty, interval or lapses.
- OD-12 accepted: one net quarter per word per round, where wrong wins.
- OD-13 accepted: "green" = knowledge ring tier 3, not the Progress card's «выучено».
- OD-14 accepted: a credited, non-pending word is skipped by today's batches and keeps its FSRS
  due date.
- OD-15 accepted, as revised: a game change to `knowledgeTier` or to the synced counter bumps
  `updatedAt`, once per changed word per round, with one change signal per finished round.
- OD-16 reversed by the user: the counter (`gameTierQuarters`, `gameTierBase`) syncs with the
  word, last-write-wins; concurrent multi-device play is accepted.
- OD-17 accepted: «+K сверх плана» on the result card only; the hero stays «M из M ·
  Выполнен».

## Revision 3 (plan-reviewer findings, all accepted)

1. `GameRoundView` owns the xmark toolbar item and the back-button hiding; there is no close
   binding. The signature is unchanged, and AC-11, Views §4–5 and Future are updated together.
   `GameScreen` no longer owns the xmark.
2. OD-6 scope: `AchievementEvaluatorTests.testCatalogIsValid` becomes 16 achievements / 245
   points.
3. `GameDeck.distractor` is a non-consuming lookup in `.stable` order and a separate seeded draw
   when shuffled. A pinned test covers ryba=рыба, ser=молоко, mleko=молоко.
4. `isPlayable(for:)` is checked per kind in the picker cards, the Today status and
   `GameScreen`. A new string covers a kind that is unplayable even with ≥ 6 words.
5. A new E2E close-flow test.
6. New unit tests for `UserDefaultsGameRecordRepository`: round trip, corrupt blob, unknown
   version.
7. Reused localization keys are marked.
8. docs/architecture.md persisted-format list gains `games.records.v1` and `gameMissedIDs`.
9. AC-6 uses the literal `PrimaryButtonStyle(kind: .inverse)`.

## Goal

Short Elevate-style rounds that each train one skill, with a score, a personal best per game and
workspace, and difficulty that rises during the round. Three games, for every pair
(pl/en/de × ru/uk/en), on current data only: the active workspace's active dictionary words,
including catalog words the user has already met (they are `Word`s with `catalogEntryID`):

1. **True / false** (`trueFalse`): "word = translation", swipe right/left or tap ✓ Yes / ✕ No.
   The answer window gets shorter as the streak grows, and the multiplier goes ×1…×5.
2. **Timed pairs** (`timedPairs`): two columns of 5. A matched pair is replaced by a new one.
   Points for speed, −50 for a mistake, 60 s.
3. **Memory** (`memory`): flip cards and find word ↔ translation pairs. Calm, no timer; the
   score is the number of moves (fewer is better).

Entry: a dark «Разминка» card on Today → the «Игры» picker → a game → the R2 result screen.
Games and FSRS follow the hybrid rule (decided 2026-12-01, refined 2026-12-02):
- A game never grades a card and never changes the FSRS schedule.
- A word missed in a game goes on a separate "game misses" list and comes back first in the
  next Today batch.
- Games nudge the knowledge ring by ±0.25 tier per counted answer.
- A word that turns green (tier 3) through games today counts toward today's plan.
- A finished game counts as a study day.

## Constraints (user instructions, verbatim)

- Games and FSRS: hybrid (option 3). A game never rates a card as "Good" and never shifts the schedule. A word missed in a game becomes pending and comes back in the next Today batch. Scheduling goes only through SRSEngine; no FSRS imports outside FSRSScheduler.
- Personal bests per game, per workspace. Storage is your choice (local SwiftData or UserDefaults; sync is not needed for now), but SwiftData changes must stay backward compatible (optional fields or defaults).
- Minimum word count to start a game. If there are fewer, the entry shows a clear empty state.
- Timers through an injectable clock, so unit tests and E2E stay deterministic (in UITests the clock is controlled through launch args or a fixture).
- Game logic (deck generation, distractors, scoring, difficulty curve, round end) lives in Services/, not in Views, with unit tests.
- Haptics: answer feedback .success/.error as in quiz. Every animation (flip, swipe, pair replacement) needs a Reduce Motion branch. AX sizes must not clip. State is never shown by colour alone.
- All strings en + ru. Logging only through AppLog enums, never the words themselves.
- Achievements: if a hook fits cleanly (first game, a record), propose it in the plan, but it is optional for this batch.
- E2E: a new GamesFlowTests on an existing or new UITEST_FIXTURE: entry from Today → each game → result. Locally run only the affected classes; the full suite runs in CI.
- Done = clean build without warnings, green unit tests, green E2E for the new flow, /code-review, a PR, CI green. Update feedback-todo.md (Phase 6: branch, plan, PR).
- User decisions 2026-12-02 (relayed by the coordinator):
  - each correct game answer moves the knowledge ring +0.25 tier and each wrong one −0.25
    ("games are much easier, so a smaller coefficient");
  - a finished game counts as a study day for the streak;
  - words that turn green through games today count toward today's plan progress while the
    plan is not done, and beyond it as over-fulfilment measured against the daily load (D9:
    goal, not cap);
  - the FSRS schedule stays untouched;
  - the «Разминка» achievement is in this batch.
- Coordinator addition (2026-12-02): make later integration into the Today plan / guided session
  cheap, without building it now: a host-agnostic round (pool + config in, `GameResult` out, the
  host owns result screen and persistence through a closure), one `GameKind` enum + registry, a deck
  builder that takes an explicit word list, the miss → Today path as a reusable store function, and
  a "Future: Today plan integration" section.

"Becomes pending" is implemented as a separate `gameMissedIDs` list, not the existing
`pendingIDs`. The reason is in Data/persistence › D2. The behaviour the user sees is the same:
the word comes back in the next Today batch.

## Acceptance criteria

- **AC-1 Entry card.** When the active workspace has at least one active word, Today shows the
  dark «Разминка · 1 минута» card right under the camera card (`todayGamesCard`). This holds
  whether a folder filter is on or not. The card is hidden when the workspace has no words
  (empty Today and day 1 with only the catalog). It has three game chips and a status line:
  the last result («Последний результат: Верно или нет · 1 240»), or the intro line if nothing
  has been played in this workspace. With fewer playable words than the minimum (6), the status
  line reads «Нужно минимум 6 слов · сейчас N». The whole card is one button and one VoiceOver
  element; its value is the status line. It opens the picker.
- **AC-2 Picker.** «Игры» (pushed, inline title) lists three cards (`gameCard-true_false`,
  `gameCard-timed_pairs`, `gameCard-memory`). Each card has a 48 pt tile, title, description and a
  best capsule: trophy + best score, «N ходов» for Memory, or «Ещё не играли». A calm
  `info.circle` hint sits below. With fewer than 6 playable words the picker shows only the empty
  state «Пока мало слов для игр» (`gamesEmptyState`) with the current count. It adds «Открыть
  наборы» when the pair has a catalog. With ≥ 6 words, a kind whose `isPlayable(for:)` fails
  (not enough meaning-distinct words for its board) shows its card disabled with the subtitle
  «Пока мало разных слов для этой игры» instead of the best capsule.
- **AC-3 True/false.** The card shows «term = translation». ✕ Нет and ✓ Да buttons are always
  present, and swiping is an accelerator only. A correct answer adds 10 × multiplier, with the
  multiplier = min(5, 1 + streak / 3). A wrong answer or an expired window resets the streak and
  marks the word as missed. The window is max(1.5 s, 4.0 s − 0.25 s × streak) and does not
  expire while VoiceOver is running. The round ends at 60 s. A false pair never shows a
  translation that shares a meaning with any translation of that term anywhere in the pool.
  Meanings are compared as split, normalized sets: «дом, жилище» and «дом» share «дом».
- **AC-4 Timed pairs.** The board has 5 terms (left) and 5 translations (right). No two visible
  terms, and no two visible translations, are equal after normalization. Selecting one tile per
  column checks the pair. A match scores 50 + speed bonus (up to 50), and both tiles are replaced
  by a new word in the same slots. A mismatch scores −50 (the score never goes below 0), flashes
  ✕ and marks the term's word as missed. If the pool runs out, matched words are reused (never
  two copies on the board). The round ends at 60 s.
- **AC-5 Memory.** 12 cards (6 pairs) in a 3×4 grid, 2 columns with scrolling at AX sizes. A
  move is a second flip. Matched cards stay face up with ✓ and «Пара найдена». A mismatch stays
  visible until 0.9 s pass or the next tap. The round ends when every pair is found. Score =
  moves (fewer is better). There is no timer and Memory marks no word as missed (decision OD-5).
- **AC-6 Result (R2).** A yellow hero card shows the game kicker, the big score, «Прошлый рекорд
  N» or «Первый результат», a «★ Рекорд» pill (text + icon) when the result beats a previous
  best, a decorative bar chart of the last 7 results of that game (hidden from VoiceOver) and
  «Ещё раз» (`PrimaryButtonStyle(kind: .inverse)`) inside the card. Below come a stats card (3 values
  per game), then (only when a word turned green) the knowledge card «Стало зелёным: N» with
  «+K к плану дня» and/or «+K сверх плана», then the «Вернутся в «Сегодня»: N» card listing up
  to 5 missed words («term —
  translation») plus «и ещё N». With 0 misses it shows the line «Без ошибок в словах», and the
  card is not shown for Memory. Last comes the «Другая игра» text action (pops to the picker).
- **AC-7 Persistence.** The best score and the last 7 results are stored per game per workspace
  and survive relaunch. A different workspace has its own records. Memory's best is the minimum
  number of moves. Closing a round early records nothing.
- **AC-8 FSRS untouched, knowledge nudged.**
  - A game never calls `SRSEngine` and never writes a `ReviewLogEntry`.
  - It never changes `dueDate`, `intervalDays`, `repetitions`, `easeFactor`, `fsrs*`,
    `lapseCount` or `lastReviewGradeRawValue`.
  - The only `Word` fields a game may write are `knowledgeTier`, `consecutiveSoftMisses` (reset
    to 0 on a tier change, as `apply` does), the synced accumulator
    `gameTierQuarters`/`gameTierBase`, and `updatedAt` (whenever one of those changed).
  - `completedIDs`, `pendingIDs`, `quizCompletedIDs`, `answers`, `introducedIDs`,
    `dueTodayAnsweredIDs` and `slots` are unchanged after a game.
  - The hero moves only through the green credit (AC-15).
- **AC-14 Knowledge fractions.** After a finished True/false or Timed pairs round, every target
  word answered in the round gets one net step:
  - −0.25 if any of its answers in the round was wrong (or timed out);
  - otherwise +0.25 if it had a correct answer.
  This is a per-round, per-word cap of one quarter (OD-12). Memory changes nothing.
  - Four net quarters in the same direction move `knowledgeTier` by ±1, through
    `KnowledgeProgressService.applyGameStep`, bounded 0…3. A step that would pass a bound is
    dropped (no build-up at 0 or 3).
  - Any full tier change (game, quiz, listening, flashcard grade, sync pull) resets the
    accumulator.
  - Every word whose tier or counter changed gets `updatedAt = now` once per round, so both
    sync (the counter syncs with the word, last-write-wins).
  - The result screen shows «Стало зелёным: N» when N > 0.
- **AC-15 Green words count toward the plan.** "Green" means knowledge ring tier 3 (the
  `appMastery` ring), not the interval-based «выучено» bucket of the Progress card (games
  cannot change intervals; OD-13).
  - A word that reached tier 3 through a game today (`gameMasteredIDs`) is a green credit.
  - The credit is **sticky** until local midnight: losing tier 3 later, turning pending, or
    being completed in free practice does not remove it, so the bar never goes backwards.
  - A word is counted at most once. While a word is counted by the slot progress
    (`reviewsDone`/`newDone`), its credit is not added; if it later leaves the slot count, the
    credit applies again.
  - The hero shows completed = min(M, slot progress + credits). With a goal of 10 and one
    credit, it reads «1 из 10 … Осталось: 9».
  - Credits beyond M are over-fulfilment: the result screen reads «+K сверх плана» and the hero
    stays «M из M · Выполнен», as for other off-plan work (D9).
  - A credited word is skipped by today's batches (treated like completed today) but keeps its
    FSRS due date, so it is served again from tomorrow (OD-14).
  - A credited word is never double-counted with a slot it fills later.
  - If the credit completes the plan while due plan reviews are still open, the hero shows «M
    из M · Выполнен» with the CTA «Учить ещё» (`heroAction(planDone: true, batch: .plan)`),
    and that batch serves the remaining due reviews. This is accepted: they are then
    off-the-count work, as after any completed plan.
  - The result card's «+K к плану дня» / «+K сверх плана» are the before/after difference of
    the same `dayStatus` the hero shows. Without a goal (`slots == nil`) no plan line is
    shown.
- **AC-16 Streak and achievement.** A finished round (not an abandoned one) counts as a study
  day for the streak and increments `gamesPlayed`. The first finished round unlocks «Разминка»
  (5 points, `gamecontroller`) with the normal banner.
- **AC-9 Misses come back.** After a game with misses, the next Today batch starts with the
  missed words, oldest miss first, and holds at most 10 words in total. The rule is explicit:
  - **Whole-workspace scope (no folder filter):** the batch always leads with all of today's
    misses. Games always use the whole workspace (OD-3).
  - **Folder scope:** the batch leads only with the misses that belong to that folder. The
    others are not lost; they lead as soon as the filter is cleared.

  If nothing else is due, the hero label changes from «Свободная практика» to «Продолжить». A
  plan-affecting answer on the word (flashcards, quiz, listening) takes it off the list. Misses
  expire at local midnight with the rest of the day's activity.
- **AC-10 Deterministic tests.** Every timer in the games reads an injected `GameClock`.
  `UITEST_GAMES=quick` gives a frozen clock, a stable (unshuffled) order and short rounds, so
  the E2E steps are deterministic.
- **AC-11 Host-agnostic rounds.** There is one signature, used the same way everywhere (AC,
  Views and Future):
  `GameRoundView(kind: GameKind, pool: GamePool, config: GameConfig, clock: any GameClock, onFinish: (GameResult) -> Void, onClose: (GameAbandon) -> Void)`.
  - It owns its `GameRoundSession`, handles `scenePhase` pause/resume itself, and owns the
    xmark close toolbar item and `navigationBarBackButtonHidden(true)`. The host supplies no
    close binding.
  - It reports a finished round only through `onFinish`, exactly once, and an abandoned round
    only through `onClose` (which carries the kind and answers so far).
  - After the round has finished, close is a no-op, so the final tick cannot race it.
  - It does not depend on the picker, navigation, `GameStore` or `DailyStudyStore`.
  - The pool is built as "targets + filler": targets drive prompts, misses and correct word ids,
    and the filler supplies distractors and board fill. For the workspace game the targets are
    the whole pool. A unit test builds a round from an explicit target list with a separate
    filler.
- **AC-12 Accessibility and motion.** Every new control is ≥ 44 pt, has a localized VoiceOver
  label and the identifier listed in the Design spec. Correct/wrong/selected/matched states
  always show an icon and text, never colour alone. Each animation (swipe/tilt, stamp, pair
  replacement, ✕ flash, flip, bars, score) has a Reduce Motion branch. Feedback and replacement
  delays never block input: the next tap resolves a pending delay at once. Haptics: `.success` /
  `.error` per answer in True/false and Timed pairs, `.success` on a Memory pair, none on flips.
  Nothing clips at AX5.
- **AC-13 Localization and logging.** Every new string has en + ru, with all plural forms where
  a count appears. `scripts/check-localization.sh` passes. Logs are only `game.started`,
  `game.finished` and `game.abandoned`, with the game id, ints and bools; they never contain a
  word.

## Design spec

The approved mockups are binding. This section settles the open conflicts and adds exact
tokens. DESIGN.md is updated in the same change (see Changes › docs).

### Today entry card (direction C)

- Position: in the non-empty Today branch, right after the camera `TodayActionRow`, before
  `StudyProgressCard`. Shown only when `!allWords.isEmpty`, in any folder scope (the pool is
  always the whole workspace, OD-3).
- Surface: `appInverseSurface`, 1 pt `appInverseEdge` stroke, radius `AppRadius.hero`, padding
  `AppSpacing.m`, `VStack(alignment: .leading, spacing: AppSpacing.s)`. No shadow (it is not
  floating).
- Content:
  - Kicker «РАЗМИНКА · 1 МИНУТА» in section-header style with `appOnInverse.opacity(0.75)`.
  - Title «Проверьте скорость на своих словах» (`.title3.bold`, `appOnInverse`).
  - Chip row: three capsules (`appOnInverse.opacity(0.12)` fill, `appOnInverse` text,
    `.subheadline.weight(.semibold)`, padding 12/6), each with the game glyph + title. Chips are
    decorative, not buttons. They stack vertically at AX sizes and are hidden from VoiceOver
    (the card label names the games).
  - Status line (`.subheadline`, `appOnInverse.opacity(0.75)`; no own id, because it is inside
    the card's single element and is read as the card's value): the last result, the intro line,
    or the minimum line. The status is chosen per kind with `pool.isPlayable(for:)`:
    - `.notEnoughWords` for every kind → «Нужно минимум 6 слов · сейчас N»;
    - ≥ 6 words, but no kind playable (every kind returns `.boardIncomplete`) → «Пока мало
      разных слов для этой игры»;
    - otherwise the last result or the intro line.
  - CTA row «Выбрать игру» + `chevron.right` (`.body.weight(.bold)`, `appAccent` on inverse,
    allowed by colour rule 2).
- Interaction (OD-1, recommended): the whole card is one `Button` (`TileButtonStyle`), so there
  is no second yellow button on Today. The day card stays the only `appAccent` fill. VoiceOver
  sees one element (`.accessibilityElement(children: .ignore)`): label «Разминка: Верно или нет,
  Пары на время и Память», value = the status line, hint «Открывает список игр», id
  `todayGamesCard`. The title list is built with
  `GameKind.allCases.map { String(localized: $0.title) }.formatted(.list(type: .and))`, so the
  conjunction is localized and no hand-joined string is needed. E2E reads the status through
  `waitForValue(element("todayGamesCard"), …)`.
- Below the minimum (OD-2, recommended): the card stays enabled, shows «Нужно минимум 6 слов ·
  сейчас N» and opens the picker, which shows the empty state with a way forward (sets). A
  disabled card would be a dead end; a hidden card would hide the feature.

### Picker «Игры»

- Pushed on Today's `NavigationStack` (`GameRoute.picker`), inline title «Игры», `appBackground`,
  tab bar visible (it is a list, like «Наборы»). `ScrollView` with padding `AppSpacing.l` and
  spacing `AppSpacing.s`.
- Game card: `NavigationLink(value: GameRoute.play(kind))`, `TileButtonStyle`, `cardStyle()`,
  padding `m`, min height 44. Layout is `HStack(spacing: s)`:
  - a 48 pt `@ScaledMetric` `appAccentSoft` tile (radius control) with the ink glyph
    (`.title2.medium`);
  - a `VStack` with the `.headline` title, the `.subheadline` `subtleText` description and the
    best capsule (`appSecondarySurface`, `.footnote.semibold` monospaced `appInk`, `trophy`
    icon + score, or «Ещё не играли» without an icon);
  - a trailing `chevron.right`.
  At AX sizes the tile stacks above the text. One combined element: label = title, value
  «Рекорд: 1 240» / «Рекорд: 14 ходов» / «Ещё не играли», hint = description, id
  `gameCard-<kind raw>`.
  Each card calls `pool.isPlayable(for: kind)`. On `.boardIncomplete` the card is
  `.disabled(true)` (tile and title dimmed to 0.45, like ModeRow). The capsule is replaced by
  «Пока мало разных слов для этой игры» (`.footnote`, `subtleText`), which also becomes the
  VoiceOver value. The whole-picker empty state is only for `.notEnoughWords`.
- Hint under the cards: the calm `info.circle` footnote (`subtleText`, icon stacks at AX): «Игры
  не меняют расписание повторений. Слова с ошибкой вернутся в «Сегодня».» (id `gamesScheduleHint`).
- Empty state (fewer than 6 playable words): the standard Empty-state pattern. It has a 64 pt
  `appAccentSoft` tile with ink `gamecontroller`, «Пока мало слов для игр» (`.title3.bold`), the
  body «Для игр нужно минимум 6 слов в словаре. Сейчас: N.» and, only when
  `catalog.setSummaries` is non-empty, the text action «Открыть наборы»
  (`NavigationLink(value: CatalogRoute.allSets)`, `appAccentText`, id `gamesOpenSetsButton`).
  The container id is `gamesEmptyState`. The empty state uses the full height and scrolls.

### Game screen chrome (all three games)

- Pushed as `GameRoute.play(kind)`. It hides the tab bar (practice-screen rule) and calls
  `.navigationBarBackButtonHidden(true)` while a round runs (this also disables swipe-back).
  The leading toolbar button `xmark` (label «Закрыть», id `gameCloseButton`, `appAccentText`)
  is a toolbar item owned by `GameRoundView` itself (as is the back-button hiding). While playing
  it abandons the round without a result (`onClose(GameAbandon)`), and the picker-flow host then
  pops to the picker; after the round has finished it does nothing. On the result screen the
  system back button returns, and there is no xmark.
- Top bar (`.safeAreaInset(edge: .top)` on `appBackground`, padding `l`/`xs`):
  - Line 1, in a `ViewThatFits`-style HStack that becomes a VStack at AX:
    - the score «720 очков» (reuses key `%lld points`; `.headline` monospaced, `numericText`,
      id `gameScore`);
    - for True/false, the multiplier pill «×3» (key `×%lld`, en and ru both `×%lld`;
      `appAccentSoft` capsule, ink `.subheadline.heavy` monospaced; VoiceOver «Множитель 3»,
      id `gameMultiplier`) and
      «Серия 7» (`.footnote`, `subtleText`);
    - for Timed pairs, «Пар: 11»;
    - for Memory, «Найдено 2 из 6» (id `gameProgress`) and the moves count «9 ходов» as the
      score.
  - Line 2 (timed games only): the time «0:35» (`.subheadline` monospaced; one element with label
    «Осталось времени», value «35 секунд», `.updatesFrequently`, id `gameTimer`) and a
    `MarkerProgressBar` (6 pt, track `appSecondarySurface`, fill `appAccentStrong`,
    `animated: false`) for the remaining fraction.
  - `MarkerProgressBar` currently animates every value change internally
    (`.animation(reduceMotion ? nil : .snappy(duration: 0.3), value: clamped)`). At 10 ticks/s
    that would lag and restart constantly. It therefore gets a new parameter
    `var animated: Bool = true`, which existing callers keep, and the animation becomes
    `animated && !reduceMotion ? .snappy(0.3) : nil`. The timer bar passes `false` and so jumps
    tick by tick, which needs no Reduce Motion branch. The DESIGN.md Progress bar row is updated
    to match. The score uses `numericText` (none with Reduce Motion).
- Round end: VoiceOver announces «Раунд окончен», then the screen swaps to the result content
  (opacity transition, `.smooth(0.25)`; with Reduce Motion the swap has no animation).

### True / false

- Card: flashcard geometry (`cardBackground`, radius flashcard, 1 pt `appCardEdge`, min height
  260). It shows the term in `WholeWordText`, the separator `Text(verbatim: "=")` in
  `subtleText` (not a catalog key), and the
  translation in `.title2.semibold`, wrapping. Under the card sits the hint «Свайп ← нет · → да»
  (`.footnote`, `subtleText`), hidden from VoiceOver.
- Drag (accelerator): the card follows the finger horizontally with rotation (offset / 20)°,
  capped at 12°. Past 30 pt a stamp appears: «✕ НЕТ» (`xmark`, `appError` text on
  `appErrorSurface`) or «✓ ДА» (`checkmark`, `appMastery` on `appMasterySurface`), with icon and
  text. Releasing past 100 pt answers; otherwise the card springs back (`.snappy(0.3)`).
  Reduce Motion: no offset or rotation; the stamp still shows from the drag direction and the
  answer still fires past 100 pt of translation.
- Buttons under the card: an `HStack(spacing: s)` that becomes a VStack at AX, both
  `PrimaryButtonStyle(kind: .card)` (its DESIGN.md row is widened from "Google sign-in" to
  "Google sign-in, game answer buttons"). These are not yellow; the screen has no accent button.
  - «Нет» with `xmark` (id `trueFalseNoButton`).
  - «Да» with `checkmark` (id `trueFalseYesButton`).
- Feedback after an answer: a 0.35 s view-task delay (`Task.sleep`, not the `GameClock`) that
  never blocks input. The next Yes/No tap or swipe cancels the delay, shows the next card at
  once and answers it (DESIGN.md §7: an animation never blocks the next action). The engine has
  already advanced the prompt when the answer was given; the delay only keeps the badge visible.
  The badge sits over the card
  («Верно» with `checkmark.circle.fill` on `appMasterySurface` / «Неверно» with
  `xmark.circle.fill` on `appErrorSurface`) plus the `.success`/`.error` haptic. Then the next
  card comes in with a trailing move + opacity (opacity only with Reduce Motion), plus a
  VoiceOver announcement «Верно» / «Неверно». An expired window shows «Время вышло» with
  `clock` in the same way, with the `.error` haptic.
- VoiceOver: the card is one element, label «jabłko = груша», hint «Это правильный перевод?», id
  `trueFalseCard`. Two named accessibility actions «Да» / «Нет» are available on the card too.

### Timed pairs

- Board: `HStack(alignment: .top, spacing: s)` of two `VStack(spacing: xs)` columns with 5 tiles
  each. At AX sizes it becomes a `ScrollView` with two stacked groups: header «Слова» and the 5
  term tiles, then header «Переводы» and the 5 translation tiles.
- Tile: a `Button`, min height 52, radius control, padding 12, `.body.semibold`, wrapping, text
  centred. States:
  - idle: `cardBackground` + 1 pt `appCardEdge`;
  - selected: `appAccentSoft` + 2 pt `appAccentStrong` stroke + `.isSelected` trait + value
    «Выбрано»;
  - matched (shown for a 0.35 s view-task delay before the replacement appears; the engine
    has already refilled the slot, and any next tap ends the delay at once): `appMasterySurface`
    + leading `checkmark` +
    `appMastery` text, value «Пара найдена»;
  - wrong (0.5 s view-task delay, cleared by the next tap; the tiles accept input
    throughout): `appErrorSurface` + leading `xmark` + `appError` text, with the VoiceOver
    announcement «Не пара».
- Ids: `pairsTerm-<slot>` / `pairsTranslation-<slot>`, slot 0…4 (stable slots).
- Replacement: the new tile is inserted in the same slot with `.move(edge: .trailing)` +
  opacity (opacity only with Reduce Motion). The wrong flash has a 0.2 s horizontal shake of 6 pt
  (none with Reduce Motion; the ✕ icon and the surface still show).
- Haptics: `.success` on a match, `.error` on a mismatch.

### Memory

- Grid: `LazyVGrid` with 3 flexible columns (2 at AX sizes, with scrolling) and spacing `s`.
  Cards have a min height of 88 and radius card.
- Face-down card: `appSecondarySurface` with an ink `questionmark` (`.title2.medium`); VoiceOver
  label «Карточка 3», value «Закрыта».
- Face-up card: `cardBackground` + 1 pt `appCardEdge`, text `.headline` wrapping
  (`minimumScaleFactor(0.8)`); the label is the text.
- Matched card: `appMasterySurface`, leading `checkmark` + text in `appMastery`, opacity 0.7,
  value «Пара найдена», disabled.
- Ids: `memoryCard-<index>`, index 0…11 in grid order.
- Flip: the flashcard flip (`.snappy(0.35)` Y rotation, faces switch edge-on); with Reduce Motion
  an opacity crossfade.
- Haptic `.success` when a pair is found; none on a flip or a mismatch (Memory is calm). The
  0.9 s mismatch hide is a cancellable view task (like the quiz advance), not the game clock;
  the next tap also resolves it at once.
- **Rule for all games:** every feedback or replacement delay is a view-side, cancellable
  `Task.sleep` and never reads the `GameClock`. Game state (score, prompt, board) changes
  immediately in the engine; the delay is presentation only and never blocks the next input.

### Result screen (direction R2)

- Same pushed screen (the content swaps), `ScrollView`, padding `l`, spacing `l`.
- **Yellow hero card** (`appAccent`, radius hero, content `appOnAccent`, padding `m`,
  `VStack(alignment: .leading, spacing: s)`, id `gameResultCard`):
  - kicker = game title in hero-kicker style;
  - the big score (`@ScaledMetric(relativeTo: .largeTitle)` 56, heavy, monospaced, `numericText`;
    Memory «14 ходов» with the suffix `.title3.semibold` 0.75; id `gameResultScore`);
  - line «Прошлый рекорд 1 240» or «Первый результат» (`.subheadline`, 0.75; id
    `gameResultPreviousBest`);
  - on a new record, the pill «Рекорд» with `star.fill`: `appInverseSurface` capsule,
    `appAccent` text and icon, `.footnote.bold`, id `gameResultRecord`; its VoiceOver label is
    «Новый рекорд»;
  - the chart: 7 bars, an `HStack(alignment: .bottom, spacing: 6)` of capsules, height
    `@ScaledMetric` 44. A bar's fraction is score / max for higher-is-better games and
    min / score for Memory. Earlier bars use `appOnAccent.opacity(0.25)` and the current one
    full `appOnAccent`. The chart is `.accessibilityHidden(true)`. The bars grow `.snappy(0.3)`
    after 0.3 s (final values with Reduce Motion).
  - «Ещё раз» `PrimaryButtonStyle(kind: .inverse)` (id `gamePlayAgainButton`). This is the
    Today-hero pattern, so the screen has one yellow zone and no accent button.
- **Stats card** (`cardStyle()`, padding `m`, 3 columns, stacked as rows at AX, id
  `gameResultStats`): each column is a value (`.title2.heavy` monospaced) over a `.footnote`
  `subtleText` caption. The captions are count-free, so no plural forms are needed:
  - True/false: Ответы, Точность (%), Лучший множитель (×N);
  - Timed pairs: Пары, Ошибки, На пару (seconds, one decimal, «4,1 с»);
  - Memory: Ходы, Пары, Точность (pairs / moves, %).
  Each column is one VoiceOver element «Точность: 94 %».
- **Knowledge card** (only when N > 0 words turned green in this round; never for Memory;
  `cardStyle()`, padding `m`, id `gameResultKnowledge`), placed between the stats card and the
  missed card:
  - header row: a `KnowledgeTierBadge` at tier 3 (the existing ring, `appMastery` arc, size 22)
    and the `.headline` text «Стало зелёным: N». The ring is decorative; the text carries the
    state.
  - up to 3 rows «ryba — рыба» (`.body`, `Text(verbatim:)`), then «и ещё N»;
  - a footer line (`.subheadline`, `subtleText`, id `gameResultPlanCredit`):
    - «+K к плану дня» when K credits went into an unfinished plan;
    - «+K сверх плана» (reused key `+%lld beyond the plan`) for credits past M;
    - both, joined by « · », when a round crosses the goal.
    The values are `GameFinish.planCredit` / `beyondPlan` (the before/after `dayStatus`
    difference). The line is hidden when they are nil (no goal) or both 0.
  - One combined VoiceOver element, label «Стало зелёным: 1», value «ryba — рыба. +1 к плану
    дня».
  - Partial (quarter) steps are not shown; they are invisible by design, and only full tier
    changes surface, as with every other mode.
- **Missed card** (not for Memory; `cardStyle()`, padding `m`, id `gameResultMissed`):
  - header `Label` «Вернутся в «Сегодня»: 2» with `sun.max` (`.headline`);
  - up to 5 rows «jabłko — яблоко» (`.body`; `Text(verbatim:)` with domain data), 1 pt
    `appBorder` hairlines;
  - «и ещё N» (`.footnote`, `subtleText`) when there are more.
  With no misses the card shows only `Label` «Без ошибок в словах» with `checkmark`
  (`appMastery`, `.subheadline.semibold`).
- «Другая игра» text button (`appAccentText`, `.body.bold`, min 44, centred, id
  `gameOtherGameButton`). It pops to the picker.
- No haptic on the result screen.

### Icons (DESIGN.md §6 rows to add)

| Purpose | Symbol |
|---|---|
| Games entry / games empty state | `gamecontroller` |
| True / false · Timed pairs · Memory | `arrow.left.arrow.right` · `timer` · `rectangle.grid.3x2` |
| Game best capsule / new-record pill | `trophy` / `star.fill` (state) |
| Memory face-down card | `questionmark` |
| Game close · answer badges · time out | `xmark` · `checkmark.circle.fill`/`xmark.circle.fill` · `clock` |

The mockup's `square.grid.3x3` is already the «Знаток» (Scholar) achievement glyph. Memory uses
`rectangle.grid.3x2` instead so a symbol does not mean two things (OD-8). `trophy` keeps its
meaning of "best/achievement".

### Motion and haptics (DESIGN.md §7 rows to add)

| Where | Animation | Reduce Motion |
|---|---|---|
| True/false drag | offset + rotation ≤ 12°, spring back `.snappy(0.3)` | no offset/rotation; stamp only |
| True/false next card | trailing move + opacity `.snappy(0.3)` | opacity |
| Pair replacement | trailing move + opacity `.snappy(0.3)` | opacity |
| Wrong pair flash | 6 pt shake 0.2 s | none (icon + surface stay) |
| Memory flip | flashcard flip `.snappy(0.35)` | opacity crossfade |
| Result bars | 0.3 s delay, `.snappy(0.3)` grow | final values |
| Round → result | opacity `.smooth(0.25)` | no animation |

| Event | Haptic |
|---|---|
| True/false answer, Timed pairs match/mismatch | `.success` / `.error` |
| Memory pair found | `.success` (no haptic on flip or mismatch) |

### Review rubric self-check

- Colours: no raw colour. `appAccent` is used only as a fill (result card) and as text on
  inverse (Today CTA, record pill), which rule 2 allows.
- New pairs: `appOnInverse` 0.75 on ink is about 10:1; `appMastery`/`appError` on their
  surfaces are already verified. Ink on `appAccentSoft` and the `appAccentStrong` stroke follow
  existing usage.
- Primary actions: one yellow zone per screen state. Today has the day card (games card is
  inverse); results have the hero with the inverse button; the game screens have none.
- Gestures always have buttons or actions. State always has an icon and text. Every animation
  has a Reduce Motion branch, and every AX layout is listed above.
- SRS behaviour change is intended and explicit (the miss list), not hidden in a visual task.

## Changes (file by file)

### Services/Games/ (new folder, pure, no SwiftUI/SwiftData imports except where noted)

1. **GameKind.swift** — the single registry.
   - `enum GameKind: String, CaseIterable, Codable, Identifiable, Hashable { case trueFalse = "true_false", timedPairs = "timed_pairs", memory }`.
   - Members: `title: LocalizedStringResource`, `summary: LocalizedStringResource`, `symbol: String`,
     `minimumWords: Int` (all `GameRules.minimumWords` = 6), `scoreOrder: ScoreOrder`
     (`.higherIsBetter` / `.lowerIsBetter`, Memory lower), `isTimed: Bool`,
     `defaultConfig: GameConfig`, and
     `func makeRound(pool: GamePool, config: GameConfig) -> Result<GameRoundState, GameSetupError>`.
     It checks `pool.isPlayable(for:)` first and returns a typed failure instead of a partial
     board:
     - `GameSetupError.notEnoughWords(have:need:)`;
     - `.boardIncomplete`: Timed pairs cannot fill 5 rows, or Memory cannot fill `memoryPairs`
       pairs, with meaning-disjoint words.
     A round is never created with an empty slot.
   - `enum GameRoundState { case trueFalse(TrueFalseRound), timedPairs(TimedPairsRound), memory(MemoryRound) }`,
     with forwarding `isFinished`, `score`, `result(kind:)`.
   - `LocalizedStringResource` needs only Foundation.
2. **GameConfig.swift**
   - `struct GameConfig: Equatable`:
     - `roundSeconds: TimeInterval?` (60 / 60 / nil);
     - `answerLimit: Int?` (nil; quick: TF 3 answers, TP 2 matches);
     - `memoryPairs: Int` (6; quick 2);
     - `startLevel: Int` (0, for future workouts);
     - `order: GameOrder` (`.shuffled(seed: UInt64)` / `.stable`);
     - `answerWindowEnabled: Bool` (false while VoiceOver runs).
   - `enum GameRules { static let minimumWords = 6 }`.
3. **GameClock.swift**
   - `protocol GameClock: AnyObject { func now() -> TimeInterval }` (monotonic seconds);
   - `final class SystemGameClock` (`ProcessInfo.processInfo.systemUptime`);
   - `final class FrozenGameClock` (always 0; used by `UITEST_GAMES=quick` and previews);
   - `final class ManualGameClock` (`advance(by:)`; lives here so unit tests and previews can use
     it).
4. **GameRandom.swift** — `struct SeededGenerator: RandomNumberGenerator` (SplitMix64), so
   shuffles, truth draws and distractors are reproducible in tests.
5. **GamePool.swift**
   - `struct GameWord: Equatable, Identifiable { id: UUID; term: String; translation: String; createdAt: Date }`.
   - `extension GameWord { init?(_ word: Word) }` (imports SwiftData). It returns nil for an
     inactive word, a word with nil `uuid`, or an empty trimmed term or translation.
   - **Meanings.** `GameMeaning.set(_ text: String) -> Set<String>` splits on `,` and `;`, then
     normalizes every part with `Word.normalizedText` and drops empty parts. For example,
     «дом, жилище» gives {дом, жилище} and «Дом» gives {дом}. Two texts "share a meaning" when
     their sets intersect. Every correctness, distractor and board-uniqueness check uses
     meaning sets, never whole-string equality.
   - **Targets + filler** (the same split as `QuizQuestion.generate(questions:pool:)`):
     `struct GamePool { let targets: [GameWord]; let filler: [GameWord]; let knownPairs: [GameMeaningPair] }`.
     - `targets` drive prompts (True/false), board and card words (Timed pairs, Memory),
       `missedWordIDs` and `correctWordIDs`.
     - `filler` only supplies True/false distractors and Timed pairs refills once the targets
       are used up. A filler word is never reported as missed or correct.
     - A deck always draws targets first and moves to filler only when the targets are used
       up.
   - `static func make(targets: [GameWord], filler: [GameWord] = []) -> GamePool`:
     - both lists are ordered oldest first (`createdAt`, then id);
     - dedupe on the normalized full term and translation (keep the oldest), applied to
       targets first, then to filler; a filler word that duplicates a target is dropped;
     - `knownPairs` holds every (term meaning set, translation meaning set) of every input word,
       built before dedupe;
     - `isKnownPair(term:translation:)` is true when some known pair's term set intersects the
       term's set and its translation set intersects the translation's set.
   - `count` = targets + filler after dedupe. `isPlayable(for kind) -> Result<Void, GameSetupError>`
     is checked on the combined pool:
     - `.notEnoughWords(have:need:)` when `count < kind.minimumWords`;
     - `.boardIncomplete` when the kind cannot fill its board with words whose term and
       translation meanings are pairwise disjoint: Timed pairs needs 6 (5 on the board + 1
       refill) and Memory needs `memoryPairs`. True/false needs at least 2 words that can serve
       as each other's distractor.
     The picker, the Today status, `GameScreen` and `makeRound` all call this one function.
   - `static func workspace(_ words: [Word]) -> GamePool` = `make(targets: all, filler: [])`: the
     workspace game is targets == pool. A future Today stage passes
     `make(targets: batchWords, filler: workspaceWords)`.
6. **GameDeck.swift** — `struct GameDeck`.
   - Built with `init(pool: GamePool, order: GameOrder)`; `.stable` keeps pool order (targets,
     then filler), `.shuffled(seed)` shuffles each part with `SeededGenerator`.
   - `mutating func next(conflictingWith board: [GameWord]) -> GameWord?` walks the deck. It
     skips words whose term or translation meanings intersect any board word (so two visible
     items never share a meaning) and never returns the word it returned last, unless that is
     the only candidate.
   - When the deck is exhausted it starts a new cycle (reshuffled with the next seed; stable
     stays in order). It returns nil only when no candidate fits.
   - `func distractor(for word: GameWord, rng: inout SeededGenerator) -> GameWord?` is a
     non-consuming lookup. It never advances the prompt cursor, so a word used as a distractor
     still comes up as a prompt in order.
     - `.stable`: scan the pool (targets, then filler) starting right after `word`'s index, with
       wrap-around, and return the first word whose translation shares no meaning with
       `word`'s translation and is not a known pair with `word`'s term.
     - Shuffled: take a uniform seeded draw over the same candidates, using a separate
       `SeededGenerator` (seed + 1) so the prompt order is independent of the distractor
       draws.
7. **TrueFalseRound.swift** — `struct TrueFalseRound` (value type, mutating API, all times as
   `TimeInterval` passed in).
   - `start(at:)`, `answer(_ yes: Bool, at:) -> Feedback`, `tick(at:)` (window expiry / round
     end), `pause(at:)`, `resume(at:)`.
   - State: `prompt (word, shownTranslation, isTrue)`, `score`, `streak`, `bestStreak`,
     `multiplier`, `answers`, `correct`, `missedIDs` (unique, order of first miss),
     `correctIDs`, `elapsed`, `isFinished`.
   - Rules:
     - truth = a seeded 50 % draw (`.stable`: alternate true, false, true…, starting with true);
     - a false prompt shows `deck.distractor(for:)` (meaning-set check, see GamePool;
       `.stable`: the next such word in pool order);
     - correctness: «Да» is right exactly when the shown translation shares a meaning with a
       known pair of the term (so a «дом» prompt for a word stored as «дом, жилище» is true);
     - prompts come from targets only (filler is used only for distractors and refills);
     - `multiplier = min(5, 1 + streak / 3)`; points = 10 × multiplier;
     - `window = max(1.5, 4.0 − 0.25 × Double(startLevel + streak))`;
     - expiry counts as wrong (`Feedback.timeout`);
     - wrong → streak 0 and the prompt word goes into `missedIDs`;
     - end when `elapsed ≥ roundSeconds` (a pending prompt is dropped, not counted) or when
       `answers == answerLimit`; answers after the end are ignored.
   - Elapsed time = the sum of running intervals, so time does not run while the game is
     paused.
8. **TimedPairsRound.swift** — `struct TimedPairsRound`.
   - 5 `slots`, each `(left: Tile?, right: Tile?)`, where a tile is a word id + side. Left slot
     i holds a term, right slot j a translation. With `.stable` the right column is in the same
     order as the left; with shuffled it is shuffled independently. The initial 5 words come
     from `deck.next(conflictingWith:)`, so no two visible terms or translations share a
     meaning. Matching is by word id (the right tile of the same word), so a correct match is
     unambiguous.
   - `select(_ side: Side, slot: Int, at:) -> Outcome`:
     - `.selected`;
     - `.deselected` (tap the same tile again);
     - `.switched` (another tile in the same column);
     - `.match(points)`: points = 50 + Int((50 × max(0, 1 − s / window)).rounded(.down)), with
       s = seconds since the previous match or the round start and
       window = max(2, 5 − Double(startLevel + matches / 5));
     - `.mismatch(penalty: 50)`: score = max(0, score − 50), and the term-side word goes into
       `missedIDs`.
   - After a match both slots are filled from `deck.next(conflictingWith: board)`. A
     mid-round nil is possible only with a pathological pool. In that case the round ends early
     with the score so far (`isFinished`, a normal result), so the board never shows an empty
     slot.
   - Stats: `matches`, `mistakes`, `averagePairSeconds`.
   - End at `roundSeconds` or when `matches == answerLimit`. It also has `tick`, `pause` and
     `resume`.
9. **MemoryRound.swift** — `struct MemoryRound`.
   - `cards: [Card(id: Int, wordID, side, state: .down/.up/.matched)]`: `memoryPairs` words from
     the deck with pairwise-disjoint meanings, 2 cards each. A match is by word id. Shuffled by seed; `.stable` lays them out as term0, translation0,
     term1, translation1, …
   - `flip(index) -> Outcome`:
     - `.ignored` (matched or already face up while two are up is resolved first);
     - `.flipped`;
     - `.match`;
     - `.mismatch(a, b)`.
   - `hideMismatch()` turns an open mismatch back down; a flip during an open mismatch calls it
     first.
   - `moves` = second flips; `isFinished` when every card is matched. Score = moves.
   - `missedIDs` is always empty (OD-5). Memory has no clock.
10. **GameResult.swift**
    - `struct GameResult: Equatable { kind; score: Int; stats: GameStats; correctWordIDs: [UUID]; missedWordIDs: [UUID]; elapsed: TimeInterval }`.
    - `var knowledgeSteps: [UUID: Int]` (computed, pure) gives the per-round, per-word net step:
      −1 quarter for every id in `missedWordIDs` (wrong or timeout wins), +1 quarter for every id
      in `correctWordIDs` that is not missed, and nothing for Memory (both lists are empty or
      ignored for `.memory`). Only target ids appear (filler is never scored).
    - The engines keep `correctWordIDs` unique. A word answered correctly three times in a
      round is still +1 quarter (the OD-12 cap).
    - `enum GameStats { case trueFalse(answers:correct:bestStreak:maxMultiplier:); case timedPairs(matches:mistakes:averagePairSeconds:); case memory(moves:pairs:) }`,
      with `accuracyPercent`.
    - `static func isBetter(_ score: Int, than best: Int?, order:) -> Bool`: false when best is
      nil (first result), false for score 0 in higher-is-better games.
11. **GameRecords.swift**
    - `struct GameRecord: Codable, Equatable { var best: Int?; var history: [GameHistoryEntry]; var plays: Int }`
      with `GameHistoryEntry { score: Int; playedAt: Date }` (last 7, oldest first) and
      `mutating func add(_ score: Int, order:, at:) -> (isNewRecord: Bool, previousBest: Int?)`.
      The first result sets `best` without counting as a new record.
    - `struct GameRecordBook: Codable, Equatable { var version: Int = 1; var workspaces: [String: [String: GameRecord]] }`.
      The repository treats a decoded `version` other than 1 as unknown and returns an empty
      book (the app is not in production, so there is no downgrade path); the next save writes
      version 1.
      (workspace uuidString → kind raw). Unknown kind keys are kept on decode and ignored on read;
      every field uses `decodeIfPresent` with defaults.
    - `func lastResult(workspaceID:) -> (GameKind, Int)?` is the max `playedAt` across kinds.
12. **GameRecordRepository.swift** (in `Services/Data/ProgressRepositories.swift`, next to the
    other UserDefaults seams)
    - `@MainActor protocol GameRecordRepository: AnyObject { func load() -> GameRecordBook; func save(_ book: GameRecordBook) throws }`;
    - `UserDefaultsGameRecordRepository` (key `games.records.v1`; corrupt or missing data →
      empty book);
    - `InMemoryGameRecordRepository` for tests and previews.

### Models/Word.swift (backward-compatible additions, synced)

- `var gameTierQuarters: Int = 0`: the net game steps (−3…+3) since the last full tier change.
- `var gameTierBase: Int? = nil`: the tier those quarters were collected on. A mismatch with
  the current tier means the tier changed elsewhere (quiz, flashcards, sync pull), so the
  quarters are stale and read as 0.
- Both have declaration defaults, so SwiftData's lightweight migration opens existing stores
  (the same pattern as `lapseCount`, `fsrsLearningStep`). `AppSchema` is unchanged (no
  versioned schema in use).
- Both sync with the word (D3). See the Supabase migration, `RemoteRecords` and
  `SwiftDataSyncStore` sections below.

### Services/Practice/KnowledgeProgressService.swift

- `static let gameStepsPerTier = 4` (a step is 0.25 tier).
- `@discardableResult static func applyGameStep(_ quarters: Int, to word: Word) -> (tier: Int, tierChanged: Bool)`
  (`quarters` is −1 or +1; other values are clamped to that range):
  1. `current = tier(for: word)`; if `word.gameTierBase != current`, then
     `word.gameTierQuarters = 0` and `word.gameTierBase = current`.
  2. If `quarters > 0 && current == maximumTier` or `quarters < 0 && current == minimumTier`,
     return unchanged: no build-up beyond a bound.
  3. `word.gameTierQuarters += quarters`.
  4. If `abs(gameTierQuarters) >= gameStepsPerTier`, then
     `word.knowledgeTier = bounded(current ± 1)`, `gameTierQuarters = 0`,
     `gameTierBase = new tier` and `consecutiveSoftMisses = 0`.
  5. Otherwise it sets `word.knowledgeTier = current` only if it was nil (it materializes the
     derived tier, as `apply` does), and changes nothing else.

  A quiz `+1` with three game quarters pending gives exactly one tier up and the quarters are
  discarded (reset on any full change).
- `apply(_:to:)` and `setTier(from:on:)`: when the tier they produce differs from the previous
  tier, also set `gameTierQuarters = 0` and `gameTierBase = nil`. This is the explicit reset; the
  base check in step 1 covers sync pulls without touching the sync code.

### Services/Practice/DailyPlan.swift

- Add `static func leadingGameMisses(missed: [Word], words: [Word], intros: [CatalogEntry], kind: BatchKind, limit: Int = sessionSize) -> (kind: BatchKind, words: [Word], intros: [CatalogEntry])`.
  - Result words = `missed.prefix(limit)` + the batch words that are not among them (persistent
    ID `Array.contains`), cut to `limit`. Intros fill the remaining room.
  - kind = `.offPlan` when the input kind is `.none` and `missed` is non-empty; otherwise the
    input kind.
  - Empty `missed` returns the input unchanged.
- Add `static func creditedProgress(slotCompleted: Int, total: Int, gameCredits: Int) -> (completed: Int, beyondPlan: Int)`
  (pure):
  - completed = min(total, slotCompleted + credits);
  - beyondPlan = max(0, slotCompleted + credits − total).

### Services/Data/ProgressRepositories.swift

- `DailyActivity`: add `var gameMasteredIDs: [PersistentIdentifier]?`, documented as "Words that
  reached knowledge tier 3 through a game today, in order; each counts once toward today's plan
  (see `DailyStudyStore.gameCredits`); nil in older activity".
- `DailyActivity`: add `var gameMissedIDs: [PersistentIdentifier]?` with the doc comment "Words
  missed in a game today, in miss order; served first in the next Today batch; never affects
  completion or progress. nil in activity stored before games." The new optional field means
  old JSON still decodes.
- Add the `GameRecordRepository` seam (item 12 above).

### Services/Logging/AppLog.swift

- `LogEvent`: `gameStarted = "game.started"`, `gameFinished = "game.finished"`,
  `gameAbandoned = "game.abandoned"`.
- `LogKey`: `game` ("game"), `green` ("green"), `scoreBucket = "score_bucket"`, `record` ("record"), `missed`
  ("missed"). The existing `count` key carries answers/moves.
- Properties:
  - started: `[.game: .name(kind)]`;
  - finished: `[.game, .scoreBucket: .int(bucket), .record: .bool, .missed: .int, .green: .int, .count: .int]`
    with bucket = `min(score / 100, 100)`, or `min(moves, 99)` for Memory;
  - abandoned: `[.game, .count: .int(answersSoFar)]`.

### Services/Achievements (in scope, decided 2026-12-02)

- `AchievementMetric.gamesPlayed`; `AchievementLedger.gamesPlayed` (decodeIfPresent default 0,
  in `metrics`); `AchievementEvent.gameFinished`.
- `apply(.gameFinished)` increments `gamesPlayed` and calls the existing `updateStreak(now:calendar:)`,
  so a finished game is a study day. It does not touch `totalAnswers` or `correctAnswers`
  (those stay practice answers). An abandoned round sends no event.
- Definition `practice.games.1`: category practice, title «Разминка» / "Warm-up", detail
  «Сыграйте первую игру» / "Finish your first word game", symbol `gamecontroller` (unique in
  the catalog), 5 points, threshold 1.
- A record achievement is left out: records on a small pool are easy to farm.

### supabase/ (sync of the counter, per AGENTS.md)

- **New migration** `supabase/migrations/20261202120000_words_game_tier.sql`. The timestamp is
  after the latest applied one (`20261130120000`), and no applied migration is edited. It
  follows the `words_lapse_count` pattern:
  ```sql
  begin;
  alter table public.words
      add column game_tier_quarters integer not null default 0
          constraint words_game_tier_quarters_range check (game_tier_quarters between -3 and 3),
      add column game_tier_base integer
          constraint words_game_tier_base_range check (game_tier_base is null or game_tier_base between 0 and 3);
  comment on column public.words.game_tier_quarters is
      'Net word-game quarter steps since the last full knowledge-tier change (-3..3); client-maintained.';
  comment on column public.words.game_tier_base is
      'Knowledge tier the quarter steps were collected on; null = none. A mismatch with knowledge_tier means stale steps.';
  commit;
  ```
  - The header comment states that the security model is unchanged: RLS and grants on
    `words` are table-level. To verify while implementing: `words_select_own` /
    `words_insert_own` / `words_update_own` / `words_delete_own` are scoped by
    `(select auth.uid()) = user_id` with WITH CHECK on insert and update (from
    `20261117230400_words_language_neutral.sql`), and no column-level grants exist for
    `words` (only `app_logs` has them).
  - So the new columns are covered and no `anon` grant appears.
  - Adding a defaulted column fires no UPDATE trigger, so existing rows keep `updated_at` and
    there is no sync churn.
  - No SECURITY DEFINER.
- **New test** `supabase/tests/words_game_tier.sql`: one transaction that is rolled back,
  modelled on `words_lapse_count.sql`. It checks:
  - an insert without the columns (an older app) gives 0 / null;
  - both columns are updatable (3 / 2);
  - an update that does not name them keeps them;
  - CHECK violations for quarters 4 and −4 and base 4 and −1;
  - base null with any quarters is accepted;
  - user B cannot see A's row;
  - `anon` has no select privilege on either column.
- Run `scripts/test-db.sh <empty Postgres URL>` locally (Docker `postgres:17`, per memory).
  CI runs it too.

### Backend/RemoteRecords.swift

- `RemoteWordRecord` (decode): `var gameTierQuarters: Int? = nil`, `var gameTierBase: Int? = nil`,
  keys `game_tier_quarters` / `game_tier_base` via `decodeIfPresent`, so rows from before the
  migration decode.
- `RemoteWordUpsert` (encode): `var gameTierQuarters: Int = 0`, `var gameTierBase: Int? = nil`.
  Both are always encoded (an explicit null for base) and added to `selectColumns`.
- `ValidatedRemoteWord`: `var gameTierQuarters: Int = 0`, `var gameTierBase: Int? = nil`.
- `RemoteRecordValidator.validate`: the counter **never rejects a row**. Add
  `static func validGameTier(quarters: Int?, base: Int?) -> (Int, Int?)`. It returns `(q, b)`
  only when:
  - `q ∈ −3…3`;
  - `b` is nil or `b ∈ 0…3`;
  - `q == 0` whenever `b` is nil.
  Anything else (out of range, quarters without a base, missing values) gives `(0, nil)`, the
  defaults. Corrupt server data therefore costs at most the fraction and never the word.
- No `import Supabase` change. `RemoteMergePolicy` is unchanged: whole-row last-write-wins by
  `updated_at`, and it never hard-deletes.

### Services/Sync/SwiftDataSyncStore.swift and Services/UITestSupport/UITestSyncRemote.swift

- Pull (`apply`, next to `word.knowledgeTier = remote.knowledgeTier`, about :397): set
  `word.gameTierQuarters = remote.gameTierQuarters` and `word.gameTierBase = remote.gameTierBase`.
  The tier and counter come from the same validated row, so they are consistent. No special
  case is needed; the `applyGameStep` base check stays as the safety net for older clients
  (D3).
- Push (the upsert builder, about :594–611): send `gameTierQuarters` /
  `gameTierBase` from the word, passed through `RemoteRecordValidator.validGameTier`, so a
  locally corrupt value is pushed as the defaults.
- `UITestSyncRemote`: carry the two fields in its in-memory rows (default 0 / nil), so the sync
  E2E fixtures keep compiling and round-tripping.

### Services/UITestSupport

- **UITestLaunchConfiguration.swift**
  - `static let gamesKey = "UITEST_GAMES"`;
  - `enum UITestGames: String, CaseIterable, Sendable { case standard, quick }`;
  - `var games: UITestGames = .standard`;
  - a `ParseError.unknownGames` case, which also counts as a key that implies fixture `.empty`;
  - `func makeEnvironment() -> GameRoundEnvironment`. Quick =
    - `FrozenGameClock`;
    - `.stable` order;
    - TF `answerLimit` 3, TP `answerLimit` 2;
    - `memoryPairs` 2.
- **UITestFixtures.swift**: new case `wordGames`, documented as follows. pl ← ru with goal 5
  and 8 words in this list order:
  - кот kot, дом dom, вода woda, хлеб chleb, книга książka, молоко mleko, сыр ser, рыба ryba;
  - (`.translation`/`.term` source as in other fixtures).
  - Seven are learned and not due (+30 d, repetitions 3; derived tier 2).
  - **ryba** is the one due review (`due: true`, due yesterday). It has `knowledgeTier = 2`,
    `gameTierQuarters = 3` and `gameTierBase = 2`, so one counted correct game answer turns it
    green deterministically.
  - Oldest first (the stable game order): ryba, ser, mleko, książka, chleb, woda, dom, kot.
  - The day plan is 1 review slot («0 из 1», hero «Начать»; slots: floor(5/2) = 2 reviews
    capped by 1 due, 0 new available).
  - Append it to `allCases` order last, and mirror it in `E2ETestCase.Fixture`.
- `GameRoundEnvironment` (in Services/Games/GameConfig.swift):
  `struct GameRoundEnvironment { let makeClock: () -> any GameClock; let overrides: (inout GameConfig) -> Void; let seed: () -> UInt64 }`.
  `.live` = system clock, no overrides, random seed.

### Stores

1. **Stores/DailyStudyStore.swift**
   - `func recordGameRound(steps: [(word: Word, quarters: Int)], missed: [Word], context: ModelContext, now: Date = .now) throws -> GameRoundEffect`
     is the single game → word/plan write, reusable by a future guided stage.
     - `GameRoundEffect: Equatable` holds `tierChanged: Int` and
       `newlyGreen: [PersistentIdentifier]`.
     - It calls `refresh(now:)`.
     - For each step it calls `KnowledgeProgressService.applyGameStep(quarters, to: word)` and
       remembers the previous `(knowledgeTier, consecutiveSoftMisses, gameTierQuarters,
       gameTierBase, updatedAt)`. A word whose tier went from < 3 to 3 is newly green.
     - It builds the next activity:
       - `gameMissedIDs` += missed, without duplicates;
       - `gameMasteredIDs` += newly green, without duplicates;
       - a newly green word is removed from `gameMissedIDs`, and a missed word from
         `gameMasteredIDs`;
       - no other set changes.
       Then it calls `prepareSave`.
     - It saves the context with `logger.logged("game_progress.save")`. On failure it restores
       every word's remembered fields and rethrows; the activity is not published.
     - When a step changed the tier or the counter, it sets `word.updatedAt = now` once per
       word per round.
     - On success it assigns the activity and commits, then calls `changeSignal?.notify()`
       **once per round** when any word changed. This coalesces sync: one debounced cycle
       pushes all the round's words, never one per answer. The steps are applied only at round
       end, so no per-answer write exists.
     - No `ReviewLogEntry`, no `SRSEngine`, no answers or totals, no `completedIDs`.
   - `func recordGameMisses(_ words: [Word], now: Date = .now) throws` stays as the narrow
     helper that `recordGameRound` uses for the miss list (also reusable on its own):
     - it calls `refresh(now:)`;
     - it appends each active word's `persistentModelID` not already present (`Array.contains`)
       to `gameMissedIDs`;
     - it does `prepareSave` → assign → commit;
     - no `changeSignal`, no `Word` write, no log entry, no other set touched; an empty input
       does nothing.
   - `private func gameMissedWords(in scopeWords: [Word], now:) -> [Word]`: today's ids in miss
     order, mapped to active scope words. `nextBatch` already receives `scopeWords`, which
     equals `workspaceWords` when no folder is selected. That gives the AC-9 rule directly: in
     the whole-workspace scope every miss leads, and in a folder scope only the folder's misses
     lead. The others stay on the list and lead once the filter is cleared.
   - `nextBatch`: compute the existing result as `base` (both the no-slots and the slots
     branches), then return `DailyPlan.leadingGameMisses(missed:words:intros:kind:)`. This
     changes `batchKind` and `sessionPlan(.today)` consistently, since both already go through
     `nextBatch`.
   - `nextActivity`: also `gameMissedIDs?.removeAll { $0 == wordID }`, and nil when it becomes
     empty. `answerOnlyActivity` (reinforcement) leaves the list alone.
   - `private func gameCredits(in workspaceWords: [Word], now:) -> [Word]`: today's
     `gameMasteredIDs` mapped to active workspace words, **minus the words that `slotCounts`
     currently counts** as `reviewsDone` or `newDone` (`completedIDs` ∧ ¬pending ∧ (introduced ∨
     dueTodayAnswered)). There is no tier, pending or free-practice check: the credit is
     sticky (Revision 5).
     - A word completed in free practice (not due, not introduced) is not in the slot count,
       so it stays credited.
     - A word that fills a slot moves from credit to slot (same total).
     - If a later «Не помню» takes it out of the slot, the credit applies again.
     So progress never goes backwards and nothing is counted twice.
   - Batch skip (OD-14) uses `gameMasteredIDs` minus pending words: a credited word is not
     served today unless it becomes pending, since pending always wins for serving.
   - `dayStatus` (slots branch): `progress` = `DailyPlan.creditedProgress(slotCompleted:total:gameCredits:)`.
     `DayStatus` gains `gameBeyondPlan: Int`. Without slots (no goal) credits are ignored. The
     split capsules stay the pinned slots.
   - `nextBatch`: at entry, remove credited, non-pending words (`gameMasteredIDs`) from `scopeWords`
     before `base` is computed, so a credited due word is treated like completed today
     (OD-14). `workspaceWords` (slot counts, pin) are unchanged.
   - Save-failure rollbacks: `recordPracticeAnswer` (about :588) and `review` (about :669)
     now also remember and restore `gameTierQuarters` and `gameTierBase`. `apply` and
     `setTier` reset them, so a failed save must not leave the accumulator reset while the
     tier is rolled back.
   - Convenience used by TodayView and GameScreen, so both compute the plan the same way:
     `func dayStatus(workspaces: WorkspaceStore, catalog: CatalogStore, storedWords: [Word], now: Date = .now) -> DayStatus`.
     It wraps the existing call with TodayView's `catalogEntries` closure; TodayView switches to
     it.
   - Future hook: add a doc comment above `recordGameRound`: "Future: game answers that count
     as plan answers would go through a `recordGameAnswers` sibling that reuses
     `nextActivity`; not implemented."
2. **Stores/GameStore.swift** (new, `@MainActor @Observable`)
   - `init(repository: any GameRecordRepository, dailyStudy: DailyStudyStore, achievements: AchievementStore?, logger: any AppLogging, environment: GameRoundEnvironment = .live)`.
   - API:
     - `record(for: GameKind, workspaceID: UUID) -> GameRecord`;
     - `lastResult(workspaceID:) -> (kind: GameKind, score: Int)?`;
     - `pool(for words: [Word]) -> GamePool`;
     - `config(for: GameKind, voiceOverRunning: Bool) -> GameConfig` (default + environment
       overrides + a fresh seed);
     - `roundAbandoned(_ abandon: GameAbandon)`, which logs `game.abandoned` (kind, answers);
     - `makeClock()`;
     - `roundStarted(_ kind:)`, which logs;
     - `finish(_ result: GameResult, poolWords: [Word], workspaceID: UUID, dayStatus: () -> DailyStudyStore.DayStatus, context: ModelContext, now: Date = .now) -> GameFinish`.
   - `struct GameFinish: Equatable` holds:
     - `isNewRecord`, `previousBest: Int?`, `history: [Int]`;
     - `missedWords: [GameMissedWord]` (term, translation);
     - `greenWords: [GameMissedWord]`;
     - `planCredit: Int?` and `beyondPlan: Int?` (nil when `dayStatus().slots == nil`, so no
       plan line is shown).
   - `finish` order:
     1. update the book and save (an encode failure is logged as `storage.failed` and the
        in-memory record is kept);
     2. `before = dayStatus()`;
     3. resolve `result.knowledgeSteps` and `missedWordIDs` to `poolWords` by `uuid`, then call
        `dailyStudy.recordGameRound(steps:missed:context:now:)`;
     4. `after = dayStatus()`, then
        `planCredit = after.progress.completed − before.progress.completed` and
        `beyondPlan = after.gameBeyondPlan − before.gameBeyondPlan`. Both are nil when
        `after.slots == nil`. The card and the hero therefore read the same source;
     5. `achievements?.record(.gameFinished)`;
     6. log `game.finished`.

     A failed save (step 2) is logged (`storage.failed`, operation `game_progress.save`) and
     shown through the existing `errorAlert` on the result screen («Не удалось сохранить»
     pattern). The record and the result stay, `greenWords` is empty, and the plan line is
     hidden.
   - It never calls `SRSEngine` and never writes words itself: words are written only through
     `DailyStudyStore.recordGameRound`.
3. **Stores/GameRoundSession.swift** (new, `@MainActor @Observable`, per round, like
   `AddWordDraft`)
   - `init(kind:pool:config:clock:onFinish: (GameResult) -> Void)`. It builds the round through
     `kind.makeRound(pool:config:)`. A `.failure` is exposed as `setupError` (no round, no tick).
   - It owns the `GameRoundState`, the `GameClock`, the deck and a 100 ms tick `Task` (timed
     kinds only).
   - `func tick(at time: TimeInterval)` is the internal seam. The `Task` calls
     `tick(at: clock.now())`, and tests call it directly with `ManualGameClock` times.
   - It forwards user intents (`answer`, `select`, `flip`, `hideMismatch`) and exposes
     `feedback` plus a monotonically increasing `feedbackCount` (the haptic and announcement
     trigger).
   - `pause()` / `resume()` read `clock.now()`.
   - `onFinish(GameResult)` is called exactly once (a `didFinish` guard) when an intent or a tick
     ends the round. The tick `Task` is cancelled at that moment.
   - `func abandon() -> GameAbandon?` returns nil (a no-op) after the round has finished, so a
     close tapped in the same run-loop turn as the final tick cannot report both. Otherwise it
     cancels the task, marks the session finished and returns
     `GameAbandon(kind:answers:elapsed:)`.
   - `cancel()` stops the task (view disappear).
   - It has no dependency on `GameStore`, `DailyStudyStore` or navigation, which is what makes
     AC-11 hold.
   - `struct GameAbandon: Equatable { kind: GameKind; answers: Int; elapsed: TimeInterval }` lives
     in Services/Games/GameResult.swift.

### App wiring

- **MojSlownikApp.swift / AppResources**:
  - add `let games: GameStore`, built after `dailyStudy` and `achievements` with
    `UserDefaultsGameRecordRepository(defaults:)` and the logger;
  - `uiTest(_:)` passes `configuration.makeEnvironment()`;
  - inject `.environment(games)` once at the root;
  - previews use `InMemoryGameRecordRepository`;
  - add `.environment(resources.games)` to every `#Preview` that renders Today and the game
    views.

### Views

1. **Views/Games/GameRoute.swift**: `enum GameRoute: Hashable { case picker, play(GameKind) }` and
   `func gameDestinations() -> some View` (picker → `GamePickerView`, play → `GameScreen(kind:)`).
2. **Views/Today/TodayView.swift**:
   - add `.gameDestinations()` next to `.catalogDestinations()`;
   - add a private `GamesEntryCard` (or a `gamesCard(...)` function) after the camera row when
     `!allWords.isEmpty`;
   - read `@Environment(GameStore.self)`; the pool count is
     `games.pool(for: allWords).count`, computed once per body; `lastResult` comes from the
     store;
   - tap → `path.append(GameRoute.picker)`.
3. **Views/Games/GamePickerView.swift**:
   - `@Query` words → `WorkspaceScope.words(_, workspaceID: workspaces.activeID)` → pool;
   - three `GamePickerCard`s, or the empty state; the hint line;
   - `NavigationLink(value:)`.
4. **Views/Games/GameScreen.swift** (the host for the picker flow):
   - on appear and on «Ещё раз» it snapshots the workspace `[Word]` and builds
     `games.pool(for:)`, which stays stable during the round;
   - it re-checks `pool.isPlayable(for: kind)` each time. `.boardIncomplete` shows the
     empty-state view with the title «Пока мало разных слов для этой игры» (same layout and id
     `gamesEmptyState`). `.notEnoughWords` (for example, words were deleted in another tab)
     shows the same `gamesEmptyState` view as the picker instead of
     a round;
   - its phase is `.playing(roundID: UUID)`, `.result(GameResult, GameFinish)` or
     `.unplayable(have: Int)`;
   - it embeds
     `GameRoundView(kind:pool:config:clock:onFinish:onClose:)`, with
     `onFinish: { result in let finish = games.finish(result, poolWords:, workspaceID:, dayStatus: { dailyStudy.dayStatus(workspaces: workspaces, catalog: catalog, storedWords: storedAllWords) }, context: modelContext); phase = .result(result, finish) }`
     and `onClose: { abandon in games.roundAbandoned(abandon); dismiss() }`;
   - «Ещё раз» sets a new `roundID` (a fresh `GameRoundView` identity, so a new session);
   - it owns only the tab-bar hiding (`.toolbar(.hidden, for: .tabBar)`) and the result
     content. It has no xmark and no back-button logic: while the round view is on screen, the
     round view owns both. On the result phase the system back button is visible again.
5. **Views/Games/GameRoundView.swift**: the host-agnostic entry, the single signature
   `GameRoundView(kind: GameKind, pool: GamePool, config: GameConfig, clock: any GameClock, onFinish: (GameResult) -> Void, onClose: (GameAbandon) -> Void)`.
   - It creates and owns the `GameRoundSession` (`@State`).
   - It handles `@Environment(\.scenePhase)` itself (pause when not active, resume when active)
     and `onDisappear` → `cancel()`.
   - It draws `GameChrome` and switches to `TrueFalseGameView` / `TimedPairsGameView` /
     `MemoryGameView`.
   - It shows `setupError` as a plain empty state: the same view as `gamesEmptyState`,
     extracted as a private `GamesEmptyStateView` in Views/Games that both files use.
   - It owns its chrome:
     - `.navigationBarBackButtonHidden(true)` (which also disables swipe-back);
     - a leading `ToolbarItem` xmark («Закрыть», id `gameCloseButton`, `appAccentText`).
     The xmark calls `session.abandon()` and then `onClose(abandon)` only when that returns
     non-nil; after finish it is a no-op. There is no close binding or `requestClose()`. Any
     host (the picker flow, a future guided stage) gets the same close behaviour and only
     decides what `onClose` does (the picker flow calls `dismiss()`).
   - Feedback delays (badges, the replacement reveal, the Memory hide) are view-side
     cancellable `Task.sleep`s; any next intent cancels them first.
6. **Views/Games/GameChrome.swift**: the top inset (score, multiplier, timer, progress).
7. **Views/Games/TrueFalseGameView.swift**, **TimedPairsGameView.swift**,
   **MemoryGameView.swift**: presentation, the gestures and buttons above, `.sensoryFeedback`
   triggers from the session's feedback counter, Reduce Motion branches,
   `AccessibilityNotification.Announcement`.
8. **Views/Games/GameResultView.swift**: the R2 layout (hero card, `ResultBars`, stats card,
   missed card, actions).
9. No new `Views/Components/` file: each piece is used by one screen. `PrimaryButtonStyle`,
   `TileButtonStyle`, `WholeWordText` and `cardStyle` are reused.
10. **Views/Components/MarkerProgressBar.swift**: add `var animated: Bool = true`; the animation
    becomes `animated && !reduceMotion ? .snappy(duration: 0.3) : nil`. Existing callers are
    unchanged; the game timer passes `false`.

### Resources

- **Localizable.xcstrings**: every key below in en + ru (plural variations where marked).
  Existing keys that are reused (marked "reused" below; their en/ru values are not changed):
  `Answers`, `%lld points`, `Close`, `Selected`, `Sets`. `Correct!` is not reused (a short
  «Верно» is needed).

| Key (en source) | ru | Notes |
|---|---|---|
| Warm-up · 1 minute | Разминка · 1 минута | kicker |
| Test your speed on your own words | Проверьте скорость на своих словах | |
| True or false | Верно или нет | game title |
| Timed pairs | Пары на время | |
| Memory | Память | |
| Is the translation right? Answer faster and faster, a streak multiplies points | Перевод правильный? Отвечайте всё быстрее, серия умножает очки | |
| Match a word and its translation while the minute runs | Соединяйте слово и перевод, пока идёт минута | |
| Turn cards over and find the pairs. No timer | Откройте карточки и найдите пары. Без таймера | |
| Three one-minute games on your words | Три игры по минуте на ваших словах | intro line |
| Last result: %@ · %@ | Последний результат: %1$@ · %2$@ | game, score text |
| At least %lld words needed · now %lld | Нужно минимум %1$lld слов · сейчас %2$lld | plural on arg 1: one «слово», few «слова», many/other «слов» |
| Choose a game | Выбрать игру | |
| Warm-up: %@ | Разминка: %@ | card VO label; the argument is the titles joined with `.formatted(.list(type: .and))` («Верно или нет, Пары на время и Память») |
| ×%lld | ×%lld | multiplier pill and the «Лучший множитель» stat value |
| %lld%% | %lld %% | accuracy value (ru uses a narrow no-break space U+202F before %) |
| Opens the list of games | Открывает список игр | hint |
| Games | Игры | title |
| Not played yet | Ещё не играли | |
| Best: %@ | Рекорд: %@ | VO value |
| %lld moves | %lld ход / хода / ходов / хода | plural (one/few/many/other); en move/moves |
| Games don’t change your review schedule. Words you miss come back in Today. | Игры не меняют расписание повторений. Слова с ошибкой вернутся в «Сегодня». | |
| Not enough words for games yet | Пока мало слов для игр | |
| Games need at least %lld words in your dictionary. Now: %lld. | Для игр нужно минимум %1$lld слов в словаре. Сейчас: %2$lld. | plural on arg 1 |
| Open sets | Открыть наборы | |
| Time left | Осталось времени | VO label |
| %lld seconds | %lld секунда / секунды / секунд / секунды | plural, VO value |
| Streak %lld | Серия %lld | |
| Multiplier %lld | Множитель %lld | VO |
| Pairs: %lld | Пар: %lld | |
| Found %lld of %lld | Найдено %1$lld из %2$lld | |
| Score | Счёт | VO label |
| No | Нет | |
| Yes | Да | |
| Swipe ← no · → yes | Свайп ← нет · → да | |
| Is this the right translation? | Это правильный перевод? | VO hint |
| Right | Верно | badge + announcement |
| Wrong | Неверно | |
| Time’s up | Время вышло | |
| Not a pair | Не пара | |
| Pair found | Пара найдена | |
| Words | Слова | AX group header |
| Translations | Переводы | |
| Card %lld | Карточка %lld | |
| Face down | Закрыта | |
| Round over | Раунд окончен | announcement |
| Previous best %@ | Прошлый рекорд %@ | |
| First result | Первый результат | |
| Record | Рекорд | pill |
| New record | Новый рекорд | pill VO |
| Answers | (existing) | stat caption — **reused** |
| %lld points | (existing) | score — **reused** |
| Close | (existing) | xmark label — **reused** |
| Selected | (existing) | pair tile value — **reused** |
| Not enough different words for this game yet | Пока мало разных слов для этой игры | picker card, Today status, GameScreen `.boardIncomplete` |
| Accuracy | Точность | |
| Best multiplier | Лучший множитель | |
| Pairs | Пары | |
| Mistakes | Ошибки | |
| Per pair | На пару | |
| %@ s | %@ с | seconds per pair |
| Back in Today: %lld | Вернутся в «Сегодня»: %lld | |
| Turned green: %lld | Стало зелёным: %lld | knowledge card header |
| +%lld to today’s plan | +%lld к плану дня | knowledge card footer |
| +%lld beyond the plan | (existing) | knowledge card footer — **reused** |
| Couldn’t save word progress | Не удалось сохранить прогресс слов | errorAlert title after a failed `recordGameRound` |
| Warm-up | Разминка | achievement title (in scope) |
| Finish your first word game | Сыграйте первую игру | achievement detail |
| and %lld more | и ещё %lld | |
| No word mistakes | Без ошибок в словах | |
| Play again | Ещё раз | |
| Another game | Другая игра | |

  Accuracy values could use `Double.formatted(.percent)` instead of the `%lld%%` key. Pick one
  and use it everywhere; the key is recommended so the E2E/VO text is pinned. The «=» separator
  in the True/false card and its VoiceOver label «jabłko = груша» are built with
  `Text(verbatim:)` / string interpolation of domain data, not catalog keys.
  The implementer keeps the exact
  en-string ↔ ru pairs above.
- **Domain data**: the `wordGames` fixture words sit in `// l10n:data` lines.

### Docs and tracker

- **DESIGN.md**:
  - §2 role notes: `appInverseSurface` adds "games entry card, record pill"; `appAccent` adds
    "game result hero";
  - §5 rows: Games entry card, Game picker card, Game chrome, True/false card, Pair tile, Memory
    card, Game result hero, Game result stats/knowledge/missed cards; plus an empty-state note (games);
  - §6 and §7 rows from the Design spec;
  - §5 Primary button row: `.card` becomes "(Google sign-in, True/false answer buttons)";
  - §5 Progress bar row: `MarkerProgressBar(value:track:fill:height:animated:)`, `.snappy`
    change unless `animated: false` (game timer) or Reduce Motion;
  - §7: "feedback/replacement delays are cancellable and never block the next input".
- **docs/architecture.md**:
  - Application map row "Games" (Services/Games, GameStore, GameRoundSession, Views/Games);
  - Daily progress: `gameMissedIDs` semantics and `leadingGameMisses`;
  - a new "Games" subsection (pool, deck, engines, clock, records, hybrid FSRS rule, future
    hooks);
  - Achievements: `gamesPlayed`, «Разминка», and the note that a finished game extends the
    streak;
  - Practice/knowledge: the game step rule (±0.25, the accumulator, reset on any full change,
    synced fields, the base safety net for older clients, the `updatedAt` rule);
  - Sync: the two new word columns, their validation (out of range → defaults) and the
    pull/push mapping;
  - Daily progress: `gameMasteredIDs`, the live credit, the cap at M, beyond-plan, and
    credited words skipped today;
  - Non-obvious Constraints: "green" in games = knowledge tier 3, not the Progress card's
    «выучено» (interval ≥ 21);
  - E2E: `UITEST_GAMES` and the `wordGames` fixture;
  - Non-obvious Constraints, the persisted-format bullet (about line 550, "`achievements.v1` and
    `dailyStudyActivity.v1` formats are owned by `ProgressRepositories.swift`…"): add
    `games.records.v1` (`GameRecordBook`, version 1) and the optional
    `DailyActivity.gameMissedIDs` to the formats that must stay byte-compatible.
- **AGENTS.md** (one invariant line): "Games never touch FSRS (no SRSEngine grade, no due/interval
  change); they write only the knowledge tier and its synced quarter counter, through
  `DailyStudyStore.recordGameRound`."
- **.codex/plans/feedback-todo.md**: Phase 6 status `[~]`, branch `feature/word-games`, plan
  `.codex/plans/word-games.md`, and the PR link when it exists. Decision-log entries
  (2026-12-02):
  - "Games design: entry C (dark warm-up card, one Button), result R2 (yellow hero + last 7),
    picker and games per mockup G; Memory `rectangle.grid.3x2`; pool = whole workspace,
    minimum 6; Memory gives no misses or knowledge."
  - "Games vs knowledge: ±0.25 tier per counted game answer (one net step per word per round),
    a quarter counter synced with the word (last-write-wins), reset on any full tier change;
    FSRS untouched."
  - "Games vs the day: a finished game is a study day (streak); words that turn green (tier
    3) through games today count toward N of M while the plan is open, beyond it as
    over-fulfilment; credited words are skipped today; misses lead the next batch, today
    only."
  - "«Разминка» achievement for the first finished game."

## Data / persistence

- **D1 Records storage: UserDefaults JSON** (`games.records.v1`) behind
  `GameRecordRepository`. Reasons:
  - device-local, no sync needed (stated);
  - small (3 kinds × 7 entries per workspace);
  - same pattern as `achievements.v1`, `workspace.inputSide.v1` and `dailyStudyActivity.v1`;
  - no SwiftData schema change, so no `AppSchema` or migration risk and no effect on sync DTOs.

  Records are keyed by workspace UUID string. A deleted workspace's records stay (harmless,
  restored with the workspace). No Supabase changes.
- **D2 Misses: `DailyActivity.gameMissedIDs` (optional), not `pendingIDs`.** Reusing
  `pendingIDs` is unsafe:
  1. `nextActivity` treats any word already in `pendingIDs` as `answeredBefore`. A due word
     missed in a game and then answered correctly in Today would never enter
     `dueTodayAnsweredIDs`, so `reviewsDone` would not count it and the hero bar could never
     reach M.
  2. Pending removes completion (`completedWords` excludes pending), so a game would move the
     bar backwards, which the "a game never marks or unmarks anything" rule forbids.
  3. A pending never-reviewed word stops being "planned new" (`isPlannedNew` excludes pending)
     and would take a review slot.
  4. A not-due pending word only reaches the off-plan tier (after the plan), so it would not
     come "in the next batch".

  The separate list is read only by `nextBatch` (lead the batch) and cleared by plan-affecting
  answers, so completion, slots and progress stay exactly as today. Day-scoped: it resets at
  local midnight with the activity (OD-10).
- **D3 Knowledge accumulator: `Word.gameTierQuarters` + `gameTierBase`, synced (user,
  2026-12-02).**
  - **Why on `Word` (SwiftData):** it belongs to the word, must survive relaunch, and is written
    atomically with `knowledgeTier` in the same context save (rollback together).
  - **Sync:** two new `words` columns, `game_tier_quarters` and `game_tier_base`, with
    last-write-wins on the whole row as for every word field (`RemoteMergePolicy` semantics
    unchanged). The user accepts that concurrent multi-device play can lose a quarter.
  - **Tier and counter arrive together on a pull**, so a pulled row is self-consistent (base ==
    tier, or base nil with quarters 0). The base check in `applyGameStep` step 1 is kept as a
    safety net for:
    - rows written by an older app version (it updates `knowledge_tier` without naming the
      new columns, so the server keeps the old counter with a stale base);
    - any row where base ≠ tier.
    In both cases the stale quarters read as 0 on the next game step, so the "reset on any full
    change" rule still holds across devices and versions.
  - **`updatedAt` rule (OD-15):** a game round bumps `updatedAt` on every word whose tier *or*
    counter changed (a counter-only change must push, or it never syncs). There is one bump
    per word per round and one change signal per round.
- **D4 Green credit: `DailyActivity.gameMasteredIDs` (optional), day-scoped.**
  - It records words that reached tier 3 through a game today.
  - The credit is sticky until midnight: once credited, a word stays credited even if it
    later loses tier 3, turns pending, or is completed in free practice. Progress never goes
    backwards.
  - No double count: a credit is not added while the same word is counted by the slot
    progress.
  - It is added on top of slot progress and capped at M. The excess is "beyond the plan".
  - Credited, non-pending words are skipped by today's batches (OD-14) but keep their FSRS
    due date, so they come back tomorrow as overdue reviews.
  - The result card's plan numbers are the before/after difference of `dayStatus` (one
    source of truth with the hero).
  - The pinned slots never change.
  - It resets at local midnight with the activity.
- **Compatibility**:
  - `gameMissedIDs` and `gameMasteredIDs` are optional, so stored v1 activity decodes.
  - `Word.gameTierQuarters`/`gameTierBase` have defaults (lightweight migration).
  - Server: the new columns default to `0`/`null`, so inserts and updates from older app
    versions keep working (they never name the columns).
  - Rows pulled from the server before the migration decode the absent keys as 0/nil. `GameRecordBook`
  decodes missing keys to defaults. `AchievementLedger.gamesPlayed` uses `decodeIfPresent`. No
  persisted property is renamed or removed; games never delete a word and write only the
  fields listed in AC-8.
- **Identity**: the pool uses `Word.uuid` (backfilled at startup). Words with a nil uuid are
  skipped, a rare transitional state. Misses map back to `Word` by uuid from the host's snapshot,
  then to `persistentModelID` with `Array.contains` matching (see architecture › persisted ID
  collections).

## Tests (unit + E2E)

### Unit (MojSlownikTests, flat)

- **GamePoolTests**:
  - inactive, empty and nil-uuid words are skipped;
  - normalized dedupe keeps the oldest word for a duplicate term and for a duplicate
    translation;
  - `knownPairs` covers dropped duplicates;
  - order is oldest first;
  - `isPlayable` at 5 / 6 returns `.notEnoughWords(have:need:)`, checked on targets + filler
    combined (3 targets + 3 filler is playable);
  - meaning sets: «дом, жилище» splits into {дом, жилище}, `;` splits too, and «Дом » matches
    «дом»;
  - `isKnownPair(term: "dom", translation: "дом")` is true when the stored word is «dom — дом,
    жилище»;
  - targets + filler: filler duplicates of a target are dropped; the workspace pool has
    targets == all and empty filler;
  - an explicit target list with a workspace filler builds a playable pool.
- **GameDeckTests**:
  - stable order;
  - the same seed gives the same order and a different seed a different one;
  - a cycle reuses words after exhaustion;
  - targets are drawn before filler;
  - `next(conflictingWith:)` never returns a word that shares a term or translation meaning with
    the board;
  - `distractor(for:)` never shares a meaning with the word's translation;
  - no immediate repeat;
  - nil only when no candidate fits.
- **TrueFalseRoundTests** (with `ManualGameClock` times):
  - a false prompt never shows its own or a known-pair translation (a pool with polysemous
    duplicates);
  - «Да» is correct for «dom = дом» when the word is stored as «dom — дом, жилище» (meaning-set
    regression);
  - prompts, `missedWordIDs` and `correctWordIDs` contain only target ids; filler words appear
    only as distractors;
  - stable truth pattern;
  - a pinned stable sequence on the `wordGames` word list (oldest first: ryba, ser, mleko,
    książka, chleb, woda, dom, kot): prompts are exactly «ryba = рыба» (true), «ser = молоко»
    (false), «mleko = молоко» (true). Using mleko as ser's distractor does not consume it as
    a prompt;
  - multiplier 1/1/1/2…5 cap;
  - points;
  - a wrong answer resets the streak and records the miss once;
  - window 4.0 → 1.5 floor;
  - expiry counts a miss when `answerWindowEnabled`, never when disabled;
  - end at 60 s drops the open prompt;
  - `answerLimit` end;
  - answers after the end are ignored;
  - pause does not consume time;
  - stats and accuracy.
- **TimedPairsRoundTests**:
  - the initial board has 5 unique terms and translations;
  - selection transitions (select / deselect / switch);
  - match points at s = 0 (100), s ≥ window (50) and partial values;
  - the window shrinks after 5 matches;
  - a mismatch gives −50 with a floor at 0 and marks the term word;
  - replacement fills the same slots with an off-board word;
  - a 6-word pool cycles without board duplicates;
  - end at 60 s and at `answerLimit`;
  - average seconds per pair;
  - a board never shows two items sharing a meaning;
  - with targets exhausted, refills come from filler and are never reported as missed;
  - `makeRound` on an unplayable pool returns `.failure(.notEnoughWords)` (no partial board);
  - a pathological mid-round refill nil ends the round with a normal result.
- **MemoryRoundTests**:
  - 2 × pairs cards, each word twice (term + translation);
  - stable layout;
  - flip rules (matched/up ignored, a third flip resolves a mismatch);
  - the moves count;
  - finished when all are matched;
  - `missedIDs` empty;
  - a pool without enough meaning-disjoint words gives `.failure(.boardIncomplete)`.
- **GameRoundSessionTests** (`ManualGameClock`, `tick(at:)` seam, `@MainActor`):
  - `onFinish` is called exactly once:
    - with an intent ending the round (`answerLimit`);
    - with a tick ending the round (60 s);
    - with both in the same turn (a tick after the end does nothing);
  - a tick-driven end: `tick(at: 59.9)` keeps playing and `tick(at: 60)` finishes;
  - pause/resume: after `pause()`, `advance(by: 30)` and `resume()`, the remaining time is
    unchanged;
  - `cancel()` stops the tick Task (no further `tick` call; checked through a counter hook);
  - `feedbackCount` increments once per answer, timeout, match and mismatch and not for a
    select or deselect;
  - `abandon()` returns `GameAbandon` while playing and nil after finish, and never calls
    `onFinish`;
  - an unplayable pool sets `setupError` and starts no Task.
- **GameResultTests / GameRecordTests**:
  - `isBetter` for both orders, first result, zero;
  - history capped at 7, oldest dropped;
  - best = min for Memory;
  - per-workspace isolation;
  - `lastResult` across kinds;
  - a corrupt or old payload decodes to empty or defaults;
  - unknown kind keys are ignored.
- **GameStoreTests** (`InMemoryGameRecordRepository`, `AppLogSpy`, in-memory container):
  - `finish` saves the record and returns `isNewRecord`/`previousBest`/`history`;
  - the missed uuids reach `DailyStudyStore` as Words;
  - the logged properties are only `game`/`score_bucket`/`record`/`missed`/`count` with Int/Bool
    values and no word text;
  - abandon logs and saves nothing;
  - quick-environment config overrides apply;
  - VoiceOver disables the TF window.
- **KnowledgeProgressServiceTests** (additions, the user-requested home for these):
  - four +1 steps from tier 2 → tier 3, quarters 0, base 3, `consecutiveSoftMisses` 0;
  - three steps → tier unchanged, quarters 3;
  - −1 after +3 → quarters 2;
  - four −1 from tier 1 → tier 0;
  - +1 at tier 3 and −1 at tier 0 are dropped (quarters stay 0);
  - a stale base (base 1, tier now 2 after a quiz or sync) resets to 0 before applying;
  - a nil `knowledgeTier` is materialized from the derived tier;
  - `apply(.choice(isCorrect: true))` with quarters 3 → exactly +1 tier and the quarters are
    reset;
  - `setTier(from:)` resets the quarters;
  - an unchanged-tier soft miss keeps the quarters;
  - quarters outside ±1 are clamped.
- **GameResultTests (additions)**: `knowledgeSteps` gives −1 for a word that is both correct
  and missed in a round, +1 for a word that is correct three times, nothing for Memory, and
  never includes filler ids.
- **LegacySchemaMigrationTests (addition)**: a store written without the two new `Word`
  properties opens, and they read 0 / nil.
- **DailyStudyStoreTests** (additions):
  - `recordGameRound`:
    - changes only `knowledgeTier`, `consecutiveSoftMisses`, the accumulator and (on a tier
      change) `updatedAt`;
    - `dueDate`, `intervalDays`, `repetitions`, `easeFactor`, `fsrs*`, `lapseCount` and
      `lastReviewGradeRawValue` are byte-equal before and after;
    - no `ReviewLogEntry` is inserted;
    - a failed save restores every word and publishes no activity;
    - `changeSignal` fires once per round when any tier or counter changed;
    - newly green → `gameMasteredIDs`; a missed word is removed from `gameMasteredIDs` and
      vice versa.
  - Green credit:
    - goal 10 with one credit → `dayStatus.progress` 1 of 10, remaining 9;
    - a credited word answered Good in Today counts once (slot or credit, never both);
    - sticky credit: a credited word that later drops below tier 3, turns pending («Не
      помню»), or is completed in free practice (not due) keeps the credit, and completed
      never decreases;
    - a word already in `completedIDs` and counted by a slot when it turns green adds no
      credit;
    - a pending word that turns green is credited, and it is served again by the batch
      (pending wins for serving);
    - when credit completes the plan with an open due review, `progress.remaining == 0`,
      `heroAction == .learnMore`, and `sessionPlan(.today)` serves that due review;
    - credits past M → completed == M and `gameBeyondPlan` > 0;
    - no goal → no credit;
    - a credited due word is not in `sessionPlan(.today)` and keeps its `dueDate`;
    - the next day it is served as overdue.
  - `recordGameMisses` leaves `completedIDs`/`pendingIDs`/`quizCompletedIDs`/`answers`/
    `introducedIDs`/`dueTodayAnsweredIDs`/`slots` and the Word's SRS fields and `updatedAt`
    unchanged, and `dayStatus` is identical before and after;
  - `sessionPlan(.today)` leads with the misses (miss order), capped at 10, and dedupes a
    missed word that is also pending;
  - the scope rule: in the whole-workspace scope (`scopeWords == workspaceWords`) all misses
    lead, including words that belong to some folder; in a folder scope only that folder's
    misses lead, and the others are still on the list and lead after switching back to the
    whole workspace;
  - `batchKind` goes `.none` → `.offPlan` with misses;
  - a flashcard `review` and a `recordPracticeAnswer` clear the word from the list;
    reinforcement does not;
  - regression for D2: a due word missed in a game and then answered Good still enters
    `dueTodayAnsweredIDs` and fills a review slot;
  - stored activity JSON without `gameMissedIDs` decodes;
  - a new day clears the list.
- **DailyPlanTests**: `leadingGameMisses` (empty, dedupe, cap, intros trimmed, kind mapping);
  `creditedProgress` (cap at total, beyond).
- **DailyStudyStoreTests (rollback addition)**: with a failing context save,
  `recordPracticeAnswer` and `review` on a word with `gameTierQuarters = 3`, `gameTierBase = 2`
  restore both fields (and the tier) after the throw.
- **GameStoreTests (additions)**:
  - `finish` routes steps and misses to `recordGameRound` and fills
    `greenWords`/`planCredit`/`beyondPlan` from the before/after `dayStatus` difference;
  - no goal (`slots == nil`) → `planCredit` and `beyondPlan` are nil;
  - a word already in `completedIDs` (counted by a slot) turning green → `planCredit` 0;
  - a pending word turning green → `planCredit` 1;
  - a save failure keeps the record, empty `greenWords`, nil plan line;
  - an abandoned round writes no word.
- **AchievementLedgerTests (additions)**: `.gameFinished` increments `gamesPlayed` and
  extends the streak exactly like an answer (same day once, next day +1, gap → 1); it leaves
  `totalAnswers` unchanged.
- **UITestSupportTests**:
  - fixture names pinned (+ `wordGames`);
  - the `wordGames` contents: 8 words, only ryba due; ryba has tier 2, quarters 3 and base 2;
    goal 5;
  - after `seed`, `dayStatus` is 0 of 1;
  - `UITEST_GAMES` parse `quick`/`standard`/unknown → error, and it alone implies `.empty`;
  - quick environment = frozen clock, stable order, limits.
- **RemoteRecordValidatorTests (additions)**:
  - `validGameTier`: (3, 2) is kept; (−3, 0) is kept; (0, nil) is kept;
  - (4, 2), (−4, 2), (1, nil), (0, 4), (0, −1) and (nil, nil) all give (0, nil);
  - a row with an invalid counter is still accepted, and its tier and schedule are intact.
- **SupabaseAdapterTests (additions)** (the only test file that may import Supabase):
  - `RemoteWordUpsert` encodes `game_tier_quarters` and `game_tier_base`, with an explicit null
    when base is nil;
  - `RemoteWordRecord` decodes both, and a JSON row without the keys decodes as nil/nil;
  - `selectColumns` contains both.
- **SwiftDataSyncStoreTests (additions)**:
  - push → pull round trip of a word with quarters 3 / base 2 restores both on a fresh store;
  - a pulled row with tier 3, quarters 0, base 3 replaces local tier 2 / quarters 3 / base 2
    exactly;
  - a pulled row from an "older client" (tier changed, counter left at quarters 2 / base 1)
    makes the next `applyGameStep` start from 0 (the base safety net);
  - a pull does not mark the row dirty.
- **DailyStudyStoreTests (sync additions)**:
  - a counter-only step (2 → 3 quarters, same tier) bumps `updatedAt`, so the row is
    sync-dirty;
  - one round with five changed words fires `changeSignal` exactly once;
  - a round with no changes fires none.
- **GameRecordRepositoryTests** (`UserDefaultsGameRecordRepository` on a private suite):
  - round trip (save → load equal, two workspaces, three kinds);
  - corrupt blob (non-JSON data under `games.records.v1`) → empty book, no crash;
  - unknown version (`"version": 99`) → empty book; the next save writes version 1;
  - missing key → empty book.
- **GamePickerState / isPlayable tests** (in GamePoolTests):
  - 6 words where 2 share the translation meaning «дом» → True/false playable, Timed pairs
    `.boardIncomplete`;
  - 5 words → `.notEnoughWords` for every kind;
  - the Today status selector (a pure `GamesEntryStatus.make(pool:lastResult:)` in
    Services/Games) returns `.minimum(have:)`, `.noDistinctWords`, `.lastResult` or `.intro`.
- **AppLogTests**: the new events match `serverPattern`; the new key raw values are pinned.
- **Achievement tests** (in scope): ledger decode default and increment, evaluator unlock at 1,
  catalog symbol uniqueness (the existing `AchievementCatalogSymbolTests`).
  `AchievementEvaluatorTests.testCatalogIsValid` is updated from 15 / 240 to 16 achievements /
  245 points.
- Existing **SourceHygieneTests / LocalizationCatalogTests** cover the FSRS import rule and the
  en+ru completeness.

### E2E — `MojSlownikUITests/GamesFlowTests.swift` (new class, catch-all `dictionary` shard)

- `E2ETestCase` gains `enum GamesMode: String { case quick }` and a `launch(... games:)`
  parameter → `UITEST_GAMES`, plus `Fixture.wordGames`.
- All tests use `launch(.wordGames, games: .quick)` (frozen clock, stable order), except the
  empty-state test.
- **Content waits:** before every next tap in a round, the test waits for the content to change,
  so a tap never lands on stale content (input is never blocked, but the test needs the new
  prompt):
  - True/false: `waitForLabel(element("trueFalseCard"), equals: "<next prompt>")`;
  - Timed pairs: `waitForLabel(element("pairsTerm-0"), equals: "<refill term>")`;
  - Memory: `waitForValue` on the flipped card.
- **Achievement banner:** every game test calls `dismissAchievementBannerIfPresent()` right after
  the result appears (the OD-6 «Разминка» banner can cover the toolbar and the result
  actions).
- **Today card status:** read as the card's value, `waitForValue(element("todayGamesCard"), …)`.
  There is no separate status id.

1. `testTrueFalseGreenCountsAndMissComesBack` (about 12 steps; the doc comment explains that
   it covers the whole hybrid path: knowledge step, plan credit, miss list):
   - Today: `todayProgress` value «0 из 1. Осталось: 1», `practiceStartButton` label «Начать» →
     scroll to `todayGamesCard` → tap → `gameCard-true_false` → tap;
   - `trueFalseCard` label «ryba = рыба» → Yes → wait for label «ser = молоко» → Yes → wait for
     «mleko = молоко» → Yes (✓, ✗, ✓);
   - `gameResultCard` exists → `dismissAchievementBannerIfPresent()`;
   - `gameResultScore` label «20»; `gameResultPreviousBest` «Первый результат»;
     `gameResultRecord` does not exist; `gameResultMissed` contains «ser — сыр»;
     `gameResultKnowledge` label «Стало зелёным: 1»; `gameResultPlanCredit` label «+1 к плану
     дня» (ryba had 3 quarters at tier 2, so its correct answer turns it green);
   - back ×2 → Today: `todayProgress` value «1 из 1. Осталось: 0» (the credit) and
     `todayStatus` «Выполнен»;
   - `practiceStartButton` label «Продолжить» (ryba is credited and skipped, and the miss
     makes the batch `.offPlan`) → tap → `flashcard` label is «ser» or «сыр» (the only batch
     word).
2. `testTimedPairsRoundShowsResultAndPlaysAgain`:
   - card → `gameCard-timed_pairs`;
   - `pairsTerm-0` label «ryba» → tap it and `pairsTranslation-0` → wait for the `pairsTerm-0`
     label «woda» (the refill: the 6th oldest) → tap `pairsTerm-0` and `pairsTranslation-0`;
   - `gameResultScore` «200» → `dismissAchievementBannerIfPresent()`;
   - `gamePlayAgainButton` → `gameTimer` exists (a new round).
3. `testMemoryRoundRecordsBestMoves`:
   - card → `gameCard-memory`;
   - tap `memoryCard-0`…`memoryCard-3` (stable layout term0, translation0, term1,
     translation1), waiting for each card's value «Пара найдена» after the second tap of a
     pair;
   - `gameResultScore` contains «2» → `dismissAchievementBannerIfPresent()`;
   - `gameOtherGameButton` → the `gameCard-memory` value «Рекорд: 2 хода».
4. `testClosingMidRoundRecordsNothing`:
   - card → `gameCard-true_false` → `trueFalseCard` label «ryba = рыба» → Yes → wait for the
     label «ser = молоко»;
   - tap `gameCloseButton` → the picker: `waitForValue(element("gameCard-true_false"), equals: "Ещё не играли")`.
5. `testFewWordsShowEmptyState`:
   - `launch(.basicVocabulary)` (5 words);
   - `waitForValue(element("todayGamesCard"), equals: "Нужно минимум 6 слов · сейчас 5")` →
     tap the card → `gamesEmptyState` exists;
   - `gamesOpenSetsButton` does not exist (no catalog).

All waits use the helpers and `E2ETestCase.defaultTimeout`, there are no sleeps, and queries
use identifiers only (labels are checked only where the text is the assertion).
`check-e2e-shards.sh` needs no change (catch-all).

## Verification

1. `xcodegen generate` (new files under Services/Games, Stores, Views/Games).
2. Build `MojSlownik` scheme for the iOS 26 simulator (by id) with
   `-onlyUsePackageVersionsFromResolvedFile`; zero warnings.
3. `scripts/check-localization.sh <DerivedData>`; `scripts/check-secrets.sh`.
3a. Database: start Docker (or ask the user) and run `scripts/test-db.sh` against an empty
    `postgres:17`. It must pass with the new `supabase/tests/words_game_tier.sql`. Never skip
    it.
4. Unit tests: `MojSlownikUnitTests` scheme, `-parallel-testing-enabled NO`. Read the totals
   from the xcresult summary.
5. E2E locally, one simulator, one run per class list:
   - `-only-testing:MojSlownikUITests/GamesFlowTests`;
   - because the Today card adds height (scroll positions) and `nextBatch` changed, also:
     - `TodayFlowTests`, `GuidedSessionFlowTests`, `FlashcardsFlowTests`;
     - `QuizFlowTests`, `ListeningFlowTests`, `StudyProgressFlowTests` (mode rows and the
       progress card move further down);
     - `StudyPlanFlowTests` (`dayStatus` now adds game credits) and `AccountFlowTests` (the
       Account sheet is unaffected, but `KnowledgeProgressService`/`Word` changed). Run each
       list once.
6. `bash .github/scripts/check-e2e-shards.sh .github/workflows/ci.yml MojSlownikUITests`.
7. Pilot gate (mobile-ios-design §4): simulator screenshots (light, dark, AX5) of the Today
   card, the picker, True/false and the result, shown to the user before the remaining
   polish.
8. `/code-review`, then a PR, watch CI to green, and update feedback-todo.md.
9. After merge (AGENTS.md):
   - apply `20261202120000_words_game_tier.sql` to the Supabase project;
   - confirm the two columns and constraints exist;
   - run the Supabase security advisors and the performance advisors and record "nothing new"
     (or the findings) in feedback-todo.md, as was done for `catalog_topics_more`.
   - Until it is applied, a pushing client would hit an unknown-column error, so the app must
     not ship to the device before the migration is live (same order as earlier column
     migrations).

**Manual checks (cannot be automated here):**

- haptics on a physical iPhone;
- the feel of the swipe gesture;
- VoiceOver walk-through of all three games (announcements, the TF window off);
- Reduce Motion on device;
- AX5 on the Timed pairs stacked layout during a live round;
- scene background mid-round pauses the timer.

## Risks

- **`nextBatch` change** touches the most sensitive logic. It is mitigated by keeping the
  existing computation intact as `base` and adding a pure post-step with its own tests. The
  existing DailyStudyStore/DailyPlan tests must stay green unchanged.
- **Small pools with many polysemous duplicates** can fall below 6 after dedupe even though
  the dictionary shows more words. The empty-state count shows the deduped number, which may
  surprise users. The status line uses the pool count consistently.
- **Timer precision.** A 100 ms tick `Task` on the main actor; elapsed time comes from the
  monotonic clock, not tick counts, so jitter does not accumulate.
- **E2E step cost.** Test 1 is long (about 12 taps, around 40–60 s on CI). Accepted because it
  is the only end-to-end proof of the hybrid rule.
- **Determinism depends on stable mode**, which bypasses shuffling. Shuffled behaviour is
  covered by the seeded unit tests.
- **Misses are lost at midnight** if Today isn't opened. The FSRS schedule is unaffected, so
  nothing is lost permanently.
- **TodayView growth** (609 lines): the card goes into a private struct to keep the body
  readable.
- **Knowledge inflation through games.** Small pools cycle words, so without the cap a word
  could gain a whole tier in one round. Mitigation: one net quarter per word per round
  (OD-12). The remaining path is many short rounds: about 4 rounds per tier, about 4 minutes.
  A daily per-word cap is listed as OD-12 (b).
- **Green credit could make the plan feel "free".** It is capped at M, never double-counted,
  and needs the word to be at tier 3 now. The FSRS due date is unchanged, so the real review
  still comes tomorrow.
- **Word writes from a game** reach sync (`knowledgeTier`, the counter, `updatedAt`). They go
  through one store function with full rollback and one change signal per round, so there is
  at most one push per changed word per round.
- **Concurrent play on two devices** can lose a quarter-step through last-write-wins on the
  row. The user accepted this (rare). An older app version updating the tier without the
  counter is neutralized by the base check.
- **Schema change on a shared table.** The migration is additive and defaulted, with CHECK
  constraints and no trigger side effects (adding a defaulted column fires no UPDATE trigger,
  so `updated_at` does not churn). It is covered by a rolled-back test and the security
  advisors.
- **`dayStatus` change** affects the hero everywhere. Credit is additive and capped, and the
  existing `dayStatus` tests stay green because credits are 0 without games.

## Future: Today plan integration (extension points, not built now)

- **Guided stage**: a `GuidedSession` stage `.game(GameKind)` would host
  `GameRoundView(kind:pool:config:clock:onFinish:onClose:)` with
  `pool: GamePool.make(targets: batchWords, filler: workspaceWords)`. The targets are the
  session's words (prompts, misses, `correctWordIDs`) and the filler supplies distractors and
  refills, so even a 3-word batch is playable when the workspace has ≥ 6 words.
  - It would use the guided header and route `onFinish` to `DailyStudyStore.recordGameRound`
    (knowledge steps, misses, green credit), and `onClose(GameAbandon)` to "leave stage".
  - The `GameStore` record update is optional there, so a guided round need not affect bests.
  - `GameRoundView` already owns pause/resume, the xmark, back-button hiding and the
    single-finish guarantee, so the host adds nothing. Inside `TodaySessionView` the guided
    header stays as the `safeAreaInset`, and the round's xmark replaces the session's back for
    that stage; `onClose` decides whether that leaves the stage or the session.
- **Daily workout of 3 games**: pick kinds from `GameKind.allCases` by `minimumWords` and
  `defaultConfig`, with `GameConfig.startLevel` for adaptive difficulty. `GameRecordBook`
  already keeps per-kind history.
- **Counting game answers toward the day**: partly exists now.
  - `DailyStudyStore.recordGameRound` is the single entry point for a round's effect on words
    and the day (knowledge steps, misses, green credits); a guided game stage would call it
    unchanged.
  - Counting plain correct answers as plan completions would be a `recordGameAnswers`
    sibling reusing `nextActivity`. It is not built, and it needs a decision on which outcomes
    count.
- **Weak-word decks**: `GamePool.make(targets: StudyProgress.hardWords(words), filler: words)`.
  Nothing in the engines assumes the whole workspace; only targets are scored.
- **What would change**: `GuidedSession` stage list/total, the `TodaySessionView` stage switch,
  `DailyPlan.dayCard` (fold `gameBeyondPlan`/credit into «+N за эту тренировку»), and the hero
  hint copy. The knowledge step (`KnowledgeProgressService.applyGameStep`) and the green credit
  (`gameMasteredIDs`) already exist and need no change.

## Open decisions (recommendation first)

All open decisions (OD-1…OD-17) are settled; see `## Decisions`. None remain open for this
batch.

## Approval

2026-12-02: approved by user (Revision 6), with three low plan-review notes folded in:
1. `UITestSyncRemote`: both hand-built `RemoteWordRecord` sites — `put(...)` (~:260) and
   `RemoteWordRecord.replacing(...)` (~:349) — carry `gameTierQuarters`/`gameTierBase`; a unit assertion
   checks that `replacing()` keeps the counter.
2. Deploy order: the migration is additive and safe for old clients, so apply and verify it in Supabase
   (plus security/performance advisors) BEFORE any device install of this build; applying it needs the
   user's separate go-ahead.
3. Risks: an old client moving a tier 2→3→2 without touching the counter leaves (quarters, base) matching
   again, so stored quarters can return; effect ≤ one early tier step, within the accepted concurrency risk.
