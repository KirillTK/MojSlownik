# Phase 3: Today home screen

Mode: full. Branch `feature/today-screen`, base `23dc53b`. Approved design (user, 2026-11-29):
[today-screen/final.html](today-screen/final.html), direction A plus floating buttons
([today-screen/mockups.html](today-screen/mockups.html) only records rejected variants). Tracker:
[feedback-todo.md](feedback-todo.md) Phase 3; roadmap [feedback-roadmap.md](feedback-roadmap.md) (O5, D5, D9).

## Goal

The app opens on a new **Today** tab that merges the old Practice tab (TrainingView). Tabs become Today and
Dictionary. Today leads the user: a day card with one next action and a new "N reviews · M new" split, a
camera card right under it, the existing Progress card, the practice modes as a compact list, and the
Achievements row. An empty dictionary is no longer a dead end: Today offers Scan and Add, and the Dictionary
empty state points to the floating buttons and back to Today. The floating "+" and an icon-only scan button
show on both tabs. The scanner can be opened from either tab and from the Home Screen quick action.

## Constraints (user instructions, verbatim)

- Task: "Phase 3 Today screen — .codex/plans/feedback-todo.md (Phase 3) + approved design .codex/plans/today-screen/final.html"
- Decision log 2026-11-29 (feedback-todo.md): "Phase 3 design A approved with floating buttons: Today keeps the camera card under the day card, and + / scan float on both tabs. The scan FAB drops its text label (reverses Phase 0's visible label; VoiceOver label stays) and uses `text.viewfinder`."
- final.html: "Все экраны раздела A как нарисованы (карточка дня, карточка камеры под ней, режимы списком, пустое состояние, «план выполнен») плюс плавающие «+» и кнопка сканирования — только иконка text.viewfinder, без текста — на обеих вкладках, всегда видны. Пустой Словарь — с обеими плавающими кнопками и ссылкой «Открыть «Сегодня»»."
- Brief from the caller (derived from the user's approval): "No change to SRS, plan, achievements or translation logic beyond the new reviews/new split."
- Project invariants (AGENTS.md): logic in Stores/Services; every string en + ru with all plural forms and no dead keys; DESIGN.md updated in the same change; fixture-based E2E; never lose words; build with zero warnings.

## Decisions taken in this plan (no user input needed)

| # | Decision | Why |
|---|---|---|
| P1 | Today tab icon `sun.max` (the selected tab gets the system fill). Tab order Today, Dictionary; `selectedTab` defaults to `.today`. | Matches the mockup sun; outline name per DESIGN §6. |
| P2 | Title: Today keeps the inline workspace title menu (`.workspaceTitleMenu`) and adds an **in-content heading** "Today" (`.largeTitle.weight(.bold)`, `.isHeader`) as the first scroll item. No system large title. | One `navigationTitle` cannot be both the workspace menu and "Today", and DESIGN §3 requires the inline title on workspace screens (no menu chevron on iOS 26 with a large title). The heading reproduces the mockup's look. |
| P3 | **The scanner moves to the root.** A new `ScanFlowHost` modifier on the TabView owns the scanner full-screen cover, the `ScanResultView` sheet, the 0.4 s hand-off delay, the workspace-switch reset, the UI-test prefill and the quick-action consumption. Tabs get an `openScanner` closure. | One presenter that works from either tab and the quick action. Today does not have to switch to Dictionary first. The scan result → AddWordView nesting is unchanged, because it lives inside `ScanResultView`. |
| P4 | `QuickActionStore.takeScanRequest(isPresenting:)` drops the `dictionaryIsSelected` parameter. The action is still kept until the tabs exist and is still dropped while something is presented. The root no longer changes the selected tab for a quick action. | The scanner opens over whichever tab is showing (Today on a cold launch). |
| P5 | The "Add word" sheet stays **per tab**. Each tab passes its own selected folder as `initialFolderID`. | The folder selection lives in each tab. Today's folder is the practice scope, which matches what Dictionary does today. |
| P6 | FAB accessibility ids: Dictionary keeps `addWordButton` / `scanButton`. Today uses `todayAddWordButton` / `todayScanButton`. | E2E can tell the tabs apart (`waitForDictionary`) whatever the TabView does with tabs that are not selected. |
| P7 | The ✓/✕ badges and "Answers: N" leave Today without a replacement. `DailyStudyStore.answerTotals`, `AnswerTotals`, their unit tests and the stored `answers` field stay unchanged. | The caption of the approved design says they leave the hero. Session results already show correct and incorrect counts (quiz, listening). Removing the store API would change tested store code for no user value. |
| P8 | Split rule: across today's plan set (completed today plus remaining, the same sets `progress()` counts), a word counts as **new** if it was introduced today (`DailyActivity.introducedIDs`) or is still never reviewed (`DailyPlan.isNew`). Every other word counts as a **review**. Capsules with a count of 0 are hidden. The line is hidden when both counts are 0. | `reviews + new == progress.total` always holds, so the split adds up to "M". A new word that gets "Again" stays new for the rest of the day. |
| P9 | Status copy: "Remaining: N" / «Осталось: N» while `remaining > 0`. `Label("Completed", systemImage: "checkmark")` / «Выполнен» when `remaining == 0 && completed > 0`. No status when the plan total is 0. The key is "Completed" because the key "Done" is already «Готово» (toolbars). | The status is text plus an icon, not colour alone. |
| P10 | The Home Screen quick action icon changes `camera.viewfinder` → `text.viewfinder`. The scanner's "translate all text" control changes `text.viewfinder` → `translate`. The scan-result "Original" label keeps `text.viewfinder` (it is scanned text) and is now documented. | One symbol means "scan text" everywhere. The brief asked for a different symbol in the scanner. |
| P11 | The footnote "Words in the selected set: N" is dropped. It is not in the approved mockup. | Less noise. The scope check in E2E uses `studyProgressSummary`. |
| P12 | "Back to Practice" (flashcards completion) becomes "Back to Today" / «Назад к «Сегодня»». The id `backToPracticeButton` is kept. | The Practice tab no longer exists. Keeping the id keeps E2E churn small. |
| P13 | The "word saved" light haptic moves out of WordListView into a tiny private background view, `WordSavedHaptic`. It is mounted once at the root as `.background { WordSavedHaptic() }`, the same pattern as `AchievementTracker`. It owns the `@Query`, and its trigger is the active-workspace word count. It fires only when the count grows while `workspaces.activeID` is unchanged: the view remembers the last workspace id and skips the change that a switch causes. | Words are now added from Today too, and the Dictionary view may never load. Keeping the `@Query` out of RootTabView means a Word write does not re-render the root. Scoping to the active workspace matches the old WordListView behaviour without the false fire on a switch. |
| P14 | Mode list ids: `flashcardsModeRow`, `quizModeRow`, `listeningModeRow`. They replace `flashcardsModeTile` / `quizModeTile`. | The component is no longer a tile. |
| P16 | The Today empty-state body names no specific language. It says "Scan any text %@ …" with `pair.term.names.adverb` (ru «… любой текст по-польски …»), where the approved mockup reads «любой польский текст». Mention this deviation at the screenshot gate. | The app has no localized adjective form of the language name, and hardcoding «польский» would be wrong for the de and en pairs. |
| P15 | Today and Dictionary file layout: `Views/Practice/TrainingView.swift` is moved (`git mv`) to `Views/Today/TodayView.swift` and the struct is renamed `TodayView`. Session screens stay in `Views/Practice/`. `TileButtonStyle` moves to `Views/Components/TileButtonStyle.swift` (StudyProgressCard and Today both use it). | Names match the screens. |

The roadmap's "plan not set" fixture is obsolete. Since Phase 2 every workspace has a plan (`goalMinutes`
defaults to 10), so `basicVocabulary` and `dueForReview` already cover the default plan.

