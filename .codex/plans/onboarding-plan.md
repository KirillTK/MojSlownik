# Phase 2: wizard and study plan settings (`feature/onboarding-plan`)

Base: `51d4a1e`. Umbrella: [feedback-roadmap.md](feedback-roadmap.md) › Phase 2; tracker:
[feedback-todo.md](feedback-todo.md). Approved design: [onboarding-plan/mockups.html](onboarding-plan/mockups.html)
(direction A). Its layout and Russian copy are the source of truth, except the goal wording changed
by D9 (see "Copy changes against the mockup"). This plan defines the English source strings.

Revision 3:
- Applies user decision **D9**: the daily load is a goal, not a cap.
- Applies plan-critic findings 1–13 (mapping at the end).
- Applies plan-reviewer findings R1–R6 (mapping at the end).

## Goal

First launch leads the user through a wizard: soft sign-in → studied language → translation language
→ daily load. Each language pair stores an optional, synced daily plan (`dailyMinutes`). The plan sets
a **daily new-word goal**. It is never a cap.

Today's plan has two parts:
- due reviews;
- new words up to the goal, minus new words already introduced today, oldest first.

The Today hero's "N of M" and progress bar measure that plan. Once the plan is done, the hero offers
"Learn more" (internally `keepGoing`), which serves further never-reviewed words with no limit.

Other entry points:
- A workspace without a plan shows a "Set up your plan" card on Practice.
- Account gets a "Study plan" section with one "Per day" row.

## Constraints (user instructions, verbatim)

- "Phase 2 of .codex/plans/feedback-roadmap.md ("Phase 2 — Wizard and study plan settings"), tracker
  .codex/plans/feedback-todo.md. Approved design: .codex/plans/onboarding-plan/mockups.html (direction A,
  4 steps: sign-in soft → studied → translation → daily load; "Set up your plan" card on Practice;
  Account "Study plan" with one "Per day" row). Decisions D7/D8: no level, no topics. Branch
  feature/onboarding-plan (exists)."
- D9 (user): "a person can learn as many words as they want — the time etc. is needed for the day's
  plan and, in the future, for notifications."
  - `dailyMinutes` sets a daily new-word goal of 5/10/20/30. It is never a cap, and nothing blocks or
    hides words beyond it.
  - Backlog rule: if today's review load is more than 3× the goal, the day's plan contains 0 new
    words. "Learn more" still works.
  - A goal change applies immediately.
  - No plan means exactly today's behaviour.
- Roadmap decisions:
  - D1 soft sign-in.
  - D3 wizard on first launch; plan editable in Account.
  - D4 due reviews are never cut.
  - O2 plan per pair, stored on `Workspace`, synced.
- AGENTS.md invariants:
  - SwiftData additions must be optional.
  - Schema changes go in a new migration file with RLS, a rolled-back DB test, and the advisors run
    after applying it.
  - Server rows are validated in Backend/RemoteRecords.swift.
  - Every string has en and ru.
  - Views write only through stores.
  - Log events are enums; values are Int or ASCII.
- Pre-existing uncommitted files are not part of this change; leave them alone:
  - `.codex/plans/feedback-roadmap.md`
  - `.codex/plans/feedback-todo.md`
  - `.codex/plans/onboarding-plan/`
- No real OAuth in tests. Use `StaticAuthBackend` via `UITEST_AUTH`.

## Acceptance criteria

- **AC-1 (fresh install, signed out):**
  - The wizard shows "Step 1 of 4" with the Apple and Google buttons and a "Continue without an
    account" text button. There is no yellow button on this step.
  - "Continue without an account" leads through:
    - step 2, the studied language;
    - step 3, the translation language, ending with "Next";
    - step 4, the daily load: 5/10/20/30 minutes, 10 preselected and badged "typical".
  - "Start — 🇩🇪 ← 🇷🇺" creates the workspace with the chosen `dailyMinutes` in one save and opens the
    app.
- **AC-2 (sign-in on step 1):** when sign-in succeeds, the wizard closes and the existing gate shows
  "Loading dictionary…" while the account's first pull runs. The outcome depends on the account:

  | Case | Result |
  |---|---|
  | The account has a workspace | That workspace opens. |
  | Empty account, failed pull or 10 s timeout | The wizard is shown again without the sign-in step: "Step 1 of 3", starting at the studied language. |
  | Sync unavailable, or linked to another account | The wizard rebuilds in place as 3 steps. |
  | Sign-in fails | The calm `info.circle` line appears and the wizard stays on step 1. Leaving step 1 clears the error. |

- **AC-3 (3-step wizard):** the sign-in step appears only on first launch while not signed in.
  - The wizard has 3 steps ("Step N of 3") in two cases: the user is already signed in when it appears,
    or it opens from the "New language…" / "Add language" sheet.
  - Step 4 preselects the pair's existing goal if the chosen pair exists or can be restored with a
    goal. Otherwise it preselects 10.
- **AC-4 (daily-load rows):**
  - Each row shows the minutes, "N new words a day", the tone ("relaxed" / "serious" / "intensive")
    and the "typical" badge on 10.
  - The selected row has a yellow badge, a checkmark and `.isSelected`.
  - The info line reads "This is a goal, not a limit: you can always learn more. Scheduled reviews come
    on top."
  - The initial selection fires no haptic.
- **AC-5 (plan card on Practice):**
  - It sits between the folder picker and the Today hero.
  - It shows while the active workspace has `dailyMinutes == nil` and the card was not dismissed in
    this process.
  - "Set up" opens a sheet with the daily-load list (10 preselected) and "Save". Saving stores the goal
    and the card disappears.
  - ✕ hides the card for that workspace until the next launch.
- **AC-6 (Account):**
  - The sheet shows the section "Study plan · 🇵🇱 ← 🇷🇺" for the active pair, with one row "Per day".
    Its value is "10 min · 10 words" or "Not set".
  - Placement: signed in, between the account card and the sync card; signed out, below the sign-in
    buttons.
  - Tapping the row pushes the daily-load list, and a tap saves immediately.
  - Footnotes:
    - section: "Each language pair has its own plan.";
    - pushed list: the goal info line.
  - A change applies immediately: the Practice hero reflects the new goal on return.
- **AC-7 (plan with goal G):** the Today hero and the flashcard review session use today's plan.
  - Reviews: unchanged. Pending words, plus due words not completed today.
  - New words:

    | Condition | New words in the plan |
    |---|---|
    | Review load is more than 3 × G | 0 for the whole day |
    | Otherwise | Up to G − (new words introduced today in this workspace), oldest first |

  - The review load counts reviews due before the end of the local day, plus reviews answered today
    while due today. It does not change as `now` moves within the day.
  - Due reviews are never cut. Nothing is hidden outside the plan: Dictionary, quiz and listening are
    unchanged.
  - A workspace without a plan behaves exactly as today.
- **AC-8 (Keep going):**
  - When a plan exists, the plan is done (`remaining == 0`), and never-reviewed words remain in scope,
    the hero's single primary button reads "Learn more" (ru «Учить ещё»). The label is tentative and
    the user confirms it at approval. It was chosen so it cannot be confused with the existing
    «Продолжить · N».
  - It opens a flashcard session with the next G never-reviewed words in scope, oldest first. The user
    can repeat it as often as they like.
  - Without remaining new words, the button stays "Free practice". With no plan, today's buttons are
    unchanged.
- **AC-9 (sync):**
  - `dailyMinutes` syncs through `public.workspaces.daily_minutes`. The column is nullable with a CHECK
    of null or 5/10/20/30.
  - A pulled row with any other value is rejected by `RemoteRecordValidator`: the row is skipped and
    the local data is kept.
  - Existing workspaces open with `dailyMinutes == nil`, and no word is lost.
- **AC-10 (checks):**
  - Clean build with zero warnings.
  - Green unit tests, DB test, and E2E for the changed flows.
  - `scripts/check-localization.sh` passes, with en and ru for every new string.

## User decisions (2026-11-28, user)

