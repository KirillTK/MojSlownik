# Phase 4b: Catalog sets follow-up

Branch `feature/catalog-sets` from `main` at 0ccf160 (Phase 4, PR #23). Approved design:
[catalog-sets/mockups.html](catalog-sets/mockups.html) (sections 1, 2A, 3, 4 T1). Phase 4 plan:
[word-catalog.md](word-catalog.md) (its decisions D-A…D-N still hold unless this plan overrides them).
Tracker: [feedback-todo.md](feedback-todo.md) › Phase 4b and the decision log entry of 2026-11-29.

Files that are already changed in the working tree and are NOT part of this task: `.codex/plans/feedback-todo.md`
(tracker update), `MojSlownik/InfoPlist.xcstrings` (rewritten by local Xcode; restore it before committing, never
`git commit -a`), `.codex/plans/catalog-sets/` (approved mockups).

## Goal

Make the catalog's topic sets a visible way to learn:

- Every topic set of the pair's catalog is always listed, empty ones too. Each set opens its own Set screen with
  progress, a "Learn set" session and all its words with a text status.
- Today gets a carousel of set tiles under the plan card.
- The daily plan's new-word slots are shared 50/50 between catalog entries and the user's own never-reviewed words.
- A catalog word still becomes a `Word` only when the user meets it. No DB schema change.

## Constraints (user instructions, verbatim)

Task text:

> Phase 4b — catalog sets follow-up. Context: .codex/plans/feedback-todo.md (Phase 4b, decision log 2026-11-29) and
> the merged plan .codex/plans/word-catalog.md. Approved design: .codex/plans/catalog-sets/mockups.html — sets always
> visible in the folder sheet (all topics, empty ones too); direction A: a set opens its own screen (progress, "Learn
> set", all words with status new/learning/known, preview for not-met words); "Learn set" = intro cards of that topic,
> then its due words, counted toward today's plan; Today T1 carousel of set tiles (selected topics first, "All ›");
> daily plan new-word slots split 50/50 between catalog and own never-reviewed words, a short side gives its slots to
> the other. A catalog word becomes a Word only when met. No DB schema change expected. Branch feature/catalog-sets,
> plan .codex/plans/catalog-sets.md.

Key decisions already made by the user (not reopened here):

> 1. Every topic set of the pair's catalog is always visible in the folder sheet's "Sets · A1" section, empty ones
>    too ("0 of 5"). Nothing is copied up front: a catalog word becomes a Word only when met ("Learn" / "I already
>    know this"). Decide in the plan whether the always-visible rows are virtual (from the catalog) with the persisted
>    set folder created lazily as today — prefer that (no empty folder rows synced). "Other" topic: think about whether
>    it is shown as a set (Phase 4 has an "A1 · Other" folder).
> 2. Direction A: tapping a set (folder sheet or Today) pushes a Set screen: header (topic icon, title, "N of M in
>    dictionary", progress bar known/learning), one primary "Learn set" button, then all words of the set with a TEXT
>    status: new (not met, muted), learning, known. Tapping an own word opens its existing detail; tapping a not-met
>    word shows a preview (term, translation, example, pronounce) — keep it simple. Define "known" vs "learning" using
>    existing study progress classifications (StudyProgress / mastery) — do not invent new SRS logic. Decide what
>    selecting a set folder in the Dictionary filter does now (the folder sheet currently selects a folder as a
>    filter) — the user chose A "separate screen" so that sets do not filter the dictionary; work out how the folder
>    sheet row navigates and keep folder filter behavior for user folders.
> 3. "Learn set" runs a session: intro cards (the same CatalogIntroCard with Learn / I already know this + undo) from
>    that topic only, up to a goal-sized batch (DailyPlan.newWordGoal of the workspace goal, default fallback as in
>    keep-going), then the set's due words. Words learned there count toward today's plan (introduced today). When
>    the set has no unmet entries, the session is due words only; when nothing at all, the button is disabled or
>    shows a done state (decide).
> 4. Today: T1 horizontal carousel of set tiles under the plan card, header "Sets · A1" with "All ›" (opens the full
>    sets list — decide: the folder sheet or a dedicated list screen; prefer reusing). Order: selected topics first,
>    then started sets, then the rest. Only for pairs with a catalog and for the whole-workspace scope as in Phase 4.
> 5. Plan split 50/50: the daily plan's planned new-word slots are shared between catalog entries and own
>    never-reviewed words: catalogShare = ceil or floor (decide and state) of planned/2; if own new words are fewer
>    than their half, catalog takes the rest; if catalog has fewer available entries, own words take the rest. Update
>    DailyStudyStore (catalogSlots, reviewWords/new-word selection, progress, planSplit, offersKeepGoing, keep-going
>    extra slots) consistently in Today and FlashcardsView; the session interleaves intro cards with own new words (or
>    state the order). Unit-test the split thoroughly (edge cases: planned odd, 0, backlog rule, no catalog, folder
>    scope).
> 6. No DB schema change expected; verify that and say so.

Binding project rules (AGENTS.md): persistence and logic in Stores/ and Services/, never in Views; views write words
only through `VocabularyStore`; never lose stored words; due words are filtered in memory; every new string gets
`en` and `ru` in the same change; domain data stays in `// l10n:data` regions; read DESIGN.md before UI work.

## Decisions taken in this plan

Each decision gives its reason. Material points that need the user are under Open decisions.

- **S-1 Sets are virtual rows; folders stay lazy.** The "Sets" lists (folder sheet, Today carousel, sets list) are
  built from the pair's catalog (`CatalogStore`), not from `WordFolder` rows. The persisted set folder is still
  created by `CatalogWordStore` with the first met word (Phase 4 D-H, unchanged). No empty folder rows are created or
  synced. Reason: the user's preference, no sync churn, no schema change. Set membership and status come from
  `catalogEntryID` and term matching (S-4), not from folder memberships, so a set's list is correct even when an old
  build or a race left a membership missing.
- **S-2 "Other" is shown as a set, last.** When the pair's catalog has `.other` entries (the bundled catalog has
  2), an "Other" set («Другое», `square.grid.2x2`) is listed after every topic in the folder sheet, the sets list and
  the carousel. It is never offered in the topic picker (Phase 4 D-J stays). Reason: every catalog word sits in a set
  (Phase 4 has the `a1.other` folder). Hiding it would leave met "Other" words without a set screen. The UITest
  `sample` catalog has no `.other` entries, so this is covered by unit tests.
- **S-3 Sets never filter the Dictionary.** Set folders are no longer selectable as a filter anywhere. In the
  folder sheet (Today and Dictionary), a set row closes the sheet and pushes the Set screen onto the tab's
  `NavigationStack`. User-folder rows keep their select-as-filter behaviour, their checkmark and edit mode.
  `FolderPicker.selectableOptions` becomes `library.userOptions` everywhere, so `reconcileSelection` clears a set id
  (none can be selected any more). Reason: direction A.
- **S-4 Word status in a set.** Each catalog entry of the set maps to at most one active `Word` of the workspace. The
  first choice is a word with `catalogEntryID == entry.id`. Otherwise it is an active word whose term keys
  (`CatalogPlanner.termKeys`, German article-insensitive) match the entry; if several match, the oldest
  (`DailyPlan.oldestFirst`) wins. These are the same rules as `CatalogPlanner.metCount`, so "N of M in dictionary"
  agrees with the Account topics list. The status follows `StudyProgress.stage` with no new SRS logic:
  - no word: **new** («новое», muted);
  - `.learned` (interval ≥ 21 d, including "I already know this", Phase 4 D-A): **known** («знаю»);
  - `.learning`, or `.new` (met through "Learn" but not graded yet): **learning** («учу»).

  Soft-deleted words do not count. The entry shows as new, and the planner keeps blocking it (D-C).
- **S-5 Tapping a word in the Set screen opens a preview sheet.** The app has no word detail screen: Dictionary rows
  edit category and folders inline, and there is no edit or detail view to open. So every row opens the same
  read-only preview sheet: status pill, term, translation, part of speech, example and pronounce. For a met word
  the sheet shows the stored `Word.term` / `Word.translation` (a manual word may differ from the gloss) and the
  catalog example. Approved by the user (Revision 2).
- **S-6 "Learn set" session.** `FlashcardSession.set(CatalogSetKey)`:
  - **Intros:** up to `DailyPlan.newWordGoal(minutes: goalMinutes) ?? DailyPlan.defaultMinutes` available entries of
    that set, in rank order (`CatalogPlanner.next` restricted to the set). Topic preference does not matter inside
    one set.
  - **Then the set's words:** `dailyStudy.reviewWords(for: setWords, plannedNewWords: nil)`, which returns pending
    words, due words and met-but-never-graded words, shuffled.
  - **Order:** intros first (`FlashcardQueue.Order.introsFirst`), as the user specified.
  - **"I already know this":** the replacement intro is the next available entry of the same set. "Learn" appends
    the recall card, as in Phase 4.
  - **Plan credit:** grading a recall card adds the word to `DailyActivity.introducedIDs` (existing
    `DailyStudyStore.review` behaviour), so it counts toward today's plan on the catalog side (S-8).
  - **The Set screen's primary action** (pure `CatalogSetProgress.action(availableEntries:dueWords:)`):
    - available entries > 0: «Учить набор» ("Learn set");
    - else due words > 0: «Повторить набор · N» ("Review set · N");
    - else a done line instead of a button: `checkmark.circle` + «В наборе сейчас нечего повторять» ("Nothing to
      review in this set right now").

    Reason: no disabled primary button (DESIGN accessibility), and the screen always says what is possible.
- **S-7 "All ›" opens a dedicated pushed list screen, `CatalogSetListView` («Наборы»).** It reuses the same
  `CatalogSetRow` component as the folder sheet, grouped "Sets · A1" per level. Reason: on Today the folder sheet is
  a filter picker, and it is hidden on day 1 (no words). Opening it from "All ›" would mix filter rows with
  navigation. Reusing the row component keeps one visual definition. The user chose this (Decisions, 2026-11-29).
- **S-8 50/50 split (pure `DailyPlan.splitNewWords`).** Inputs: `planned` (today's planned new words, existing
  `plannedNewWordCount`), `goal`, `introducedCatalog` (words introduced today that carry a `catalogEntryID`),
  `catalogAvailable` and `ownAvailable`.
  - **Rounding:** the catalog's half is `floor(goal / 2)`, so own words get the odd slot (goal 5 → 2 catalog + 3
    own). Reason: own words were chosen by the user (scanned or typed), and Phase 4 D-E gave them priority, so this
    is the smaller change for existing users. On a fresh day this is exactly the user's formula
    `catalogShare = floor(planned / 2)`.
  - **Per-day accounting:** `catalogTarget = min(planned, max(0, floor(goal/2) − introducedCatalog))` and
    `ownTarget = planned − catalogTarget`. Since `planned = goal − introducedToday` (outside the backlog rule),
    `ownTarget` equals `goal − floor(goal/2) − introducedOwn` capped by `planned`, so no separate own count is needed.
    Reason: splitting the remaining `planned` again after every graded card would shift the plan's composition
    during the day. For example, the queue was built as 5 + 5, and after one catalog word Today would show 5 + 4. A
    "Learn set" session would also never use up the catalog half. With per-day accounting, both sides count down in
    step and the day stays 50/50 of the goal. Approved by the user (Revision 2).
  - **Short side:** `c0 = min(catalogTarget, catalogAvailable)`, `o0 = min(ownTarget, ownAvailable)`, then
    `catalog = c0 + min(catalogAvailable − c0, ownTarget − o0)` and `own = o0 + min(ownAvailable − o0, catalogTarget − c0)`.
    `catalog + own ≤ planned` always holds, because only one side can be short and still have spare supply.
  - **Edge cases:** `planned` nil (no plan) → no quota; `planned` 0 (backlog rule or goal reached) → 0 / 0; no
    catalog → `catalogAvailable` counts only met catalog words, so own words take every slot (identical to today's
    behaviour when no catalog words exist).
  - **Catalog side:** never-reviewed words with a `catalogEntryID` (met through "Learn" but never graded, oldest
    first), then unmet entries in planner order (intro cards). **Own side:** never-reviewed words without a
    `catalogEntryID` (manual and scanned, including D-D term matches), oldest first.
  - **Folder scope** (Today folder selected, `folderID != nil`): no quota and no intros. The old oldest-first
    selection is unchanged (Phase 4 D-F).
- **S-9 Keep going.** The goal-sized batch `L` (`newWordGoal ?? defaultMinutes`) uses the same split with
  `planned = goal = L` and `introducedCatalog = 0`. Own side: extra never-reviewed own words. Catalog side: extra
  never-reviewed catalog words, then further entries. With a folder selected it stays the old own-words-only batch.
  `offersKeepGoing` keeps its rule (`planned != nil`, nothing remaining, more own words or more catalog entries) and
  takes the quota so "remaining" matches the hero.
- **S-10 Session order in the plan session.** The queue alternates intro, plan word, intro, plan word…, starting with
  an intro. Leftovers of the longer list follow in their order. Plan words are reviews plus own and catalog new
  words, shuffled as today. Recall cards ("Learn") and replacement intros ("I already know this") are still appended
  at the end. Reason: the mockup says "intro cards and own new words alternate". Alternating with the whole shuffled
  plan keeps `FlashcardQueue` simple and keeps day-1 sessions (intros only) unchanged.
- **S-11 One plan computation for Today and the session.** A new `DailyStudyStore.todayPlan(…)` returns `planned`,
  the quota, the intro entries and `catalogHasMoreBeyondPlan`. It takes a `catalogEntries: (Int) -> [CatalogEntry]`
  closure (the view passes `catalog.entries(for:storedWords:excluding:limit:)`). `TodayView` and
  `DailyStudyStore.sessionPlan` (which `FlashcardsView.startSession` calls) both use it, so the hero count and the
  session queue cannot disagree. Reason: Phase 4
  duplicated this math in both views.
- **S-12 No DB schema change, no SwiftData change.** Verified:
  - No new persisted property: set rows are virtual, the split reads existing `catalogEntryID`, `introducedIDs`
    and `catalogTopicIDs`, and set folders keep `catalog_set`.
  - No new Supabase migration, RLS or DB test is needed.
  - No sync, `RemoteRecords` or `RemoteMergePolicy` change.
- **S-13 Logging.** No new events. `.wordAdded` (`source: catalog`, `known`) already covers words created in a set
  session. Set ids, terms and topic names are never logged.

## Acceptance criteria

The `catalogStart` fixture is pl ← ru, goal 5, no words, run with `UITEST_CATALOG=sample`. Sample sets: food 3
(woda, chleb, jabłko), home 1 (dom), nature 1 (kot), people 1 (mama), travel 1 (pociąg). The new `catalogSets`
fixture is defined under UI-test support.

- **AC-1 Always-visible sets.** With `catalogStart`, the Dictionary folder sheet shows "Sets · A1" with five rows in
  `WordCategory.allCases` order: food, home, travel, nature, people. Each row shows "0 of N in dictionary" and a
  chevron. Rows exist for empty sets. No `WordFolder` row exists before a word is met.
- **AC-2 Set row navigates and does not filter.** Tapping a set row in the folder sheet (Today or Dictionary) closes
  the sheet and pushes the Set screen on that tab. Going back shows the tab with its previous folder filter
  unchanged ("All folders"). User-folder rows still select a filter with a checkmark. A set can never be the selected
  filter.
- **AC-3 Set screen.** For food in `catalogSets`, the screen shows:
  - the topic tile and title «Еда и напитки»;
  - the subtitle «A1 · 2 из 3 в словаре · 1 знаю»;
  - a known/learning bar;
  - one accent button «Учить набор»;
  - the header «Слова · 3»;
  - rows woda «знаю», chleb «учу», jabłko «новое» (muted), in catalog rank order.
- **AC-4 Preview.** Tapping a row opens a sheet with the status pill, term, translation, part of speech, example
  (with translation) and a pronounce button. «Закрыть» closes it. Nothing is written.
- **AC-5 Learn set is topic-only.** With `catalogStart`, food › «Учить набор» shows intro cards woda, then chleb
  (not dom, which ranks higher globally), then jabłko. After "Learn" on woda and going back, woda shows «учу» and the
  header reads «1 из 3 в словаре».
- **AC-6 Learn set credit.** A word learned in a set session and graded counts as introduced today. Today's planned
  new words drop by one, and the catalog half shrinks first (S-8). Unit-tested.
- **AC-7 Learn set states.** A set with available entries shows «Учить набор». A set with only due words shows
  «Повторить набор · N», and its session holds those words only. A set with neither shows the done line and no
  button. In `catalogSets`, nature (kot is a learned manual word, matched by term) shows the done line.
- **AC-8 Today carousel.** For the whole-workspace scope of a pair with a catalog, Today shows the header «Наборы ·
  A1» with «Все ›» and a horizontal row of set tiles (icon, title, "N of M", bar) between the plan card and the
  camera card, on day 1 too. The order is selected topics first, then started sets (met > 0), then the rest, each
  group in `allCases` order, with "Other" always last. In `catalogSets` (topic travel selected) the order is travel,
  food, nature, home, people. The carousel is hidden when a folder is selected or the pair has no catalog.
- **AC-9 All sets list.** «Все ›» pushes «Наборы» with every set row grouped by level. A row pushes the Set screen.
- **AC-10 50/50 split.** In `catalogSets` (goal 5, two own never-reviewed words, four available entries, no due
  reviews), the plan is 3 catalog + 2 own (own is short by one). The hero shows «0 из 5» and «5 новых». The session
  starts with intro pociąg (selected topic first), and the card after "Learn" is an own-word flashcard (S-10).
- **AC-11 Split edge cases** (unit): odd planned, planned 0, backlog rule, no catalog, folder scope, both sides short,
  catalog over its half after a set session, keep-going batch.
- **AC-12 Unchanged behaviour.** The `dailyPlan` fixture without a catalog shows «0 из 6» and keep-going as before.
  Day-1 `catalogStart` shows «5 новых», and the first intros stay woda then dom. Quiz, listening, Add Word, scanner
  and the word-row folder menu are unchanged. Removing folders never deletes words.
- **AC-13 Accessibility.** At AX5, tiles grow taller and the row still scrolls horizontally. The set header stacks
  the tile above the text. Rows wrap without clipping. VoiceOver reads tiles and rows as one element each, with
  label, value and hint. Status is text, never colour-only. Dark mode uses tokens only.
- **AC-14** Build with zero warnings, unit tests green, `CatalogFlowTests` green, localization check clean, no DB
  migration.

## Design spec

Turns mockup sections 1, 2A, 3 and 4 T1 into SwiftUI with existing tokens. Copy below is the Russian localization;
the English source strings are in Localization keys. No new colour tokens, so ThemeTests is unchanged.

### Shared: `CatalogSetRow` (new, `Views/Components/CatalogSetRow.swift`; folder sheet + sets list)

- Content: `HStack(spacing: AppSpacing.s)`:
  - 32 pt `@ScaledMetric(relativeTo: .body)` `appAccentSoft` tile (radius `AppRadius.control`) with the ink topic
    symbol (`WordCategory.catalogSymbol`, `.body`, `.fontWeight(.medium)`), hidden from accessibility;
  - a `VStack(alignment: .leading, spacing: AppSpacing.xxs)`: topic title (`topic.title`, `.body`, `appInk`; no
    "A1 ·" prefix because the section header carries the level), «3 из 6 в словаре» (`.footnote`, `subtleText`,
    `.monospacedDigit()`, existing key `%lld of %lld in dictionary`, also for 0: «0 из 5 в словаре»), and a 4 pt
    `ProgressSegmentsBar` with three segments from `ProgressSegmentsBar.Segment.knowledge(learned: known,
    learning: learning, new: total − known − learning)` (known `appMastery`, learning `appLearning`, new
    `appRingTrack`, as in `StudyProgressCard`). The bar sizes segments against the sum of the visible ones, so
    without the `new` segment, known + learning alone would fill it (Revision 1, finding 1);
  - `Spacer`, `chevron.right` (`.caption.semibold`, `subtleText`, hidden).
- `frame(minHeight: 44)`, `contentShape(Rectangle())`.
- At AX sizes the tile stacks above the texts (`AnyLayout` as in `ModeRow`).
- It is a `Button` (the caller passes the action) with `.accessibilityElement(children: .combine)`:
  - label: the topic title;
  - value: «3 из 6 в словаре, знаю: 1, учу: 2»;
  - hint: «Открыть набор»;
  - identifier passed by the caller.
- Mockup deviation (small): the empty row reads «0 из 5 в словаре» instead of «0 из 5», so every row uses one string.

### Folder sheet (mockup 1)

- The existing "Sets · A1" section (`Text("Sets · \(level)")`, id `folderSetsSection`) now lists `CatalogSetRow`s for
  every set of the pair, grouped by level, "Other" last. It is still hidden in edit mode, and set rows still have no
  swipe, delete or move.
- Row ids stay `folderOption-set-<raw>` (e.g. `folderOption-set-a1.food`). A tap stores the key in
  `pendingSet`, sets `showFolders = false`, and the sheet's `onDismiss` calls `openSet(key)`, so the push happens
  after the sheet is gone (no simultaneous sheet/push transition).
- Set rows show no checkmark and no `.isSelected` trait. The "Learned" footer stays under the user-folder section
  only.
- Existing bug fix (Revision 1, finding 1): the "All folders" and user-folder progress rows (FolderPicker.swift
  ~293–296) pass only learned and learning, so a folder with 1 learned word out of 40 shows a full bar. They now pass
  `Segment.knowledge(learned:learning:new: breakdown.new)`, so the bar has the `appRingTrack` new segment like the
  Progress card.
- Rows appear only where the caller passes sets (Today and Dictionary filters). Add Word and scanner pickers pass
  none (unchanged).

### Set screen `CatalogSetView` (new, `Views/Catalog/CatalogSetView.swift`; mockup 2A)

- Pushed screen, inline navigation title empty (the mockup shows only the back button), `appBackground`,
  `ScrollView` → `VStack(alignment: .leading, spacing: AppSpacing.l)`, horizontal padding `AppSpacing.l`, top
  `AppSpacing.xs`.
- **Header card** (`cardStyle()`, radius `AppRadius.card`, padding `AppSpacing.m`, `VStack(spacing: AppSpacing.s)`):
  - Title line: 36 pt `@ScaledMetric(relativeTo: .title3)` `appAccentSoft` tile (radius control) with the ink topic
    symbol (`.title3`, medium); next to it a `VStack(alignment: .leading, spacing: AppSpacing.xxs)` with the title
    (`topic.title`, `.title3.weight(.bold)`, `.isHeader`, wraps, id `catalogSetTitle`) and the subtitle
    `Text(verbatim: "A1 · \(String(localized: "\(met) of \(total) in dictionary")) · \(String(localized: "\(known) known"))")`
    (`.footnote`, `subtleText`, monospaced digits). The tile stacks above the texts at AX sizes.
  - Progress: `ProgressSegmentsBar` 6 pt `@ScaledMetric` with the same three `Segment.knowledge(…)` segments (known
    `appMastery`, learning `appLearning`, new `appRingTrack`). The subtitle
    and bar form one accessibility element: label = title, value = the row value string, id `catalogSetProgress`.
  - Action, per S-6:
    - `NavigationLink { FlashcardsView(session: .set(key)) }` labelled «Учить набор» or «Повторить набор · N»,
      `PrimaryButtonStyle(kind: .accent)` (the only accent button on the screen), id `catalogSetLearnButton`.
      Hint for `.learn`: «Сначала новые слова набора, потом повторение». Hint for `.review(n)`: «Повторить слова
      набора, которые пора повторить» (its own key, Revision 1, finding 6);
    - or the done line: `Label` with `checkmark.circle`, `.subheadline`, `subtleText`, wraps, id `catalogSetDoneLine`.
- **Words**: section header «Слова · 3» (`.footnote.bold`, uppercase, tracking 0.6, `subtleText`), then one
  `cardStyle()` card of rows with 1 pt `appBorder` hairlines inset `AppSpacing.m` (no inset at AX).
  - Row: a `Button` that opens the preview, `frame(minHeight: 52)`, padding `AppSpacing.s` vertical / `AppSpacing.m`
    horizontal.
  - Leading `VStack(alignment: .leading, spacing: 2)`: term (`.headline`; `appInk` when met, `subtleText` when new)
    and translation (`.subheadline`, `subtleText`; `Word.translation` when met, gloss when new). Both wrap.
  - Trailing status pill (`SetStatusPill`, private to the screen file and reused by the preview through the same
    file):
    - new: `subtleText` on `appSecondarySurface` capsule (≈4.8:1 light, ≈5.8:1 dark);
    - learning: `appInk` on `appAccentSoft`;
    - known: `appMastery` text on clear with a 1 pt `appMastery` capsule stroke (5.65:1 on paper, ≈5.9:1 on card;
      dark 8BD3A8 on card ≥ 8:1).

    Pill text is `.caption.weight(.bold)`, padding 8 / 4, `fixedSize`.
  - At AX sizes the pill moves under the texts (`AnyLayout` VStack).
  - Accessibility: one element; label «woda, вода», value = status text, hint «Показать слово», id
    `catalogSetWord-<entry.id>` (e.g. `catalogSetWord-water.noun`).
- No haptics. No animation besides the bar's built-in `.snappy` (none with Reduce Motion).

### Word preview sheet (mockup 2A caption, S-5)

- `.sheet(item:)` from the Set screen, `presentationDetents([.medium, .large])`, drag indicator visible,
  `appBackground`. Inside a `NavigationStack`: inline title empty, trailing «Закрыть» (existing key "Close",
  `appAccentText`, id `catalogWordPreviewClose`). Content in a `ScrollView`, padding `AppSpacing.l`.
- Content: the card face of `CatalogIntroCard`, extracted as `CatalogEntryFace` (same file). It has the same
  flashcard geometry, pills row, pronounce overlay, `WholeWordText` term, gloss, part of speech and example block,
  and takes `term`, `gloss` and a leading pill view:
  - intro card: «Новое слово» (`sparkles`) + «A1 · Еда и напитки», exactly as today;
  - preview: the `SetStatusPill` + «A1 · Еда и напитки».

  No buttons. One accessibility element: label «A1 · Еда и напитки, знаю: woda — вода, существительное», example
  as value, id `catalogWordPreview`.

### Learn set session (mockup 3)

- `FlashcardsView(session: .set(key))`: navigation title = topic title (inline), and the same card views,
  `CatalogIntroCard`, `UndoBanner` and `SessionProgress` as the plan session.
- The completed screen's button reads «К набору» ("Back to the set") instead of «Назад к «Сегодня»»; it still
  `dismiss()`es. Mockup deviation: no extra «Набор · знакомство» label above the progress, because
  `SessionProgress` already shows «Ответы N из M» and the title names the set.

### Today carousel T1 (mockup 4)

- Placement: in the non-empty branch, directly after `todayHero`, before the camera card. Only when
  `selectedFolderID == nil` and the pair has a catalog (`!setSummaries.isEmpty`). On day 1 too (the folder picker
  stays hidden then).
- Header: `HStack(alignment: .firstTextBaseline)`:
  - `sectionHeader("Sets · \(level)")`, using the first summary's level;
  - `Spacer`;
  - `NavigationLink { CatalogSetListView() }` showing «Все» + `chevron.right` (`.subheadline.weight(.semibold)`,
    `appAccentText`, min 44 × 44 hit area, id `todaySetsAllButton`, label «Все наборы» via the key "All sets").

  At AX sizes the header stacks (link under the title).
- Row: `ScrollView(.horizontal, showsIndicators: false)` → an eager `HStack(spacing: AppSpacing.s)` of tiles (at
  most about 8 sets, so no lazy stack is needed; an eager stack lets tiles share the tallest height),
  `.contentMargins(.horizontal, AppSpacing.l, for: .scrollContent)` and `.padding(.horizontal, -AppSpacing.l)`, so
  tiles bleed to the screen edge while the first one aligns with the content.
- Tile (`Button`, `TileButtonStyle`):
  - layout: `VStack(alignment: .leading, spacing: AppSpacing.xs)`, width `@ScaledMetric(relativeTo: .body)` 128
    capped at 220, padding `AppSpacing.s`, `cardStyle()` radius `AppRadius.card`;
  - content: a 32 pt `@ScaledMetric` `appAccentSoft` tile (radius control) with the ink symbol; the title
    (`.headline`, wraps, up to 3 lines then `minimumScaleFactor(0.9)`); «3 из 6» (`.footnote`, `subtleText`,
    monospaced, existing key `%lld of %lld`); a 4 pt `ProgressSegmentsBar` with the three `Segment.knowledge(…)`
    segments.
  - Tiles in a row share the tallest height (`frame(maxHeight: .infinity, alignment: .top)` inside a
    `fixedSize(horizontal: false, vertical: true)` HStack).
  - Accessibility: one element, label = title, value as `CatalogSetRow`, hint «Открыть набор», id
    `todaySetTile-<raw>`.
  - The tap sets `openedSet = key`; the push uses `.navigationDestination(item: $openedSet)`.
- **Accessibility sizes** (`dynamicTypeSize.isAccessibilitySize`): no carousel. At AX5 a `.headline` title such as
  «Путешествия» is about 50 pt tall per line, and a tile has about 196 pt of usable width, so tile titles would clip.
  Instead, the same header (stacked) is followed by one `cardStyle()` card of `CatalogSetRow`s in carousel order,
  with `appBorder` hairlines (no inset at AX). Row ids stay `todaySetTile-<raw>`, so tests and VoiceOver behave the
  same at every size (Revision 1, finding 3).
- Reduce Motion: no custom animation (system scroll and push only).

### Sets list `CatalogSetListView` (new, `Views/Catalog/CatalogSetListView.swift`)

- Pushed, inline title «Наборы». `ScrollView` → per level, a section header «Наборы · A1», then one `cardStyle()`
  card of `CatalogSetRow`s with `appBorder` hairlines inset `AppSpacing.m + 32 + AppSpacing.s` (none at AX).
- Row ids `setListRow-<raw>`. Each row is a `NavigationLink { CatalogSetView(set:) }`.

### Rubric check (mobile-ios-design §10)

- No raw colours or font sizes. Accent fill is used only for the «Учить набор» button.
- New contrast pairs are checked above (status pills).
- Rows and tiles stack or grow at AX sizes. Every control is ≥ 44 pt. There are no gesture-only actions (preview,
  set rows and tiles are buttons).
- No new animations. State is text (pills, done line, counts), never colour only. One primary action per screen
  state.
- No destination is duplicated in the tab bar (Sets are reached from Today and the folder sheet, not a tab).
- Behaviour changes are deliberate and listed: S-3 (no set filter), S-8 to S-10 (plan math, order).

## Changes by file

Order: model/services → stores → views → UI-test support → docs. Run `xcodegen generate` after adding files.

### Model

- No change (S-12).

### Services

- `Services/Practice/DailyPlan.swift`
  - Add `struct NewWordQuota: Equatable { let own: Int; let catalog: Int; var total: Int; static let zero }`.
  - Add `static func splitNewWords(planned: Int, goal: Int, introducedCatalog: Int, catalogAvailable: Int,
    ownAvailable: Int) -> NewWordQuota`, exactly per S-8. Clamp negative inputs to 0. `planned <= 0` → `.zero`.
    Doc comment: floor for the catalog, per-day accounting, short-side rule.
- `Services/Catalog/CatalogPlanner.swift`
  - `next(…)` gains `set: CatalogSetKey? = nil`. When set, only entries with `entry.set == set` are considered.
    Order stays `ordered(…)` (rank within one set). Existing callers are unchanged.
- `Services/Catalog/CatalogSetProgress.swift` (new, pure, no SwiftUI)
  - `enum CatalogSetStatus: Equatable { case new, learning, known }`.
  - `struct CatalogSetItem: Identifiable, Equatable { let entry: CatalogEntry; let word: Word?; let status:
    CatalogSetStatus; var id: String { entry.id } }`.
  - `struct CatalogSetSummary: Identifiable, Hashable { let set: CatalogSetKey; let total: Int; let met: Int; let
    known: Int; let learning: Int; var id: String { set.rawValue } }`.
  - `enum CatalogSetAction: Equatable { case learn, review(Int), done }`.
  - `enum CatalogSetProgress`:
    - `static func sets(_ catalog: PairCatalog) -> [CatalogSetKey]`: every (level, topic) with entries, sorted by
      `CatalogSetKey.isOrderedBefore`, except that `.other` goes last within its level (S-2).
    - `static func items(_ catalog: PairCatalog, set: CatalogSetKey, workspaceWords: [Word]) -> [CatalogSetItem]`:
      S-4 matching. Build two lookups once in O(words): active words by `catalogEntryID`, and active words by each
      term key (oldest first). Then map the set's entries in `ordered(catalog, topics: [])` order. Status comes from
      `StudyProgress.stage`.
    - `static func summary(_ set: CatalogSetKey, items: [CatalogSetItem]) -> CatalogSetSummary`.
    - `static func summaries(_ catalog: PairCatalog, workspaceWords: [Word]) -> [CatalogSetSummary]`: builds the
      lookups once for all sets (performance, see Risks).
    - `static func carouselOrder(_ summaries: [CatalogSetSummary], selected: Set<WordCategory>) -> [CatalogSetSummary]`:
      stable groups (selected → met > 0 → rest), each in input order, `.other` always last.
    - `static func action(availableEntries: Int, dueWords: Int) -> CatalogSetAction`.
- `Services/Practice/FlashcardSession.swift` (new): move `enum FlashcardSession` out of FlashcardsView.swift so stores
  can use it. It becomes `Equatable` with cases `review`, `hardWords`, `keepGoing` and `set(CatalogSetKey)`, plus
  `var replacementSet: CatalogSetKey?` (the key for `.set`, nil otherwise). The replacement intro after "I already
  know this" comes from that set, or from the whole catalog when nil.
- `Services/Catalog/FlashcardQueue.swift`
  - Add `enum Order { case interleaved, introsFirst }`. Change the init to
    `init(words:intros:order: Order = .interleaved)`. `.interleaved` alternates intro/word starting with an intro and
    appends the rest of the longer list. `.introsFirst` keeps today's behaviour.
  - `resolveCurrent(using:isIntroAvailable:)` and `skipUnresolved(using:isIntroAvailable:)` gain
    `isIntroAvailable: (CatalogEntry) -> Bool = { _ in true }` (Revision 1, finding 5). An intro that is no longer
    available is skipped like an unresolved word; `skipUnresolved` also removes it from `unresolvedIntroIDs` so
    `total` shrinks. Example: the Today plan session and a Dictionary-tab set session are both open, and the other
    session already met the entry. The view passes `{ catalog.isAvailable($0, for: active, storedWords:
    storedAllWords) }`. `CatalogWordStore.add` stays idempotent as a backstop when the `@Query` has not refreshed
    yet.
  - Otherwise unchanged: `total`, `learn`, `markKnown` and `undoKnown` work on positions. Note in the doc comment
    that `undoKnown` reinserts at the current index, which stays correct with interleaving. A pending "already
    known" entry is not written yet, so it stays available and its undo card is never skipped.

### Stores

- `Stores/DailyStudyStore.swift`
  - `func newWordQuota(goalMinutes: Int?, words workspaceWords: [Word], plannedNewWords: Int?,
    availableCatalogEntries: Int, now: Date = .now) -> DailyPlan.NewWordQuota?`:
    - nil without `plannedNewWords` or a goal;
    - `introducedCatalog` = active words in today's `introducedIDs` with `catalogEntryID != nil` (Array `contains`,
      as the file already does for persistent ids);
    - candidates = the same "planned new" filter `reviewWords` uses (due, not done today, `DailyPlan.isNew`, not
      pending), split by `catalogEntryID`;
    - calls `DailyPlan.splitNewWords` with `catalogAvailable = catalogCandidates + availableCatalogEntries`.
  - `reviewWords(for:plannedNewWords:quota: DailyPlan.NewWordQuota? = nil, now:)`: with a quota, new words =
    `oldestFirst(own).prefix(quota.own) + oldestFirst(catalogWords).prefix(quota.catalog)`. Without one, today's
    path is unchanged (folder scope, existing tests).
  - `progress`, `planSplit`, `offersKeepGoing`, `hasExtraNewWords`: add `quota: DailyPlan.NewWordQuota? = nil` and
    pass it to `reviewWords`. `catalogNewWords` stays the intro count.
  - Replace `catalogSlots(for:plannedNewWords:now:)` with `catalogSlots(for words: [Word], quota:
    DailyPlan.NewWordQuota?, now:) -> Int` = `quota.catalog − min(quota.catalog, catalog never-reviewed candidates)`;
    0 without a quota.
  - Replace `extraCatalogSlots` and the catalog part of keep-going with
    `struct KeepGoingBatch { let words: [Word]; let catalogEntries: Int }` and
    `func keepGoingBatch(for words: [Word], plannedNewWords: Int?, quota: DailyPlan.NewWordQuota?, goalMinutes: Int?,
    availableExtraCatalogEntries: Int, now: Date = .now) -> KeepGoingBatch` per S-9. With a nil quota it returns
    `keepGoingWords(…)` and 0 entries. Keep `keepGoingWords(for:plannedNewWords:goalMinutes:now:)` as the
    folder-scope path.
  - `struct TodayPlan: Equatable { let planned: Int?; let quota: DailyPlan.NewWordQuota?; let intros: [CatalogEntry];
    let catalogHasMoreBeyondPlan: Bool; var catalogCount: Int { intros.count } }` and
    `func todayPlan(goalMinutes: Int?, workspaceWords: [Word], includesCatalog: Bool,
    catalogEntries: (_ limit: Int) -> [CatalogEntry], now: Date = .now) -> TodayPlan`. Steps:
    1. `planned = plannedNewWordCount(…)`.
    2. If `!includesCatalog` → quota nil, no intros.
    3. Else `candidates = catalogEntries((planned ?? 0) + 1)`, `quota = newWordQuota(…, availableCatalogEntries:
       candidates.count)`, `slots = catalogSlots(for: workspaceWords, quota:)`, `intros = candidates.prefix(slots)`,
       `hasMore = candidates.count > slots`.
  - Session building moves out of `FlashcardsView` (Revision 1, finding 2):
    `struct SessionPlan: Equatable { let words: [Word]; let intros: [CatalogEntry]; let order: FlashcardQueue.Order;
    let isFreePractice: Bool }` and `func sessionPlan(_ session: FlashcardSession, workspaceWords: [Word],
    scopeWords: [Word], includesCatalog: Bool, goalMinutes: Int?,
    catalogEntries: (_ set: CatalogSetKey?, _ limit: Int) -> [CatalogEntry],
    setWords: (CatalogSetKey) -> [Word], now: Date = .now) -> SessionPlan`. Cases:
    - `.hardWords`: `StudyProgress.hardWords(scopeWords)`, no intros.
    - `.review`: `todayPlan` (with `catalogEntries(nil, $0)`); words = `reviewWords(for: scopeWords, plannedNewWords:
      plan.planned, quota: plan.quota)`; intros = `plan.intros`; order `.interleaved`.
    - `.keepGoing`: `todayPlan`; `fetched = catalogEntries(nil, plan.intros.count + L)`; `batch =
      keepGoingBatch(…, availableExtraCatalogEntries: max(0, fetched.count − plan.intros.count))`; intros =
      `fetched.prefix(plan.intros.count + batch.catalogEntries)`; words = `batch.words`; `.interleaved`.
    - `.set(key)` (S-6): L = `newWordGoal(minutes:) ?? defaultMinutes`; intros = `catalogEntries(key, L)`; words =
      `reviewWords(for: setWords(key), plannedNewWords: nil)`; `.introsFirst`; never free practice.
    - `isFreePractice` is true for `.review` / `.keepGoing` when both lists are empty and `scopeWords` is not; then
      `words = scopeWords`.

    Words come back unshuffled. The view only shuffles, takes `prefix(10)` when `isFreePractice`, and builds the
    queue.
  - `func setAction(setWords: [Word], availableEntries: Int, now: Date = .now) -> CatalogSetAction` =
    `CatalogSetProgress.action(availableEntries:dueWords: reviewWords(for: setWords, plannedNewWords: nil,
    now:).count)`. The Set screen and the `.set` session share this definition of "due in the set".
- `Stores/CatalogStore.swift`
  - `func setSummaries(for workspace: WorkspaceStore.Option, storedWords: [Word]) -> [CatalogSetSummary]`, in display
    order (empty without a catalog).
  - `func setItems(for:set:storedWords:) -> [CatalogSetItem]`.
  - `func setEntries(for:set:storedWords:excluding:limit:) -> [CatalogEntry]`: `CatalogPlanner.next(…, set:)`.
  - `func setWords(for:set:storedWords:) -> [Word]`: the items' words.
  - `func nextEntries(for:set: CatalogSetKey?, storedWords:excluding:limit:) -> [CatalogEntry]`: `setEntries` when a
    set is given, else the existing `entries(…)`. It feeds the `sessionPlan` closure and the replacement intro
    (`session.replacementSet`).
  - `func isAvailable(_ entry: CatalogEntry, for:storedWords:) -> Bool`: `CatalogPlanner.isAvailable` over the
    workspace presence (finding 5).
  - All of them scope `storedWords` to the workspace through the existing private `presence`-style filter
    (`effectiveWorkspaceID`). `topicSummaries` stays for Account.
- `Stores/FolderLibraryStore.swift`
  - Remove `SetSection` and `setSections` (no caller left). Keep `setOptions`/`userOptions`. Update
    `CatalogFolderRulesTests` line ~102.

### Views

- `Views/Components/CatalogIntroCard.swift`: extract `CatalogEntryFace` (Design spec). `CatalogIntroCard` uses it
  with the «Новое слово» pills; its identifiers and accessibility stay the same.
- `Views/Components/CatalogSetRow.swift` (new): Design spec.
- `Views/Components/ProgressSegmentsBar.swift`: add `extension ProgressSegmentsBar.Segment { static func
  knowledge(learned: Int, learning: Int, new: Int) -> [Segment] }`, returning ids `learned` / `learning` / `new` with
  `appMastery` / `appLearning` / `appRingTrack` and `new` clamped at 0. `StudyProgressCard` switches to it (same
  output). Set row, tile, Set header and FolderPicker progress rows use it (finding 1).
- `Views/Components/FolderPicker.swift`
  - Replace `showsSets: Bool` with `sets: [CatalogSetSummary] = []` and `openSet: ((CatalogSetKey) -> Void)? = nil`.
  - `selectableOptions` → `library.userOptions` always.
  - The Sets section groups `sets` by `set.level` and renders `CatalogSetRow` (id `folderOption-set-<raw>`). A tap
    stores the key in `@State pendingSet` and closes the sheet; `.sheet(isPresented:onDismiss:)` calls
    `openSet(pendingSet)` and clears it.
  - `selectionTitle` reads user options only. Remove the `onChange(of: showsSets)`.
  - `optionRow` progress bar: `Segment.knowledge(learned: breakdown.learned, learning: breakdown.learning, new:
    breakdown.new)` (fixes the pre-existing full-bar bug, finding 1).
- `Views/Catalog/CatalogSetView.swift` (new folder `Views/Catalog`)
  - `let set: CatalogSetKey`; env `WorkspaceStore`, `CatalogStore`, `DailyStudyStore`; `@Query storedWords`.
  - Computes:
    - `items = catalog.setItems(…)` and `summary = CatalogSetProgress.summary(…)`;
    - `action = dailyStudy.setAction(setWords: catalog.setWords(…), availableEntries: catalog.setEntries(…,
      excluding: [], limit: 1).count)`; the view has no due logic of its own.
  - Preview state: `@State previewItem: CatalogSetItem?`.
  - The view only reads; nothing is written here.
  - If the pair loses its catalog (workspace switch), `onChange(of: workspaces.activeID)` calls `dismiss()`.
- `Views/Catalog/CatalogSetListView.swift` (new): Design spec. It reads `catalog.setSummaries`.
- `Views/Practice/FlashcardsView.swift`
  - `FlashcardSession` moves to Services (see above).
  - `startSession` becomes:
    1. `let plan = dailyStudy.sessionPlan(session, workspaceWords: allWords, scopeWords: words, includesCatalog:
       folderID == nil && workspaces.active != nil, goalMinutes: workspaces.active?.goalMinutes, catalogEntries: {
       catalog.nextEntries(for: active, set: $0, storedWords: storedAllWords, excluding: [], limit: $1) }, setWords:
       { catalog.setWords(for: active, set: $0, storedWords: storedAllWords) })`.
    2. Shuffle the words (prefix 10 when `plan.isFreePractice`).
    3. `FlashcardQueue(words:intros:order: plan.order)`; create the undo controller when there are intros.

    No plan math stays in the view.
  - `markKnown`: replacement = `catalog.nextEntries(for: active, set: session.replacementSet, storedWords:,
    excluding: queue.introEntryIDs, limit: 1).first`.
  - `resolveCurrent` / `skipUnresolved` calls pass `isIntroAvailable` (finding 5).
  - Navigation title: `.set(key)` → `Text(verbatim: key.topic.title)`. Completed button: «К набору» for `.set`.
- `Views/Today/TodayView.swift`
  - Replace the inline plan math (lines 33–49) with `let plan = dailyStudy.todayPlan(…includesCatalog:
    selectedFolderID == nil …)`. Pass `plan.quota` to `progress`, `planSplit` and `offersKeepGoing` (with
    `catalogNewWords: plan.catalogCount` and `catalogHasMoreBeyondPlan: selectedFolderID == nil &&
    plan.catalogHasMoreBeyondPlan`).
  - `let sets = workspaces.active.map { catalog.setSummaries(for: $0, storedWords: storedAllWords) } ?? []`.
  - Add `setsCarousel(CatalogSetProgress.carouselOrder(sets, selected: active.catalogTopics))` after the hero when
    `selectedFolderID == nil && !sets.isEmpty`.
  - `FolderPicker(…, sets: sets, openSet: { openedSet = $0 })`.
  - `@State private var openedSet: CatalogSetKey?` + `.navigationDestination(item: $openedSet) { CatalogSetView(set: $0) }`
    on the `TimelineView` content inside the `NavigationStack`. Reset `openedSet = nil` on workspace change.
  - The carousel tile is a private `SetTile` view in this file (one screen only). At accessibility sizes the section
    renders `CatalogSetRow`s in a card instead of the carousel (Design spec).
- `Views/Dictionary/WordListView.swift`
  - `FolderPicker(…, sets: catalog.setSummaries(…), openSet: { openedSet = $0 })`, with env `CatalogStore` and the
    same `navigationDestination(item:)` on the `VStack` inside the `NavigationStack`.
  - The "Delete folder" toolbar guard and the Add Word initial folder stay (they already check user folders). Reset
    `openedSet` on workspace change.

### UI-test support

- `Services/UITestSupport/UITestFixtures.swift`: new case `catalogSets` (doc comment: launch with
  `UITEST_CATALOG=sample`):
  - pl ← ru workspace: `dailyMinutes = 5`, `catalogTopicIDs = ["travel"]` (l10n:data).
  - Set folder `a1.food` at `CatalogFolderID.make(workspaceID:set:)`, with `catalogSetRawValue = "a1.food"`.
  - Words:
    - «вода»/woda: `catalogEntryID "water.noun"`, category food, learned (repetitions 3, interval 30, due +30 d),
      member of the food set;
    - «хлеб»/chleb: `catalogEntryID "bread.noun"`, food, learning (repetitions 2, interval 3,
      `lastReviewGradeRawValue = "good"`, due +2 d), member of the food set;
    - «кот»/kot: manual, learned (matches `cat.noun` by term);
    - «книга»/książka and «молоко»/mleko: manual, never reviewed (`fresh`).

  Expected values: plan 3 catalog + 2 own; the food set has 2 of 3 met, 1 known, 1 learning; nature has 1 of 1, done;
  carousel order travel, food, nature, home, people.
- `MojSlownikUITests/E2ETestCase.swift`: add `catalogSets` to the mirrored `Fixture` enum.

### Docs (same change)

- `DESIGN.md`:
  - §5 Folder progress row: set rows are virtual `CatalogSetRow`s, every set listed, a tap pushes the Set screen,
    no filter, ids unchanged.
  - New component rows: Set row (its 4 pt bar has three segments known/learning/new through
    `Segment.knowledge`, track colour `appRingTrack` for new), Set screen (header, action states with their hints,
    word rows, status pills), Word preview, Today sets carousel (eager HStack of equal-height tiles; at AX sizes a
    vertical card of set rows), Sets list.
  - Segmented progress bar: callers always pass the `new` segment (it sizes against visible segments); the Folder
    progress row entry notes the fix.
  - New-word card: mention `CatalogEntryFace`.
  - §6: no new symbols (`checkmark.circle` for the done line, added to the table).
- `docs/architecture.md`:
  - Word catalog › Plan math: rewrite for S-8, S-9 and S-11 (`DailyPlan.splitNewWords`, `newWordQuota`,
    `todayPlan`, `keepGoingBatch`; floor for the catalog; per-day accounting).
  - Session: interleaving (S-10), `.set` sessions.
  - New bullet "Sets": virtual from the catalog, S-4 status, Set screen, «Учить набор», carousel order.
  - Study Folders › Set folders: "listed only as navigation rows; never a filter".
- `.codex/plans/feedback-todo.md`: tick the plan box with this link, then the implementation and PR boxes later (the
  file already has unrelated uncommitted tracker edits; keep them).

## Reuse

- Catalog: `CatalogStore`, `CatalogPlanner` (`termKeys`, `ordered`, `next`, `isAvailable`), `CatalogSetKey`,
  `WordCategory.catalogSymbol`, `CatalogWordStore` (unchanged, still creates set folders lazily),
  `VocabularyStore.addCatalogWord`, `CatalogUndoController`, `FlashcardQueue`, `CatalogIntroCard` (refactored, not
  forked), `UndoBanner`.
- Plan: `DailyPlan` (`newWordGoal`, `isNew`, `oldestFirst`, `plannedNewWords`), `DailyStudyStore`
  (`plannedNewWordCount`, `reviewWords`, `review` → `introducedIDs`), `StudyProgress.stage`.
- UI: `cardStyle`, `PrimaryButtonStyle(.accent)`, `ProgressSegmentsBar`, `TileButtonStyle`, `PronounceButton`,
  `WholeWordText`, `SessionProgress`, the section header style, `AppSpacing`/`AppRadius`, colour tokens. No new
  tokens.
- Tests: `CatalogTestSupport.swift` (`CatalogFixtures`), `InMemoryDailyActivityRepository`, `WorkspaceTestSupport`,
  the `UITestCatalogSample` catalog, the `E2ETestCase` helpers (`openTab`, `goBack`, `waitForLabel`,
  `waitForValue`, `waitForHittable`).

## Data compatibility

- No SwiftData property is added, renamed or removed. No migration. Stored words are never touched by the new code:
  the Set screen, carousel, list and split only read. The only writes are the existing `addCatalogWord` (Learn /
  "I already know this") and `review`.
- Existing set folders (Phase 4) stay as they are, and empty sets never get a row. Older builds still see their
  set folders. A user who had a set selected as a filter loses nothing: the selection is `@State` and resets to
  "All folders".
- `DailyActivity` JSON is unchanged. `introducedIDs` already exists, and classifying it by `catalogEntryID` is a
  read.
- Words created before this change without `catalogEntryID` are "own". Phase 4 catalog words carry the id and are
  "catalog". A manual word that matches a catalog term stays own (D-D) but shows as met in its set.
- Supabase: no migration, no RLS or DB test change, no advisor run needed (S-12).

## Verification

### Unit tests to add or update (MojSlownikTests)

- `DailyPlanSplitTests` (new) for `DailyPlan.splitNewWords`:
  - goal 10, planned 10, plenty → 5 / 5;
  - goal 5 → catalog 2, own 3 (floor for the catalog);
  - goal 1 → 0 / 1, and with `ownAvailable 0` → 1 / 0;
  - own short (own 1) → catalog 4 / own 1;
  - catalog short (catalog 1) → 1 / 4;
  - no catalog (`catalogAvailable 0`) → 0 / planned;
  - both short (1 / 1) → 1 / 1;
  - planned 0 (backlog) → 0 / 0;
  - negative inputs → clamped;
  - `introducedCatalog` 2 of goal 5, planned 3 → 0 / 3;
  - `introducedCatalog` 6 of goal 10, planned 4 → 0 / 4, and with `ownAvailable 1` → 3 / 1;
  - `introducedCatalog` 1 of goal 10, planned 9 → 4 / 5;
  - invariant over a small grid: `catalog + own <= planned`, each side ≤ its availability, and the sum equals
    `min(planned, catalogAvailable + ownAvailable)`.
- `CatalogPlanMathTests` (update for the new API):
  - `newWordQuota`: never-reviewed catalog words count on the catalog side; own words on the own side; a known word
    is neither; nil without a plan; 0 / 0 under the backlog rule.
  - `reviewWords(quota:)` picks the oldest own words and the oldest catalog words up to each quota; the quota-nil
    path equals the old output.
  - `catalogSlots(quota:)` subtracts met catalog words in the plan.
  - `progress` and `planSplit` totals stay equal with a quota.
  - `todayPlan` with a stub closure: intros count, `catalogHasMoreBeyondPlan`, `includesCatalog false` → no quota
    and no intros (folder scope), and the closure is asked for `planned + 1`.
  - Set-session credit (AC-6): `CatalogWordStore.add(known: false)` then `review(.good)` → `introducedIDs` contains
    the word, `plannedNewWordCount` drops by 1, and the next `newWordQuota` lowers the catalog target first.
  - Keep-going: `keepGoingBatch` splits L 50/50 with the short-side rule, a nil quota equals `keepGoingWords`, and
    `offersKeepGoing` with a quota.
- `DailyStudyStoreTests` / `DailyStudyPlanTests`: compile against the defaulted `quota` parameter and stay green.
  Add one test that a pair without catalog words gives the old selection when a quota is passed.
- `CatalogSetProgressTests` (new):
  - `items`: matching by id; by term (manual word); German article-insensitive term match; an id match beats a term
    match; a soft-deleted word gives new; a Learn-created word that was never graded gives learning; interval 21
    gives known; the rank order.
  - `summaries`: `met` equals `CatalogPlanner.metCount` for every topic.
  - `sets`: only topics with entries; `.other` last within its level.
  - `carouselOrder`: selected → started → rest; an empty selection; `.other` last even when started.
  - `action`: learn / review(n) / done.
- `CatalogPlannerTests`: `next(set:)` returns only that set, respects `excluding` and blocks met and deleted entries.
- `CatalogStoreTests` (new or in `WorkspaceCatalogTests`): `setSummaries` is empty for a pair without a catalog and
  scopes words to the workspace; `setEntries` and `setWords` for the sample catalog.
- `FlashcardQueueTests`: interleaved order (3 intros + 2 words → i, w, i, w, i; 1 intro + 3 words → i, w, w, w);
  `.introsFirst` keeps the old order; `total`, `learn`, `markKnown` and `undoKnown` behave the same with
  interleaving (undo restores the card at the current position).
- `CatalogFolderRulesTests`: drop the `setSections` assertion.
- `SessionPlanTests` (new, finding 2), `DailyStudyStore.sessionPlan` with stub closures that record their `(set,
  limit)` calls:
  - `.review`: intros = the `todayPlan` intros, words = the quota selection, `.interleaved`; the closure is called
    with set nil.
  - `.keepGoing`: intros = plan intros + `batch.catalogEntries`; the closure limit is `plan.intros.count + L`; words
    = the batch words.
  - `.set(food)`: the closure is called with `(food, L)` for goal 5 → L 5 and the default goal → 10; words = the set's
    due, pending and never-graded words only (a non-due learned set word and words outside the set are excluded);
    `.introsFirst`; never free practice.
  - `.hardWords`: hard words only.
  - Free practice: `.review` with nothing due and no intros → `isFreePractice` and `words == scopeWords`.
  - Folder scope (`includesCatalog false`): no intros for `.review` / `.keepGoing`.
- `FlashcardSessionTests` (new): `replacementSet` is the key for `.set` and nil for the other cases.
- `DailyStudyStore.setAction` tests: learn when entries are available; `review(n)` counts due and pending set words;
  done when neither exists.
- `CatalogStore`: `nextEntries(set: nil)` equals `entries`, `nextEntries(set:)` equals `setEntries`; `isAvailable`
  is false after `CatalogWordStore.add` and for a term-matched manual word.
- `FlashcardQueueTests` (finding 5): with `isIntroAvailable` returning false for the current intro, `resolveCurrent`
  skips to the next item, and `skipUnresolved` removes it from `unresolvedIntroIDs` (`total` drops by 1). A pending
  known entry (still available) is restored by `undoKnown` and not skipped.
- `ProgressSegmentsBarSegmentTests` (new, finding 1): `Segment.knowledge(learned: 1, learning: 2, new: 3)` returns
  three segments with values 1/2/3, ids learned/learning/new and the three colours. A negative `new` is clamped to
  0. The set-summary call site uses `new = total − known − learning` (a summary of 6 / 1 / 2 gives new 3).
- `UITestSupportTests`: the `catalogSets` fixture seeds the five words, the food set folder at its derived id and two
  memberships. With `UITestCatalogSample`: the quota is own 2 / catalog 3, food has 2 / 3 met (1 known, 1
  learning), nature is done, and the carousel order is travel, food, nature, home, people.
- `LocalizationCatalogTests` / `SourceHygieneTests`: pass with the new keys.

### E2E (MojSlownikUITests/CatalogFlowTests, shard `study`; `UITEST_CATALOG=sample`)

Shard lists are unchanged (the class already exists).

1. `testFolderSheetListsEverySetAndOpensSetScreen` (`catalogStart`):
   - `openTab("Словарь")`, tap `folderPickerButton`;
   - assert `folderOption-set-a1.home` exists (an empty set);
   - tap `folderOption-set-a1.food`; wait for `catalogSetTitle` with label «Еда и напитки»;
   - `catalogSetWord-water.noun` value «новое»;
   - `goBack()`; `folderPickerButton` label «Папка: Все папки» (no filter was applied).
2. `testLearnSetIntroducesOnlyItsTopic` (`catalogStart`; replaces `testLearnAddsWordToTopicSet`, which used the set
   filter):
   - Today → tap `todaySetTile-a1.food` → `catalogSetLearnButton`;
   - intro contains «woda» → `catalogLearnButton` → intro contains «chleb» (not «dom»);
   - `goBack()`; `catalogSetWord-water.noun` value «учу».
3. `testSetScreenShowsStatusesAndPreview` (`catalogSets`; it covers the Today folder-sheet push, finding 7):
   - Today → `folderPickerButton` (shown because the fixture has words) → `folderOption-set-a1.food` →
     `catalogSetTitle` label «Еда и напитки»;
   - values: water «знаю», bread «учу», apple «новое»;
   - tap `catalogSetWord-apple.noun` → `catalogWordPreview` label contains «яблоко»;
   - tap `catalogWordPreviewClose`; the preview disappears.
4. `testAllSetsListAndDoneState` (`catalogSets`):
   - Today → `todaySetsAllButton` → `setListRow-a1.travel` exists;
   - tap `setListRow-a1.nature` → `catalogSetDoneLine` exists and `catalogSetLearnButton` does not.
5. `testPlanSplitInterleavesIntroWithOwnWord` (`catalogSets`):
   - Today: `todaySplitNew` label «5 новых»;
   - Start → intro contains «pociąg» (selected topic first) → `catalogLearnButton` → `flashcard` exists (an own
     word comes next).

Unchanged and still expected green: `testDayOneWithCatalogShowsNewWordsPlan`, the undo/commit tests, topics tests,
`TodayFlowTests`, `StudyPlanFlowTests`, `FoldersFlowTests` (user folders still filter). Each new test stays under
about 8 taps and uses no sleeps or numeric timeouts.

Run locally on one simulator:
`-only-testing:MojSlownikUITests/CatalogFlowTests -only-testing:MojSlownikUITests/FoldersFlowTests
-only-testing:MojSlownikUITests/TodayFlowTests -only-testing:MojSlownikUITests/StudyPlanFlowTests`.

### Build and checks

- `xcodegen generate` (new files), then build `MojSlownik` with `-onlyUsePackageVersionsFromResolvedFile`: zero
  warnings.
- Unit tests: the `MojSlownikUnitTests` scheme with `-parallel-testing-enabled NO`. Read totals from the xcresult.
- `scripts/check-localization.sh <DerivedData>` (no missing or dead keys); `bash .github/scripts/check-e2e-shards.sh`.
- `scripts/check-catalog.sh` is not needed (no catalog data change). `scripts/test-db.sh` is not needed (no
  migration), but CI runs it.
- Before committing: `git checkout MojSlownik/InfoPlist.xcstrings` (Xcode rewrite) and stage files explicitly.

### Manual checks (simulator; screenshots for the design gate)

- AX5 screenshot of Today with words: the sets section shows a vertical card of set rows instead of the carousel,
  and no title clips (finding 3). Default size: the carousel tiles share one height.
- Light, dark and AX5 screenshots of: the folder sheet with Sets (user-folder bars now show the new-word track), the Set screen (with and without met words, the
  done state), the preview sheet, the Today carousel (day 1 and with words) and the sets list.
- VoiceOver pass on a tile, a set row, a word row and the progress element. Reduce Motion: nothing animates beyond
  the system.
- The real bundled catalog on a pl ← ru pair: "Other" is listed last; de/en pairs list their sets.

### Localization keys (new; en source → ru; `Localizable.xcstrings`)

| en | ru |
|---|---|
| `Learn set` | Учить набор |
| `Review set · %lld` | Повторить набор · %lld |
| `Nothing to review in this set right now` | В наборе сейчас нечего повторять |
| `Introduces this set’s new words, then reviews its due words` | Сначала новые слова набора, потом повторение |
| `Reviews this set’s words that are due` (hint of «Повторить набор · N») | Повторить слова набора, которые пора повторить |
| `Words · %lld` | Слова · %lld |
| `%lld known` | %lld знаю |
| `New` (status pill) | новое |
| `Learning` (status pill) | учу |
| `Known` (status pill) | знаю |
| `%lld of %lld in dictionary, %lld known, %lld learning` | %1$lld из %2$lld в словаре, знаю: %3$lld, учу: %4$lld |
| `Open the set` | Открыть набор |
| `Show the word` | Показать слово |
| `See all` | Все |
| `All sets` (VoiceOver label of “See all”) | Все наборы |
| `Sets` (list title) | Наборы |
| `Back to the set` | К набору |

Reused existing keys: `Sets · %@`, `%lld of %lld in dictionary`, `%lld of %lld`, `Close`, `Learn`,
`I already know this`, `New word`, `Other`. The `%lld` keys need no plural variations (the ru forms read the same for
every count). If `scripts/check-localization.sh` or `SourceHygieneTests` rejects the capitalised status keys `New` /
`Learning` / `Known` next to the existing lowercase `new` / `learning`, use `String(localized: "status.new",
defaultValue: "New", comment: …)`-style explicit keys instead (same ru values).

## Risks

- **Composition change for existing users (intended).** Users with many own new words now get only
  `ceil(goal/2)` of them per day while the catalog has entries. This is the approved 50/50; it is mentioned in the PR
  description.
- **Per-day accounting vs the literal formula (S-8).** On a fresh day it equals `floor(planned/2)`. After
  introductions or a set session the split differs from re-splitting the remainder. This is deliberate for
  stability, and approved by the user (Revision 2).
- **Render cost.** Today recomputes set summaries in its `TimelineView` (every minute and on every change). The
  summaries are O(words + entries) through one-pass lookups. A naive per-entry scan of all words would be
  O(entries × words); the plan forbids it. Fine for the 27-concept bundle and the planned ~500 entries.
- **Sheet dismissal then push.** A push started while the sheet is still animating out can be dropped. Mitigation:
  the push is triggered from `onDismiss` (FolderPicker). E2E 1 (Dictionary) and E2E 3 (Today) cover it.
- **`navigationDestination(item:)` placement.** It must sit inside the `NavigationStack`, not in a lazy container.
  On Today it goes on the `TimelineView`; in the Dictionary on the root `VStack`.
- **Interleaving and undo.** `undoKnown` reinserts at the current index, which is correct regardless of order. This
  is covered by a queue test.
- **Manual-word matches (D-D) in sets.** A manual "woda" shows as met in food, while its own translation may differ
  from the gloss. The preview shows the stored translation. Known limit from Phase 4: a manual "jeść" does not match
  "jeść / zjeść".
- **Two live sessions** (Today tab and Dictionary tab) can hold the same intro. The current intro is skipped once
  it is no longer available (finding 5). The `@Query` refresh may lag one card behind; `CatalogWordStore.add` is
  idempotent for Learn and Known, so no duplicate word is written.
- **Capitalised status keys** next to lowercase keys (see Localization). There is a fallback.
- **E2E 2 replaces an existing test.** The set-filter assertion of `testLearnAddsWordToTopicSet` is intentionally
  dropped (S-3).

## Open decisions

None left. Resolved 2026-11-29 (see Revision 2):

1. **Own-word tap target (S-5):** user approved. Every row opens the read-only preview sheet; met words show the
   stored term and translation.
2. **"All ›" target (S-7):** user chose a pushed «Наборы» list
   built from `CatalogSetRow`. If the user later wants the folder sheet instead, only the `todaySetsAllButton`
   destination changes.
3. **Split accounting (S-8):** user approved per-day accounting.
4. **Catalog rounding (S-8):** user chose `floor(goal/2)` for the catalog, so own
   words get the odd slot.

## Revision 1 (critic findings, 2026-11-29)

All seven findings were checked against the source and applied. The four open decisions are unchanged.

1. **HIGH, segment bars.** Confirmed: `ProgressSegmentsBar` sizes segments against the sum of visible segments
   (ProgressSegmentsBar.swift:19-34). A new `ProgressSegmentsBar.Segment.knowledge(learned:learning:new:)` helper
   always adds the `appRingTrack` new segment. It is used by the set row, the carousel tile, the Set header and the
   FolderPicker progress rows (pre-existing bug at FolderPicker.swift ~293-296, fixed). `StudyProgressCard` adopts
   it with unchanged output. Unit test `ProgressSegmentsBarSegmentTests`. The Design spec and DESIGN.md notes are
   updated.
2. **MEDIUM, session logic in views.** `FlashcardSession` moves to `Services/Practice/FlashcardSession.swift` (with
   `replacementSet`). `DailyStudyStore.sessionPlan` builds the `.review`, `.keepGoing`, `.set` and `.hardWords`
   sessions, including the keep-going intro arithmetic, the goal-sized set batch, `.introsFirst` and free practice.
   `DailyStudyStore.setAction` owns the "Review set · N" due count. `CatalogStore.nextEntries(set:)` is the single
   source for intros and same-set replacements. The views only shuffle and build the queue. Tests:
   `SessionPlanTests`, `FlashcardSessionTests`, `setAction` and `nextEntries` cases.
3. **MEDIUM, AX5 clipping.** At accessibility sizes Today shows a vertical card of `CatalogSetRow`s (ids unchanged)
   instead of the carousel. An AX5 screenshot check is added.
4. **MEDIUM, equal-height tiles.** An eager `HStack` replaces `LazyHStack`.
5. **LOW, duplicate intros across sessions.** `FlashcardQueue.resolveCurrent` / `skipUnresolved` take
   `isIntroAvailable` and skip, and un-reserve, an intro that is no longer available. Backed by
   `CatalogStore.isAvailable`; unit-tested.
6. **LOW, hint.** «Повторить набор · N» gets its own hint key "Reviews this set’s words that are due" (en + ru).
7. **LOW, Today folder-sheet push.** E2E 3 now reaches the Set screen through Today's `folderPickerButton` →
   `folderOption-set-a1.food` → `catalogSetTitle`. The Risks line is updated.


## Plan review notes (feature-plan-reviewer, approved, 2026-11-29)

Low-severity notes for the implementer:
1. `catalogSets` fixture: define its own fresh-word helper (the `dailyPlan` `fresh` closure is local); `chleb` needs custom state (repetitions 2, interval 3, `lastReviewGradeRawValue = "good"`); add the case to `MojSlownikTests/UITestSupportTests.swift:33` as well as the E2E `Fixture` enum.
2. Keep `dailyStudy.refresh()` at the start of `FlashcardsView.startSession` (day rollover) when moving logic into `sessionPlan`.
3. `TodayView.swift:60` empty-day branch: a catalog pair with no goal has `catalogCount == 0`; show the carousel in the empty branch when the pair has sets, so AC-8 "day 1 too" holds.
4. A soft-deleted catalog word shows as "new" in its set but stays blocked by the planner (Phase 4 D-C); note it in Risks and in the preview behaviour.
5. A `.set` session includes never-graded manual words that term-match the set; they bypass the own-words quota (harmless) — state this in S-6.

## Decisions (user, 2026-11-29)

- Q1 Own word in a set: the shared read-only preview sheet (stored term and translation for met words).
- Q2 "All ›": a pushed "Sets" list reusing the set row.
- Q3 Split: per day — catalog half = floor(goal/2) minus catalog words introduced today, capped by the remaining plan.
- Q4 Rounding: floor for the catalog; own words get the odd slot (goal 5 = 2 catalog + 3 own).

## Approval

2026-11-29 — approved by user.

## Revision 2 (user decisions, 2026-11-29)

- **Open decision 1 (own-word tap, S-5):** the user accepts the recommendation. Every Set-screen row opens the
  read-only preview sheet, and met words show the stored term and translation. No word detail screen is built.
- **Open decision 3 (split accounting, S-8):** the user accepts per-day accounting. The catalog half is
  `floor(goal/2)` minus catalog words introduced today, capped by `planned`; the short-side rule is unchanged.
- **Open decisions 2 and 4:** the user chose a pushed «Наборы» list for «Все ›», and `floor` for the catalog half
  (own words get the odd slot). All four answers are in "Decisions (user, 2026-11-29)" above.