## Acceptance criteria

- AC-1: A cold launch with any workspace shows the Today tab selected. The tab bar reads "Today · Dictionary" (ru «Сегодня · Словарь»), with `sun.max` and `character.book.closed`. There is no Practice tab.
- AC-2: Today, with words in scope and items left, shows from top to bottom: the heading "Today" (`todayTitle`), the compact FolderPicker, the yellow day card (kicker "Plan for today", trailing status "Remaining: N", big "C of M", split capsules, progress bar, inverse CTA `practiceStartButton` reading "Start review · N" / "Continue · N"), the camera card (`todayCameraCard`), the Progress card, the section "Other practice" with three rows (Flashcards, Quiz, Listening), and the Achievements row (`achievementsRow`).
- AC-3: The split shows "R reviews" (`todaySplitReviews`) and "K new" (`todaySplitNew`) where R + K = M. A zero count is hidden. `dailyPlan` fixture: "1 повторение" and "5 новых", "0 из 6". `dueForReview`: "2 повторения", no new capsule.
- AC-4: Plan done (remaining 0, completed > 0): the status reads "Completed" with a checkmark (`todayStatus`, label «Выполнен»), the bar is full, and the CTA reads "Learn more" when extra new words exist, otherwise "Free practice". The plan counts and FSRS results are the same as before this change.
- AC-5: No ✓/✕ badges and no "Answers: N" on Today (the `answerTotal` id is gone).
- AC-6: The camera card is one button (title, subtitle, chevron). It opens the scanner (`closeScannerButton` appears).
- AC-7: Empty dictionary (no active words in the workspace): the day card shows the kicker, the title "Let’s start with the first words" (`todayEmptyTitle`), body text, and the CTA "Scan text" (`todayEmptyScanButton`), which opens the scanner. Below it is the row "Add a word manually" (`todayAddManuallyRow`), which opens AddWordView, then the Achievements row. No FolderPicker, camera card, Progress card or modes.
- AC-8: Both tabs always show the floating pair at the bottom trailing edge: an icon-only scan button (`text.viewfinder`, card background, VoiceOver "Scan text") and the yellow "+" (VoiceOver "Add word"). Scroll content gets a bottom margin, so the last row can scroll fully clear of them.
- AC-9: The Dictionary empty state shows the title "Your words will be here", text pointing to the camera button, "+" and the Today tab, and a text action "Open Today" (`openTodayButton`) that selects the Today tab.
- AC-10: The Home Screen quick action "Scan text" (and `UITEST_QUICK_ACTION=scan-text`) opens the scanner on launch over Today. While something is presented, the action is dropped, as before. Scanned text opens `ScanResultView`. A word chip opens AddWordView, and dismissing it returns to the same scan result.
- AC-11: Switching the workspace closes the scanner, the scan result and Today's add sheet, and resets Today's folder.
- AC-12: Account toolbar button and workspace title menu on both tabs.
- AC-13: Every new or changed string has en and ru (all plural forms). Dead keys are removed and `scripts/check-localization.sh` passes. DESIGN.md and docs/architecture.md describe the new structure.

## Design spec

Values come from DESIGN.md and Theme.swift. No new tokens or colour pairs. All pairs below are already
verified: `appOnAccent` on `appAccent` with `appOnAccent.opacity(0.12)` capsules (as in the old answer
badges), `appInk` / `subtleText` on `cardBackground`, `appInk` on `appAccentSoft`.

**Today screen** (`TodayView`, `NavigationStack`, `appBackground`, `.foregroundStyle(appInk)`, `.tint(appAccentText)`):
- A `ScrollView` holding a non-lazy `VStack(alignment: .leading, spacing: AppSpacing.l)`. Horizontal padding `AppSpacing.l`, top padding `AppSpacing.xs`. Bottom margin `.floatingActionsBottomMargin()` instead of the old `.padding(.bottom, xl)`.
- Heading: `Text("Today")`, `.largeTitle.weight(.bold)`, `appInk`, `.accessibilityAddTraits(.isHeader)`, id `todayTitle`. Spacing to the next item is the stack's 20.
- Toolbar: `.workspaceTitleMenu(words:)` (inline) and `.accountToolbarButton()`, as in TrainingView now.
- FAB overlay: `.floatingActionButtons(.today, onScan: openScanner, onAdd: { showAddSheet = true })`.

**Day card (with words)**. This is the existing hero, changed. Yellow fill, radius `hero`, padding `m`, content `appOnAccent`, `VStack(spacing: s)`:
1. Top row: the existing `AnyLayout` (HStack with firstTextBaseline, VStack at AX sizes). Leading: kicker "Plan for today" in section-header style (`appOnAccent.opacity(0.75)`) above the hero line. Trailing: the status (`.subheadline`, 0.75 opacity; for "Completed" a `Label` with `checkmark` at `.subheadline.weight(.semibold)` and full `appOnAccent`), id `todayStatus`, `.accessibilityElement(children: .combine)`.
2. Hero line, unchanged: "C" (`heroNumber` 40 heavy, monospaced, numericText) + " of M" (`.title3.semibold`, 0.75). When `total == 0`: "No reviews" (`.title2.bold`).
3. Split line (new), hidden when both counts are 0: an `HStack(spacing: xs)` of capsules, a `VStack(alignment: .leading, spacing: xs)` at AX sizes. Capsule: `.footnote.weight(.semibold)`, `.monospacedDigit()`, `appOnAccent`, padding horizontal `AppSpacing.s` and vertical `AppSpacing.xxs`, background `appOnAccent.opacity(0.12)` in `Capsule()`. Ids `todaySplitReviews` / `todaySplitNew`. Each capsule is a separate static text, so no combined label is needed.
4. `MarkerProgressBar`, unchanged, including its accessibility label, value and the `todayProgress` id.
5. CTA, unchanged: `PrimaryButtonStyle(kind: .inverse)`, same texts, hints, `FlashcardsView` destinations, id `practiceStartButton` and `.disabled(words.isEmpty)` for an empty folder.
6. Removed: the answer badges and the "Answers" caption.
- `.animation(reduceMotion ? nil : .snappy, value: progress.completed)` stays.