1. **Supabase:** approved. The orchestrator applies `20261128214520_workspaces_daily_minutes.sql` and
   runs the security advisors after implementation, before the PR. The implementer does not apply it.
2. **Reviews due later today:** keep the default. The hero and the session show only words due now or
   pending; only the backlog load looks ahead to the end of the day. In the user's words: not in
   production, minor.
3. **"Learn more" (`keepGoing`):** one goal-sized batch per tap, repeatable. The label "Learn more" /
   «Учить ещё» is shown to the user at approval.
4. **Account button on Practice:** added in this branch, as in the mockup. A `person.crop.circle`
   toolbar button on TrainingView opens the same Account sheet as the Dictionary tab. Both screens
   need identical code, so it is extracted into one shared modifier (see Changes 27a).

## Decisions taken in this plan

These are not open questions; each is the simplest correct option.

- **Plan slots:** the new-word slots in the plan go to the oldest never-reviewed words first, by
  `(createdAt, uuid)`.
- **Keep going batch:** the next G never-reviewed words in scope, oldest first (fewer if fewer remain).
  Answering them makes them "introduced", which does not reopen the plan. Like free practice today, the
  completions also count in the hero (`completed` and `total` grow, e.g. "12 of 12").
- **Reviews in the plan:** reviews keep today's rule, due now or pending. Words that fall due later
  today join the total when they fall due, as documented today. Only the backlog load looks ahead to
  the end of the day, so the backlog decision stays stable.
- **Wrong answers on words not due today (critic 3):** these add the word to `pendingIDs`, as today.
  Such a word is counted in the review load only when it was due today; the load does not use
  `pendingIDs` at all (see `reviewLoad`). Unit-tested.
- **Clearing a goal (critic 13):** the UI does not offer clearing a goal back to nil in this phase. A
  goal never restricts anything, so there is nothing to undo. The store and sync still accept nil.
- **Sign-in from the wizard (critic 5):** resets the existing root gate instead of adding a parallel
  wizard state machine (see Changes 9 and 21). After a sign-in the wizard has 3 steps.

## Design spec

DESIGN.md tokens and components only. No new tokens or colours.

### Wizard (`WorkspaceWizardView`)

- **Shared header** (generalised `WizardStepView`):
  - `total` progress capsules: 4 pt, `appAccentStrong` up to and including the current step,
    `appSecondarySurface` after it, hidden from accessibility.
  - Kicker "Step N of M" in section-header style.
  - `.title.weight(.heavy)` title with `.isHeader`, and a `.subheadline` `subtleText` message.
  - Content, an optional `info.circle` footnote (stacks at AX sizes), and a bottom `safeAreaInset`
    action on `appBackground`.
  - Back: the existing custom "Back" toolbar button plus `accessibilityAction(.escape)`.
- **Step 1, sign-in** (first launch, signed out):
  - A 64 pt `appAccentSoft` tile (radius `AppRadius.card`) with an ink `person.crop.circle`
    (`.largeTitle`, `.medium`).
  - Title "Save your progress" and the message.
  - Bottom area, in order:
    1. `SignInButtons`: Apple `.ink`, Google `.card`.
    2. The "Continue without an account" text button: `.body.weight(.semibold)`, `appAccentText`, full
       width, min height 44, id `wizardContinueWithoutAccount`.
    3. `AuthErrorLine`.
  - No `.accent` button on this step.
- **Steps 2–3:** as today, with "Step N of M". Step 3 ends with an accent "Next" (id
  `wizardTranslationNextButton`). The step-3 footnote stays.
- **Step 4, daily load:**
  - Title "How much time per day?"; message "Sets your daily goal for new words."
  - A `DailyLoadPicker` with the goal footnote.
  - The accent "Start — 🇩🇪 ← 🇷🇺" button, keeping its existing label, accessibility label and id
    `wizardStartButton`.

### `DailyLoadPicker` (new component, used by 3 screens)

- **Card:** one `cardStyle(cornerRadius: AppRadius.card)` card with four rows (5/10/20/30). Rows are
  separated by 1 pt `appBorder` hairlines inset by `AppSpacing.m + 40`.
- **Row:** a `Button` with `.plain` style. Min height 56; padding `AppSpacing.m` horizontal and
  `AppSpacing.xs` vertical. Contents:
  - **Badge:** `@ScaledMetric` 40×32, `RoundedRectangle(AppRadius.control)`, number in
    `.subheadline.weight(.heavy)` `.monospacedDigit()`, hidden from accessibility. Selected:
    `appAccent` + `appOnAccent`. Otherwise: `appSecondarySurface` + `appInk`.
  - **Title:** "10 minutes", `.body.weight(.semibold)`. Row 10 adds a "typical" capsule:
    `.caption.weight(.bold)`, `appInk` on `appAccentSoft`, padding `AppSpacing.xs` horizontal and
    `AppSpacing.xxs / 2` vertical.
  - **Subtitle:** `.footnote` `subtleText`. Row 10 reads "10 new words a day". Rows 5, 20 and 30
    use one localized format, "5 new words a day · relaxed" ("· serious", "· intensive"). The tone
    word is itself a localized key passed as the `%@` argument.
  - **Selected mark:** a trailing `checkmark` (`.body.bold`, `appAccentStrong`).
- **AX sizes:** the badge stacks above the texts and the texts wrap.
- **Accessibility:**
  - Each row is one combined element with `.isSelected` when selected.
  - Label: title + ", " + subtitle (+ ", typical").
  - Id: `dailyLoad-<minutes>`.
- **Haptic:** `.sensoryFeedback(.selection, trigger: selection)`. Callers set the initial selection
  before the picker first appears (critic 12), so no haptic fires without a tap.
- **API:** `DailyLoadPicker(selection: Int?, footnote: LocalizedStringKey, select: (Int) -> Void)`. The
  footnote is the calm `info.circle` line.

### "Set up your plan" card (Practice, `StudyPlanCard`)

- **Placement:** after `FolderPicker`, before `todayHero`.
- **Container:** `cardStyle()` (not yellow), padding `AppSpacing.m`, top-aligned HStack with spacing
  `AppSpacing.s`.
  - `.accessibilityElement(children: .contain)` and id `planCard` (critic 12).
- **Contents:**
  - An `appAccentSoft` tile (radius control), sized by `@ScaledMetric(relativeTo: .body) planTile = 40`
    (the same pattern as `achievementTile`), with an ink `target` (`.title3`, `.medium`), hidden
    from accessibility.
  - Text column: "Set up your plan" (`.headline`); body (`.subheadline` `subtleText`, wraps);
    "Set up" + `chevron.right` (`.subheadline.weight(.semibold)`, `appAccentText`).
  - A trailing ✕ (`xmark`, `.footnote.weight(.semibold)`, `subtleText`) with a 44×44 hit frame.
- **AX sizes:** the tile stacks above the text.
- **Tile + text column:** one `Button` with `TileButtonStyle` that opens the sheet.
  - Id: `planCardSetUp`.
  - Label: "Set up your plan. <body>".
  - Hint: "Choose the time per day".
- **✕ button:** a sibling element.
  - Id: `planCardDismiss`.
  - Label: "Hide".
  - Hint: "Shows again the next time you open the app".
- The hero CTA stays the screen's only accent button.

### Account button on Practice (user decision 4)

- TrainingView gets a trailing toolbar button, the same as on the Dictionary tab:
  - `Button("Account", systemImage: "person.crop.circle")`, tinted `appAccentText`;
  - id `accountButton`;
  - it opens the same `AccountView` sheet.
- Both tabs use the shared `.accountToolbarButton()` modifier. It adds the button and the sheet
  presentation, and keeps its own `showAccount` state.
- The title menu stays in the principal position; the account button is the only trailing item.

### Plan sheet from the card (`StudyPlanSheet`)

- A `.sheet` containing a `NavigationStack`, inline empty title, and a leading "Cancel"
  (`appAccentText`).
- A header like the wizard's, without capsules or kicker.
- `DailyLoadPicker` (initial selection 10 via `State(initialValue:)`) with the goal footnote.
- A bottom accent "Save" (id `studyPlanSaveButton`) saves and dismisses. A failure shows the
  `errorAlert` "Couldn’t save the study plan".

