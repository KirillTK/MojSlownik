# Today guided session: ten-word batches, day progress, Listening translation, no tab bar in practice

Mode: full. Base: `0eea8fe` on `feature/today-guided-session` (PR #27, open), clean.
Follow-up to `.codex/plans/today-guided-session.md`. Its decisions still apply, except where this
plan says "overrides": D2 (goal-sized batches) becomes fixed ten-word batches, and D1 is narrowed
(a folder still narrows the session, but the hero numbers are now always the whole workspace's).

## Goal

Four fixes from phone feedback on the guided Today session:

1. **Folder scope, plan already done.** The hero shows the workspace plan state ("Выполнен"), the same
   as with "Все". "Learn more" takes new words from that folder only, never from the catalog.
2. **Ten-word sessions.** One hero tap gives at most 10 words (reviews and new words together; 50/50
   catalog/own with "Все"). The load (5/10/20/30) sets only the day's plan, not the session size.
   The hero shows progress for the day ("24 из 60 слов за сегодня"). The done screen shows a "Сегодня"
   card whose bar fills from the before value to the after value (no animation with Reduce Motion). The next tap gives the next batch
   until the plan is done, then "Learn more" (also 10).
3. **Listening feedback** shows the word and its translation ("Правильный ответ: sześć — шесть"),
   in the guided session and in the regular Listening mode.
4. **Tab bar** (Today / Dictionary, the floating bar) is hidden on every practice screen, so bottom
   buttons such as "Next question" are visible and reachable, also at AX5.

### Root causes (verified in source)

**Item 1: "No reviews" with an empty bar in folder scope.**

- `TodayView` builds the plan with `includesCatalog: selectedFolderID == nil && …`
  (`MojSlownik/Views/Today/TodayView.swift:38-45`). It then computes `progress` and `planSplit` over
  `words`, the folder's words (`TodayView.swift:30`, `:47`, `:52`).
- `plannedNewWords` is read from the whole workspace (`DailyStudyStore.swift:179-195`). Once other
  sessions have used the day's new words, it is `0`. Then `reviewWords(folderWords, plannedNewWords: 0)`
  drops every never-reviewed folder word (`DailyStudyStore.swift:129-136`). Nothing in the folder was
  completed today either.
- So `Summary(completed: 0, remaining: 0)`:
  - `heroLine` shows "No reviews" for `total == 0` (`TodayView.swift:255-257`);
  - `fraction` is 0, so the bar is empty (`DailyStudyStore.swift:14`, `TodayView.swift:163`);
  - `isDone` needs `completed > 0` (`DailyStudyStore.swift:16`), so there is no status (`TodayView.swift:186`).
- "Done" is therefore decided per scope. With "Все", the completed words of the whole workspace make
  `isDone` true. With a folder, only that folder's words count.
- The button reads "Learn more" through `offersKeepGoing` (`TodayView.swift:49-51`,
  `DailyStudyStore.swift:242-249`). The `.keepGoing` session in folder scope is already folder-only:
  - `fetched = includesCatalog ? … : []` (`DailyStudyStore.swift:316`);
  - `keepGoingBatch` with a nil quota falls back to `keepGoingWords(folderWords)` (`DailyStudyStore.swift:223-227`, `:197-203`).

  So the bug is in the display. The session is already folder-only and must stay so.

**Item 2: 63 words in one session.**

- `sessionPlan(.today)` takes `sessionReviewLimit` reviews (= the goal, 30) plus every planned new word
  (30) plus every catalog intro (`DailyStudyStore.swift:324-326`, `DailyPlan.swift:25-27`).
- `FlashcardsView.startSession` queues all of them (`FlashcardsView.swift:129-131`).
- `.keepGoing` is goal-sized (`DailyStudyStore.swift:229`).

**Item 3: the correct-answer feedback has no translation.**

- The only feedback is `ListeningPracticeView.feedbackView` (`ListeningPracticeView.swift:279-299`), shared
  by the regular mode and both guided stages (Написание = `.typing`, На слух = `.audio`).
- It shows `"Correct answer: \(question.correctAnswer)"` on a wrong answer and "Correct!" on a right one (`:281`).
- `ListeningQuestion` keeps `prompt` and `correctAnswer` (always `word.term`) but no translation
  (`ListeningQuestion.swift:16-21`, `:42-48`).

**Item 4: the floating menu is the system tab bar.**

- `RootTabView` puts Today and Dictionary in a `TabView` (`RootTabView.swift:80-89`). On iOS 26 that is
  the floating Liquid Glass tab bar.
- Practice screens are pushed inside each tab's `NavigationStack`. Entry points:
  - the hero → `TodaySessionView` (`TodayView.swift:269-270`);
  - "Other practice" → `FlashcardsView` / `QuizView` / `ListeningPracticeView` (`TodayView.swift:354-377`);
  - hard words → `FlashcardsView(.hardWords)` (`StudyProgressCard.swift:128`);
  - set sessions → `FlashcardsView(.set)` (`CatalogRoute.swift:19`, registered on both tabs).
- No screen hides the tab bar: there is no `.toolbar(.hidden, for: .tabBar)` in the app. It overlaps the
  last item of the scroll content, e.g. the listening "Next question" (`ListeningPracticeView.swift:149-160`).
- The FABs (`FloatingActionButtons`) are an overlay on each tab's root only (`TodayView.swift:99`), so
  they never show on pushed screens.

## Decisions (taken in this plan; implementer: do not revisit)

### User decisions (2026-11-30)

- **U1 (Q1): the daily goal is the day's plan:** reviews due today plus the load's new words, as
  recommended (P1).
  - **The unit is words, never "cards".** The user objected to "cards". All copy, specs and ACs say
    "24 из 60 слов за сегодня" / "24 of 60 words today".
- **U2 (P8): design direction B · Bar** (`mockups.html`, marked CHOSEN).
  - The Today hero keeps today's layout: the kicker, the big "N" + "of M words", a "today" caption
    line, the status, the split capsules, `MarkerProgressBar` and the CTA.
  - The done screen keeps its layout and adds a "Сегодня" card with the same bar, animating from the
    before value to the after value. Under the bar: "24 из 60 слов" and "+10 за эту тренировку", or
    "✓ Дневная цель выполнена" once the plan is done.
  - There is no ring anywhere. Reduce Motion: the bar is drawn at the final value, with no animation.
- **U3 (Q2):** a short last batch is not topped up (P2).
- **U4 (Q3):** the translation shows after **both** correct and wrong answers, in every Listening mode,
  regular and guided (P6).
- **U5 (Q4):** reviews come first within a batch (P2).

### Planning decisions

- **P1: the day goal is today's plan** (see Open question Q1 for the alternative). The hero's "N of M"
  stays what it is today, but always for the **whole workspace**:
  - M = the plan for the day = due and pending reviews + the day's new words from the load (5/10/20/30
    minutes → 5/10/20/30 new words, backlog rule unchanged) + catalog intros (with a catalog);
  - N = distinct words answered correctly today and not pending (flashcard Hard/Good/Easy, a correct
    answer in regular Quiz/Listening), unchanged semantics;
  - reinforcement answers never count (`affectsPlan: false`, unchanged).

  The hero line becomes "N of M words" + "today" ("N из M слов" / "за сегодня", U1). "Выполнен" means the workspace plan is done
  (`Summary.isDone`), whichever folder is selected.
- **P2: batch = 10 words** (`DailyPlan.sessionSize`):
  - reviews come first, pending ones first and then the most overdue (`DailyPlan.reviewBatch`);
  - the remaining slots take the plan's new words, split 50/50 by the existing `splitNewWords` rule:
    the catalog gets `floor(slots/2)`, own words get the odd slot, and a short side gives its slots to
    the other. Catalog words come before catalog entries (intros);
  - in folder scope there is no catalog and no split: the folder's planned new words, oldest first;
  - the last plan batch of the day can be smaller than 10. It is **not** topped up with extra new
    words (Q2);
  - once the scope's plan part is empty, the batch is the "Learn more" batch: up to 10 further new
    words. With "Все" they are split 50/50 between own words and catalog words + further entries; in
    folder scope they are the folder's own never-reviewed words, oldest first, with no catalog.
- **P3: hero button** (pure `DailyPlan.heroAction`):
  - no batch in scope → "Free practice";
  - the scope's batch is `.extra` → "Learn more". This applies whether or not the workspace plan is
    done, e.g. a folder whose plan words are all elsewhere while the workspace still has reviews left;
  - workspace plan done → "Learn more";
  - nothing completed today → "Start";
  - otherwise "Continue".

  Counts leave the button ("Start review · N" and "Continue · N" go away). A tap now serves at most 10
  words while N could be 35, so a count would mislead. The hero line and "Remaining: N" already show
  the day.
- **P4:** the hero opens `TodaySessionView(session: .today)` every time. `FlashcardSession.keepGoing`
  and the keep-going APIs are removed, because `.today` decides between the plan batch and the
  "Learn more" batch itself.
- **P5:** the done screen of the guided session shows a "Сегодня" card with the hero's bar, animated
  before → after, over the workspace plan (direction B, see U2).
- **P6:** Listening feedback shows `term — translation` on wrong **and** correct answers (Q3). The
  translation is never localized (domain data); the separator ` — ` is language-neutral, as in the
  guided step header (`TodaySessionView.swift:129`). The existing key "Correct answer: %@" is reused
  with the pair as its argument.
- **P7:** every practice screen hides the tab bar with `.toolbar(.hidden, for: .tabBar)`:
  `TodaySessionView`, `FlashcardsView`, `QuizView` and `ListeningPracticeView`. These four cover the
  guided session, Flashcards, Quiz, Listening, hard words and sets. After an answer, Listening scrolls
  "Next question" into view, so it is visible at AX5 without a manual scroll.
- **P8 (design direction):** B · Bar (U2). It is applied in the Design spec section below.
- **P9 — SUPERSEDED by U6/U7 (2026-12-01, see the Amendment A1 section at the end): M is the pinned slot plan.** Historical text:
- ~~P9 (orchestrator decision, revisable at approval): M grows with extra words.~~
  - `Summary.total = completed + remaining` (`DailyStudyStore.swift:13`, `:99-106`), so words answered
    after the plan is done (in "Learn more" or "Free practice") raise both N and M.
  - The hero then stays full and reads "20 of 20 words today · Completed", later "30 of 30 words
    today · Completed".
  - The done card takes its start value from `before`'s own fraction, clamped and never above the end
    value. So the bar never visibly drops, and an after-plan session shows a full bar with
    "+N this session".
  - "Daily goal reached" shows only in the session that completes the plan (before not done, after
    done).
  - The pure `DailyPlan.dayCard` holds these rules.

## Constraints (user instructions, verbatim)

> Follow-up к PR #27 (guided Today session). Четыре пункта по фидбеку с телефона:
>
> 1. Выбранная папка, план на сегодня уже выполнен. Пример: папка «Урок 4», в ней 14 новых слов. Дневная норма новых слов уже выбрана в других тренировках, план считается на весь воркспейс, поэтому в папке остаётся 0. Карточка плана пишет «No reviews» с пустой полосой, кнопка — «Learn more». Нужно: показывать, что план на сегодня выполнен (статус «Выполнен», как в режиме «Все»), а «Learn more» берёт новые слова именно из этой папки, без каталога.
>
> 2. Размер сессии и дневной прогресс. Сейчас при нагрузке 30 минут одна сессия даёт 63 карточки: до 30 повторов, 30 новых слов и карточки каталога. Нужно:
>    - одна сессия = всегда 10 карточек (повторы и новые слова вместе, 50/50 каталог/свои при «Все»);
>    - выбранная нагрузка (5/10/20/30) задаёт только дневную цель, а не размер сессии;
>    - на карточке Today — дневной прогресс к цели (кружок или полоса «24 из 60 за сегодня»);
>    - после десятки и закрепления (Викторина → Написание → На слух) — итог, где дневной кружок заполняется с анимацией (без анимации при Reduce Motion). Следующее нажатие на Today даёт следующую десятку, пока цель не выполнена; после неё — «Learn more».
>
> 3. «На слух»: после ответа в подсказке с правильным ответом показывать и перевод слова («Правильный ответ: sześć — шесть»). Это касается и сессии с Today, и обычного режима «На слух».
>
> 4. Меню (Today / Dictionary) на экранах практик. Плавающее меню видно во время сессии и перекрывает нижние кнопки, например «Next question» в «На слух» с вариантами ответа. Скрыть меню на всех экранах практик (сессия с Today, Карточки, Викторина, На слух, сложные слова, наборы) и проверить, что нижние кнопки видны и доступны, в том числе при крупном шрифте (AX5).
>
> Ограничения:
> - Ответы на закреплении по-прежнему не меняют расписание и уровень слова.
> - «Другие практики» ведут себя как раньше, кроме скрытого меню и перевода в «На слух».
> - Скриншоты для одобрения: светлая и тёмная тема, AX5.

User decisions after the task text (they override the text where they differ):
- the unit is words, never cards (U1);
- the progress element is the bar, not a ring (U2);
- the design gate is the HTML mockups at `.codex/plans/today-session-batches/mockups.html`, direction
  B chosen. There are no simulator screenshots; this overrides the screenshot line above and D8 of the
  prior plan.

From the launching agent: E2E tests use named `UITEST_FIXTURE` fixtures only. Unit tests cover all new
logic. Every string has en + ru, and dead keys are removed.

## Acceptance criteria

Each criterion names its check: **U** = unit test (MojSlownikTests), **E** = E2E (MojSlownikUITests),
**M** = manual check.

- **AC-1 (folder, plan done).** Setup: the workspace plan is done (the new-word goal was used elsewhere,
  no due reviews left) and the folder «Урок 4» holds never-reviewed words. Then:
  - the hero shows the same numbers as with «Все» (value "5 из 5. Осталось: 0", a full bar);
  - the status is «Выполнен»;
  - the button reads «Учить ещё»;
  - a tap opens a session with only that folder's never-reviewed words (≤ 10), and no catalog intro
    even when the catalog has entries.

  Checks: U `testTodayInFolderScopeAfterThePlanServesOnlyFolderNewWords`,
  `testDayStatusIsTheWorkspacePlanWhateverTheScope`; E
  `StudyPlanFlowTests.testFolderWithPlanDoneShowsCompletedAndLearnsFolderWordsOnly`.
- **AC-2 (folder, plan not done).** With a folder selected, the hero numbers, status and split always
  equal those of «Все». The session holds only folder words.
  Checks: U `testDayStatusIsTheWorkspacePlanWhateverTheScope`, `testTodayInFolderScopePlanBatchHasNoIntrosAndIsCapped`;
  E `StudyProgressFlowTests.testHardOnNewWordsKeepsTodayCompleted` (workspace values in folder scope).
- **AC-3 (ten-word batch).** A hero tap queues at most 10 words at the start (`sessionProgress`
  "Ответов: 0 из ≤10"; "Again" re-queues still add answers). A 12-word plan (2 reviews + 10 new)
  starts with exactly 10 (2 + 8); the next tap serves the remaining 2.
  Checks: U `testTodayBatchIsTenWithReviewsFirstPendingFirst`, `testFullDayOfBatchesCoversThePlanFiftyFifty`;
  E `StudyPlanFlowTests.testTodaySessionServesTenWords`.
- **AC-4 (composition).** In a batch:
  - pending reviews come first, then the most overdue, up to 10;
  - free slots go to the plan's new words, `floor(slots/2)` catalog (words before intros) and the rest
    own words with «Все», with a short side giving its slots to the other;
  - in folder scope there is no catalog and new words come oldest first;
  - over a whole day the batches cover exactly the plan, 50/50.

  Checks: U `DailyPlanTests.testBatchCounts*`, `testTodayBatchFillsFreeSlotsWithPlannedNewWordsFiftyFifty`,
  `testFullDayOfBatchesCoversThePlanFiftyFifty`.
- **AC-5 (Learn more / Free practice).**
  - With the workspace plan done and further new words (or, with «Все», catalog entries) in scope, the
    button reads «Учить ещё» and a tap serves up to 10 of them (50/50 with «Все», folder-only in a
    folder).
  - Whenever the scope's batch is `.extra`, the button reads «Учить ещё», even while the workspace plan
    is not done (a folder whose plan words are all elsewhere).
  - Without them the button reads «Свободная практика» (10 random scope words).

  Checks: U `testTodayAfterThePlanServesTenExtrasFiftyFiftyWithEntries`, `testBatchKind`, `testHeroAction`; E
  `StudyPlanFlowTests.testDailyPlanBatchAndLearnMore`.
- **AC-6 (button labels).** The labels are «Начать» (nothing completed today), «Продолжить» (plan not
  done), «Учить ещё» and «Свободная практика», with no count.
  Checks: U `DailyPlanTests.testHeroAction`; E `TodayFlowTests`/`FlashcardsFlowTests` («Начать»),
  `testFolderWithPlanDone…` («Учить ещё»).
- **AC-7 (day progress on the hero).** The hero shows a big N, then " из M слов" (plural-correct for M),
  then the caption «за сегодня». The bar shows N/M.
  - After the plan, M grows with extra words and the hero stays full with «Выполнен» (P9).
  - VoiceOver keeps "Повторено сегодня" with the value "N из M. Осталось: R".

  Checks: U `testAfterThePlanExtraWordsGrowBothNumbersAndStayDone`; E `todayProgress` values in
  `testTodaySessionServesTenWords`; M copy at AX5.
- **AC-8 (done "Сегодня" card).** Below «Повторено слов: N»:
  - a card with the kicker «Сегодня» and the hero's bar, filling from the start value to the end value
    of `DailyPlan.dayCard` after a 0.3 s delay;
  - the count line «24 из 60 слов» counts up with `numericText`;
  - the result line reads «✓ Дневная цель выполнена» in the session that completes the plan,
    «+N за эту тренировку» otherwise when N > 0, and nothing for N == 0;
  - after-plan sessions show a full bar with «+N за эту тренировку»;
  - Reduce Motion: final values at once, with no animation;
  - VoiceOver: one bar element, label «Сегодня», value "N из M. Осталось: R".

  Checks: U `DailyPlanTests.testDayCard*`; E guided test (`guidedDayProgress`, `guidedDayCount`,
  `guidedDayStatus`); M animation, Reduce Motion and VoiceOver.
- **AC-9 (reinforcement unchanged).** Quiz, Написание and На слух answers in the guided session change
  no FSRS state, tier, soft misses, `updatedAt` or completed/pending/introduced set, so neither the hero
  nor the done card moves because of them.
  Checks: U the existing PR #27 reinforcement test (`DailyStudyStoreTests`), kept green; E guided test's
  final «1 из 1».
- **AC-10 (Listening translation).** After any answer in Listening (regular mode and guided Написание
  and На слух; choices, translation typing, dictation), the feedback shows `term — translation`:
  - wrong: «Правильный ответ: sześć — шесть» (plus «Ваш ответ: …» for typed answers);
  - right: «Верно!» with «sześć — шесть» under it.

  Checks: U `ListeningQuestionTests.testQuestionCarriesTheTranslationInEveryMode`,
  `testAnswerWithTranslationJoinsTermAndTranslation` (these cover the correct-answer pair); E guided
  test (wrong listening «kot — кот») and `ListeningFlowTests` (regular, wrong); M a correct answer in
  regular Listening and in guided Написание / На слух (the pair shows under «Верно!»).
- **AC-11 (tab bar hidden).**
  - The tab bar is hidden on the guided session (every stage and the done screen), Flashcards, Quiz,
    Listening, hard words and set sessions, from Today and from Dictionary (sets).
  - It comes back after Back.
  - The set screen, the set list and other non-practice screens keep it.

  Checks: E guided test, `testTodaySessionServesTenWords` and `ListeningFlowTests` (hittable before the
  push, not hittable after it, hittable again after Back); M Quiz, hard words, set from Dictionary,
  iOS 17 and iOS 26.
- **AC-12 (bottom buttons at AX5).** At AX5, after a wrong Listening answer, «Дальше» scrolls into view,
  is hittable and advances. Grade buttons, «Проверить», the undo banner and «Назад к «Сегодня»» are
  reachable by scrolling, with nothing covering them.
  Checks: E `ListeningFlowTests.testWrongAnswerShowsTranslationAndNextIsReachableAtLargestText`; M the
  other buttons at AX5.
- **AC-13 (Other practice unchanged).** The Flashcards mode row (`.review`), Quiz, Listening, hard words
  and sets serve the same words as before; only the hidden tab bar and the translation differ.
  Checks: U `testReviewAndOtherSessionsStayUncapped` and the existing set/hard-words tests; E
  `FlashcardsFlowTests`, `QuizFlowTests`, `CatalogFlowTests` green.

## Design spec

**Direction: B · Bar, chosen from mockups.html (see Decisions U2).**
- Mockups: `.codex/plans/today-session-batches/mockups.html` (light/dark toggle, AX5 variant); B is
  marked CHOSEN.
- The unit in all copy is **words** (U1). There is no ring anywhere.

Tokens only (DESIGN.md, `Theme.swift`); no new colour or token.

### Today hero (changed: today's layout, new numbers and copy)

- **Structure (unchanged):** kicker, hero line, trailing status, split capsules, `MarkerProgressBar`,
  inverse CTA.
- **Data:** always the workspace plan (`DailyStudyStore.dayStatus`), whichever folder is selected.
- **Hero line:** a `VStack(alignment: .leading, spacing: 0)` of two lines.
  1. `Text("\(N)")` in the hero number style (`@ScaledMetric(relativeTo: .largeTitle)` 40, heavy,
     monospaced, `numericText`), followed by `Text(" of \(M) words")` (a plural key, see Copy) in
     `.title3.weight(.semibold)`, `appOnAccent` opacity 0.75.
  2. The caption `Text("today")` («за сегодня») in `.subheadline`, `appOnAccent` opacity 0.75.
  - Both lines wrap at AX sizes (`fixedSize(horizontal: false, vertical: true)`).
  - When M == 0, "No reviews" shows instead and there is no caption.
- **Status:** unchanged («Осталось: R», or a `Label` «Выполнен» with `checkmark`), now from the
  workspace summary.
- **Bar:** the existing `MarkerProgressBar(value: N/M)` shows the day's progress; its a11y is unchanged
  (label "Reviewed today", value "%lld of %lld. Remaining: %lld").
- **Split capsules:** unchanged (today's plan split). The mockup's "Next 10: …" capsules are not
  adopted; see Q5.
- **CTA:** labels per P3. Hints:
  - "Start" / "Continue": "Flashcards, then a quiz, spelling and listening with the same words" (existing);
  - "Learn more": "Learn more new words" (existing);
  - "Free practice": "Practice up to ten random words" (existing).
- **After the plan (P9):** extra words raise both N and M, so the hero stays full and reads
  "20 из 20 слов · за сегодня · Выполнен", then "30 из 30 …". M never shrinks within the day, and the
  bar never goes backwards.
- **AX5:** the existing stacking (status under the line, capsules stacked); nothing new.

### Guided done screen (changed: adds the "Today" card)

The `ScrollView` holds a `VStack(spacing: AppSpacing.l)` with padding `xl`. Top to bottom:
1. The `flag.checkered` tile (unchanged).
2. «Тренировка завершена» (`.title.bold`, `.isHeader`, focus target, id `guidedDone`), unchanged.
3. «Повторено слов: N», unchanged.
4. **The "Today" card** (new): `cardStyle()`, padding `AppSpacing.m`, full width, containing a
   `VStack(alignment: .leading, spacing: AppSpacing.xs)` of:
   - **Kicker:** `Text("Today")` («Сегодня», existing key) in the section header style (`.footnote.bold`,
     uppercase, tracking 0.6, `subtleText`), hidden from VoiceOver.
   - **Bar:** `MarkerProgressBar(value: shown)` with the default track (`appSecondarySurface`) and fill
     (`appAccentStrong`), height 8. It is one VoiceOver element (`.accessibilityElement()`), label
     "Today", value `"\(after.completed) of \(after.total). Remaining: \(after.remaining)"` (existing
     key), id `guidedDayProgress`.
   - **Count:** **one concatenated `Text`**, `Text("\(shownCount)") + Text(" of \(after.total) words")`
     (the same plural key as the hero, built the way `heroLine` is at `TodayView.swift:249-253`), in
     `.headline`, `appInk`, monospaced, `.contentTransition(.numericText())`, id `guidedDayCount`. Its
     XCUITest label is e.g. «1 из 1 слова».
   - **Result line** (id `guidedDayStatus`), from `DailyPlan.dayCard(...).result`:
     - `.goalReached` → `Label("Daily goal reached", systemImage: "checkmark")` in
       `.subheadline.weight(.semibold)`, `appMastery`;
     - `.gained(n)` → `Text("+\(n) this session")` in `.subheadline`, `subtleText`;
     - `.none` → nothing.
5. The score capsules, then "Back to Today" (unchanged).

**Contrast:**
- `appAccentStrong` fill on `appSecondarySurface`, the existing progress-bar pair.
- `appMastery` text on `cardBackground` is ≥ 4.5:1 in both appearances (DESIGN §2: success text).
- State is not colour-only: the count and the result text carry it.

**Motion:**
- `shown` starts at `dayCard.start` and `shownCount` at `before.completed`. The targets are
  `dayCard.end` and `after.completed`.
- `dayCard.start` is `before`'s own fraction, clamped to `0…end`, so the bar never visibly drops. An
  after-plan session (20/20 → 30/30) shows a full bar with "+10 this session" (P9).
- `onAppear` of the done stage:
  - without Reduce Motion: wait 0.3 s (a cancellable `Task.sleep`, so the stage transition finishes),
    then set them to the `after` values;
  - `MarkerProgressBar` animates its own value change with `.snappy(0.3)`;
  - the count uses `.animation(.snappy(duration: 0.3), value: shownCount)` with `numericText`.
- Reduce Motion: set the `after` values in `onAppear` at once; the bar already has no animation then,
  and the count gets none.
- `after` is computed only inside the done-stage subview `DayProgressCard`, never in
  `TodaySessionView.body` (the freeze precedent at `FlashcardsView.swift:42-44`).
- `onChange(of: after)` (the `@Query` catching up with a catalog word saved in another context) applies
  the same update.
- No haptic.

**AX5:** the card is full width; the count line and the result line wrap; everything scrolls.

### Listening feedback (changed; U4)

- The container is unchanged (mastery/error surface, radius control, padding 14, `.combine`). Add id
  `listeningFeedback`.
- `pair` = `question.answerWithTranslation`, i.e. `term — translation`.
- **Wrong answer:** `Label("Correct answer: \(pair)", systemImage: "xmark.circle.fill")`, then
  "Your answer: …" for typed modes, as today.
- **Correct answer:** `Label("Correct!", systemImage: "checkmark.circle.fill")`, then `Text(verbatim: pair)`
  (`.subheadline`, `appInk`, centred, wraps).
- This applies to every mode (choices, translation typing, dictation), regular and guided.
- Give the prompt `Text` (translation mode) id `listeningPrompt`.
- **Scroll to "Next question":** after `submit` sets `submittedAnswer`, call
  `proxy.scrollTo("listeningNextButton", anchor: .bottom)`.
  - Use `withAnimation(.smooth(duration: 0.25))`, or no animation with Reduce Motion.
  - The button gets `.id("listeningNextButton")` in addition to its accessibility identifier.

### Practice screens: no tab bar

Put `.toolbar(.hidden, for: .tabBar)` on the body of `TodaySessionView`, `FlashcardsView`, `QuizView`
and `ListeningPracticeView`. Bottom content then ends at the home-indicator safe area. No other chrome
changes: the navigation bar and Back stay.

### Copy (en → ru)

| Key | en | ru | Note |
|---|---|---|---|
| `Continue` | Continue | Продолжить | new |
| ` of %lld words` | **plural:** one " of %lld word", other " of %lld words" | **plural:** one " из %lld слова", few " из %lld слов", many " из %lld слов", other " из %lld слова" | new (hero line, done card) |
| `today` | today | за сегодня | new (hero caption; add a catalog comment, distinct from the "Today" title key) |
| `+%lld this session` | +%lld this session | +%lld за эту тренировку | new (done card) |
| `Daily goal reached` | Daily goal reached | Дневная цель выполнена | new (done card) |
| `Start review · %lld` | — | — | **remove** (dead) |
| `Continue · %lld` | — | — | **remove** (dead) |
| ` of %lld` | — | — | **remove** (dead, replaced by ` of %lld words`) |

- **Plural forms:** Russian uses the genitive after «из»: 1, 21 → «слова»; 2–4 and 5+ → «слов»;
  fractions → «слова». English: one → word, other → words.
- **Reused keys:** "Correct answer: %@", "Correct!", "Your answer: %@", "Today", "Completed",
  "Remaining: %lld", "%lld of %lld. Remaining: %lld", "Reviewed today".

### DESIGN.md updates (same change)

- **Today hero row:**
  - the numbers are always the workspace plan (a folder selection only narrows the session);
  - the hero line is «N из M слов» with the caption «за сегодня»;
  - CTA labels are «Начать» / «Продолжить» / «Учить ещё» / «Свободная практика», with no count;
  - a tap serves at most 10 words.
- **Guided done row:** add the "Сегодня" card (spec above, ids `guidedDayProgress` / `guidedDayCount` /
  `guidedDayStatus`, rules from `DailyPlan.dayCard`).
- **Today hero row, P9:** after the plan, extra words grow N and M together. The hero stays full with
  «Выполнен»; the done card shows a full bar and «+N за эту тренировку».
- **Motion table:** add "Done day bar | 0.3 s delay, then `MarkerProgressBar` `.snappy(0.3)` + numericText |
  final value, no animation".
- **Patterns:** add "Practice screens (guided session, flashcards, quiz, listening, hard words, set
  sessions) hide the tab bar; bottom actions must clear the home indicator only."
- **Components:** add a "Listening feedback" row with the `term — translation` line after every answer
  and the auto-scroll to «Дальше».
- **Floating buttons row:** keep it, but state "root tab screens only".

## Changes by file

### Services

**`MojSlownik/Services/Practice/DailyPlan.swift`**

- Remove `sessionReviewLimit(goalMinutes:)`.
- Add:

```swift
/// Words in one guided Today session (a plan batch or a "Learn more" batch).
static let sessionSize = 10

struct BatchCounts: Equatable {
    let reviews: Int
    let own: Int
    let catalog: Int
    var total: Int { reviews + own + catalog }
}

/// Reviews first (at most `size`), then the free slots split 50/50 by `splitNewWords`
/// (planned = goal = free slots, introducedCatalog 0): catalog floor(slots/2), own the odd slot,
/// a short side gives its slots to the other. Negative inputs count as 0.
static func batchCounts(size: Int = sessionSize, reviews: Int, own: Int, catalog: Int) -> BatchCounts

/// What the next hero tap serves in the selected scope.
enum BatchKind: Equatable { case plan, extra, none }

enum HeroAction: Equatable { case start, `continue`, learnMore, freePractice }

/// none → freePractice; extra → learnMore (whatever planDone); planDone → learnMore;
/// completedToday == 0 → start; else continue.
static func heroAction(planDone: Bool, completedToday: Int, batch: BatchKind) -> HeroAction

/// The done screen's "Today" card (P9). Pure; Ints only (no Store types in Services).
struct DayCard: Equatable {
    enum Result: Equatable { case goalReached, gained(Int), none }
    /// Bar start: before's own fraction, clamped to 0...end (never visibly drops).
    let start: Double
    /// Bar end: after.completed / after.total, clamped to 0...1 (0 when total is 0).
    let end: Double
    let result: Result
}
/// done = total > 0 && completed == total. goalReached when after is done and before was not;
/// else gained(after.completed - before.completed) when > 0; else none.
static func dayCard(beforeCompleted: Int, beforeTotal: Int, afterCompleted: Int, afterTotal: Int) -> DayCard
```

- Update the type's doc comment: the load sets the day's new words; sessions are `sessionSize`.

**`MojSlownik/Services/Practice/FlashcardSession.swift`**

- Remove `case keepGoing`.
- Doc for `.today`: "The guided Today batch: at most `DailyPlan.sessionSize` words of today's plan,
  or, once the scope's plan part is empty, of further new words."

**`MojSlownik/Services/Practice/ListeningQuestion.swift`**

- Add `let translation: String` to `ListeningQuestion`, set to `word.translation` in
  `question(for:among:format:)` for every mode.
- Add:

```swift
/// "term — translation" for the answer feedback; the term alone when the translation is blank.
var answerWithTranslation: String
```

The ` — ` separator is not UI copy (same pattern as the guided step header).

**`MojSlownik/Services/Practice/GuidedSession.swift`**

- `reinforcementLimit` stays 10. Add a doc line: it matches `DailyPlan.sessionSize`. No logic change.

**`MojSlownik/Services/UITestSupport/UITestFixtures.swift`** (DEBUG)

- `static let lesson4ID = UUID(uuidString: "00000000-0000-0000-0000-0000000000F5")!`. Not `…F4`: that
  is `lektion1ID` (`UITestFixtures.swift:44`). `…F5` is unused in app, unit and UI test sources.
- **New case `.todayBatches`**: pl ← ru, `dailyMinutes = 10`, no folders.
  - 12 never-reviewed own words (`repetitions 0`, `intervalDays 0`, `dueDate = createdAt`) with distinct
    Polish terms, e.g. kot, dom, woda, chleb, książka, mleko, ser, ryba, okno, stół, krzesło, drzwi.
    Each sits in an `// l10n:data` line.
  - 2 due reviews (`due: true`), e.g. jabłko, gruszka.
  - Plan: review load 2 ≤ 30, so 10 new are planned. M = 12, and the first batch is 2 reviews + 8 new.
  - Doc comment with those numbers.
- **New case `.folderPlanDone`**: pl ← ru, `dailyMinutes = 5`.
  - Folder "Урок 4" (`lesson4ID`, `// l10n:data`) with 3 never-reviewed own words (ser, ryba, okno).
  - 5 further never-reviewed own words (kot, dom, woda, chleb, książka) that `seedActivity` grades as
    reviewed today.
  - Doc: "launch with `UITEST_CATALOG=sample`. The workspace plan is done (5 of 5) and the folder holds 3
    new words beyond the plan."
- **New method:**

```swift
/// Today's activity a fixture starts with, written through the real store (no UI).
@MainActor func seedActivity(dailyStudy: DailyStudyStore, context: ModelContext, now: Date) throws
```

  - `.folderPlanDone`: fetch the active words and, for kot, dom, woda, chleb and książka, call
    `try dailyStudy.review(.easy, to: word, context: context, now: now)`. They become introduced and
    completed today; Easy keeps them out of today's reviews (FSRS due in days).
  - Every other fixture: no-op.

### App wiring

**`MojSlownik/MojSlownikApp.swift`**

- In `AppResources.uiTest`, right after `configuration.fixture.seed(...)`, call
  `try configuration.fixture.seedActivity(dailyStudy: resources.dailyStudy, context: resources.container.mainContext, now: now)`.

### Stores

**`MojSlownik/Stores/DailyStudyStore.swift`**

1. **Split `reviewWords`.** Add

   ```swift
   private func planParts(for words: [Word], plannedNewWords: Int?, quota: DailyPlan.NewWordQuota?, now: Date) -> (reviews: [Word], own: [Word], catalog: [Word])
   ```

   It holds the body of today's `reviewWords`:
   - `reviews` = `rest` (pending + due and not done, minus planned-new);
   - with a quota, `own` / `catalog` = the oldest per side, prefixed by the quota;
   - without a quota, `own` = the oldest planned-new prefixed by `plannedNewWords`, and `catalog = []`;
   - without a plan (`plannedNewWords == nil`), `reviews` = every current word and the other two are empty.

   `reviewWords(for:plannedNewWords:quota:now:)` returns `reviews + own + catalog`, the same order as
   now. **Remove the `reviewLimit` parameter.**
2. **Remove** `keepGoingWords`, `KeepGoingBatch`, `keepGoingBatch` and `offersKeepGoing`. Keep
   `hasExtraNewWords` and `extraNewWords`.
3. **Add:**

```swift
/// The hero and the done screen's Today card: the whole workspace's plan, progress and split (never a folder).
struct DayStatus: Equatable {
    let plan: TodayPlan
    let progress: Summary
    let split: PlanSplit
}
func dayStatus(goalMinutes: Int?, workspaceWords: [Word], includesCatalog: Bool,
               catalogEntries: (_ limit: Int) -> [CatalogEntry], now: Date = .now) -> DayStatus
```

   It runs `todayPlan(...)`, then `progress(for: workspaceWords, plannedNewWords: plan.planned, quota: plan.quota, catalogNewWords: plan.catalogCount)`
   and `planSplit` with the same arguments.

```swift
/// The plan as a scope sees it: unchanged for the whole workspace; for a folder no quota,
/// no intros and no catalog beyond the plan (the planned count stays the workspace's).
static func scopePlan(_ plan: TodayPlan, includesCatalog: Bool) -> TodayPlan

/// .plan when the scope's plan part (reviewWords) or the plan's intros are not empty; else .extra
/// when a plan exists and the scope has extra new words or (with a catalog) catalogHasMoreBeyondPlan;
/// else .none.
func batchKind(scopeWords: [Word], scopePlan: TodayPlan, now: Date = .now) -> DailyPlan.BatchKind
```

4. **`sessionPlan`:** the `case .review, .today, .keepGoing` branch becomes two cases.
   - `.review`: unchanged, uncapped:

     ```
     plan = todayPlan(...)
     words = reviewWords(for: scopeWords, plannedNewWords: plan.planned, quota: plan.quota)
     intros = plan.intros
     ```

     Free practice when empty, as now.
   - `.today`: the batch.
     1. `plan = todayPlan(…)`. Note `includesCatalog` is already false in folder scope, so `plan.quota`
        is nil and `plan.intros` is empty there.
     2. `parts = planParts(for: scopeWords, plannedNewWords: plan.planned, quota: plan.quota, now: now)`.
     3. If `parts` or `plan.intros` is not empty (**plan batch**):
        - `c = DailyPlan.batchCounts(reviews: parts.reviews.count, own: parts.own.count, catalog: parts.catalog.count + plan.intros.count)`;
        - `reviews = DailyPlan.reviewBatch(parts.reviews, pendingIDs: <today's pending>, limit: c.reviews)`;
        - `own = parts.own.prefix(c.own)`;
        - `catalogWords = parts.catalog.prefix(min(c.catalog, parts.catalog.count))`;
        - `intros = plan.intros.prefix(c.catalog - catalogWords.count)`.
     4. Else, if `plan.planned != nil` (**"Learn more" batch**):
        - `extra = extraNewWords(for: scopeWords, excluding: [], now: now)`, oldest first;
        - with `includesCatalog`:
          - `ownExtra = extra.filter { $0.catalogEntryID == nil }`;
          - `catalogExtra = extra.filter { $0.catalogEntryID != nil }`;
          - `entries = catalogEntries(nil, DailyPlan.sessionSize)`;
        - without it: `ownExtra = extra`, `catalogExtra = []`, `entries = []` (folder: no catalog, AC-1);
        - `c = batchCounts(reviews: 0, own: ownExtra.count, catalog: catalogExtra.count + entries.count)`;
        - the words and intros are prefixed as in step 3.
     5. Free practice when words and intros are both empty and `scopeWords` is not (unchanged rule).
        `order: .interleaved`.
   - Add a `pendingIDs(now:)` private helper if needed. Do not hash persistent IDs (Array methods only,
     docs/architecture.md).
5. Update the doc comments (`reviewWords`, `todayPlan`, `sessionPlan`) to the new rules.

### Views

**`MojSlownik/Views/Today/TodayView.swift`**

- Replace lines 38-53 with:

  ```swift
  let status = dailyStudy.dayStatus(goalMinutes: workspaces.active?.goalMinutes, workspaceWords: allWords,
                                    includesCatalog: workspaces.active != nil, catalogEntries: { … same closure … }, now: now)
  let scopePlan = DailyStudyStore.scopePlan(status.plan, includesCatalog: selectedFolderID == nil)
  let batch = dailyStudy.batchKind(scopeWords: words, scopePlan: scopePlan, now: now)
  let action = DailyPlan.heroAction(planDone: status.progress.remaining == 0, completedToday: status.progress.completed, batch: batch)
  ```

- Replace `catalogCount` with `status.plan.catalogCount` (the empty-day-card condition at `:65`).
- `todayHero(progress:split:action:hasScopeWords:)`: pass `status.progress` and `status.split`.
- `heroLine`:
  - change the suffix to `Text(" of \(progress.total) words")` (plural key);
  - wrap it in a `VStack(alignment: .leading, spacing: 0)` with the caption `Text("today")` per the Design spec;
  - keep "No reviews" without the caption.
- `practiceButton`:
  - `NavigationLink { TodaySessionView(folderID: selectedFolderID, session: .today) }`;
  - the label is a `switch action`: `"Start"`, `"Continue"`, `"Learn more"`, `"Free practice"`;
  - the hint follows the Design spec;
  - `.disabled(batch == .none && words.isEmpty)`;
  - drop `startsNewWordsOnly`.
- Sets carousel, Progress card and mode list: unchanged (still scoped by `selectedFolderID`).

**`MojSlownik/Views/Practice/TodaySessionView.swift`**

- Add `@Environment(DailyStudyStore.self)` and `@Environment(CatalogStore.self)`, and
  `private var allWords: [Word]` (`WorkspaceScope.words(storedAllWords, workspaceID:)`).
- Add `private func dayProgress(now: Date = .now) -> DailyStudyStore.Summary`. It calls
  `dailyStudy.dayStatus(...)` with `includesCatalog: workspaces.active != nil` and the same entries
  closure as TodayView: `catalog.entries(for:storedWords:excluding:[]:limit:)`.
- Add `@State private var dayBefore: DailyStudyStore.Summary?`. In `onAppear`, when it is nil:
  `dailyStudy.refresh()`, then `dayBefore = dayProgress()`.
- The done view keeps the `flag.checkered` tile and the title.
  - Insert a private `DayProgressCard` view (in this file; one screen only) after «Words reviewed».
  - It takes `before: Summary` and owns its own `@Query` words, the environment stores and the
    `dayStatus` call, so `after` is computed **only inside this subview** (only on the done stage),
    never in `TodaySessionView.body` (the freeze precedent at `FlashcardsView.swift:42-44`).
  - `dayCard = DailyPlan.dayCard(beforeCompleted:beforeTotal:afterCompleted:afterTotal:)`.
  - It holds `@State shown: Double` (starts at `dayCard.start`) and `@State shownCount: Int` (starts at
    `before.completed`).
  - `onAppear` and `onChange(of: after)` move them to `dayCard.end` / `after.completed` per the Design
    spec. The delay `Task` is cancelled on disappear.
  - The count is one concatenated `Text` (as `heroLine`) with id `guidedDayCount`.
  - Reuse `MarkerProgressBar`; do not add a new component.
  - `dayProgress()` in `TodaySessionView` is called only from `onAppear` (for `before`).
- Add `.toolbar(.hidden, for: .tabBar)` on the body.

**`MojSlownik/Views/Practice/FlashcardsView.swift`**

- `navigationTitle`: `case .review, .today: Text("Flashcards")` (`.keepGoing` is gone).
- Add `.toolbar(.hidden, for: .tabBar)` on the body.
- `startSession`: unchanged. `isFreePractice` still takes `prefix(10)`. The `.today` plan is already
  ≤ 10, so no extra cap is needed.

**`MojSlownik/Views/Practice/QuizView.swift`**

- Add `.toolbar(.hidden, for: .tabBar)` on the body.

**`MojSlownik/Views/Practice/ListeningPracticeView.swift`**

- Add `.toolbar(.hidden, for: .tabBar)` on the body.
- `questionView`: wrap the `ScrollView` in a `ScrollViewReader`.
  - Give the "Next question" button `.id("listeningNextButton")`.
  - Add `.onChange(of: submittedAnswer)`: when it becomes non-nil, scroll per the Design spec.
- Give the prompt `Text` (`:129`) `.accessibilityIdentifier("listeningPrompt")`.
- `feedbackView`:
  - wrong → `"Correct answer: \(question.answerWithTranslation)"`;
  - right → the "Correct!" label plus `Text(verbatim: question.answerWithTranslation)`;
  - add `.accessibilityIdentifier("listeningFeedback")` on the container.

### Resources and docs

**`MojSlownik/Localizable.xcstrings`**: per the Copy table:
- add 5 keys, en + ru;
- ` of %lld words` gets plural variations (en one/other; ru one/few/many/other);
- remove 3 dead keys.

**`DESIGN.md`**: per "DESIGN.md updates".

**`docs/architecture.md`**:
- **Guided Today session** (`:138-150`): one batch of ≤ 10 words (`DailyPlan.sessionSize`,
  `batchCounts`), the plan batch vs the "Learn more" batch, the done screen's "Today" bar over the workspace plan, and
  practice screens hiding the tab bar.
- **Study plan goal** (`:174-199`):
  - the hero numbers come from `dayStatus` over the whole workspace in every scope;
  - a folder narrows only the session;
  - replace the `keepGoing`/`reviewLimit` sentences with the batch rules and `heroAction`.
- **Word catalog › Plan math / Session** (`:217-231`): drop the `keepGoingBatch` / `offersKeepGoing` /
  `.keepGoing` mentions and describe the extras batch.
- **Practice row** (`:40`): Listening feedback shows `term — translation`.

### Test support (E2E side)

**`MojSlownikUITests/E2ETestCase.swift`**

- `Fixture`: add `todayBatches` and `folderPlanDone`.
- `launch(...)`: add `contentSize: ContentSize? = nil`. When set, append
  `["-UIPreferredContentSizeCategoryName", contentSize.rawValue]`.
- `enum ContentSize: String { case accessibility5 = "UICTContentSizeCategoryAccessibilityXXXL" }`,
  doc: "AX5".

## Reuse

- `DailyPlan.splitNewWords` (the 50/50 + short-side rule) inside `batchCounts`. There is no second split rule.
- `DailyPlan.reviewBatch` (pending first, most overdue), `extraNewWords`, `hasExtraNewWords`, `todayPlan`,
  `progress` and `planSplit`. `dayStatus` only composes them.
- The existing hero layout, `MarkerProgressBar`, `PrimaryButtonStyle(.inverse)` and the
  `sectionHeader` style.
- The done card reuses `MarkerProgressBar` and `cardStyle()`. There is no ring and no new component.
- Reused keys: "Correct answer: %@", "Correct!", "Your answer: %@", "Today", "Completed",
  "Remaining: %lld", "%lld of %lld. Remaining: %lld", "Reviewed today", "Learn more", "Free practice",
  "Start", the hints.
- `recordPracticeAnswer(affectsPlan: false)`, unchanged (AC-9).
- E2E helpers: `waitForLabel`, `waitForValue`, `waitForHittable`, `scrollTo`, `selectFolder` (move it
  from `StudyProgressFlowTests` into `E2ETestCase` so StudyPlanFlowTests can use it).

## Data compatibility

- No SwiftData model change. `DailyActivity` keeps its JSON shape, so no new field and no migration.
- Removing `FlashcardSession.keepGoing` touches no stored data (it is an in-memory enum).
- `Workspace.dailyMinutes` keeps its meaning: new words per day; nil → the 10-minute default
  (`WorkspaceStore.Option.goalMinutes`).
- No word is created, deleted or rewritten by the new logic. Catalog words are still created only by
  "Learn".

## Verification

### Unit tests (MojSlownikTests)

**`DailyPlanTests`**
- `testSessionSizeIsTen`.
- `testBatchCountsTakeReviewsFirstUpToTheSize`: (reviews 14, own 5, catalog 5) → (10, 0, 0).
- `testBatchCountsSplitFreeSlotsFiftyFiftyWithTheOddSlotToOwn`: (7, 5, 5) → (7, 2, 1); (0, 9, 9) → (0, 5, 5).
- `testBatchCountsShortSideGivesItsSlots`: (0, 2, 9) → (0, 2, 8); (0, 9, 0) → (0, 9, 0); (3, 0, 0) → (3, 0, 0).
- `testBatchCountsClampNegatives`.
- `testHeroAction`: covers all four outcomes, including:
  - `planDone` + `.none` → `freePractice`;
  - `planDone` + `.extra` → `learnMore`;
  - `planDone == false` + `.extra` (with `completedToday` 0 and > 0) → `learnMore`.
- `testDayCardGainedWithinThePlan`: 14/60 → 24/60 gives start 14/60, end 24/60 and `.gained(10)`.
- `testDayCardGoalReachedWhenThePlanCompletes`: 50/60 → 60/60 gives end 1 and `.goalReached`.
- `testDayCardAfterThePlanStaysFullAndShowsTheGain`: 20/20 → 30/30 gives start 1, end 1 and `.gained(10)`,
  not `.goalReached`.
- `testDayCardStartNeverExceedsEnd`: 10/10 → 10/12 (M grew by a new due word) gives start == end.
- `testDayCardNoGainAndEmptyTotals`: 3/5 → 3/5 gives `.none`; 0/0 → 0/0 gives start 0, end 0, `.none`.
- Remove `testSessionReviewLimitIsTheGoalOrTheDefault`.

**`SessionPlanTests`** (replace the `.today` cap tests at `:160-216`)
- `testTodayBatchIsTenWithReviewsFirstPendingFirst`: 14 due reviews (1 pending) + 5 planned new → 10
  reviews, the pending one included, no new words.
- `testTodayBatchFillsFreeSlotsWithPlannedNewWordsFiftyFifty`: 4 reviews + own planned 4 + catalog
  intros 4 → 4 reviews + 3 own + 3 intros (catalog words before intros when both exist).
- `testTodayLastPlanBatchIsNotToppedUpWithExtras`: plan has 3 words left and 5 extra new words exist → 3.
- `testTodayAfterThePlanServesTenExtrasFiftyFiftyWithEntries`: plan done (planned 0), 8 own extras,
  entries available → 5 own + 5 intros.
- `testTodayInFolderScopeAfterThePlanServesOnlyFolderNewWords` (**item 1 core**):
  - the workspace introduced 5 today (goal 5);
  - a folder holds 3 never-reviewed words and other words exist outside it;
  - the catalog closure returns entries;
  - → exactly the 3 folder words, `intros` empty.
- `testTodayInFolderScopePlanBatchHasNoIntrosAndIsCapped`: 12 due folder reviews → 10, no intros.
- `testTodayFreePracticeWhenNothingIsLeft`: unchanged semantics.
- `testFullDayOfBatchesCoversThePlanFiftyFifty` (**multi-batch day**):
  - Store fixture: goal 30 with a catalog (the entries closure returns ≥ 20 entries, excluding entries
    already created as words); 7 due reviews; 20 own never-reviewed words.
  - Initial M = 7 + 30 = 37 (review load 7 ≤ 90; quota 15 catalog / 15 own).
  - Loop until the batch is empty or it is free practice:
    - `plan = sessionPlan(.today, …, now: now)`;
    - assert `plan.words.count + plan.intros.count <= 10`;
    - for each intro, create the catalog word (a never-reviewed `Word` with that `catalogEntryID`,
      inserted and saved in the test context, as `addCatalogWord` does);
    - grade every word `.good` via `store.review(_:to:context:now:)`;
    - collect the ids.
  - Expected batches: 7 reviews + 1 catalog + 2 own; then 5 + 5; then 5 + 5; then 4 catalog + 3 own.
  - Assert:
    - the union has 37 distinct words: 7 reviews, 15 with `catalogEntryID`, 15 own;
    - `dayStatus(...).progress == Summary(completed: 37, remaining: 0)`;
    - `batchKind(...)` is `.extra` (5 own extras left).
- `testAfterThePlanExtraWordsGrowBothNumbersAndStayDone` (**P9**):
  - after the plan above (or a small goal-5 plan) is done, grade one `.today` "Learn more" batch;
  - assert `progress` grows to `(M + n, 0)`, `isDone` stays true and `fraction == 1`.
- Keep `testReviewAndOtherSessionsStayUncapped` (`.review` with 14 due → 14; hard words; set) and the
  existing set/hard-words tests.
- **`.keepGoing` references in this file:**
  - `:72` `testKeepGoingAddsTheBatchToThePlansIntros`: port it into
    `testTodayAfterThePlanServesTenExtrasFiftyFiftyWithEntries`.
  - `:138` (inside `testFolderScopeHasNoIntrosAndKeepsTheOldSelection`): replace `plan(.keepGoing, …)`
    with `plan(.today, …, includesCatalog: false)` and expect the 5 planned folder words (goal 5, ≤ 10),
    `intros` empty and `calls.values` empty (no catalog call). The folder after-plan case is
    `testTodayInFolderScopeAfterThePlanServesOnlyFolderNewWords`.
  - `:191` (inside `testReviewAndOtherSessionsStayUncapped`): delete the `.keepGoing` line.
  - `:248` `XCTAssertNil(FlashcardSession.keepGoing.replacementSet)`: delete the line.

**`DailyStudyStoreTests` / `CatalogPlanMathTests`**
- `testDayStatusIsTheWorkspacePlanWhateverTheScope`: `dayStatus` over the workspace words gives
  `Summary(5, 0)` and `isDone` when the goal was introduced elsewhere, while
  `progress(for: folderWords…)` would give (0, 0). This documents the item 1 root cause.
- `testScopePlanDropsQuotaIntrosAndCatalogForAFolder`.
- `testBatchKind`:
  - plan words in scope → `.plan`;
  - plan intros only → `.plan`;
  - folder with extras and planned 0 → `.extra`;
  - "All" with only `catalogHasMoreBeyondPlan` → `.extra`;
  - nothing → `.none`;
  - no plan (`planned == nil`) and no current words → `.none`.
- Port `testKeepGoingBatch*` (`CatalogPlanMathTests.swift:225-263`) to `.today` after the plan
  (50/50 split, short side, extra catalog words before further entries). Delete `testOffersKeepGoing`
  (`:279-295`) and `DailyStudyPlanTests.swift:185-211` (keep-going), replacing them with a
  `.today`-after-plan oldest-first test.
- Keep a regression test that reinforcement leaves the plan alone (AC-9). It already exists from
  PR #27; confirm it still passes.

**`ListeningQuestionTests`**
- `testQuestionCarriesTheTranslationInEveryMode`: choices, translation and dictation, for words entered
  on either side and for a German pair → `translation == word.translation`.
- `testAnswerWithTranslationJoinsTermAndTranslation`: "sześć — шесть"; a blank translation → "sześć".

**`UITestSupportTests`**
- `testTodayBatchesFixtureHasTwelveInThePlanAndATenCardFirstBatch`: through `AppResources.uiTest(.todayBatches)`,
  `dayStatus` → (0, 12), and `sessionPlan(.today)` gives 10 words: the 2 reviews + 8 new.
- `testFixtureNamesArePinned` (`UITestSupportTests.swift:31-34`): append "todayBatches" and
  "folderPlanDone" after "guidedCatalog", in declaration order. Mirror them in `E2ETestCase.Fixture`.
- `testFolderPlanDoneFixtureHasThePlanDoneAndThreeFolderWords`:
  - through `AppResources.uiTest` with the catalog `.sample` (`seedActivity` runs);
  - `dayStatus.progress == (5, 0)`, and `isDone`;
  - the folder's `sessionPlan(.today, includesCatalog: false)` gives 3 words and no intros;
  - `batchKind` is `.extra` in both scopes.
- Update `testDailyPlanFixtureHasGoalFiveSixNewWordsAndOneReview` (`:609`): replace the
  `keepGoingWords` assertion with `sessionPlan(.today)` → 6 words (plan < 10, not topped up). After
  marking them done, the `.today` batch has the 7th word.

The existing `SourceHygieneTests` and localization checks need no change.

### E2E (MojSlownikE2E, `xcuitest-e2e`; fixtures only, Russian UI)

**Tab-bar check pattern (AC-11)**, used in scenarios 1, 3 and 4. Let `todayTab = app.tabBars.buttons["Сегодня"]`.
1. **Before the push:** `waitForHittable(todayTab)`. This proves the query matches the real tab button,
   so the later "not hittable" result cannot come from a query that never matched.
2. **On the practice screen:** `XCTAssertTrue(todayTab.wait(for: \.isHittable, toEqual: false, timeout: Self.defaultTimeout), "tab bar still visible")`.
   Hidden or removed both count as not hittable.
3. **After returning to Today:** `waitForHittable(todayTab)` again (the bar comes back).

**New or changed scenarios:**

1. **`StudyPlanFlowTests.testTodaySessionServesTenWords`** (AC-3, AC-6, AC-7). About 2 taps.
   - `launch(.todayBatches)`.
   - Hero `todayProgress` value "0 из 12. Осталось: 12"; `practiceStartButton` label "Начать".
   - Tab-bar check step 1.
   - Tap it → `sessionProgress` value "Ответов: 0 из 10"; tab-bar check step 2.
   - `goBack()` → hero unchanged (`todayProgress` "0 из 12. Осталось: 12"); tab-bar check step 3
     (`waitForHittable(app.tabBars.buttons["Сегодня"])`).
2. **`StudyPlanFlowTests.testFolderWithPlanDoneShowsCompletedAndLearnsFolderWordsOnly`** (AC-1). About 5 taps.
   - `launch(.folderPlanDone, catalog: .sample)`, then `selectFolder("Урок 4")`.
   - `todayProgress` value "5 из 5. Осталось: 0"; `todayStatus` label "Выполнен"; `practiceStartButton`
     label "Учить ещё".
   - Tap it → `sessionProgress` "Ответов: 0 из 3", `flashcard` exists, and `catalogIntroCard` does not
     exist (`XCTAssertFalse(element("catalogIntroCard").exists)` after the flashcard appeared).
3. **`GuidedSessionFlowTests.testCardsThenQuizSpellingAndListeningKeepTodayDone`** (extend; AC-8, AC-10, AC-11).
   - Tab-bar check step 1 before tapping `practiceStartButton`, then step 2 once the flashcard stage
     shows (`Шаг 1 из 4`).
   - No E2E assertion on the correct spelling answer's feedback: its 4 s auto-advance makes that flaky.
     The correct-answer pair is covered by the unit tests and the AC-10 manual check.
   - In the На слух stage after "x": `waitFor(element("listeningFeedback"), "label BEGINSWITH 'Правильный ответ: kot — кот'", …)`.
   - On the done screen (no extra taps):
     - `waitForValue(element("guidedDayProgress"), equals: "1 из 1. Осталось: 0")`;
     - `waitForLabel(element("guidedDayCount"), equals: "1 из 1 слова")` (checks the plural key and the
       final value, also with no animation);
     - `waitForLabel(element("guidedDayStatus"), equals: "Дневная цель выполнена")` (the session completes
       the plan: 0/1 → 1/1).
   - After «Назад к «Сегодня»»: tab-bar check step 3 (`waitForHittable(app.tabBars.buttons["Сегодня"])`),
     then the existing hero assertions.
   - The rest is unchanged.
4. **New class `ListeningFlowTests`** (lands in the catch-all `dictionary` shard; no CI edit):
   `testWrongAnswerShowsTranslationAndNextIsReachableAtLargestText` (AC-10 regular mode, AC-11, AC-12).
   About 5 taps. Doc comment: two checks share one flow to stay inside the step budget.
   - `launch(.basicVocabulary, contentSize: .accessibility5)`. All words are tier 2, so Listening asks
     the translation-typing task, which is deterministic.
   - `waitForToday()`; tab-bar check step 1; `scrollTo(element("listeningModeRow"))`, tap.
   - Tab-bar check step 2.
   - `let prompt = element("listeningPrompt").label`.
   - Type "x" into `listeningAnswer` (`scrollTo` if needed), then `scrollTo` and tap `listeningCheckButton`.
   - `listeningFeedback` label: BEGINSWITH "Правильный ответ: " AND CONTAINS " — \(prompt)".
   - `waitForHittable(element("listeningNextButton"))` with no swipe (the auto-scroll), tap →
     `sessionProgress` "Ответов: 1 из 5".

**Existing tests to update** (label/value changes only):
- `TodayFlowTests.swift:18`, `FlashcardsFlowTests.swift:10`: "Начать повторение · 2" → "Начать".
- `StudyProgressFlowTests.testHardOnNewWordsKeepsTodayCompleted` (`:99-100`): the hero is now the
  workspace's, so the value is "4 из 5. Осталось: 1" (the hard word outside the folder stays due). The
  label stays "Свободная практика" (the folder has nothing left).
  - Move `selectFolder` to `E2ETestCase`.
  - If the computed numbers differ when run, re-derive them from the `studyProgress` fixture doc and
    assert the workspace values. Never assert the folder's.
- `StudyPlanFlowTests.testDailyPlanGoalAndKeepGoing`: expected unchanged (6 words, then "Учить ещё" →
  "Ответов: 0 из 1"). Rename it to `testDailyPlanBatchAndLearnMore`.
- `CatalogFlowTests`: no change expected. The plans have ≤ 10 words; "Начать" stays for nothing
  completed. Run the class to confirm.

**Run locally:**

```
-only-testing:MojSlownikUITests/StudyPlanFlowTests -only-testing:MojSlownikUITests/GuidedSessionFlowTests
-only-testing:MojSlownikUITests/ListeningFlowTests -only-testing:MojSlownikUITests/TodayFlowTests
-only-testing:MojSlownikUITests/FlashcardsFlowTests -only-testing:MojSlownikUITests/StudyProgressFlowTests
-only-testing:MojSlownikUITests/CatalogFlowTests -only-testing:MojSlownikUITests/QuizFlowTests
```

These run one at a time, on one simulator, with `-parallel-testing-enabled NO`. The full suite runs in
CI. Run `bash .github/scripts/check-e2e-shards.sh`.

### Build and checks

1. `xcodegen generate` (new file `MojSlownikUITests/ListeningFlowTests.swift`).
2. Build the `MojSlownik` scheme with `-onlyUsePackageVersionsFromResolvedFile`, with zero warnings.
3. Unit tests: `MojSlownikUnitTests`, `-parallel-testing-enabled NO`.
4. `scripts/check-localization.sh <DerivedData>`: no missing keys, no dead keys (5 added, 3 removed).
5. Restore `InfoPlist.xcstrings` if Xcode rewrote it (memory note); do not use `commit -a`.

### Manual checks

There is no screenshot approval step. The design is approved beforehand from `mockups.html`.
Check by hand that the implementation matches the chosen direction:
- light, dark and AX5;
- the done-card bar animation from the before value to the after value, with "+N this session" or
  "Daily goal reached";
- with Reduce Motion (Settings › Accessibility), the bar and count are drawn final at once;
- VoiceOver on the done bar (one element, label "Сегодня" and the value above) and on the feedback
  (the pair is read after both right and wrong answers);
- every visible copy says «слов»/words, never «карточек»/cards (U1).
- The tab bar returns after Back on iOS 17 and iOS 26 simulators, with no jump left on Today.
- The set session from Dictionary hides the tab bar.
- On the physical iPhone, the original scenario: «Урок 4» with the day's new words used elsewhere.

## Risks

- **Hero numbers no longer reflect the folder.** That is intended (item 1). The Progress card,
  `FolderPicker` progress and the session stay folder-scoped. If the user wants folder numbers back,
  that is a new decision.
- **`@Query` lag on the done card.** A catalog word created by "Learn" lives in another context. The
  bar's target is computed live and re-applied on change (`onChange(of: after)`), so it settles
  correctly. At worst the "after" value is briefly one word short.
- **`.toolbar(.hidden, for: .tabBar)` on iOS 17** can animate the bar back late on pop, or interact
  with `toolbarBackground(.visible, for: .tabBar)` on Today (`TodayView.swift:104`). Covered by the
  manual check on both OS versions. If it misbehaves, apply the modifier on the `NavigationLink`
  destination instead of inside the view (same effect, one place per entry point).
- **AX5 `scrollTo` on Today** may need more than 6 swipes to reach `listeningModeRow`. If so, add a
  `maxSwipes` parameter to `E2ETestCase.scrollTo` (default 6) rather than a longer timeout.
- **Free practice re-grades not-due words through FSRS** (existing behaviour), so free practice can raise
  N. Unchanged and accepted.
- **Removing `keepGoing` APIs** touches several test files. Port the 50/50 extra tests, do not just
  delete them, so the "Learn more" split stays covered.

## Open questions

Q1–Q4 are resolved by the user (Decisions U1, U3, U4, U5):
- **Q1:** the day's plan, counted in words;
- **Q2:** no top-up;
- **Q3:** the translation after both kinds of answers;
- **Q4:** reviews first.

- **Q5. Should the hero's split capsules show the next batch?**
  - Mockup B draws the hero's capsules as "Next 10: 4 reviews · 6 new" (the next batch's composition)
    instead of today's plan split («N повторений» / «K новых»).
  - The user's decision text describes B as "today's layout", so this plan keeps the existing capsules
    unchanged.
  - **Recommended: keep the existing capsules.** They describe the day, which matches the "N of M words"
    line. "Next 10" would need a new key, «Следующие 10:», and per-batch counts on the hero.
  - Confirm, or switch to "Next 10" before implementation.