**Day card (empty dictionary)**. Same container. Kicker "Plan for today". Title "Let’s start with the first
words" (`.title2.weight(.bold)`, id `todayEmptyTitle`). Body (`.subheadline`, `appOnAccent.opacity(0.75)`,
wraps): "Scan any text %@ or add a word manually — the words will appear in your plan." with
`workspaces.pair.term.names.adverb`. CTA `Button { openScanner() } label: { Label("Scan text",
systemImage: "text.viewfinder") }`, `.inverse` style, id `todayEmptyScanButton`. No status, split or bar.

**Action card row** (private `TodayActionRow`, used twice on Today, so it stays private per skill §6).
Used for the camera card and "Add a word manually". `Button` → `HStack(spacing: s)` (VStack(alignment:
.leading, spacing: xs) at AX sizes):
- 48 pt tile (`@ScaledMetric(relativeTo: .body)` 48): `appAccentSoft`, `RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous)`, ink glyph (`.title2`, `.fontWeight(.medium)`), `.accessibilityHidden(true)`.
- `VStack(alignment: .leading, spacing: xxs)`: title `.headline` `appInk`, subtitle `.subheadline` `subtleText`, `.multilineTextAlignment(.leading)`, `.fixedSize(horizontal: false, vertical: true)`.
- `Spacer(minLength: 0)` (not at AX), then `chevron.right` (`.caption.weight(.semibold)`, `subtleText`, hidden from accessibility).
- Padding `AppSpacing.m`, `frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)`, `.cardStyle()`, `.contentShape(Rectangle())`, `.buttonStyle(TileButtonStyle())`, `.accessibilityElement(children: .combine)`.
- Camera card: glyph `text.viewfinder`, title "Point the camera at text", subtitle "Sign, menu, book page — words straight into the dictionary", id `todayCameraCard`, action `openScanner()`.
- Add manually: glyph `plus`, title "Add a word manually", subtitle "The translation fills in by itself", id `todayAddManuallyRow`, action `showAddSheet = true`.

**Progress card**: `StudyProgressCard` unchanged, shown when `!words.isEmpty` (the folder scope).

**Other practice (mode list)**. Replaces the tile grid and the `ModeTile` type. Section header "Other
practice" (same `sectionHeader` helper), then one `VStack(spacing: 0)` with `.cardStyle()`:
- Three `NavigationLink` rows with the old destinations (`FlashcardsView(folderID:)`, `QuizView(folderID:)`, `ListeningPracticeView(folderID:)`) and the old enable rules (Flashcards and Listening disabled when `words.isEmpty`, Quiz when `words.count < 4`, with the subtitle "At least 4 words needed").
- Row: `HStack(spacing: s)` (VStack at AX sizes, chevron hidden at AX). 32 pt tile (`@ScaledMetric(relativeTo: .body)` 32, `appAccentSoft`, radius `control`, ink glyph `.body` `.medium`: `rectangle.on.rectangle` / `checklist` / `ear`). Title `.headline` and subtitle `.footnote` `subtleText` (the existing strings "Recall the translation", "Choose the correct answer" / "At least 4 words needed", "Listen and write %@"). `chevron.right` `.caption.semibold` `subtleText`. Padding vertical `s`, horizontal `m`, `minHeight: 48`, `.contentShape(Rectangle())`, `.buttonStyle(TileButtonStyle())`, `.accessibilityElement(children: .combine)`.
- Disabled rows dim only the tile and the title to 0.45 via `@Environment(\.isEnabled)`, as ModeTile did.
- Between rows: 1 pt `appBorder` hairline with leading inset `AppSpacing.m + rowTile + AppSpacing.s` (no inset at AX).

**Achievements row**: unchanged, plus `.accessibilityIdentifier("achievementsRow")`.

**Order**. With words: heading, FolderPicker, day card, camera card, Progress card (if the folder has words),
Other practice, Achievements. Empty dictionary (`allWords.isEmpty`): heading, empty day card, add-manually
row, Achievements.

**Floating buttons** (`Views/Components/FloatingActionButtons.swift`, used by both tabs).
`HStack(alignment: .center, spacing: AppSpacing.s)`, scan first and "+" trailing:
- `fabSize = min(@ScaledMetric(relativeTo: .title2) 56, 72)`.
- Scan: square `fabSize - 4`, `cardBackground` in `RoundedRectangle(cornerRadius: AppRadius.button, style: .continuous)` with a 1 pt `appCardEdge` stroke, ink `text.viewfinder` `.title2` `.fontWeight(.medium)`, shadow `.black.opacity(0.12), radius 8, y 4`, `.accessibilityLabel("Scan text")`.
- Add: unchanged (`fabSize` square, `appAccent`, `appOnAccent` `plus` `.title2.semibold`, shadow 0.18 r10 y6, "Add word").
- `.buttonStyle(.plain)`, padding trailing `l` and bottom `m`, `.ignoresSafeArea(.keyboard)`. No animation and no haptic.

**Dictionary empty state**: the existing private `EmptyStateView` with icon `character.book.closed`, title
"Your words will be here", message "Scan a text with the camera button or add a word with “+”. You learn them
on the Today tab.", and a text action `Button("Open Today") { openToday() }` (`.font(.body.weight(.bold))`,
`frame(minHeight: 44)`, tint `appAccentText` inherited, id `openTodayButton`).

Today the empty state is a fixed VStack (WordListView.swift:46-50) and clips at AX sizes. The fix:
- Wrap it in `ScrollView { EmptyStateView(...).frame(maxWidth: .infinity).containerRelativeFrame(.vertical, alignment: .center) }` with `.floatingActionsBottomMargin()` on that ScrollView.
- `containerRelativeFrame` keeps it vertically centred at normal sizes (iOS 17 API). At AX sizes the content grows past the container and scrolls.
- Drop `.padding(.bottom, fabSize)` and WordListView's own `fabScaled`/`fabSize`.