### Today hero (Practice)

- With a plan, `progress` measures today's plan (reviews + planned new words).
- When `remaining == 0`, a plan exists and never-reviewed words remain in scope, the inverse CTA reads
  "Learn more" (ru «Учить ещё»).
  - Hint: "Learn more new words".
  - Id: `practiceStartButton` (unchanged).
  - It opens `FlashcardsView(folderID:, session: .keepGoing)`.
- Every other state keeps today's copy. There is still one primary button per hero state.

### Account sheet

- **Section** (both states, only when `workspaces.active != nil`):
  - **Header:** "Study plan · 🇵🇱 ← 🇷🇺" in section-header style, leading-aligned, `.isHeader`.
    Accessibility label "Study plan: Polish – Russian" (`names.inline`).
  - **Card:** one `cardStyle()` card with a `NavigationLink` row (min height 44, padding
    `AppSpacing.m`):
    - "Per day" (`.body`, `appInk`);
    - a trailing value, "10 min · 10 words" or "Not set" (`.subheadline` `subtleText`,
      `.monospacedDigit()`);
    - `chevron.right` (`.caption.semibold` `subtleText`).
  - **Row accessibility:** a combined element with the value as `accessibilityValue`; id
    `studyPlanPerDay`.
  - **Footnote:** the calm line "Each language pair has its own plan."
- **Placement:**
  - Signed in: after the account card, before `syncCard`.
  - Signed out: after the sign-in buttons and the error line, with `AppSpacing.l` top padding.
- **Pushed `StudyPlanPerDayView`:**
  - Inline title "Per day".
  - `DailyLoadPicker` with the stored goal (nil → nothing selected) and the goal footnote.
  - A tap saves immediately. A failure shows the `errorAlert`.

### Copy changes against the mockup (D9)

| Where | Mockup | Now |
|---|---|---|
| Step-4 subtitles | "N новых слов" | «N новых слов в день» |
| Step-4 message | «Определяет, сколько новых слов добавлять каждый день.» | «Задаёт цель по новым словам на день.» |
| Step-4 info line (also the plan sheet and «В день») | — | «Это цель, а не ограничение: можно учить больше. Повторения по расписанию идут сверх неё.» |
| Account footnote | (next-day sentence) | «План у каждой языковой пары свой.» |
| Card body | «…дозировать новые слова» (implies a cap) | «Выберите время в день — и приложение составит план новых слов на каждый день.» |

### Review rubric check

- One accent button per state: wizard step 1 has none, steps 2–4 have one, the hero has one CTA, the
  sheet has "Save".
- State is never colour-only: badge, checkmark and `.isSelected` together.
- Targets are at least 44 pt.
- AX layouts are defined above.
- Changing numbers use `.monospacedDigit()`.
- Only token colours are used.
- Haptics are selection only, with no initial fire.
- No new animations.

### DESIGN.md rows to add or update

- **Update "Language wizard":**
  - A `NavigationStack(path:)` with 4 steps on first launch while signed out: sign-in → studied →
    translation → daily load.
  - 3 steps when signed in, after a sign-in from step 1, or from «Новый язык…» (a sheet with «Отмена»).
  - Capsules and kicker read «Шаг N из M».
  - Sign-in step: a 64 pt `appAccentSoft` tile with `person.crop.circle`, then `SignInButtons`, then
    «Продолжить без аккаунта» (`appAccentText`, min 44 pt), then `AuthErrorLine`. No yellow button.
  - A successful sign-in hands over to the loading gate.
  - Step 3 ends with «Далее».
  - Step 4: `DailyLoadPicker` + «Начать — 🇩🇪 ← 🇷🇺».
- **Add "Sign-in buttons":** `SignInButtons` (Views/Components).
  - Apple: `PrimaryButtonStyle(kind: .ink)` with `apple.logo`.
  - Google: `.card` with `GoogleLogo` at body size.
  - A `ProgressView` replaces the icon while that provider is pending. Both buttons are disabled while
    `auth.isBusy`.
  - Ids: `signIn.apple` / `signIn.google`.
  - Used by the Account sheet and the wizard.
- **Add "Auth error line":** `AuthErrorLine`, the calm `info.circle` footnote showing
  `auth.errorMessage` (id `accountError`). Used by Account (signed out and signed in) and the wizard.
- **Add "Daily load list":** `DailyLoadPicker` per the spec above. Used by wizard step 4, the plan sheet
  and Account › «В день».
- **Add "Study plan card":** per the spec above. Practice only, above the Today hero (moves to Today in
  Phase 3).
- **Update "Today hero":** with a plan, "N из M" measures today's plan (reviews + new words up to the
  goal). Once it is done and new words remain, the CTA reads «Учить ещё».
- **Update "Account sheet":** add the «Учебный план · 🇵🇱 ← 🇷🇺» section and the pushed «В день» screen,
  with the placement and footnotes above.
- **Add "Account button":** `.accountToolbarButton()` (Views/Components).
  - Trailing toolbar `person.crop.circle`, `appAccentText`, VoiceOver label «Аккаунт», id
    `accountButton`.
  - Opens the Account sheet.
  - Shown on Словарь and Практика (Phase 3 moves it with Today).
- **Iconography:** add `Study plan card | target` and `Dismiss card | xmark`. The Account row now
  notes "toolbar on Словарь and Практика".

## Changes by file

### Model and services

1. **`MojSlownik/Models/Workspace.swift`:** add `var dailyMinutes: Int? = nil` with the comment "daily
   new-word goal in minutes (DailyPlan.minuteOptions); nil = no plan".
   - `init(... dailyMinutes: Int? = nil)` sets it.
2. **`MojSlownik/Services/Practice/DailyPlan.swift`** (new): pure `enum DailyPlan`.
   - Constants: `minuteOptions = [5, 10, 20, 30]`, `defaultMinutes = 10`, `typicalMinutes = 10`,
     `backlogFactor = 3`.
   - `isAllowed(_:)`.
   - `newWordGoal(minutes: Int?) -> Int?`: returns nil when there is no plan or the value is not
     allowed. Otherwise returns `minutes` (O3 1:1, tunable later).
   - `isNew(_ word: Word) -> Bool { StudyProgress.stage(of: word) == .new }`.
   - `plannedNewWords(goal: Int?, introducedToday: Int, reviewLoad: Int) -> Int?`:
     - nil goal → nil (no plan);
     - `reviewLoad > backlogFactor * goal` → 0;
     - otherwise `max(0, goal - introducedToday)`.
   - `enum Tone { relaxed, typical, serious, intensive }` and `tone(minutes:)`.
   - `oldestFirst(_ words: [Word]) -> [Word]`: sorts by `(createdAt, uuid?.uuidString ?? "")`.
3. **`MojSlownik/Services/Data/ProgressRepositories.swift`:** `DailyActivity` gains two optional
   arrays. They keep `dailyStudyActivity.v1` compatible and use arrays, not sets, per the file's rule.
   - `introducedIDs: [PersistentIdentifier]?`: words that were new when first answered today.
   - `dueTodayAnsweredIDs: [PersistentIdentifier]?`: words answered today whose `dueDate` was before
     the start of the next local day at answer time.
4. **`MojSlownik/Services/Data/DataRepositories.swift`:**
   - `WorkspaceRecord.dailyMinutes: Int?`.
   - `WorkspaceRepository`:
     - `ensure(term:translation:dailyMinutes:)` (replaces `ensure(term:translation:)`);
     - new `setDailyMinutes(_ minutes: Int?, id: UUID) throws`.