- **P9 (superseded by U6/U7, Amendment A1): after the plan, M grows with extra words** (hero "20 of 20" → "30 of 30",
  «Выполнен»; the done card shows a full bar with "+N").
  - The alternative is to freeze M at the plan size and show "30 of 20". That would need a separate
    plan-size figure in `DayStatus` and changes to `dayCard`.
  - Recommended: keep P9.

## Decisions at approval (2026-11-30)

- **Q5:** keep today's day-split capsules («N повторений» / «K новых»); no "Next 10" capsules.
- **P9:** confirmed on 2026-11-30, then **superseded by U6/U7 on 2026-12-01** (Amendment A1).

## Approval

2026-11-30: approved by user.
2026-12-01: Amendment A1 (slot-based daily plan, U7) approved by user.

## Amendment A1: slot-based daily plan (U6 → U7)

Base: `3457dbf` on `feature/today-session-batches` (PR #28, CI green). This amendment **replaces P9**
and the word-id/entry-id snapshot that an earlier draft of A1 proposed. Everything else in the approved
plan stands, with these changes:
- **TodayView:** the TodayView restructure was reverted. TodayView keeps its original structure and
  `.toolbarBackground(.visible, for: .tabBar)`. A1 only adds calls to it.
- **iOS 17.5:** support was dropped. Tests run on an iOS 26 simulator; the deployment target is not
  touched.

### User decisions

- **U6 (2026-12-01):** "я хочу чтобы прогресс бар был именно дневной план и заполнялся относительно
  твоего прогресса дневного". The bar is the day's plan, fixed for the day, and off-plan work never
  moves it.
- **U7 (2026-12-01, approved): a slot-based daily plan, one per workspace, shared by every folder.**
  This supersedes the word-id snapshot parts of U6 and of the earlier A1 draft.
  - **Goal:** N = the load in minutes (5/10/20/30) = `DailyPlan.newWordGoal`.
  - **Pinning:** the day's first plan computation pins, per workspace:
    - `reviewSlots = min(reviews due today, N)`;
    - `newSlots = min(N, new words available)`, counting own words, plus catalog words with «Все».
    - The pin happens in `ensureDayPlan` (never from `body`, and `refresh(now:)` runs first).
  - M = `reviewSlots + newSlots`.
  - **Progress fills slots, not specific words:**
    - `reviewsDone = min(reviewSlots, distinct non-new words answered correctly today while due)`;
    - `newDone = min(newSlots, distinct new words learned today)`, in any folder, catalog included;
    - shown N = `reviewsDone + newDone`.
  - «Не помню» or a pending word moves that word out of done (N − 1). Reinforcement answers never count.
  - **The backlog rule is removed:** new words are always planned.
  - **Session order (10 words):**
    1. remaining review slots (pending first, then most overdue);
    2. remaining new slots (50/50 catalog/own with «Все»; in a folder, its own new words fill the shared
       new slots);
    3. «Продолжить» with due reviews beyond the slots (off-plan; never-reviewed words excluded);
    4. «Учить ещё» with new words beyond the plan;
    5. free practice.
  - Off-plan words never move the bar. The done card shows «+N сверх плана» once the plan is complete.
  - **Accepted examples:**
    - 10 min with 0 due → «0 из 10», full after 10 new words learned in any folder;
    - the next day with 6 due → «0 из 16»;
    - with 25 due → «0 из 20» (15 off-plan, via «Продолжить»);
    - 30 min with 80 due → «0 из 60».
  - A goal change mid-day re-pins the slots (done counts are kept). Each workspace uses its own slots.
    The day rollover clears them. Old stored activity decodes (optional field).

### Why the current code differs (verified)

- `Summary.total = completed + remaining` (`DailyStudyStore.swift:13-14`).
- `completedWords` counts **any** word completed today (`:99-106`).
- `remaining` is recomputed live from `reviewWords(...) + catalogNewWords` (`:73-78`). So off-plan work,
  words that become due later and pending off-plan words all move N and M.
- All due reviews join the plan without a cap.
- The backlog rule zeroes new words when the review load is above 3 × goal (`DailyPlan.swift:11`,
  `:114`; `plannedNewWordCount` at `DailyStudyStore.swift:180-195`).

### Design

**1. Pinned slots: storage.** Add a new Codable value in `Services/Data/ProgressRepositories.swift`:

```swift
/// Today's plan size for one workspace, pinned on the day's first plan computation (U7).
struct DaySlots: Codable, Equatable {
    let workspaceID: UUID
    let goalMinutes: Int
    let reviewSlots: Int
    var newSlots: Int
    /// When the slots were (re)pinned: reviews due later (dueDate > pinnedAt) are off-plan (U6).
    let pinnedAt: Date
}
```

- `DailyActivity` gets `var slots: [DaySlots]?`: optional, one entry per workspace. The synthesized
  `Codable` decodes a missing key as nil, so stored activity under `dailyStudyActivity.v1` still decodes
  (the same precedent as `introducedIDs` and `dueTodayAnsweredIDs`).
- `nextActivity` and `answerOnlyActivity` copy `activity`, so `slots` survives every answer.
- `refresh(now:)` at rollover replaces the activity, which clears `slots`.
- No SwiftData change. The earlier A1 draft's `DayPlanSnapshot`, `CatalogStore.entries(withIDs:for:)`
  and `offPlanCount` are **dropped**.

**2. Pure rules in `DailyPlan`** (unit-testable, Ints only):

```swift
/// U7: reviewSlots = min(reviewsAtPin, goal); newSlots = min(goal, newAvailable). nil goal → nil.
static func slots(goal: Int?, reviewsAtPin: Int, newAvailable: Int) -> (reviews: Int, new: Int)?
/// A1-D2: newSlots grows (never shrinks) only while the plan is not complete (completed < total).
static func grownNewSlots(current: Int, goal: Int, newAvailable: Int, completed: Int, total: Int) -> Int
/// N shown: min(reviewSlots, reviewsDone) + min(newSlots, newDone); M = reviewSlots + newSlots.
static func slotProgress(reviewSlots: Int, newSlots: Int, reviewsDone: Int, newDone: Int)
    -> (completed: Int, total: Int)
```

- **Remove the backlog rule:** delete `backlogFactor`. `plannedNewWords(goal:introducedToday:)` becomes
  `max(0, goal - introducedToday)` (the `reviewLoad` parameter is gone).
- Update the doc comments: "A review load above … empties the day's new words" and "`planned <= 0`
  (backlog rule, …)".

**3. Inputs, from existing `DailyActivity` sets.** No new per-answer state is needed.
- **`reviewsAtPin`** (new `private func reviewsAtPin(in:now:)`) counts reviews due **at pin time**:
  - non-new active words with `dueDate <= now` that are not completed today;
  - plus pending non-new words;
  - plus reviews already done today (the raw `reviewsDone` set below), so a mid-day re-pin keeps done
    work inside the slots.

  Reviews that become due after the pin are **off-plan** (U6: words due during the day are not added to
  M). The old end-of-day `reviewLoad` in `plannedNewWordCount` (`DailyStudyStore.swift:186-193`) only
  fed the backlog rule; with the rule gone, **delete it** together with the `reviewLoad` parameter.
- **`newAvailable`** at pin time: the active never-reviewed workspace words (own + catalog words), plus
  the words introduced today, plus, with a catalog, the available catalog entries. The entries come from
  the `catalogEntries(goal)` closure; asking for `goal` is enough because the cap is N.
- **`reviewsDone`:** distinct active workspace words in `completedIDs`, not in `pendingIDs`, in
  `dueTodayAnsweredIDs`, and not in `introducedIDs`.
  - This covers flashcard Hard/Good/Easy **and regular Quiz/Listening correct answers on words due
    today** (A1-D1: they count, as they complete the word today already).
  - A correct answer on a not-due word (free practice, Quiz on learned words) is not "due", so it never
    counts.
- **`newDone`:** distinct active workspace words in `introducedIDs` ∩ `completedIDs`, not in
  `pendingIDs`. Catalog intros count once learned and graded. A folder session counts the same way.
- **«Не помню» / a wrong answer** puts the word in `pendingIDs`, so it leaves done (N − 1), and the slot
  is open again. **Reinforcement** (`affectsPlan: false`) never touches these sets (unchanged).

**4. Store API** (`Stores/DailyStudyStore.swift`):

```swift
/// Pins today's slots for the workspace if none exist for today, or re-pins them when the goal
/// changed (A1-D3, recounting reviewsAtPin at re-pin time). Calls refresh(now:) first. While the plan
/// is not complete (completed < M) and newSlots < goal, it raises newSlots to min(goal, newAvailable now)
/// (grow-only, A1-D2). Once complete, adding words never changes the slots, so the bar never drops.
/// reviewSlots never change after the pin except on a goal re-pin.
func ensureDayPlan(workspaceID: UUID, goalMinutes: Int?, workspaceWords: [Word], includesCatalog: Bool,
                   catalogEntries: (_ limit: Int) -> [CatalogEntry], now: Date = .now) throws
```

- **Writes:** it writes only when something changes (`prepareSave`, then commit, as `review` does).
  Repository errors are logged by `LoggingDailyActivityRepository` and rethrown; callers use `try?`.
- **Scope helpers stay.** `progress(for:)` and `planSplit(for:)` keep their current meaning as
  documented scope helpers, used by the `.review` / `.set` scopes and their existing tests. Only
  `dayStatus` switches to the slot logic, so no mass rewrite of tests is needed.
- **Reads stay pure.** `dayStatus(...)` gains `workspaceID: UUID?`. It reads the pinned slots for today
  and that workspace, else computes **virtual** slots with the same rule (not stored). So `body` never
  writes, and the numbers match what the pin will store.
- **`dayStatus` returns:**
  - `progress = Summary(completed: N, remaining: M - N)`, through `slotProgress`;
  - `split = PlanSplit(reviews: reviewSlots, newWords: newSlots)`, so the capsules show the pinned slots
    and add up to M;
  - `plan`: a `TodayPlan` for the session math (below).
- **Callers, all outside `body`:**
  - TodayView: `refreshClock()` (on `onAppear` and scene `.active`), `onChange(of: workspaces.activeID)`,
    `onChange(of: workspaces.active?.goalMinutes)` and `onChange(of: allWords.count)` (day 1 / new words,
    for grow-only `newSlots`);
  - TodaySessionView: `onAppear`, before `dayBefore` is captured.

**5. Sessions** (`sessionPlan(.today)`, `batchKind`, `heroAction`). At most 10 words, no top-up.
Workspace-level counts:
- `openReviews = max(0, reviewSlots - reviewsDone)`;
- `openNew = max(0, newSlots - introducedToday)`. The planned count includes pending introduced words,
  so a pending new word does not open a second new slot.

**`todayPlan`** uses `planned = openNew` in place of `plannedNewWordCount`. The 50/50 quota keeps the
existing per-day rule (`newWordQuota` with goal N).

**One function for both the hero and the session:**

```swift
/// Steps 1–3 below; the only source of what the next tap serves.
private func nextBatch(scopeWords: [Word], plan: TodayPlan, slots: DaySlots, includesCatalog: Bool,
                       catalogEntries: (_ limit: Int) -> [CatalogEntry], now: Date)
    -> (kind: DailyPlan.BatchKind, words: [Word], intros: [CatalogEntry])
```

- `batchKind(...)` returns `nextBatch(...).kind`. It gains the `catalogEntries` closure, which only asks
  for `sessionSize` entries in step 3.
- `sessionPlan(.today)` uses `words` / `intros`, then the free-practice rule.

The steps, in order, over the scope words:
1. **Plan batch (`.plan`).** Built from `planParts(scope, plannedNewWords: openNew, quota:)`. Plan
   reviews are the `reviews` part with `dueDate <= slots.pinnedAt` or pending. Later-due words are not
   plan reviews (U6). The reviews are limited:
   - `reviewBatch(parts.reviews, pendingIDs:, limit: openReviews + pendingNewInScope)`. Pending first,
     then the most overdue. Pending new words are served but take no review slot;
   - new words: `batchCounts` over the remaining free slots, 50/50 with «Все» (catalog words before
     intros); a folder has no catalog;
   - `.plan` when this yields anything.
   - In a folder, the folder's new words fill the shared `openNew`.
2. **Off-plan (`.offPlan`), defined here only.** Only when step 1 is empty:
   - `planParts(scope, plannedNewWords: 0, quota: nil).reviews`: current non-new words (due now, not
     done) and every pending word. The never-reviewed, non-pending words are excluded by planned-new 0,
     since `dueDate = createdAt` at `Word.swift:63`;
   - served by `reviewBatch(limit: 10)`;
   - covers:
     - due reviews beyond `reviewSlots`;
     - reviews that became due after the pin;
     - pending words outside the plan, e.g. a non-new word answered «Не помню» in free practice that
       was never due today.
3. **"Learn more" (`.extra`).** Only when steps 1 and 2 are empty: never-reviewed words beyond the plan
   (`extraNewWords`) plus, with «Все», catalog entries, split 50/50. Unchanged code.
4. **Free practice:** unchanged.

**`heroAction`**, in order:
1. `.none` → free practice;
2. `.extra` → «Учить ещё»;
3. `.offPlan` → «Продолжить»;
4. plan done → «Учить ещё»;
5. completed 0 → «Начать»;
6. else «Продолжить».

`.review`, `.set` and `.hardWords` are unchanged (AC-13).

**6. Bar invariant.** Answers beyond the slots cannot move the bar, because both terms are capped by
`min(...)`: off-plan due reviews, «Учить ещё» words and free practice. A due review answered after the
review slots are full adds nothing. Sessions never serve a later-due word as a plan review (step 1
filters on `pinnedAt`). If one is answered elsewhere (e.g. regular Quiz) while review slots are still
open, it fills a slot: progress counts slots, not words (U7), and this is accepted.

**7. Goal change, workspaces and rollover.**
- **Goal change:** the next `ensureDayPlan` re-pins both slots with the new goal, from `reviewsAtPin`
  recounted at re-pin time and the current `newAvailable` (a new `pinnedAt`). The done counts are derived from the activity sets, so
  they are kept.
- **Workspaces:** slots are keyed by `workspaceID`; switching back the same day keeps them.
- **Rollover:** `refresh` clears them.

**8. Hero.** The layout and copy are unchanged ("N из M слов", «за сегодня», status, capsules, bar).
- After the plan it stays «M из M · Выполнен».
- **M == 0** (no reviews due, no new words, no catalog) keeps «Нет повторений» with no caption, status
  or fill. The CTA then follows `heroAction`: «Продолжить» for off-plan due words, «Учить ещё» or
  «Свободная практика». An empty plan was never completed, so it does not say «Выполнен».

**9. Done card** (`DailyPlan.dayCard`, `DayProgressCard`):
- Signature: `dayCard(beforeCompleted:beforeTotal:afterCompleted:afterTotal:gradedCorrectly:)`.
  `gradedCorrectly` is the number of distinct words graded Hard/Good/Easy on flashcards in this session
  (from `results`).
- `Result` adds `.beyondPlan(Int)`. Priority:
  1. `.goalReached` (after done, before not done);
  2. `.gained(n)` (n = after − before > 0, shown as «+N за эту тренировку»);
  3. `.beyondPlan(k)`, only when after is done, with `k = gradedCorrectly - max(0, after.completed - before.completed)`
     and k > 0 (shown as «+K сверх плана» on a full bar);
  4. `.none`.
- An Again that lowers N lets the bar step down (start ≤ end, clamped). This is accepted (N − 1).

**10. Copy (en → ru).**

| Key | en | ru | Note |
|---|---|---|---|
| `+%lld beyond the plan` | +%lld beyond the plan | +%lld сверх плана | new, no plural |

No key becomes dead.

**11. Docs.**
- `DESIGN.md`, Today hero row: M = pinned review + new slots; only plan slots fill the bar; M == 0 →
  «Нет повторений»; after the plan «M из M · Выполнен». Guided done row: «+K сверх плана». Remove the P9
  wording.
- `docs/architecture.md`:
  - Study plan goal (`:174-199`):
    - the slots replace the "plan set" and the backlog rule (`:183`);
    - replace the stale `:185` sentence "after the plan, words answered grow both N and M";
    - update the `batchKind` kinds list (`.plan`, `.offPlan`, `.extra`, `.none`) and the `heroAction`
      labels;
  - Word catalog › Plan math (`:212`): drop "0 under the backlog rule" from `plannedNewWordCount`; the
    planned count is now `openNew`;
  - Daily progress: done counts and pending → N − 1;
  - Non-obvious constraints: `body` never pins.

### Amended acceptance criteria

- **AC-7 (replaced).** The hero shows N from M, where M = pinned `reviewSlots + newSlots` for the
  workspace and N = capped done slots.
  - Accepted examples: 10 min / 0 due → «0 из 10»; 6 due → «0 из 16»; 25 due → «0 из 20»; 30 min / 80 due
    → «0 из 60».
  - "Due" means due **at pin time** (`dueDate <= now`, or pending). Reviews that become due later in
    the day are off-plan («Продолжить») and never added to M.
  - Folders show the workspace's numbers.
  - After the plan the hero stays «M из M · Выполнен».

  Checks: U `testSlotExamplesFromTheUser`, `testHeroIsTheWorkspaceSlotsInEveryFolder`; E
  `StudyPlanFlowTests`.
- **AC-8 (amended).** The result line reads «✓ Дневная цель выполнена», else «+N за эту тренировку»,
  else (plan done) «+K сверх плана» on a full bar, else nothing.
  Checks: U `DailyPlanTests.testDayCard*`; E the guided test (goal reached); M an after-plan session.
- **AC-14 (new): slot plan.**
  - (a) Slots are pinned once per day and workspace. Another `ensureDayPlan` keeps them, except that
    `newSlots` grows when new words appear **while the plan is not complete** (A1-D2). Once complete,
    adding words never lowers the bar.
  - (a2) `reviewSlots` counts reviews due at pin time. A review that becomes due later is off-plan.
  - (b) New words learned in any folder fill the shared new slots.
  - (c) The backlog rule is gone: 80 due at 30 min plans 30 reviews and 30 new.
  - (d) Off-plan due reviews, «Учить ещё» words and free practice never move N or M once their slots
    are full.
  - (e) A correct regular-Quiz/Listening answer on a word due today counts as a done review; on a not-due
    word it does not.
  - (f) «Не помню» on a done word gives N − 1.
  - (g) Reinforcement answers change nothing.
  - (h) A goal change re-pins and keeps the done counts.
  - (i) Each workspace has its own slots.
  - (j) Rollover clears the slots.
  - (k) Old stored activity decodes.
  - (l) M == 0 shows «Нет повторений» with the right CTA.
  - (m) Sessions follow the order: plan reviews → plan new → «Продолжить» off-plan due → «Учить ещё» →
    free practice.

  Checks: U one test each (below); E `QuizFlowTests` (e: off-plan, not due), `StudyPlanFlowTests` (d).
- **AC-3/4/5** stay; their sources are now `openReviews` / `openNew` (no backlog).

### Unit tests (MojSlownikTests)

**`DailyPlanTests`:**
- `testSlotsCapReviewsAtTheGoalAndNewAtAvailability`: (0 due, goal 10, 50 available) → (0, 10);
  (6, 10, 50) → (6, 10); (25, 10, 50) → (10, 10); (80, 30, 100) → (30, 30); (0, 10, 4) → (0, 4);
  nil goal → nil.
- `testSlotProgressCapsEachSide`: reviewsDone 15 with 10 slots counts 10; newDone over newSlots is
  capped.
- `testPlannedNewWordsHasNoBacklogRule`: goal 5, 0 introduced → 5, whatever the review load (the
  parameter is gone).
- `testDayCardBeyondThePlanOnlyWhenDone`, `testDayCardPriority`, `testDayCardAgainMayStepDown`.
- `testHeroAction` adds `.offPlan` → `.continue`.

**`DailyStudyStoreTests` / `DailyStudyPlanTests`** (in-memory repository, fixed `now`):
- `testSlotExamplesFromTheUser`: the four accepted examples through `dayStatus`.
- `testEnsureDayPlanPinsOnceAndKeepsReviewSlots`: a newly due review after the pin leaves M unchanged.
- `testReviewSlotsCountReviewsDueAtPinTimeOnly` (a2):
  - fixed `now` = 09:00; one review due at 08:00 and one due at 15:00 the same day;
  - pin at 09:00 → reviewSlots 1;
  - at 16:00 (`now` + 7 h) M is unchanged, and once the plan review is done, `batchKind == .offPlan`
    serves the 15:00 word;
  - a goal re-pin at 16:00 counts 2 (recounted at re-pin time).
- `testNewSlotsGrowWhenNewWordsAppear`: (0, 0) on an empty day; after 3 words are added, `ensure` →
  newSlots 3; after 20 → 10 (cap). They never shrink.
- `testNewSlotsDoNotGrowOnceThePlanIsComplete`: plan 3/3 done (newSlots 3); add 5 new words, `ensure` →
  newSlots stays 3 and progress stays (3, 0), `isDone`. `DailyPlan.grownNewSlots` gets its own
  `DailyPlanTests` case for completed == total vs completed < total.
- `testLearningInAFolderFillsTheSharedNewSlots` (b).
- `testBacklogNoLongerEmptiesNewWords` (c): 80 due at 30 min → `openNew` 30 and the plan batch includes
  new words once the review slots are done.
- `testOffPlanAnswersDoNotMoveTheBar` (d): after the plan is full, grade an off-plan due review, a
  «Учить ещё» word and a free-practice word → progress unchanged.
- `testQuizOnADueWordCountsAndOnANotDueWordDoesNot` (e).
- `testAgainMovesADoneWordBack` (f).
- `testReinforcementDoesNotCount` (g): extend the existing PR #27 test to assert progress is unchanged.
- `testGoalChangeRePinsAndKeepsDoneCounts` (h).
- `testSlotsArePerWorkspace` (i).
- `testRolloverClearsSlots` (j): pin, `refresh(now: tomorrow)` → no stored slots; the next pin uses
  tomorrow's load.
- `testEnsureDayPlanRefreshesBeforeWriting`: the store's activity is from yesterday; `ensure(now: today)`
  stores today's slots without yesterday's sets.
- `testActivityWithoutSlotsDecodes` (k): legacy JSON (extend the `LegacyActivity` precedent at
  `DailyStudyStoreTests.swift:266-272`) decodes with `slots == nil`; with slots it round-trips.
- `testEmptyPlanShowsNoReviewsAndContinueForOffPlanDue` (l).
- `testDayStatusInBodyNeverWrites`: a spy repository sees no `prepareSave` from `dayStatus`.

**`SessionPlanTests`:**
- `testSessionOrderPlanReviewsPlanNewOffPlanThenLearnMore` (m): 25 due + 15 new at 10 min →
  - batch 1 has 10 reviews;
  - after they are graded, batch 2 has 10 new (5/5 with a catalog);
  - then `.offPlan` with 10 of the 15 off-plan due;
  - then 5 more;
  - then `.extra`.
- `testPendingNotDueReviewWithFullSlotsIsOffPlanAndServed`:
  - review slots are full (done);
  - a non-new word that was not due today gets «Не помню» in free practice (so it is pending);
  - → `batchKind == .offPlan`, and `sessionPlan(.today)` serves exactly that word;
  - both come from the one `nextBatch` function.
- `testOffPlanExcludesNeverReviewedWords`: a plan that is full, plus never-reviewed words outside it →
  `.extra`, not `.offPlan`; a pending never-reviewed word → `.offPlan`.
- `testPendingNewWordDoesNotOpenASecondNewSlot`.
- Update `testFullDayOfBatchesCoversThePlanFiftyFifty` (goal 30, 7 due): M = 7 + 30 = 37 is unchanged.
  Assert the pinned slots and the final `(37, 0)`.
- Replace `testAfterThePlanExtraWordsGrowBothNumbersAndStayDone` (P9) with
  `testAfterThePlanExtraWordsLeaveTheBarFull`.

**Existing tests that assert the backlog rule and must change** (rewrite to the no-backlog rule, or
delete):
- `DailyPlanTests.swift:10` (`backlogFactor == 3`): delete.
- `DailyPlanTests.swift:20-24` `testPlannedNewWordsAndBacklogBoundary`: becomes
  `testPlannedNewWordsHasNoBacklogRule`.
- `DailyPlanSplitTests.swift:43` `testNothingIsPlannedUnderTheBacklogRuleOrWhenTheGoalIsReached`: keep
  only "goal reached → .zero".
- `DailyStudyPlanTests.swift:103-133`: `testBacklogOverThreeGoalsEmptiesTheNewWordsAndStaysSoAfterAnswering`
  is deleted or inverted to "new words stay planned"; `testFifteenReviewsAreNotABacklog…` is deleted
  (its end-of-day "stable load" no longer exists). It is replaced by
  `testReviewSlotsCountReviewsDueAtPinTimeOnly`.
- `DailyStudyPlanTests.swift:261` `testSplitUnderBacklogHasNoNewWords`: becomes "split = (reviewSlots,
  newSlots)".