**Tab bar**: `Label("Today", systemImage: "sun.max")` and `Label("Dictionary", systemImage: "character.book.closed")`, `.tint(.appAccentStrong)`.

**Tint of root-presented scan screens**: the scanner cover and the `ScanResultView` sheet now present from
the TabView, which sets `.tint(.appAccentStrong)`. Without a fix, "Done" (`scanDoneButton`) would turn ink.
ScanFlowHost applies `.tint(.appAccentText)` to the cover content and the sheet content, so the text-action
tint stays as it was when WordListView presented them.

**Motion and haptics**: no new animation. Haptic per P13.

**Accessibility**:
- Heading has `.isHeader`. Each row is one combined button.
- Status is text and icon. Disabled modes are announced as dimmed by the system.
- All targets are at least 44 pt (FABs 52/56, rows 48).
- At AX sizes the status, split, rows and action cards stack vertically. Long titles wrap.
- Dark mode uses tokens only.

**Review rubric (skill §10), self-check**:
- No raw colours or fixed font sizes. All sizes are `@ScaledMetric`.
- Accent is used only as fill. One accent primary action per state: the hero CTA is inverse and the FAB is a floating action.
- The camera card and the scan FAB both open the scanner on one screen. This is intentional and user-approved (D5: "faster entry points").
- No destination appears both as a tab and as a row.
- Behaviour change is limited to the split summary (P8).

## Changes by file (in implementation order)

### Services
1. `MojSlownik/Services/QuickActions/QuickAction.swift`: `symbolName` for `.scanText` → `"text.viewfinder"`.

### Stores
2. `MojSlownik/Stores/DailyStudyStore.swift`
   - `Summary`: add `var isDone: Bool { remaining == 0 && completed > 0 }`.
   - Add `struct PlanSplit: Equatable { let reviews: Int; let newWords: Int; var total: Int { reviews + newWords } }`.
   - Add `func planSplit(for words: [Word], plannedNewWords: Int? = nil, now: Date = .now) -> PlanSplit` implementing P8. Steps:
     1. Filter `isActive`.
     2. Read today-only `completedIDs` / `pendingIDs` / `introducedIDs ?? []`. Use `Array.contains`, never a Set (persistent-ID hashing note in docs/architecture.md).
     3. `remaining = reviewWords(for:plannedNewWords:now:)`.
     4. `completed` = the same filter `progress` uses.
     5. `newCount = (completed + remaining).filter { introducedIDs.contains($0.persistentModelID) || DailyPlan.isNew($0) }.count`.
   - Extract the completed-words filter into one private helper that `progress` and `planSplit` both use, so the two cannot drift. `progress` must not change behaviour.
   - Doc comment: the split adds up to `progress(...).total`, and "new" means introduced today or still never reviewed.
3. `MojSlownik/Stores/QuickActionStore.swift`: `func takeScanRequest(isPresenting: Bool) -> Bool`: `guard pending == .scanText else { return false }; pending = nil; return !isPresenting`. Update the doc comment: "taken by the root scan host once the tabs exist".

### Views: components
4. **New** `MojSlownik/Views/Components/FloatingActionButtons.swift`:
   - `struct FloatingActionButtons: View` with `enum Screen { case today, dictionary }`. Ids are `scanButton` / `addWordButton` for `.dictionary` and `todayScanButton` / `todayAddWordButton` for `.today`.
   - Properties `screen`, `onScan: () -> Void`, `onAdd: () -> Void`. Visual spec as above.
   - `extension View`:
     - `floatingActionButtons(_ screen:onScan:onAdd:)`: `overlay(alignment: .bottomTrailing)`.
     - `floatingActionsBottomMargin()`: a private modifier with its own `@ScaledMetric(relativeTo: .title2)` 56 that applies `.contentMargins(.bottom, min(size, 72) + AppSpacing.m * 2, for: .scrollContent)`.
   - Apply the margin modifier **directly** to the scroll view (List / ScrollView). On an ancestor it would also inflate the Dictionary's horizontal filter `ScrollView`.
5. **New** `MojSlownik/Views/Components/TileButtonStyle.swift`: move `TileButtonStyle` out of TrainingView with no code change.
6. `MojSlownik/Views/Components/AccountToolbarButton.swift`: comment "(Dictionary and Practice)" → "(Today and Dictionary)".
7. `MojSlownik/Views/Components/FolderPicker.swift`: comment "(Practice)" → "(Today)". Comment only.

### Views: scanner host and Dictionary
8. **New** `MojSlownik/Views/Dictionary/ScanFlowHost.swift`:
   - Move `struct ScannedText` here from WordListView.swift.
   - Add `private struct ScanFlowHost: ViewModifier` with `@Binding var isPresented: Bool`, `@State scannedResult: ScannedText?`, `@State didHandleTestPrefill`, `@Environment(WorkspaceStore.self)` and `@Environment(QuickActionStore.self)`.
   - Body: content plus
     - `.fullScreenCover(isPresented:) { ScannerScreen(pair: workspaces.pair) { text in isPresented = false; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { scannedResult = ScannedText(text: text) } }.tint(.appAccentText) }`, moved from WordListView with its comment.
     - `.sheet(item: $scannedResult) { ScanResultView(scannedText: $0.text, pair: workspaces.pair).tint(.appAccentText) }`. The tint keeps `scanDoneButton` ochre instead of inheriting the TabView's `appAccentStrong`.
     - `.onChange(of: quickActions.pending, initial: true) { if quickActions.takeScanRequest(isPresenting: PresentationProbe.isPresenting) { isPresented = true } }`.
     - `.onChange(of: workspaces.activeID) { isPresented = false; scannedResult = nil }`.
     - The `#if DEBUG` `onAppear` prefill block, moved verbatim from WordListView.
   - Add `extension View { func scanFlow(isPresented: Binding<Bool>) -> some View }`.