5. **`MojSlownik/Services/Workspaces/WorkspaceCatalog.swift`:**
   - `StoreError.invalidDailyMinutes`: "This daily time isn’t available" / «Такое время в день
     недоступно».
   - `ensure(term:translation:dailyMinutes: Int? = nil, context:now:)` (critic 9). It throws
     `.invalidDailyMinutes` when the value is non-nil and not allowed. Then:

     | Case | What `ensure` does |
     |---|---|
     | Insert | Pass `dailyMinutes` to `init`. |
     | Revive | Also set `dailyMinutes` if it is non-nil. Part of the same restore-on-failure tuple. |
     | Active existing row, non-nil value that differs | Set it, set `updatedAt = now` and save (restore on failure). |

     There is one save in every case. The `container` and `ensureReportingOutcome` variants pass the
     value through.
   - `setDailyMinutes(_ minutes: Int?, id:container:now:)` (critic 10, pattern of `delete`):
     1. Use its own context with autosave off.
     2. Collect `targets = active.filter { $0.id == id }`; if empty, throw `.missingWorkspace`.
     3. If the value is non-nil and not allowed, throw `.invalidDailyMinutes`.
     4. For every target whose value differs, set it and set `updatedAt = now`.
     5. Save only if something changed.
6. **`MojSlownik/Services/Data/SwiftDataRepositories.swift`:** map `dailyMinutes`, and implement both
   methods via `WorkspaceCatalog`.
7. **`MojSlownik/Services/Data/LoggingRepositories.swift`:** the `ensure` signature change, plus
   `setDailyMinutes` logged as `"workspaces.set_daily_minutes"`.
8. **`MojSlownik/Services/Logging/AppLog.swift`:**
   - `LogEvent.studyPlanChanged = "study_plan.changed"`.
   - `LogKey.minutes`.
   - Values: `.minutes: .int(m)`, `.source: .name(StudyPlanSource.rawValue)`.
9. **`MojSlownik/Services/Workspaces/WorkspaceGate.swift`:**
   - `enum WizardStep: Hashable { signIn, studied, translation, dailyLoad }`.
   - `enum WorkspaceWizardSteps`:
     - `steps(offersSignIn: Bool) -> [WizardStep]`: all four, or `[.studied, .translation, .dailyLoad]`;
     - `position(of:in:) -> (index: Int, total: Int)`, with a 1-based index.
   - `WorkspaceGate.restartsWaitAfterSignIn(from previous: Auth, to current: Auth, phase: WorkspaceGatePhase) -> Bool`
     returns `current == .signedIn && previous != .signedIn && phase == .needsSetup`.
     - Any transition into signed in counts, including from `.unknown` (critic 8).
     - Only the wizard can be on screen in `.needsSetup`, so such a sign-in comes from the wizard or
       from a late session restore.
   - `phase(...)` is unchanged and stays the single source of truth (critic 5). No `wizardSignIn`
     function.
10. **`MojSlownik/Backend/RemoteRecords.swift`:**
    - `RemoteWorkspaceRecord`: `var dailyMinutes: Int? = nil`, key `daily_minutes`. The default keeps
      memberwise call sites compiling; synthesized `Decodable` still decodes it, and a missing key gives
      nil.
    - `ValidatedRemoteWorkspace`: `let dailyMinutes: Int?`, required.
    - `RemoteRecordError.invalidPlan`. Doc: "outside `DailyPlan.minuteOptions`: skip, keep locally".
      This follows the `unsupportedCategory` precedent: mapping the value to nil would let this client
      write null back.
    - `validate(_ RemoteWorkspaceRecord…)`: after the timestamps,
      `if let m = record.dailyMinutes, !DailyPlan.isAllowed(m) { throw .invalidPlan }`, then pass the
      value through.
    - `RemoteWorkspaceUpsert`:
      - `let dailyMinutes: Int?`, required;
      - encoded explicitly, so nil is sent as null;
      - `selectColumns` gains `,daily_minutes`.
11. **`MojSlownik/Services/Sync/SwiftDataSyncStore.swift`:**
    - `applyWorkspaces`: `.insert`/`.insertTombstone` pass `dailyMinutes: remote.dailyMinutes` to
      `init`; `.update` sets `workspace.dailyMinutes`.
    - `pendingWorkspaces`: carry the value through the record and `valid.dailyMinutes` into the upsert.
    - `reason(for:)`: `.invalidPlan` → `"invalid_plan"`.
12. **`MojSlownik/Services/UITestSupport/UITestSyncRemote.swift`:**
    - `Server.put(RemoteWorkspaceRecord)` and `upsertWorkspaces` carry `dailyMinutes`.
    - `workspaceRecord(..., dailyMinutes: Int? = nil)`.
    - `remoteWorkspaces`: the German workspace gets `dailyMinutes: 20`.
13. **`MojSlownik/Services/UITestSupport/UITestFixtures.swift`:** new fixture `dailyPlan`.
    - pl ← ru with `dailyMinutes = 5`.
    - 6 never-reviewed words (`repetitions 0`, no grade, `dueDate = createdAt`, created 1…6 h ago).
    - 1 due review (`due: true`).
    - Texts sit in `// l10n:data` (e.g. kot, dom, woda, chleb, książka, mleko + jabłko).
    - Doc comment: "goal 5: the hero shows 0 of 6 (1 review + the 5 oldest new words); after the plan,
      Keep going serves the last new word".
14. **`supabase/migrations/20261128214520_workspaces_daily_minutes.sql`** (new). Header comment in the
    style of `words_lapse_count`:
    - additive and nullable;
    - table-level grants and owner policies cover the column;
    - adding a nullable column fires no UPDATE trigger, so `updated_at` does not churn;
    - no SECURITY DEFINER.
    ```sql
    begin;
    alter table public.workspaces
        add column daily_minutes integer
        constraint workspaces_daily_minutes_allowed
            check (daily_minutes is null or daily_minutes in (5, 10, 20, 30));
    comment on column public.workspaces.daily_minutes is
        'Study plan: daily new-word goal in minutes (5/10/20/30); a goal, never a cap; null = no plan.';
    commit;
    ```
15. **`supabase/tests/workspaces_daily_minutes.sql`** (new): `begin … rollback`, same shape as
    `words_lapse_count.sql`.
    - **User A:**
      - an insert without the column gives null;
      - an update to 20 is stored;
      - a `sort_order` update keeps 20;
      - null is allowed;
      - 15, 0 and -5 each raise `check_violation`.
    - **User B:**
      - sees no rows with value 20;
      - `update … set daily_minutes = 5` leaves A's value unchanged (verify after resetting the role).
    - **Privileges:**
      - anon has no select or update privilege on the column;
      - authenticated has both.

### Stores

16. **`MojSlownik/Stores/DailyStudyStore.swift`:**
    - **`progress(for words:, plannedNewWords: Int? = nil, now:)`:** `remaining =
      reviewWords(...).count`. With nil the output is identical to today.
    - **`reviewWords(for words:, plannedNewWords: Int? = nil, now:) -> [Word]`:**
      1. Start from the current set: pending, or due and not done.
      2. If `plannedNewWords` is non-nil, split the set into:
         - (a) new words: `DailyPlan.isNew(w) && !pendingIDs.contains(id)`;
         - (b) the rest.
      3. Return (b) in its original order, then `DailyPlan.oldestFirst(a).prefix(plannedNewWords)`.
    - **`plannedNewWordCount(goalMinutes: Int?, words workspaceWords: [Word], now:) -> Int?`:** a pure
      read over the workspace-scoped words, not folder-scoped.
      1. `goal = DailyPlan.newWordGoal(minutes:)`. If nil, return nil.
      2. `introduced` = active words in today's `introducedIDs`.
      3. `endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))`.
      4. `reviewLoad` = active words not in `introducedIDs` where
         `dueTodayAnsweredIDs.contains(id) || (!DailyPlan.isNew(w) && w.dueDate < endOfDay && !answeredToday.contains(id))`.
         Here `answeredToday = completedIDs ∪ pendingIDs` (today only), and the `dueDate` branch skips
         those words (R1). A word answered today counts only through `dueTodayAnsweredIDs`. Without
         this rule, a free-practice Again on a word due in 3 days would move its `dueDate` before
         `endOfDay` and raise the load.
      5. Return `DailyPlan.plannedNewWords(goal:introducedToday:reviewLoad:)`.

      Why the load is stable within the day (critic 2):
      - A review answered while due today stays counted, because it is in `dueTodayAnsweredIDs`.
      - A not-yet-due review is counted from morning, because of `endOfDay`.
      - A word answered today while not due today is in `completedIDs` or `pendingIDs` but not in
        `dueTodayAnsweredIDs`. It is excluded whatever its new `dueDate` is, so free-practice grades,
        quiz answers and wrong answers never move the load (critic 3, R1).
    - **`keepGoingWords(for words:, plannedNewWords: Int?, goalMinutes: Int?, now:) -> [Word]`:**
      1. Take the plan words: `reviewWords(for:plannedNewWords:now:)`.
      2. Append never-reviewed words in scope that are not already included and not pending, oldest
         first, until the extras reach `newWordGoal(goalMinutes) ?? DailyPlan.defaultMinutes`.

      Also add `hasExtraNewWords(for words:, plannedNewWords:, now:) -> Bool` for the hero.
    - **`nextActivity(wordID:isCorrect:isQuiz:wasNew:wasDueToday:now:)`:** appends to `introducedIDs`
      if `wasNew`, and to `dueTodayAnsweredIDs` if `wasDueToday`, each only if not already present.
      Call sites:
      - `review(_:to:)` and `recordPracticeAnswer`: capture `wasNew = DailyPlan.isNew(word)` and
        `wasDueToday = word.dueDate < endOfDay(now)` before the transition.
      - `record(wordID:grade:)`: `false`, `false`.
    - No snapshot, freeze or next-day machinery (D9).