- `CatalogPlanMathTests.swift:56` (the "the backlog rule plans 0" message) and `:107`
  `testQuotaIsNilWithoutAPlanAndZeroUnderTheBacklogRule`: keep the nil-plan case; the zero case comes
  from "goal reached".
- `SessionPlanTests.swift:155`: its comment mentions the backlog; reword it, the assertions stand.
- `UITestFixtures.swift:41` (doc comment "below the backlog limit"): reword.

### E2E and fixtures

Expected values under U7. All run on an iOS 26 simulator with `-only-testing`.

| Test / fixture | Expectation |
|---|---|
| `todayBatches` (10 min, 2 due, 12 new) | M = 2 + 10 = 12: «0 из 12», first batch 10. Unchanged. |
| `dailyPlan` (5 min, 1 due, 6 new) / `testDailyPlanBatchAndLearnMore` | M = 6. After «Учить ещё» and grading the extra card, then Back at «Шаг 2», `todayProgress` stays "6 из 6. Осталось: 0", «Выполнен» (AC-14d). |
| `folderPlanDone` (5 min, 5 introduced via `seedActivity`, folder 3 new) | newSlots = min(5, 3 + 5) = 5, reviewSlots 0: «5 из 5», «Выполнен», «Учить ещё». Unchanged. `seedActivity` also calls `ensureDayPlan` after the reviews (through the real store) so the pin exists at launch. |
| `guidedSession` (5 min, kot new) | M = 0 + min(5, 1) = 1: «1 из 1», goal reached. Unchanged. |
| `basicVocabulary` / `QuizFlowTests` | M = 0. After the quiz on not-due words, `todayProgress` stays "0 из 0. Осталось: 0" (AC-14e). The assertion changes from `"\(correct) из 5…"`. |
| `dueForReview` / `TodayFlowTests`, `FlashcardsFlowTests` | 2 due, 0 new: «Осталось: 2», "2 из 2". Unchanged. |
| `catalogStart`, `catalogSets` / `CatalogFlowTests` | newSlots 5 (catalog available): «5 новых». Unchanged. |
| `studyProgress` / `testHardOnNewWordsKeepsTodayCompleted` | **Fixture change** (`UITestFixtures.swift:295-297`): хлеб is due at `calendar.date(byAdding: .hour, value: 36, to: calendar.startOfDay(for: now))`, i.e. clearly tomorrow at 12:00. reviewSlots = due at pin = the hard word only = 1; newSlots = min(10, 4) = 4; M = 5. The test keeps "4 из 5. Осталось: 1" with **no clock logic**. Verified still true: `UITestSupportTests.swift:96-99`: forecast tomorrow 1 (хлеб is > now and < start + 2 days) and week 2 (хлеб, окно); breakdown unchanged (хлеб stays learning); `dueDate <= now` count 5. Update the fixture doc comment ("forecast tomorrow 1 / week 2" still holds). |