9. `MojSlownik/Views/Dictionary/ScannerView.swift`: the `compactControl` "All" symbol `"text.viewfinder"` → `"translate"`. Nothing else.
10. `MojSlownik/Views/Dictionary/WordListView.swift`
    - Replace `var isSelectedTab = true` with `let openScanner: () -> Void` and `let openToday: () -> Void`. Update the preview to pass `{}`.
    - Remove the `QuickActionStore` environment, `showScanner`, `scannedResult`, `didHandleTestPrefill`, the scanner `fullScreenCover`, the `ScanResultView` sheet, the quick-action `onChange`, the prefill `onAppear`, `ScanRequestTrigger`, `ScannedText` (moved) and the `words.count` `sensoryFeedback` (moved, P13).
    - In the workspace-switch `onChange`, keep the add-sheet, folder, category and search resets and drop the scanner lines.
    - Replace the private `floatingActions` with `.floatingActionButtons(.dictionary, onScan: openScanner, onAdd: { showAddSheet = true })`.
    - On the `List`, replace `.contentMargins(.bottom, fabSize + …)` with `.floatingActionsBottomMargin()`. Remove `fabScaled`/`fabSize` entirely.
    - Empty state: new title, message and the "Open Today" action, inside a `ScrollView` with `containerRelativeFrame(.vertical)` and `.floatingActionsBottomMargin()`, with no `.padding(.bottom, fabSize)` (Design spec, AX fix).

### Views: Today, practice and root
11. `git mv MojSlownik/Views/Practice/TrainingView.swift MojSlownik/Views/Today/TodayView.swift`. Rename the struct to `TodayView` with `let openScanner: () -> Void`.
    - Add `@State showAddSheet` and `.sheet(isPresented: $showAddSheet) { AddWordView(initialFolderID: selectedFolderID, pair: workspaces.pair, inputSide: workspaces.activeInputSide) }`.
    - Workspace-switch `onChange`: `selectedFolderID = nil; showAddSheet = false`.
    - Compute `split = dailyStudy.planSplit(for: words, plannedNewWords: planned, now: now)` next to `progress`. Remove `answers` / `answerTotals`.
    - Implement the layout, the empty branch, the private `TodayActionRow` and the private mode row/list per the Design spec.
    - Remove `ModeTile`, `answerBadge`, the "Modes" header and the footnote (P11). `TileButtonStyle` now comes from Components.
    - Keep `TimelineView`, `refreshClock`, the `scenePhase` handling, `achievementsRow` and `practiceButton`.
    - Overlay `.floatingActionButtons(.today, …)` on the `TimelineView` container (outside the scroll view).
    - Preview: `TodayView(openScanner: {})`.
12. `MojSlownik/Views/Practice/FlashcardsView.swift`: `Button("Back to Practice")` → `Button("Back to Today")` (id unchanged).
13. `MojSlownik/Views/Practice/StudyProgressCard.swift`: doc comment "Practice" → "Today". Comment only.
14. `MojSlownik/Views/RootTabView.swift`
    - `RootTab { case today, dictionary }`, `@State selectedTab = RootTab.today`, `@State showScanner = false`.
    - Tabs: `TodayView(openScanner: { showScanner = true })` with `Label("Today", systemImage: "sun.max")` and tag `.today`, then `WordListView(openScanner: { showScanner = true }, openToday: { selectedTab = .today })` with tag `.dictionary`.
    - Remove the quick-action `onChange` and the `QuickActionStore` environment (the host reads it).
    - Add `.scanFlow(isPresented: $showScanner)` on the TabView, before `.tint`.
    - Add `.background { WordSavedHaptic() }` next to `.background { AchievementTracker() }`. RootTabView itself gets no `@Query`.
    - Keep `AchievementTracker`, `.achievementBanner()` and `AppleTranslationHost`.
14a. **New** `MojSlownik/Views/Components/WordSavedHaptic.swift`: `struct WordSavedHaptic: View`, invisible (`Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)`).
    - Properties: `@Query private var storedWords: [Word]`, `@Environment(WorkspaceStore.self)`, `@State private var lastWorkspaceID: UUID?`.
    - Count: `WorkspaceScope.words(storedWords, workspaceID: workspaces.activeID).count`. `WorkspaceScope.words` already filters active words; check this, and add `.filter(\.isActive)` if it does not.
    - Feedback: `.sensoryFeedback(trigger: count) { old, new in (new > old && workspaces.activeID == lastWorkspaceID) ? .impact(weight: .light) : nil }`.
    - Workspace tracking: `.onChange(of: workspaces.activeID, initial: true) { lastWorkspaceID = workspaces.activeID }`. Order matters. If SwiftUI evaluates the feedback closure after the onChange in the same update, use a `@State private var switchedAt: UUID?` guard instead: skip the next count change after a switch. The implementer picks whichever passes the manual check. The rule is "no haptic on a switch, one haptic per save".
    - It is a component because the root mounts it once, like `AchievementTracker`.
15. `MojSlownik/Localizable.xcstrings` (en + ru, `state: translated`):
    - Add:
      - "Plan for today" / «План на сегодня»
      - "Remaining: %lld" / «Осталось: %lld»
      - "Completed" / «Выполнен»
      - "%lld reviews", plural. en one "%lld review", other "%lld reviews". ru one «%lld повторение», few «%lld повторения», many «%lld повторений», other «%lld повторения»
      - "%lld new", plural. en one/other "%lld new". ru one «%lld новое», few/many/other «%lld новых»
      - "Point the camera at text" / «Наведите камеру на текст»
      - "Sign, menu, book page — words straight into the dictionary" / «Вывеска, меню, страница книги — слова сразу в словарь»
      - "Other practice" / «Другие тренировки»
      - "Let’s start with the first words" / «Начнём с первых слов»
      - "Scan any text %@ or add a word manually — the words will appear in your plan." / «Сфотографируйте любой текст %@ или добавьте слово вручную — и слова появятся в плане.»
      - "Add a word manually" / «Добавить слово вручную»
      - "The translation fills in by itself" / «Перевод подставится сам»
      - "Your words will be here" / «Здесь будут ваши слова»
      - "Scan a text with the camera button or add a word with “+”. You learn them on the Today tab." / «Сфотографируйте текст кнопкой камеры или добавьте слово кнопкой «+». Учить их — на вкладке «Сегодня».»
      - "Open Today" / «Открыть «Сегодня»»
      - "Back to Today" / «Назад к «Сегодня»»
    - Remove (dead after this change): "Words left: %lld", "All reviewed", "Free practice is available", "Start with the dictionary", "Answers: %lld", "Modes", "Scan", "The dictionary is empty", "Add your first word with the plus button or scan it with the camera.", "Words in the selected set: %lld", "Back to Practice".
    - Keep "Practice" (achievement category), "Add your first word" (achievement detail), "Correct: %lld" / "Incorrect: %lld" (quiz and listening results), "Today" (tab and heading) and "No reviews".
    - `check-localization.sh` is the final judge of dead or missing keys.