17. **`MojSlownik/Stores/WorkspaceStore.swift`:**
    - `Option.dailyMinutes: Int?`.
    - `enum StudyPlanSource: String { case wizard, planCard = "plan_card", account }`.
    - **`setDailyMinutes(_ minutes: Int, for id: UUID, source: StudyPlanSource) throws`:**
      1. Guard `isAllowed`, else throw `.invalidDailyMinutes`.
      2. Guard the option exists, else throw `.missingWorkspace`.
      3. If the value is unchanged, return without writing or logging.
      4. Otherwise `repository.setDailyMinutes`, `changeSignal?.notify()`, log, `try load()`.
    - **`create(term:translation:dailyMinutes: Int? = nil)`:**
      1. Read `previous = options.first { $0.id == WorkspaceID.make(...) }?.dailyMinutes`.
      2. Call `repository.ensure(term:translation:dailyMinutes:)`. This is one save.
      3. Run the existing notify/log/load/select.
      4. Also log `.studyPlanChanged` (source `.wizard`) when `dailyMinutes != nil &&
         dailyMinutes != previous`.
18. **`MojSlownik/MojSlownikApp.swift`:** no wiring change. The freeze hook is dropped.

### Views

19. **`MojSlownik/Views/Components/SignInButtons.swift`** (new): the two provider buttons, moved out of
    `AccountView.signInButton` unchanged (ids, styles, logo, pending spinner).
20. **`MojSlownik/Views/Components/AuthErrorLine.swift`** (new): `AccountView.errorLabel` moved here
    unchanged (calm `info.circle` footnote, id `accountError`). It is a separate component because
    `AccountView` also uses it under "Sign out" (critic 7).
21. **`MojSlownik/Views/Components/DailyLoadPicker.swift`** (new): per the design spec. Strings:
    - `Text("\(minutes) minutes")`;
    - row 10: `String(localized: "\(minutes) new words a day")`;
    - rows 5/20/30: `String(localized: "\(minutes) new words a day · \(toneText)")`, where
      `toneText = String(localized: "relaxed")` / `"serious"` / `"intensive"`. This is one format key
      with a plural; there is no string concatenation (R6);
    - `Text("typical")`.
22. **`MojSlownik/Views/Workspaces/WorkspaceWizardView.swift`:**
    - **Init:** `init(presentation:offersSignIn: Bool = false)`. Set
      `@State steps = WorkspaceWizardSteps.steps(offersSignIn: presentation == .firstLaunch && offersSignIn)`
      via `State(initialValue:)`.
    - **Navigation:** `@State path: [WizardStep]`. The root is `steps[0]`.
    - **`WizardStepView`:** generalise it to take `(step, total, title, message, footnote, content,
      action)`. The language list becomes a private `LanguageChoiceCard`. Capsules use
      `ForEach(1...total)` and the kicker becomes `"Step \(step) of \(total)"`.
    - **Sign-in step:**
      - Contents: `SignInButtons()`, then the "Continue without an account" button, then
        `AuthErrorLine()`.
      - The Continue button calls `auth.dismissError()` and then `path.append(.studied)`. Add
        `.onDisappear { auth.dismissError() }` as well (critic 7).
      - No sign-in state handling here. The root gate takes over on success (item 23).
    - **Studied step:**
      - Back only when the step was pushed (`steps.first == .signIn`).
      - `wizardNextButton` is unchanged.
      - The "Cancel" toolbar stays for `.sheet`.
    - **Translation step:** "Next" (`wizardTranslationNextButton`, disabled while `translation == nil`).
      Its action sets `minutes` before pushing `.dailyLoad`, so the picker's initial value is set
      before display (critic 12): the existing workspace's `dailyMinutes` for
      `WorkspaceID.make(term:translation:)` from `storedWorkspaces`, else `DailyPlan.defaultMinutes`.
    - **Daily-load step:** "Start" calls `workspaces.create(term:translation:dailyMinutes: minutes)`.
    - First-launch interactive dismiss stays disabled.
23. **`MojSlownik/Views/RootTabView.swift`:**
    - **Cover content:** `WorkspaceWizardView(presentation: .firstLaunch, offersSignIn: !auth.isSignedIn).id(auth.isSignedIn)`.
      The identity change rebuilds the wizard as 3 steps if the cover stays up after a sign-in (sync
      unavailable or account mismatch).
    - **Auth change:** add `.onChange(of: authState) { previous, current in … }`, where `authState` is
      the mapped `WorkspaceGate.Auth`. If
      `WorkspaceGate.restartsWaitAfterSignIn(from: previous, to: current, phase: phase)` holds, set
      `setupShown = false`, `timedOut = false`, `timerStarted = false`.
    - **Result:** `phase` becomes `.waitingForAccount` while the pull runs. The cover closes, "Loading
      dictionary…" shows, and the existing `.task(id: phase.isWaiting)` starts a new 10 s timer. Then
      the outcome is one of:
      - an account workspace → `.ready`;
      - otherwise `.needsSetup` again → the cover returns with a 3-step wizard.
    - `AuthStore` notifies `SyncStore.accountDidChange` (which resets `workspacePullFinished` and
      links) in the same main-actor turn, before this `onChange` runs.
24. **`WorkspaceManagerView.swift` / `WorkspaceTitleMenu.swift`:** no change. `.sheet` presentation
    now has 3 steps.
25. **`MojSlownik/Views/Practice/StudyPlanCard.swift`** (new): `StudyPlanCard(onSetUp:onDismiss:)`.
26. **`MojSlownik/Views/Practice/StudyPlanSheet.swift`** (new): `StudyPlanSheet(workspaceID:)`.
    - Save calls `workspaces.setDailyMinutes(selection, for:, source: .planCard)` and then `dismiss()`.
    - A failure shows the `errorAlert`.
27. **`MojSlownik/Views/Practice/TrainingView.swift`:**
    - **State:** `@State dismissedPlanCards: Set<UUID>` and `@State planSheetWorkspaceID: UUID?`
      (sheet via `isPresented` + the id, or `.sheet(item:)` with an `Identifiable` wrapper).
      `onChange(activeID)` clears the sheet id.
    - **Card:** shown when the active workspace has a nil `dailyMinutes` and is not in
      `dismissedPlanCards`.
    - **Body:**
      `let planned = dailyStudy.plannedNewWordCount(goalMinutes: workspaces.active?.dailyMinutes, words: allWords, now: now)`,
      then `progress(for: words, plannedNewWords: planned, now: now)`.
    - **`practiceButton`:** if `planned != nil && progress.remaining == 0 &&
      dailyStudy.hasExtraNewWords(for: words, plannedNewWords: planned, now: now)`, the link goes to
      `FlashcardsView(folderID:, session: .keepGoing)`, labelled "Learn more", with the hint "Learn more
      new words". Otherwise the button is unchanged.