`UITestSupportTests.testFolderPlanDoneFixture…`: also assert the stored slots `(review 0, new 5)`. The
fixture-name list is unchanged.

### Risks

- **Pin timing.** Before the first `ensureDayPlan` of a day, the hero shows virtual slots computed by the
  same rule, so the numbers do not jump. A failed write is retried on the next event.
- **Slots, not words.** A review that became due later can fill a review slot while an originally due
  review stays due; the latter is then served off-plan. This is accepted by U7.
- **Device-local slots** (like all `DailyActivity`). A second device pins its own.

### Open questions (recommendation first)

- **A1-D1: do regular Quiz/Listening correct answers on due words count as done reviews?**
  **Recommended: yes** (via `dueTodayAnsweredIDs`). They already complete the word today.
- **A1-D2: should `newSlots` grow when new words appear later the same day?** **Decided: yes, up to N,
  never down, and only while the plan is not complete.** Otherwise day 1 (an empty workspace with no catalog) would stay «0 из 0» all day after
  the user scans words.
  - Alternative: pinned once.
- **A1-D3: goal change mid-day.** **Recommended: re-pin both slots** (U7), and keep the done counts.
- **A1-D4: the hero label for the off-plan due batch.** «Продолжить» (U7).

### U8: the plan is N words in total (2026-12-01, user decision, supersedes "M = reviewSlots + newSlots ≤ 2N")

The user expected «6 из 30» at 30 min and «6 из 10» at 10 min. The load N is the TOTAL number of plan
words for the day: reviews (reinforcing known words) and new words together.

- Split in half with spillover: reviewTarget = floor(N/2), newTarget = N - reviewTarget (the odd slot
  goes to new words). r = min(reviews due at pin, reviewTarget); n = min(new available, newTarget);
  spare = N - r - n is filled from reviews first (up to the due count), then from new words (up to available).
  M = r + n ≤ N.
- Examples (N = 10): 40 due → 5+5; 2 due → 2+8; 0 due → 0+10; no new words left → 10 reviews.
  N = 5, 40 due → 2+3.
- newSlots growth (while the plan is incomplete) is capped at N - reviewSlots.
- Load picker copy: "%lld new words a day" becomes "%lld words a day" / "%lld слов в день" (plural forms),
  so the picker matches the bar. Remove the dead key.
- Everything else in A1/U7 is unchanged (pinning, per-workspace slots, off-plan «Продолжить», «+N сверх плана»).