### Docs
16. `DESIGN.md`:
    - §2 colour roles: `appAccentSoft` adds the "camera/action card tiles" role. `appAccent` "Add FAB" stays.
    - §3 root titles row: Today gets the inline workspace title plus the in-content `.largeTitle.bold` heading "Сегодня" (`.isHeader`).
    - §4 AX line: "hero status and split stack, mode rows and action cards stack the tile above the text" replaces "hero badges stack, mode grid … one column".
    - §5 Components:
      - Rewrite "Today hero" (kicker «План на сегодня», status «Осталось: N» / ✓ «Выполнен», split capsules, no badges, empty variant with «Сканировать текст»).
      - Replace "Mode tile" with "Mode list".
      - Add "Action card" (camera card «Наведите камеру на текст», «Добавить слово вручную»).
      - Replace "Dictionary FABs" and delete the duplicate "Floating add/scan" row with one "Floating buttons" row (both tabs, icon-only scan, ids, bottom margin).
      - "Progress card": placement on Today between the camera card and «Другие тренировки».
      - "Folder progress row": Today folder sheet.
      - "Account button": shown on Сегодня and Словарь (drop "Phase 3 moves it").
      - "Achievements entry row": mention the id.
    - §5 Patterns › Empty states: add the Today empty day card and the Dictionary empty state with «Открыть «Сегодня»».
    - §6 Iconography:
      - Tabs `sun.max` / `character.book.closed`.
      - Add word / Scan text (FABs, camera card, empty-state CTA, quick action) `plus` / `text.viewfinder`.
      - Scanner translate all `translate`. Scan result "Original" label `text.viewfinder`.
      - Add-manually row `plus`.
      - Account toolbar "on Сегодня and Словарь".
      - Remove `rectangle.stack` and `camera.viewfinder`.
    - §7 haptics: "Word saved (single source: `WordSavedHaptic`, mounted once at the root; active-workspace word count, not on a workspace switch)".
17. `docs/architecture.md`:
    - Line 24 views list: add `Views/Today/`.
    - Navigation row: Today and Dictionary tabs; root `ScanFlowHost` (scanner, scan result, quick action, prefill); haptic.
    - Dictionary row: drop "camera presentation"; add the FABs component.
    - Practice row (:39): replace `Views/Practice/TrainingView.swift` with `Views/Today/TodayView.swift` (day card with split, camera card, mode list). Session screens stay in `Views/Practice/`.
    - Study progress paragraph (:137-142): "the Practice «Прогресс» card" → "the Today «Прогресс» card", "the Practice folder sheet" → "the Today folder sheet". Also grep the file for any remaining "Practice"/"Практика" that means the tab.
    - Study plan paragraph: one sentence on `planSplit`.
    - Workspaces UI: «на Сегодня и Словарь».
    - Quick actions: the root host takes the request on any tab.
17a. `.claude/skills/mobile-ios-design/SKILL.md:15`: "same real screens (Словарь, Практика, a practice card, …)" → "(Сегодня, Словарь, a practice card, …)".
17b. `.github/workflows/ci.yml` (E2E matrix, about lines 218-257):
    - Add `-only-testing:MojSlownikUITests/TodayFlowTests` to the `practice` shard selector.
    - Add `-skip-testing:MojSlownikUITests/TodayFlowTests` to the `dictionary` catch-all selector.
    - Update the balance comment ("practice = Flashcards + Quiz + Today").
    - `.github/scripts/check-e2e-shards.sh` enforces this pairing.
18. `.codex/plans/feedback-todo.md`: Phase 3 "`/ios-feature-flow` plan:" → link `[today-screen.md](today-screen.md)`. Edit only that line; the file has uncommitted user edits that must stay.

### Tests (unit)
19. `MojSlownikTests/DailyStudyPlanTests.swift`: new `// MARK: Plan split`, reusing `makeWorld` / `addNew` / `addReviews` / `planned`. Each test also asserts `split.total == progress.total`.
    - `testSplitCountsDueReviewsAndPlannedNewWords`: goal 5, 8 new and 2 due reviews → (2, 5).
    - `testSplitKeepsIntroducedWordsNewAfterGoodAndAgain`: Good on 1 review, Good on 2 new and Again on 1 new (via `review(_:to:context:now:)`) → still (2, 5). The pending new word counts as new.
    - `testSplitWithoutPlanCountsEveryDueNewWord`: `plannedNewWords: nil`, 4 new and 1 review → (1, 4).
    - `testSplitUnderBacklogHasNoNewWords`: reviews above 3× the goal → new 0.
    - `testSplitCountsFreePracticeOfANotDueWordAsAReview`: Good on a learned word that is not due → reviews +1. Documents the rule.
    - `testSplitFollowsTheFolderScopeAndResetsNextDay`: a subset of words gives subset counts. The next day, yesterday's introduced words are no longer new.
    - `testSplitOfNoWordsIsZero`.
    - `testSummaryIsDoneOnlyWithCompletedAndNothingRemaining`: (0,0) false, (1,0) true, (1,1) false.
20. `MojSlownikTests/QuickActionTests.swift`:
    - Update the calls to `takeScanRequest(isPresenting:)`.
    - Replace `testScanRequestWaitsUntilTheDictionaryTabIsSelected` with `testScanRequestIsKeptUntilTaken` (pending stays `.scanText` across repeated `handle`, taken once).
    - Add `XCTAssertEqual(QuickAction.scanText.symbolName, "text.viewfinder")` to the shortcut-item test.
21. `MojSlownikTests/UITestSupportTests.swift`: pin the E2E expectations.
    - In `testDailyPlanFixtureHasGoalFiveSixNewWordsAndOneReview` add `planSplit == PlanSplit(reviews: 1, newWords: 5)`.
    - New `testDueForReviewSplitIsTwoReviewsWithDefaultPlan`: `plannedNewWordCount(goalMinutes: DailyPlan.defaultMinutes, …)` → split (2, 0), progress (0, 2).
    - New `testBasicVocabularyQuizAnswersDriveTodayProgress`. It pins the QuizFlowTests baseline.
      - With the default plan, `progress` is (0, 0) before any answer (Today reads "0 из 0. Осталось: 0").
      - Record `recordPracticeAnswer(word:answer:context:mode: .quiz, now:)` as correct on 2 words and wrong on 3, using the correct and wrong `KnowledgeAnswer` cases the quiz uses.
      - Then `progress` is `(completed: 2, remaining: 3)`.
      - This holds because a correct quiz answer completes a word that is not due, and a wrong one makes it pending and therefore remaining.

### Tests (E2E, MojSlownikUITests)
22. `E2ETestCase.swift`:
    - `waitForDictionary()` now **selects the Dictionary tab** (`app.tabBars.buttons.element(boundBy: 1)`, wait hittable, tap) and then waits for `addWordButton`. Update its doc comment.
    - Add `waitForToday()`, which waits for `todayTitle`.
    - Move `scrollTo(_:)` from StudyProgressFlowTests into the base class and delete the private copy.