27a. **`MojSlownik/Views/Components/AccountToolbarButton.swift`** (new): a `ViewModifier` plus
     `extension View { func accountToolbarButton() -> some View }`.
     - It holds `@State showAccount`.
     - It adds `.toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Account", systemImage: "person.crop.circle") { showAccount = true }.tint(Color.appAccentText).accessibilityIdentifier("accountButton") } }`
       and `.sheet(isPresented: $showAccount) { AccountView() }`.
     - **WordListView.swift (lines 102-110):** remove its `ToolbarItem(.topBarTrailing)`, the
       `.sheet(isPresented: $showAccount)` and the `showAccount` state. Apply `.accountToolbarButton()`
       instead. Its leading "Delete folder" item stays in its own `.toolbar`.
     - **TrainingView:** apply `.accountToolbarButton()` after `.workspaceTitleMenu(words:)`.
     - The id `accountButton` stays the same, so AccountFlowTests and SyncFlowTests keep working.
28. **`MojSlownik/Views/Practice/FlashcardsView.swift`:**
    - `FlashcardSession.keepGoing` with the doc "today's plan, then further never-reviewed words
      (goal-sized batch)".
    - In `startSession`, compute
      `planned = dailyStudy.plannedNewWordCount(goalMinutes: workspaces.active?.dailyMinutes, words: allWords)`.
      - `.review` uses `reviewWords(for: words, plannedNewWords: planned)`. The free-practice fallback
        is unchanged.
      - `.keepGoing` uses `keepGoingWords(...)`, falling back to free practice if the result is empty.
    - `navigationTitle` for `.keepGoing` stays "Flashcards".
29. **`MojSlownik/Views/Account/AccountView.swift`:**
    - Add `@Environment(WorkspaceStore.self)`.
    - Use `SignInButtons()` and `AuthErrorLine()` in both states.
    - Add `studyPlanSection`, placed per AC-6. Its value is
      `"\(String(localized: "\(m) min")) · \(WorkspaceLabels.wordCount(m))"` or "Not set".
    - Update the previews to inject `AppResources.preview.workspaces`.
30. **`MojSlownik/Views/Account/StudyPlanPerDayView.swift`** (new): `DailyLoadPicker` with selection
    `workspaces.active?.dailyMinutes`.
    - A tap calls `setDailyMinutes(m, for:, source: .account)`.
    - A failure shows the `errorAlert`.
    - Inline title "Per day".

### Strings (Localizable.xcstrings; remove the dead key "Step %lld of 2")

| en | ru |
|---|---|
| Save your progress | Сохраним ваш прогресс |
| With an account, your words, folders and study plan sync across devices and aren’t lost when you change iPhones. | С аккаунтом слова, папки и учебный план синхронизируются между устройствами и не потеряются при смене iPhone. |
| Continue without an account | Продолжить без аккаунта |
| Step %lld of %lld | Шаг %1$lld из %2$lld |
| How much time per day? | Сколько времени в день? |
| Sets your daily goal for new words. | Задаёт цель по новым словам на день. |
| %lld minutes (plural: en one "%lld minute"/other; ru one "%lld минута", few "%lld минуты", many "%lld минут", other "%lld минуты") | — |
| %lld new words a day (plural: en one "%lld new word a day"/other; ru one "%lld новое слово в день", few "%lld новых слова в день", many "%lld новых слов в день", other "%lld новых слова в день") | — |
| %lld new words a day · %@ (plural on %lld: en one "%lld new word a day · %@"/other; ru one "%lld новое слово в день · %@", few "%lld новых слова в день · %@", many "%lld новых слов в день · %@", other "%lld новых слова в день · %@") | — |
| relaxed / serious / intensive / typical | спокойно / серьёзно / интенсивно / обычно |
| This is a goal, not a limit: you can always learn more. Scheduled reviews come on top. | Это цель, а не ограничение: можно учить больше. Повторения по расписанию идут сверх неё. |
| Set up your plan | Настройте план |
| Choose your time per day, and the app will plan new words for each day. | Выберите время в день — и приложение составит план новых слов на каждый день. |
| Set up | Настроить |
| Set up your plan. %@ | Настройте план. %@ |
| Choose the time per day | Выбрать время в день |
| Hide | Скрыть |
| Shows again the next time you open the app | Появится снова при следующем запуске |
| Learn more | Учить ещё |
| Learn more new words | Выучить ещё новые слова |
| Study plan · %@ ← %@ | Учебный план · %1$@ ← %2$@ |
| Study plan: %@ – %@ | Учебный план: %1$@ – %2$@ |
| Per day | В день |
| Not set | Не задано |
| Each language pair has its own plan. | План у каждой языковой пары свой. |
| Couldn’t save the study plan | Не удалось сохранить учебный план |
| This daily time isn’t available | Такое время в день недоступно |

Reused existing keys:
- Buttons: "Next", "Back", "Cancel", "Save".
- Loading and sign-in: "Loading dictionary…", "Sign in with Apple", "Sign in with Google".
- Wizard: "Start — %@ ← %@", "Start: %@, translated into %@", and the titles and messages of wizard
  steps 2–3.
- Plurals: "%lld words" (plural), and "%lld min", which already exists with plural forms and ru
  «%lld мин» (critic 11).

### Docs

31. **`docs/architecture.md`:**
    - **Workspaces:**
      - Store: `setDailyMinutes` and `create`'s plan argument via `ensure`.
      - Gate: the sign-in step, and how `restartsWaitAfterSignIn` hands over to `waitingForAccount`.
      - UI: 4 or 3 steps.
      - Fixtures: `dailyPlan`.
    - **Daily progress:** a new paragraph, "Study plan goal".
      - `DailyPlan`, and the goal is not a cap.
      - Planned new words, oldest first.
      - The backlog rule, with the end-of-day load and `dueTodayAnsweredIDs`.
      - Introduced words, and Keep going.
      - Free practice, quiz and listening are unchanged.
    - **Sync:** `public.workspaces.daily_minutes` (migration name, CHECK, the `invalidPlan` skip,
      deploy order).
    - **Application map:** mention `DailyPlan.swift` in the Practice row.
32. **`DESIGN.md`:** the rows listed in the design spec. Theme is unchanged.

## Reuse

- **Auth and gate:** `AuthStore.signIn` / `dismissError`, `StaticAuthBackend`, and the AccountView
  sign-in UI (extracted). The whole gate is reused: `phase`, `setupShown`, the 10 s timer, and the
  loading view.
- **Stores:** `WorkspaceStore` is the single writer, and `WorkspaceCatalog` keeps its save and restore
  patterns. `LocalChangeSignal` triggers the push.
- **Practice:** `StudyProgress.stage` defines "new". `DailyStudyStore` keeps its day handling and the
  `prepareSave` / commit pattern.
- **Sync:** `RemoteRecordValidator`, the explicit-null upsert, and `InMemorySyncRemote`.
- **Theme:** `cardStyle`, `PrimaryButtonStyle(.accent/.ink/.card/.inverse)`, `TileButtonStyle`,
  `AppSpacing`, `AppRadius`, `errorAlert`, `WorkspaceLabels.wordCount`, `Language.flag`, and
  `names.inline`.
- **Test fixtures:**
  - fixtures: `freshInstall`, `basicVocabulary`;
  - sync states: `remoteWorkspaces`, `empty`;
  - auth states: `signedOut`, `signedIn`, `failing`.

## Data compatibility

- **SwiftData:** `Workspace.dailyMinutes` is optional with a nil default. This is an additive
  lightweight migration; words and folders are untouched and no row becomes dirty.
- **`dailyStudyActivity.v1`:** two new optional arrays. Old JSON decodes them as empty, and nil
  optionals are omitted on encode.