23. **New** `TodayFlowTests.swift`:
    - `testAppOpensOnTodayWithDueReviews` (`dueForReview`):
      - `waitForToday()`. `app.tabBars.buttons["Сегодня"].isSelected`. The tab bar has no "Практика".
      - `todayStatus` label "Осталось: 2". `todaySplitReviews` label "2 повторения". `todaySplitNew` does not exist. `answerTotal` does not exist.
      - `practiceStartButton` label "Начать повторение · 2". `todayCameraCard`, `todayScanButton` (label "Сканировать текст") and `todayAddWordButton` are hittable.
      - `scrollTo(flashcardsModeRow)`, `quizModeRow`, `listeningModeRow`, `achievementsRow` exist.
      - Tap start → a `flashcard` exists.
    - `testDailyPlanSplitShowsReviewsAndNewWords` (`dailyPlan`): "1 повторение", "5 новых", status "Осталось: 6", `todayProgress` value prefix "0 из 6".
    - `testCameraCardOpensScanner` (`basicVocabulary`): tap `todayCameraCard` → `closeScannerButton`.
    - `testEmptyDictionaryShowsTodayEmptyStateAndDictionaryPointsBack` (`empty`):
      - `todayEmptyTitle` label "Начнём с первых слов". `todayEmptyScanButton` label "Сканировать текст". `todayAddManuallyRow` and `achievementsRow` exist. `todayCameraCard`, `flashcardsModeRow`, `studyProgressSummary` and `folderPickerButton` do not exist.
      - Tap `todayAddManuallyRow` → `sourceField` exists → navigation-bar "Отмена".
      - Tap `todayEmptyScanButton` → `closeScannerButton` → tap it.
      - `waitForDictionary()` → static text "Здесь будут ваши слова". `scanButton` and `addWordButton` are hittable.
      - Tap `openTodayButton` → `todayEmptyTitle` exists and the "Сегодня" tab is selected.
24. `ScanAccessFlowTests.swift`:
    - `testScanButtonOpensScanner` → `testScanButtonsOpenScannerOnBothTabs`. Today's `todayScanButton` (label "Сканировать текст") opens the scanner. Close it. `waitForDictionary()`, then `scanButton` (same label) opens it. Update the class comment ("icon-only buttons on both tabs").
    - The quick-action test is unchanged (now served by the root host over Today).
25. `FlashcardsFlowTests.swift`: `openTab("Практика")` → `openTab("Сегодня")`. In `testGoodRatingClearsDueWords` add `waitForLabel(element("todayStatus"), equals: "Выполнен")` (plan-done case).
26. `StudyPlanFlowTests.swift`:
    - Tab name → "Сегодня".
    - In `testDailyPlanGoalAndKeepGoing`, after the session: `todayStatus` "Выполнен", split still "1 повторение" / "5 новых", CTA "Учить ещё".
    - Update the class comment (no Practice card).
27. `QuizFlowTests.swift`:
    - Tab → "Сегодня". `scrollTo(element("quizModeRow"))` and tap.
    - Replace the final `answerTotal` assertion (P7) with a real recording check:
      - Parse S, the leading integer of the `quizScore` label ("S из 5").
      - Go back to Today.
      - `waitForValue(element("todayProgress"), equals: "\(S) из 5. Осталось: \(5 - S)")`. Correct answers complete words, wrong ones stay remaining; the baseline is pinned in UITestSupportTests (step 21).
      - When S == 0 the value is "0 из 5. Осталось: 5", which still proves all five answers were recorded.
28. `StudyProgressFlowTests.swift`: tab → "Сегодня". `quizModeTile` → `quizModeRow` with `scrollTo` (the row now sits below the Progress card).
29. `WorkspaceFlowTests.swift`:
    - Line 51 "Словарь пуст" → "Здесь будут ваши слова". `waitForDictionary` already switches tabs; also assert `todayTitle` before it, so the wizard lands on Today.
    - `testSwitchingScopes…`: "Практика" → "Сегодня". Delete both "Слов в выбранном наборе" assertions; the `studyProgressSummary` checks stay.
    - `testSameScriptDirectionControl`: `waitForDictionary()` right after launch.
30. `LocalizationFlowTests.swift`:
    - "Practice"/"Практика" → "Today"/"Сегодня" in the existing asserts.
    - In the English test, start with `waitForToday()` and `exists("Flashcards")` before `waitForDictionary()`.
31. Tests that assume the Dictionary at launch get `waitForDictionary()` inserted:
    - `AccountFlowTests.testSignOutKeepsWords`: after launch, before "кот".
    - `AddWordFlowTests`: the manual test before tapping `addWordButton`. The prefill test after `scanDoneButton`, before the list asserts.
    - `EditTranslationFlowTests`: the same two patterns.
    - `FoldersFlowTests`: both tests, after launch.
    - `SyncFlowTests`: `testFolderMembershipFromAccountAppears` and `testPulledUpdateAndDeleteChangeOpenDictionary`, after launch.
    - Before finishing, grep MojSlownikUITests for `staticTexts[`, `cells`, `folderPickerButton`, `addWordButton`, `scanButton`, `Практика`, `Practice`, `ModeTile`, `answerTotal`, `Словарь пуст`, `Слов в выбранном`, and confirm that each use runs on the intended tab.

### Project
32. Run `xcodegen generate` (new files under Views/Components, Views/Dictionary, Views/Today and MojSlownikUITests).

## Reuse

- Stores and services: `DailyStudyStore.progress` / `reviewWords` / `plannedNewWordCount` / `hasExtraNewWords` / `keepGoingWords`; `DailyPlan.isNew`; `StudyProgress.breakdown/forecast/hardWords`; `FolderStore.words`; `WorkspaceScope.words`; `QuickActionStore`; `PresentationProbe`.
- Views: `StudyProgressCard`, `FolderPicker(compact:progress:)`, `MarkerProgressBar`, `PrimaryButtonStyle(.inverse)`, `TileButtonStyle`, `cardStyle()`, `AddWordView`, `ScannerScreen`, `ScanResultView`, `.workspaceTitleMenu`, `.accountToolbarButton`, WordListView's `EmptyStateView`, the existing `achievementsRow` and `practiceButton`.
- Theme: `AppSpacing`, `AppRadius`, the colour tokens above. Fixtures: `empty`, `basicVocabulary`, `dueForReview`, `dailyPlan` (no new fixture).

## Data compatibility

- No SwiftData model, migration, sync, RemoteRecords or Supabase change.
- `DailyActivity` JSON in UserDefaults is unchanged. `planSplit` only reads `introducedIDs` (nil in older JSON, treated as empty). The stored `answers` field is still written (P7).
- Dynamic shortcut items are registered again at every launch (`AppDelegate`), so the new quick-action icon appears after one launch.
- Selected-tab state is not persisted. Nothing to migrate.

## Verification

1. `xcodegen generate`, then build with zero warnings:
   `xcodebuild -project MojSlownik.xcodeproj -scheme MojSlownik -onlyUsePackageVersionsFromResolvedFile -destination 'platform=iOS Simulator,name=<device>' -derivedDataPath <DD> build | grep -E 'error:|warning:|SUCCEEDED|FAILED'`.
2. `scripts/check-localization.sh <DD>`: no missing or dead keys. SourceHygieneTests and LocalizationCatalogTests run in the unit suite.
2a. E2E shard layout: `bash .github/scripts/test-check-e2e-shards.sh` and `.github/scripts/check-e2e-shards.sh .github/workflows/ci.yml MojSlownikUITests`. Both must pass with TodayFlowTests in `practice` and skipped by `dictionary`.
3. Unit tests (MojSlownikUnitTests scheme, `-parallel-testing-enabled NO`). Read totals from the xcresult summary, not from grep "Executed". New and changed: DailyStudyPlanTests, QuickActionTests, UITestSupportTests.
4. E2E (MojSlownikE2E scheme, one simulator) for the classes whose behaviour changed: `-only-testing:MojSlownikUITests/TodayFlowTests`, `ScanAccessFlowTests`, `StudyPlanFlowTests`, `FlashcardsFlowTests`, `QuizFlowTests`, `LocalizationFlowTests`, `WorkspaceFlowTests`. The mechanically edited classes (AddWord, EditTranslation, Folders, Account, Sync, StudyProgress) run in the full CI suite on the PR. Run them locally only if time allows, and watch CI.
5. Design gate (skill §1.4). Take simulator screenshots for the user in light, dark and AX (`extra-extra-extra-large`) of: Today with words (`dailyPlan`), Today scrolled to the mode list, Today done, Today empty (`empty`), Dictionary empty. Dictionary empty at AX is required: it must scroll and must not clip. Save the screenshots to the scratchpad. Tell the user that the Today empty-state body is language-generic (P16, «любой текст по-польски» instead of the mockup's «любой польский текст»). Get approval before the PR.
6. Manual (cannot be automated):
   - Camera and OCR on a physical iPhone from the Today FAB, the camera card and the empty-state CTA. Scanned text → chip → AddWordView → dismiss returns to the scan result.
   - Long-press the app icon → "Scan text" on a device, cold and warm, while on Today and while on Dictionary. The icon shows `text.viewfinder`.
   - Light haptic on save from Today and from Dictionary, and none when switching the workspace.
   - FABs do not cover the last row on the smallest supported iPhone or with the iOS 26 floating tab bar.

## Risks

- **E2E churn.** The app now opens on Today, which breaks every test that assumed the Dictionary. Mitigation: `waitForDictionary()` switches tabs, the per-file list in step 31, distinct Today FAB ids (P6) so a missed case fails loudly, and the grep checklist.
- **TabView and accessibility.** If the tab that is not selected stayed in the accessibility tree, shared ids would be ambiguous. P6 avoids shared FAB ids. `folderPickerButton` is on both tabs, but tests use it on the visible tab after an explicit tab switch.
- **Root presentation.** The scanner cover and result sheet attach to the TabView while the add sheets stay per tab. Only one presentation can be up at a time. The quick action already drops itself while `PresentationProbe.isPresenting`, and FAB taps cannot happen under a sheet. Prefill now opens `ScanResultView` over Today at launch; the add-word tests switch to the Dictionary after Done.
- **`contentMargins` scope.** Applying it to a container would also pad the Dictionary's horizontal filter strip. The plan applies it to the scroll view only.
- **Split semantics.** Free-practice correct answers on words that were not due count as completed reviews. This keeps the old `progress` behaviour, so M can exceed the planned count. It is documented and unit-tested.
- **Haptic move (P13).** The `@Query` lives in the `WordSavedHaptic` background view, so a Word write re-renders only that view, not RootTabView. A sync pull that adds words to the active workspace still fires it, as before. The switch guard depends on SwiftUI update ordering; this is a manual check.
- **Scope creep.** No change to SRS, plan, achievements or translation. Reviewers should flag any diff in `SRSEngine`, `DailyPlan` or `reviewWords`/`progress` beyond the helper extraction.

## Open decisions

None blocking. These defaults were taken and can be reverted cheaply if the user disagrees:
1. Today's answer counts are dropped, with no new home for them (P7). The alternative is a stats line on the Achievements screen, which needs a mockup.
2. The Home Screen quick action icon changes to `text.viewfinder` to match the FAB (P10).
3. The English status reads "Completed" (P9), because "Done" is already the «Готово» key.

## Revision 1 (critic findings, 2026-11-29)

1. (medium) Dictionary empty state clipped at AX sizes. It now sits in a `ScrollView` with `containerRelativeFrame(.vertical)` and `.floatingActionsBottomMargin()`. `.padding(.bottom, fabSize)` and WordListView's `fabScaled` are removed. "Dictionary empty at AX" is required at the screenshot gate (Design spec, step 10, Verification 5).
2. (low) Root-presented scan screens inherited `.tint(.appAccentStrong)`. ScanFlowHost now applies `.tint(.appAccentText)` to the cover and sheet content (Design spec, step 8).
3. (low) The haptic `@Query` no longer lives in RootTabView. A new `WordSavedHaptic` background view, mounted like `AchievementTracker`, is scoped to the active workspace and does not fire on a switch (P13, steps 14/14a, DESIGN §7 text, Risks).
4. (low) QuizFlowTests now checks real recording: the `quizScore` S maps to `todayProgress` "S из 5. Осталось: 5−S". The baseline is pinned by `testBasicVocabularyQuizAnswersDriveTodayProgress` (steps 21, 27).
5. (low) TodayFlowTests is added to the `practice` shard and to the `dictionary` skip list in ci.yml (step 17b). The shard checker scripts are in Verification 2a.
6. (low) Docs step 17 now also covers docs/architecture.md:39 and :137-142. Step 17a fixes `.claude/skills/mobile-ios-design/SKILL.md:15`.
7. (low) The language-generic empty-state copy is recorded as P16 and mentioned at the screenshot gate.

## Approval

2026-11-29: approved by user (plan as written, including the four default choices).