- **Server:**
  - The column is nullable with no default, so there is no table rewrite. Existing rows get null.
  - No `updated_at` trigger fires.
  - Apply the migration before installing the build. Upserts that name `daily_minutes` fail against a
    database without the column.
- **No plan:** the queue, hero and buttons are exactly as today. Existing fixtures have no plan.

## Verification

### Unit tests (MojSlownikTests)

- **`DailyPlanTests.swift`** (new):
  - options and defaults;
  - `newWordGoal`: 5/10/20/30 return the same value; nil, 0, 15 and 31 return nil;
  - `plannedNewWords`, with goal 5:
    - nil goal → nil;
    - introduced 0/3/5/7 → 5/2/0/0;
    - load 15 → 5 (boundary);
    - load 16 → 0;
  - `isNew`;
  - `tone`;
  - `oldestFirst` ordering and the uuid tie-break.
- **`DailyStudyStoreTests.swift`** (extend):
  - **No plan:** `reviewWords` and `progress` are unchanged with 8 new words.
  - **Goal 5, 8 new words, 2 due reviews:** the queue is the 2 reviews plus the 5 oldest new words, and
    `remaining == 7`.
  - **Introduced words:** after Good on 3 new words, the planned count is 2. Again on a new word keeps
    it pending in the queue, and it still counts as introduced.
  - **Backlog:**
    - 16 reviews due today → 0, and still 0 after answering 2 of them;
    - 15 → 5;
    - reviews due later today count toward the load.
  - **Stability (critic 2):** the same activity evaluated at 08:00, 13:00 and 23:30 (the Europe/Warsaw
    calendar) gives the same planned count. This includes a review that only becomes due at 18:00.
  - **Critic 3:**
    - a wrong quiz answer on a word not due today puts it into `pendingIDs` but does not change the
      load;
    - a wrong answer on a due word is counted once;
    - a correct quiz answer on a not-due word changes nothing.
  - **Free practice:** a flashcard grade on a word due tomorrow does not change the load.
  - **R1:** a free-practice Again on a word due tomorrow (its `dueDate` becomes now + 10 min) leaves
    the planned count unchanged. The same holds for Again on a word due in 3 days.
  - **Scope:** a folder scope uses the workspace-wide planned count. In two workspaces, introducing a
    word in A leaves B unchanged.
  - **Keep going:**
    - with the plan done, `keepGoingWords` returns the next 5 oldest new words, or fewer if fewer
      remain;
    - with the plan open, plan words come first;
    - `hasExtraNewWords` is false when none remain;
    - the answered extras do not reopen the plan (planned count stays 0).
  - **Next day:** introduced and due-answered words reset.
  - **Legacy:** extend `testLegacyDailyActivity…`: v1 JSON without the new keys decodes.
- **`WorkspaceStoreTests.swift`:**
  - `setDailyMinutes` persists, bumps `updatedAt`, and is reflected in `Option`.
  - The same value is a no-op: no `updatedAt` change and no log.
  - 15 throws and stores nothing.
  - Duplicate active rows with the same id are all updated (critic 10).
  - `create(..., dailyMinutes: 20)`:
    - created → one save sets the plan;
    - restored → the revive carries the plan;
    - existing with a different value → overwritten;
    - existing with the same value → no extra `updatedAt` bump;
    - logs `.studyPlanChanged` with `minutes` and `source`.
- **`WorkspaceCatalogTests.swift`:**
  - `ensure` with `dailyMinutes` covers insert, revive and active-differs, with exactly one save each.
  - A failed save restores the previous values.
- **`WorkspaceGateTests.swift`:**
  - **Steps:** `steps(offersSignIn:)` gives 4 or 3, and `position` gives "1 of 4", "2 of 4", "1 of 3".
  - **`restartsWaitAfterSignIn`** in `.needsSetup`:
    - true for signedOut → signedIn and unknown → signedIn;
    - false for signedIn → signedIn and signedIn → signedOut;
    - false in `.ready`, `.loading` and `.waitingForAccount`.
  - **Mapping after the reset** (critic 5): `phase(auth: .signedIn, linked: true, setupShown: false,
    timedOut: false)`:
    - pull running → `.waitingForAccount`;
    - pull finished, failed, or sync unavailable → `.needsSetup`;
    - active workspace → `.ready`.
- **`RemoteRecordValidatorTests.swift`:**
  - nil, 5, 10, 20 and 30 are accepted and carried;
  - 0, 15, -5 and 31 → `.invalidPlan`.
- **`SwiftDataSyncStoreTests.swift`:**
  - insert and update copy the value, including clearing to nil;
  - `keepLocal` keeps the local value;
  - pending carries the value;
  - `reason(.invalidPlan)`.
- **`RemoteMergePolicyTests.swift`:** the memberwise `ValidatedRemoteWorkspace` init in
  `workspace(deletedAt:updatedAt:)` (line 143) needs `dailyMinutes: nil` (R3). Grep for any other
  `ValidatedRemoteWorkspace(` and `RemoteWorkspaceUpsert(` call sites in MojSlownikTests and fix them
  the same way.
- **`SupabaseAdapterTests.swift`:**
  - the upsert encodes `daily_minutes` as null and as a value;
  - `selectColumns` contains it;
  - decoding works with and without the key.
- **`SyncEngineTests.swift`:** a round trip through `InMemorySyncRemote` keeps the goal.
- **`AppLogTests.swift`:** pin `study_plan.changed` and the `minutes` key.
- **`LegacySchemaMigrationTests.swift`:** a `LegacySchemaV4.Workspace` plus a word open through
  `AppResources` with `dailyMinutes == nil`. The word is intact and the workspace's `updatedAt` is
  unchanged.
- **`UITestSupportTests.swift`:**
  - `dailyPlan` is pinned among the fixture names;
  - its content: goal 5, 6 new, 1 due, planned count 5, `remaining` 6;
  - the German workspace in `remoteWorkspaces` has goal 20.

### DB test

- Run `supabase/tests/workspaces_daily_minutes.sql` via `scripts/test-db.sh <empty Postgres URL>`. CI
  runs it as well.

### E2E (MojSlownikUITests, launched in ru)

- **`E2ETestCase.swift`:** add `dailyPlan` to `Fixture`.
- **`WorkspaceFlowTests.swift`:**
  - **`testFreshInstallWizardCreatesWorkspace`:**
    1. Step 1 shows `wizardContinueWithoutAccount`, `signIn.google` and «Шаг 1 из 4».
    2. Tap Continue → de → `wizardNextButton` → ru (preselected) → `wizardTranslationNextButton`.
    3. `dailyLoad-10` is selected. Tap `dailyLoad-20`, then `wizardStartButton`.
    4. «🇩🇪 Немецкий» is shown (Dictionary tab).
    5. Open Account from the Dictionary toolbar: `studyPlanPerDay` reads «20 мин · 20 слов».
  - **`testNewLanguageSheetCreatesAndOpensTheWorkspace`:** «Шаг 1 из 3», then add the
    `wizardTranslationNextButton` → `wizardStartButton` steps.
  - **`testDeleteAndRestoreWorkspace`** (critic 1): after `wizardNextButton`, tap
    `wizardTranslationNextButton` before `wizardStartButton`.
  - **`testSignedInFreshInstallWithEmptyAccountShowsWizard`** and **`…FailedPull…`**: also assert that
    `wizardContinueWithoutAccount` does not exist.
  - **New `testWizardSignInWithAccountWorkspaceClosesWizard`:**
    1. `.freshInstall`, `auth: .signedOut`, `sync: .remoteWorkspaces`.
    2. Tap `signIn.google`.
    3. «🇩🇪 Немецкий» and "das Haus" appear.
    4. On the Dictionary tab, open Account: it shows «20 мин · 20 слов».
  - **New `testWizardSignInWithEmptyAccountContinuesToLanguages`:**
    1. `.freshInstall`, `.signedOut`, `sync: .empty`.
    2. Tap `signIn.apple`.
    3. `wizardLanguage-pl` and «Шаг 1 из 3» appear, and `wizardContinueWithoutAccount` does not exist.
  - **New `testWizardFailedSignInStaysOnStepOne`** (critic 6):
    1. `.freshInstall`, `auth: .failing`.
    2. Tap `signIn.google`.
    3. `accountError` appears and `wizardContinueWithoutAccount` still exists.
    4. Tap it: `wizardLanguage-pl` appears and `accountError` is gone.
- **`StudyPlanFlowTests.swift`** (new):
  - **`testPlanCardSetsPlanAndDisappears`:**
    1. `.basicVocabulary`, `openTab("Практика")`: `planCard` is shown.
    2. Tap `planCardSetUp`: `dailyLoad-10` is selected.
    3. Tap `dailyLoad-30`, then `studyPlanSaveButton`: the card disappears.
    4. Tap `accountButton` in Practice's navigation bar (user decision 4): it reads «30 мин · 30 слов».
  - **`testPlanCardDismissHidesIt`:**
    1. `openTab("Практика")`, then tap `planCardDismiss`: the card is gone.
    2. `openTab("Словарь")`, then `openTab("Практика")`: the card is still hidden.
  - **`testAccountPerDayRowSignedOut`:**
    1. `.basicVocabulary`, signed out, `openTab("Практика")`. Tap `accountButton` on Practice: the row
       reads «Не задано».
    2. Tap the row, then `dailyLoad-5`, then go back: the row reads «5 мин · 5 слов».
    3. Close the sheet: the card is gone (no tab switch needed).
  - **`testAccountPerDayRowSignedIn`:** `auth: .signedIn`, Dictionary tab, open Account via
    `accountButton`. This keeps coverage of the Dictionary entry point. The row sits between `accountCard` and
    `syncStatus`. Change it to 10 and check the value.
  - **`testDailyPlanGoalAndKeepGoing`:**
    1. `.dailyPlan`, `openTab("Практика")`: `todayProgress` value starts with «0 из 6», and there is no `planCard`.
    2. Tap `practiceStartButton` and grade all 6 cards Good.
    3. Back on Practice, `practiceStartButton` has the exact label «Учить ещё».
    4. Tap it: a session with 1 card (`SessionProgress` total 1).
- **Run locally on one simulator** (affected classes only; the full suite runs in CI):
  - WorkspaceFlowTests;
  - StudyPlanFlowTests;
  - AccountFlowTests and SyncFlowTests (the sign-in buttons, the error line and the account button moved into shared components);
  - StudyProgressFlowTests, FlashcardsFlowTests, QuizFlowTests (the card above the hero on fixtures
    without a plan);
  - LocalizationFlowTests.

### Build and checks

- `xcodegen generate` (new files).
- Build with `-onlyUsePackageVersionsFromResolvedFile`, zero warnings.
- Unit tests via the MojSlownikUnitTests scheme; read the totals from the xcresult.
- `scripts/check-localization.sh <DerivedData>`.
- `scripts/check-secrets.sh`.

### Manual checks

- Real Apple and Google OAuth from wizard step 1 on a device, against an account with workspaces and
  an account without.
- The Supabase migration apply and the security and performance advisors. This needs the user's
  approval and must happen before the build reaches syncing devices.
- Design screenshots (skill §1.4) in light, dark and AX5:
  - wizard steps 1 and 4;
  - the Practice card;
  - the hero with «Учить ещё»;
  - Account › Study plan and «В день».

## Risks

- **Hand-over relies on ordering:** the sign-in hand-over assumes `AuthStore` updates `SyncStore` in
  the same turn, before the view's `onChange`. If that changes, a stale `workspacePullFinished` would
  only skip the wait, and the 3-step wizard would show. The unit-tested gate plus the E2E cover the
  real ordering.
- **Cover animation:** the cover dismisses and re-presents around the wait (empty account), which is a
  visible animation. A workspace that arrives after a failed pull closes the wizard mid-choice, as
  today.
- **Two account buttons:** each tab now has an `accountButton` in its navigation bar. XCUITest queries
  only the visible tab's navigation bar, which is what the existing tests already use, but check
  AccountFlowTests and SyncFlowTests in the local run.
- **E2E layout shift:** the plan card shifts Practice content on fixtures without a plan. Run the
  listed E2E classes.
- **Invalid server value:** rejecting a pulled workspace with an invalid `daily_minutes` holds its words
  on a fresh device. The server CHECK prevents this today. A future option needs a migration plus a
  release.
- **Hero total keeps moving:** the total can still grow as reviews fall due during the day, as already
  documented. Keep-going and free-practice completions also add to it.
- **Wizard file size:** `WorkspaceWizardView` grows. If it passes about 400 lines, split the steps
  into `WizardSteps.swift`.

## Open decisions (need the user)

None remain. The user's answers of 2026-11-28 are recorded under "User decisions (2026-11-28)".

## Critic findings: resolution

| # | Resolution |
|---|---|
| 1 | Added `testDeleteAndRestoreWorkspace` to the E2E updates. |
| 2 | The load uses `dueDate < end of local day` plus `dueTodayAnsweredIDs`, with a stability test. |
| 3 | The load ignores `pendingIDs`; a word counts only when due today. Test added, false claim removed. |
| 4 | Obsolete under D9: the next-day freeze is removed. |
| 5 | `wizardSignIn` is removed. Took the simpler option: reset `setupShown`/`timedOut` on sign-in, so the existing gate waits and re-presents a 3-step wizard. Mapping tests pin the phases. |
| 6 | Added `testWizardFailedSignInStaysOnStepOne`. |
| 7 | `AuthErrorLine` is a separate component, and the wizard calls `dismissError` on leaving step 1. |
| 8 | Any transition into `.signedIn` restarts the wait. |
| 9 | `dailyMinutes` is passed into `WorkspaceCatalog.ensure`, so each case is one save. |
| 10 | `setDailyMinutes` updates every active row with the id. |
| 11 | `%lld min` moved to the reused keys. |
| 12 | `planCard` uses `.contain`, and the initial step-4 / sheet selection is set before display. |
| 13 | Recorded under Decisions: no clearing UI. |

## Plan reviewer findings: resolution

| # | Resolution |
|---|---|
| R1 | Words answered today (`completedIDs ∪ pendingIDs`) are excluded from the `dueDate` branch unless they are in `dueTodayAnsweredIDs`. Unit test: Again on a word due tomorrow leaves the planned count unchanged. |
| R2 | E2E steps switch tabs explicitly. With the Practice account button (user decision 4), the plan-card and signed-out Account tests open Account from Practice. The wizard tests and the signed-in Account test open it from the Dictionary tab, where the wizard lands. |
| R3 | `RemoteMergePolicyTests.swift:143` is added to the test changes. |
| R4 | The CTA is renamed "Learn more" / «Учить ещё» (tentative, pending user approval), and the E2E asserts an exact match. |
| R5 | The stale `InfoPlist.xcstrings` entry is removed from the pre-existing changes. |
| R6 | The plan tile uses `@ScaledMetric(relativeTo: .body)`, the badge padding uses `AppSpacing`, and the tone subtitle is one localized format key whose tone word is itself a localized key. |

## Approval

- 2026-11-28: approved by user (incl. the "Learn more" / «Учить ещё» label).

## Post-approval changes (2026-11-28, user)

- A pair without a stored plan uses the 10-minute default ("проставь по дефолту на 10 minutes"). `Workspace.dailyMinutes`
  and sync are unchanged (nil stays nil on disk and server, no migration); the app reads
  `WorkspaceStore.Option.goalMinutes` (stored value if allowed, else `DailyPlan.defaultMinutes`) in Practice, the flashcard
  session, Account "Per day" ("10 min · 10 words", never "Not set") and the Per day picker (10 preselected; tapping 10 on a
  stored nil writes 10).
- The plan is always on, so the "Set up your plan" card, `StudyPlanSheet`, the `planCard` log source and their strings are
  removed (AC-5 no longer applies; the plan-card E2E tests are replaced by one default-plan test).
- Visual fix: Account (spinner while the session loads), Per day and wizard pages fill the sheet width and the background
  ignores safe areas.
