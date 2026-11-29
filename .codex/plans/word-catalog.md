# Phase 4: Word-set catalog

Branch `feature/word-catalog` · base `f93f807` · mode FULL · plan written 2026-11-29.
Inputs: [feedback-todo.md](feedback-todo.md) (Phase 4, decision log 2026-11-29),
[feedback-roadmap.md](feedback-roadmap.md) (Phase 4 revised format, Content sources),
approved design [word-catalog/mockups.html](word-catalog/mockups.html) (1A, 2A, 3 + 3A, 3b; section 4
is for reference only).

## Goal

Ship the catalog engine. A small bundled word catalog, built from concepts, gives each language pair
ready-made new words. Today's "Start" session introduces them on an open intro card (card A), where
the user chooses "Learn" or "I already know this". Only words the user has met become real `Word`s,
with a synced `catalogEntryID`, and they go into auto "Sets · A1" topic folders. The topic preference
is stored per pair, set in Account › Study plan › Topics and in a wizard step 4 of 5. On day 1, an
empty dictionary in a pair that has a catalog shows the normal day card, not the empty state. The
real ~400-word A1 data arrives later through the content track, in the same files and format.

## Constraints (user instructions, verbatim)

From the task:

> Phase 4 — word-set catalog. Context: .codex/plans/feedback-todo.md (Phase 4, decision log 2026-11-29) and .codex/plans/feedback-roadmap.md (Phase 4, revised format). Approved design: .codex/plans/word-catalog/mockups.html (card A, folders A, topics in Account + wizard step 4 of 5, "I know it" = save as learned). The catalog is concept-based: one shared word list joined to per-language words and translations by id, the same words across pl/de/en. Branch feature/word-catalog, plan in .codex/plans/word-catalog.md.

Binding decisions from the brief and the tracker (quoted or condensed, nothing added):

- New-word card A sits inside the Today "Start" flashcard session. It shows the word, translation,
  part of speech, example plus its translation, the pills "New word" and "A1 · <topic>", and a
  pronounce button. It has an accent "Learn" button and a text button "I already know this".
  "Learn" creates the real Word through VocabularyStore in its topic folder and brings it back as a
  normal recall card later in the same session.
- "I already know this" also saves the Word in the topic folder, but as learned with a long interval,
  set through SRSEngine (never FSRS directly). It does not count against the day's new-word goal: the
  next catalog entry takes its place. A 4 s undo banner uses the banner look. Undo must not lose
  data and must be safe under the soft-delete and sync rules.
- Catalog words are NOT copied into SwiftData. Only words the user has met become Words, with an
  optional synced `catalogEntryID` (the concept id). An entry already present as a Word is never
  introduced again. Words the user added manually with the same term are matched and skipped by a
  proposed rule.
- Concept-based format: one shared concept list (stable id, level, topic = WordCategory,
  partOfSpeech, rank). Each studied language (pl, de, en) has a term and an optional example. Each
  translation language (ru, uk, en) has glosses and example translations. A pair joins by concept
  id; a concept missing on either side is skipped. Words and order are the same across pl/de/en.
  German articles and Polish aspect live inside the term. This is domain data and is never
  localized.
- Content is a separate track. The engine ships with a small, real sample catalog plus whatever a
  UI-test fixture needs. The real ~400-word A1 data lands later in the same format.
- The planner lives in Services/Catalog/. It picks entries by topic preference (selected first, then
  the rest), then by rank, up to the daily plan's new-word count. It follows the DailyPlan /
  DailyStudyStore rules: D9 (a goal, not a cap) and the backlog rule. "Keep going" can pull more. It
  feeds the Today hero counts. The empty state remains for pairs without a catalog and once the
  catalog is exhausted.
- Topic folders A: one auto folder per topic + level, shown in the folder sheet as a separate
  "Sets · A1" section with a topic icon. They cannot be renamed and can be deleted (which never
  deletes words). Each is created with its first word. Synced, with a folders migration.
- Topic preference is stored per pair on Workspace and synced. It appears in two places. Account ›
  Study plan › "Topics" pushes a multi-select screen: empty means all topics, changes save
  immediately, and the row is hidden for pairs without a catalog. The wizard step "Topics" is step 4
  of 5, only for pairs with a catalog. "Other" is not offered as a topic.
- Level: only A1 exists, so no level step and no level row.
- `scripts/check-catalog.sh` runs in CI.
- Supabase: new migrations, RLS per AGENTS.md, rolled-back DB tests, RemoteRecords validation. The
  app is not in production, so breaking changes are fine, but stored words are never lost.
- Every new string ships in en and ru. Unit tests cover the planner, joining, the known path, undo,
  sync validation and folder creation. E2E covers the fixture with the sample catalog, the wizard
  topics step and the Account topics row.

Project invariants (AGENTS.md) that bind this plan: logic lives in Stores/Services; only Backend/
imports Supabase; only FSRSScheduler imports FSRS; soft delete with `updatedAt`; SwiftData additions
must be optional or defaulted; no hardcoded UI copy; `// l10n:data` regions for domain data; no
`#Predicate` for due words; RLS, a rolled-back DB test and security advisors for every migration.

## Decisions

User answers to the open questions (2026-11-29). These are binding and override the matching plan
decisions and design 2A where they differ:

- **Q1 Examples:** one shared example meaning per concept. A gloss file holds one `example` per
  concept.
- **Q2 Set folders are system folders:** the user can neither delete nor rename them. This replaces
  "deletable without deleting words" from design 2A. They do not take part in reorder.
- **Q3 "I already know this":** a synthetic learned state with a 21-day interval (D-A).
- **Q4 "Other" concepts:** filed in an "A1 · Other" set folder, and "Other" is never offered in the
  topic picker (D-J).
- **Q5 Set folders are filled only automatically:** they are hidden from every manual folder target
  (the Add Word folder picker, the scanner, the word-row folder menu and membership toggles). Users
  cannot add words to them or remove words from them by hand. They appear only as filters (Today
  folder sheet, Dictionary folder filter) in the "Sets · A1" section. Words stay in the Dictionary
  and can still be soft-deleted as words (existing behaviour).
- **Q6 Sample scope:** the sample catalog ships for all pairs, pl/de/en × ru/uk/en.

## Decisions taken in this plan

Each decision has a reason. Choices that are material but not resolvable from source are listed
under Open questions.

- **D-A "I already know this" schedule.** New `SRSEngine.knownState(now:)` builds a synthetic
  learned state: `intervalDays = StudyProgress.learnedThresholdDays` (21), `dueDate = now + 21 d`,
  `repetitions = 1`, `lastReviewGradeRawValue = "easy"`, `lapseCount = 0`. Its memory is
  `FSRSMigration.derive(from:now:)` (state 2 review, stability 21, `lastReviewedAt = now`).
  Knowledge tier comes from `KnowledgeProgressService.setTier(from: .easy, on:)`. No review-log entry
  is written, because nothing was reviewed and it would pollute FSRS data. Reason: the approved copy
  says "immediately as learned with a long interval". A single Easy review in FSRS v6 gives about 8
  days and would show the word as "learning". The 21 d state counts as "learned" on the Progress
  card, stays below the 30-day achievement threshold and passes `ScheduleNormalizer` and
  `RemoteRecordValidator`. Later reviews use FSRS normally. This goes through SRSEngine; FSRS is not
  imported.
- **D-B Undo is a deferred commit.** "I already know this" writes nothing at first. The pending
  entry is owned by `CatalogUndoController` (Stores/, `@MainActor @Observable`, one per session).
  It writes through `VocabularyStore.addCatalogWord(_, known: true)` when any of these happens: the
  undo window ends (default 4 s, 10 s while VoiceOver runs, injectable for UI tests), another "I
  already know this" replaces the pending entry (the previous one is committed immediately), the
  session view disappears, or the scene leaves `.active`. Every commit path hides the banner. The
  timer task is keyed by the pending entry id and checks `Task.isCancelled` and the id before it
  commits, so a stale timer can never commit a newer entry early. `undo()` returns the entry (nil
  when nothing is pending, e.g. it was just committed). The view re-shows the card and adjusts the
  counts only when it gets an entry back. Reason: a write followed by an undo would need a
  soft-delete tombstone (which then blocks the entry forever, see D-C) or a hard delete (unsafe once
  sync has pushed the row). If the app is killed inside the window, the entry is simply offered
  again later, so no data is lost and nothing needs syncing.
- **D-C Re-introduction rule.** An entry is never offered when **any** `Word` row of the workspace,
  active or soft-deleted, has `catalogEntryID == concept.id`. Deleting a catalog word is a user
  decision and the word must not come back on its own. With D-B, undo never creates such a
  tombstone. No row is ever removed.
- **D-D Manual-word rule.** An entry is skipped (not linked) when an **active** Word in the workspace
  has the same normalized term (`Word.normalizedText` of the stored form). For German, both sides
  are also compared after stripping a leading `der `/`die `/`das `. The user's word is not changed
  and no `catalogEntryID` is backfilled, so there is no sync churn. Soft-deleted manual words do not
  block. If an exact (term, translation) match exists at write time (a race),
  `CatalogWordStore` reuses that word and sets `catalogEntryID` if it is nil.
- **D-E Plan math.** The plan's new-word slots (`plannedNewWordCount`) go first to existing
  never-reviewed Words (oldest first, as today). Catalog entries fill the rest:
  `catalogSlots = max(0, planned − existingNewInPlan)`. A "Learn" word becomes an existing new Word
  and counts as introduced once graded, so it takes one slot. A known word is neither new nor
  introduced, so its slot reopens and the next entry fills it. The backlog rule (planned = 0) gives
  0 catalog entries. "Keep going" adds a goal-sized batch: extra existing new words first, then
  catalog entries for the remainder. "Keep going" is offered only when
  `planned != nil && remaining == 0 && (hasExtraExistingNewWords || catalogHasMoreBeyondPlan)`. This
  combined rule lives in `DailyStudyStore.offersKeepGoing(…)` (finding 4), so day 1 shows the
  5-entry plan and not a keep-going batch.
- **D-F Scope.** Catalog entries join the plan only for the whole-workspace scope (Today folder
  "All folders", `folderID == nil`). With a folder selected, nothing changes from today's behaviour.
- **D-G Session order.** Intro cards come first, in planner order. Then come the plan words, shuffled
  as today. Every queue item that shows a Word is keyed by `PersistentIdentifier`, never by `uuid`,
  because sync adoption rekeys the uuid (SwiftDataSyncStore.swift:259-266) while the persistent id
  stays. "Learn" appends the word's recall card at the end of the queue, matching the mockup copy
  "returns at the end of this session". "I already know this" appends the next planner entry as a new
  intro card at the end. Session progress is `total = items.count + unresolvedIntroCount`, because
  each unresolved intro reserves its recall slot. Learn keeps the total. Known replaces the reserved
  slot with a replacement intro (net +1). The mockup numbers (20 → 19) were illustrative.
- **D-H Topic folders.** `WordFolder.catalogSetRawValue: String?` holds `"<level>.<topic>"`, for
  example `a1.food`. It is nil for user folders and synced as `folders.catalog_set`. The id is
  deterministic: `CatalogFolderID.make(workspaceID:set:)` is a UUID v5, so two devices that create
  the same set offline converge on one row. The stored `name` is the raw set key; the UI shows
  `"A1 · " + topic.title` (verbatim join, no new key). Name uniqueness, rename, delete, reorder and
  manual membership apply to user folders only (Q2, Q5). Set folders are system folders: only
  `CatalogWordStore` adds memberships to them. A soft-deleted local set row (a remote tombstone from
  an old build, or data from before this change) is revived (`deletedAt = nil`, `updatedAt = now`)
  by `CatalogWordStore` on the next word of that topic. Sync rule for a remote set-folder tombstone:
  when an active local set row exists, the tombstone is ignored and the row is marked dirty
  (`updatedAt = now`), so the next push writes `deleted_at = null` back. When no local row exists,
  nothing is inserted (merge rule 1) and the folder is recreated with the next word. Membership
  tombstones are not cascaded from an ignored set tombstone. Words are never touched. Sets sort in
  `WordCategory.allCases` order. `FolderLibraryStore.options` reloads only on its own CRUD, a
  workspace switch (MojSlownikApp.swift:130-134) and sync folder changes (SyncStore.swift:250). So
  when `addCatalogWord` creates or attaches a set folder, `VocabularyStore` calls
  `onFoldersChanged`, which `AppResources` wires to `try? folders.load()` (finding 1).
  `RemoteRecordValidator` rejects a remote folder whose `catalog_set` is set but whose id differs
  from `CatalogFolderID.make(workspace, set)` (`invalidID`).
- **D-I Topic preference.** `Workspace.catalogTopicIDs: [String] = []` stores `WordCategory.stableID`
  values in `allCases` order (deterministic, no churn). It is synced as
  `workspaces.catalog_topics text[] not null default '{}'`. Empty means all topics. The server
  allows only the known topic ids (allowlist CHECK, no NULL element; finding 5), so a new topic
  needs a migration. The client still keeps well-formed unknown ids verbatim, ignores them in the
  planner, and rejects NULL elements in the validator. `other` is never written by the UI.
- **D-J "Other" concepts** are allowed in data. They are never offered as a topic, they sort into "the
  rest" and they get the set folder `a1.other` (icon `square.grid.2x2`), so every catalog word lands
  in a set.
- **D-K Catalog source in UI tests.** A new launch key `UITEST_CATALOG` takes `none` (the default) or
  `sample`. All existing E2E tests keep running with no catalog and stay unchanged. `sample` is a
  small in-code JSON catalog (pl terms and ru glosses, 7 concepts) decoded through the real loader.
  It is deterministic, so later content changes cannot break E2E.
- **D-L Achievements.** The `folderCount` metric counts user folders only
  (`catalogSetRawValue == nil`), so auto sets cannot unlock "3 folders". There is one shared helper,
  `AchievementMetrics.userFolderCount(_ folders: [WordFolder]) -> Int` (active user folders), used by
  both `AchievementTracker` and `AchievementsView` (AchievementsView.swift:14), with a unit test.
  Achievements that are already unlocked stay unlocked.
- **D-M Today CTA.** When the remaining plan has new words only (`split.reviews == 0`, nothing
  completed), the CTA reads "Start" («Начать») with no count, following mockup section 4. This
  reuses the existing "Start" key from the wizard. No other label changes.
- **D-N Logging.** `.wordAdded` with `source: catalog`, plus `category`, `language`, `in_folder` and
  a new key `known` (Bool). A new event `study_plan.topics_changed` carries `count` and `source`
  (`wizard`/`account`). Concept ids, terms and topic names are never logged; the topic stable id
  goes in `category` as today.

## Acceptance criteria

- **AC-1** A pl ← ru workspace with no words, goal G and a catalog with A available entries. Today
  shows the day card "0 of K", the capsule "K new" and the CTA "Start", where K = min(G, A). For the
  `catalogStart` fixture with the `sample` catalog (G = 5, A = 7), K is 5. It does not show the empty card. The
  camera card and the Achievements row are visible. The folder picker, Progress card and modes are
  hidden.
- **AC-2** A workspace with no catalog, or whose catalog entries are all blocked, shows today's empty
  card when it has no words, and the hero counts it would show without catalog when it has words.
- **AC-3** Tapping Start opens flashcards whose first card is an intro card. It shows the term, the
  gloss, the localized part of speech, the example and its translation (when present), the pills
  "New word" and "A1 · <topic>", and a pronounce button. Its two actions are "Learn" (accent) and
  "I already know this" (text).
- **AC-4** "Learn" creates one Word in the active workspace with `catalogEntryID = concept id`,
  `category = topic`, a new-word schedule and membership in the "A1 · <topic>" set folder, creating
  the folder if needed. The next card appears. The word's recall card (normal flashcard with grades)
  appears at the end of the same session.
- **AC-5** "I already know this" shows the next card at once and a banner "“<term>” — already known"
  with "Undo" for 4 s. After the banner expires, the session is left, the app goes to the background
  or another word is marked known, the banner is gone and exactly one Word exists with
  interval 21 d, due in 21 days, stage "learned" and membership in its set folder. It is not counted
  as introduced today. Today's "K new" is unchanged because the next catalog entry fills the slot.
- **AC-6** "Undo" inside the window writes nothing and shows the same intro card again. No Word, no
  tombstone and no membership exist for that entry.
- **AC-7** An entry is never offered again once any Word (active or deleted) in the workspace carries
  its `catalogEntryID`. An entry whose term matches an active word's term (German article-insensitive)
  is skipped.
- **AC-8** With topics {Home} selected, Home entries come first by rank and then the rest by rank.
  Empty selection means pure rank order.
- **AC-9** The folder sheet (Today and Dictionary) shows the user folders, then a section "Sets · A1"
  with topic icon rows. A set created during a session appears without restarting or switching
  workspaces. Set rows cannot be renamed, deleted or reordered: there is no swipe action, no
  edit-mode control and no Dictionary "Delete folder" button for them. Set folders never appear as
  manual targets: the Add Word and scanner folder pickers and the word-row folder menu list user
  folders only. "Remove from all folders" leaves set memberships untouched. Soft-deleting a word
  still works as before, and a remote tombstone for a set folder does not remove it locally.
- **AC-10** Account › Study plan shows a second row "Topics" under "Per day" in pairs with a catalog.
  The value is "All topics", the title(s) of one or two topics, or "N topics". The pushed screen
  saves every tap immediately. The row is hidden in pairs without a catalog.
- **AC-11** The wizard shows "Topics" as step 4 of 5 (signed out, first launch) or step 3 of 4
  (signed in, or the "New language…" sheet) when the chosen pair has a catalog; otherwise the step
  counts are unchanged. "Next" is always enabled. The chosen topics are stored on the created or
  restored workspace.
- **AC-12** Topics, `catalogEntryID` and set folders sync. Malformed server values are rejected by
  RemoteRecords, and well-formed unknown ones are accepted verbatim. No sync path hard-deletes a word.
- **AC-13** `scripts/check-catalog.sh` passes on the bundled catalog and fails on each class of error
  listed in Verification. CI runs it.
- **AC-14** Every new string has en and ru (all plural forms). `check-localization.sh` and the
  localization tests pass. The build has zero warnings.

## Design spec

Source: approved mockups 1A, 2A, 3 + 3A, 3b. Tokens only (DESIGN.md). Copy is shown as en / ru.

### New-word intro card (inside `FlashcardsView`)

- The screen stays the same flashcard screen: inline title "Flashcards", `SessionProgress` on top
  (total per D-G).
- The card has the flashcard geometry: `cardBackground`, `RoundedRectangle(AppRadius.flashcard,
  .continuous)`, 1 pt `appCardEdge`, min height 300, padding `AppSpacing.m` (top) / `AppSpacing.l`.
  It is **not** a button and does not flip.
- Header row (`ViewThatFits`: an HStack, or a VStack when it does not fit; trailing padding 56 for
  the pronounce button):
  - Pill "New word" / «Новое слово» (existing key) as a `Label` with `sparkles`,
    `.caption.weight(.bold)`, `appInk` on an `appAccentSoft` capsule (padding 8/4).
  - Pill "A1 · Food & drinks", `Text(verbatim: "\(level) · \(topic.title)")`, `.caption.weight(.bold)`,
    `appInk` on an `appSecondarySurface` capsule.
  - Both pills are hidden from VoiceOver; the card label carries them.
- Pronounce: the existing `PronounceButton(text: term, language: pair.term)` as a top-trailing
  overlay (44 pt).
- Body, centered:
  - Term: `WholeWordText(text: term, baseSize: cardWordSize)`. Move `WholeWordText` from a private
    type in FlashcardsView to `Views/Components/WholeWordText.swift`, internal and unchanged.
  - Gloss: `.title3.weight(.semibold)`, `appInk`, wraps.
  - Part of speech: `.footnote`, `subtleText` (localized, e.g. "noun" / «существительное»).
- Example block, only when the term file has an example: a 1 pt `appBorder` hairline, then the
  example (`.body`, `appInk`, leading, wraps), then its translation when present (`.subheadline`,
  `subtleText`). The block is leading-aligned inside the card.
- Below the card, in a `VStack(spacing: AppSpacing.xs)`:
  - "Learn" / «Учить»: `PrimaryButtonStyle(kind: .accent)`, id `catalogLearnButton`. It is the only
    accent button on screen.
  - "I already know this" / «Я уже знаю это»: system `Button`, `.body.weight(.semibold)`, tint
    `appAccentText`, full width, min height 44, id `catalogKnownButton`.
- Hint text under the buttons: none. The flashcard's "Recall the translation…" line is not shown on
  intro cards.
- VoiceOver: the card is one element (`.accessibilityElement(children: .combine)` minus the
  pronounce sibling), id `catalogIntroCard`. Label: "New word, A1 · Food & drinks: jabłko — яблоко,
  noun". The example is read as the value. Built from parts: `String(localized: "New word")` plus
  verbatim parts. The format key is "%@: %@ — %@, %@" → `String(localized: "\(header): \(term) — \(gloss), \(pos)")`.
- AX sizes: the header pills stack (`ViewThatFits`), the buttons stay full width and the content
  scrolls (the session already sits in a `ScrollView`).
- Transition: the same `.id(currentIndex)` move + opacity transition as flashcards, opacity only with
  Reduce Motion.
- Haptic: none on Learn, Known or Undo. The existing `.sensoryFeedback(.selection, trigger:
  reviewedCount)` (FlashcardsView.swift:111) moves to a separate `gradedCount` that only grade
  buttons increment. `WordSavedHaptic` still fires when the word count changes, as for any save.

### Undo banner

- New `Views/Components/UndoBanner.swift` with the same look as `AchievementBanner`:
  `appInverseSurface`, radius 20, 1 pt `appInverseEdge`, padding 12, shadow black 0.25 r15 y6 (the
  floating-element exception).
- Content: `Text("“\(term)” — already known")` / «„…“ — уже знаете». The term is interpolated; the
  key is "“%@” — already known", `.subheadline`, `appOnInverse`, wraps. A trailing
  `Button("Undo")` / «Отменить» uses `.subheadline.weight(.bold)`, foreground `appAccent` (allowed on
  inverse), min 44×44 hit frame, id `catalogUndoButton`.
- Position: `.safeAreaInset(edge: .bottom)` on the session scroll view (not an overlay), so it never
  covers the next card's buttons. Horizontal padding `AppSpacing.s`, bottom `AppSpacing.m`. Container
  id `catalogUndoBanner`. It is shown while `undoController.bannerEntry != nil`.
- Life: the controller's window: 4 s, or 10 s when `UIAccessibility.isVoiceOverRunning`, or
  `UITEST_UNDO_SECONDS` in UI-test mode. When the banner appears, post an
  announcement with its text plus "Undo is available" / «Можно отменить». Banner element:
  `.accessibilityElement(children: .contain)`.
- Motion: bottom move + opacity, `.easeInOut(0.25)`; opacity only with Reduce Motion.
- Swiping down or the timer dismisses it; dismissing commits (D-B).

### Folder sheet "Sets · A1" (FolderPicker)

- After the user-folder section, add `Section` with header `Text("Sets · \(level)")` («Наборы ·
  %@»), id `folderSetsSection`. It appears only when set folders exist, one section per level in
  level order.
- Set row: a 32 pt `@ScaledMetric` tile (`appAccentSoft`, radius control) with the ink topic symbol
  (`.body.medium`), the name "A1 · Food & drinks" (`.body`) and, on Today, the existing progress
  subtitle and mini-bar. The identifier passed to the row is `set-<rawValue>`; the final
  accessibility id is `folderOption-set-a1.food` (FolderPicker.swift:273 prefixes `folderOption-`),
  the same in the Today and Dictionary filter pickers, and it does not depend on the UI
  language. User folder rows stay as they are today: no glyph and no tile (FolderPicker.swift:245-275).
  Only set rows get the topic tile.
- Set rows are read-only: no swipe actions, `.deleteDisabled(true)`, `.moveDisabled(true)`. The
  whole Sets section is hidden while the sheet is in edit mode, because edit mode manages user
  folders only. The Sets section is shown only by pickers created with `showsSets: true`, which are
  the Today and Dictionary filters. The Add Word and scanner pickers never show it.
- User folder rows are unchanged (no glyph or tile). The section footer about "Learned" stays on the
  last section.
- Topic symbols (outline, monochrome) go on `WordCategory.catalogSymbol`: food `fork.knife`, home
  `house`, travel `airplane`, nature `leaf`, people `person.2`, work `briefcase`, health
  `cross.case`, other `square.grid.2x2`.

### Topics list (shared component `CatalogTopicList`)

- One `cardStyle(cornerRadius: AppRadius.card)` card of rows with 1 pt `appBorder` hairlines inset
  `AppSpacing.m + tile + AppSpacing.s` (none at AX).
- Row, min height 56: a 40 pt `@ScaledMetric` tile (`appAccentSoft`, radius control, ink topic
  symbol), the title `topic.title` (`.body.weight(.semibold)`), a subtitle (`.footnote`,
  `subtleText`, monospaced digits) and a trailing `checkmark` (`appAccentStrong`) when selected.
  Each row is one combined element with `.isSelected`, id `catalogTopic-<stableID>`. At AX sizes the
  tile stacks above the text.
- Account mode:
  - The first row is "All topics" («Все темы», existing key) with tile `square.grid.2x2` and
    subtitle "by frequency" / «по частотности». It is selected when the set is empty; a tap clears
    the set. Id `catalogTopic-all`.
  - Topic subtitle: "%lld of %lld in dictionary" / «%1$lld из %2$lld в словаре» when met > 0,
    otherwise the existing "%lld of %lld".
- Wizard mode: no "All topics" row. The subtitle is "%lld words" / «%lld слово/слова/слов» (plural)
  with the topic's entry count.
- Order is `WordCategory.allCases` minus `.other`, and only topics that have at least one entry in
  the pair catalog.
- Haptic: `.selection` on change (as `DailyLoadPicker`).

### Account › Study plan

- The "Per day" row and a new "Topics" row («Темы») share one `cardStyle()` card, separated by a
  1 pt `appBorder` hairline inset `AppSpacing.m`. The Topics row has the same layout as Per day:
  value, `chevron.right`, min 44, id `studyPlanTopics`, `.accessibilityValue(value)`.
- Value: "All topics"; one or two topic titles joined with ", "; or "%lld topics" / «%lld тема/темы/тем»
  (plural) for 3+.
- Pushed `StudyPlanTopicsView`: inline title "Topics" / «Темы». It shows the lead text (`.subheadline`,
  `subtleText`) "New words come from the selected topics first, then from the rest." /
  «Новые слова сначала берутся из выбранных тем, потом из остальных.», then
  `CatalogTopicList(mode: .account)`. Padding as `StudyPlanPerDayView`. Errors go to
  `.errorAlert(title: "Couldn’t save the study plan")` (existing key).
- The Topics row is hidden when `catalog.hasCatalog(pair)` is false.

### Wizard step "Topics"

- `WizardPage(step:, total:, title: "Which topics interest you?" / «Какие темы интересны?»,
  message: "We’ll start new words with them. The rest come after." / «С них начнём новые слова. Потом
  пойдут остальные.», footnote: "No selection — all topics. Change it in Account › Topics." / «Без
  выбора — все темы. Изменить: Аккаунт › Темы.»)`.
- Content: `CatalogTopicList(mode: .wizard)`.
- Action: `Button("Next")` (existing key), `PrimaryButtonStyle()`, always enabled, id
  `wizardTopicsNextButton`.

### Today (mockup section 4)

- `allWords.isEmpty && catalogCount == 0`: today's empty variant, unchanged.
- `allWords.isEmpty && catalogCount > 0`: the normal hero (kicker, "0 of K", status "Remaining: K",
  split "K new", bar, CTA "Start"), then the camera card, then the Achievements row. No folder
  picker, Progress card, modes or "Add a word manually" row.
- With words, the layout is unchanged; the counts include catalog entries per D-E/D-F.

### DESIGN.md updates (same change)

- Components: add rows "New-word card", "Undo banner", "Topics list". Extend "Language wizard"
  (optional topics step, 5/4 steps), "Account sheet" (Study plan card with Per day + Topics rows and
  the Topics screen), "Today hero" (the «Начать» CTA when the plan is new words only; the empty
  variant only without catalog entries) and "Folder progress row" / the folder sheet (Sets section).
- Patterns › Today empty: "no words and no catalog entries for the pair".
- Folder sheet: set folders are system folders. They are read-only (no rename, delete, reorder or
  manual membership), are hidden in edit mode, and appear only in the Today and Dictionary filters,
  never in the Add Word or scanner pickers or the word folder menu.
- Iconography: add `sparkles` (new-word pill), the topic symbols listed above, and
  `square.grid.2x2` (All topics / Other).

### Rubric check (mobile-ios-design §10)

- No raw colours or sizes: every value above is a token, a text style or `@ScaledMetric`.
- The accent appears as a fill only (Learn button). Accent-coloured text on the inverse banner is
  allowed (DESIGN.md rule 2).
- New text pairs: ink on `appAccentSoft` and ink on `appSecondarySurface` are existing pairs.
  `appAccent` on `appInverseSurface` is 12.1:1 (verified pair).
- Controls are at least 44 pt (pills are not controls). VoiceOver has named elements and the
  `.isSelected` trait. Selection state is shown by a checkmark plus the trait, never by colour
  alone.
- One primary action per state: Learn. "I already know this" is a text button.
- Every animation has a Reduce Motion branch.
- Behaviour changes are deliberate and listed in Decisions: D-A schedule, D-L achievements.

## Changes by file

Order: model → services → backend/sync → stores → views → fixtures → scripts/CI/DB → docs. Run
`xcodegen generate` after adding files.

### Catalog data (new, `// domain data`, never localized)

`MojSlownik/Resources/Catalog/`. File names are flat and unique, because xcodegen copies JSON into
the bundle root:

- `catalog-concepts.json`
- `catalog-terms-pl.json`, `catalog-terms-de.json`, `catalog-terms-en.json`
- `catalog-glosses-ru.json`, `catalog-glosses-uk.json`, `catalog-glosses-en.json`

Schema (version 1, strict: unknown keys are an error):

```json
// catalog-concepts.json
{ "version": 1,
  "concepts": [ { "id": "water.noun", "level": "A1", "topic": "food", "pos": "noun", "rank": 20 } ] }
// catalog-terms-pl.json  (studied language)
{ "version": 1, "language": "pl",
  "entries": [ { "id": "water.noun", "term": "woda", "example": "Piję wodę." } ] }
// catalog-glosses-ru.json  (translation language; "example" translates the concept's shared example)
{ "version": 1, "language": "ru",
  "entries": [ { "id": "water.noun", "gloss": "вода", "example": "Я пью воду." } ] }
```

Rules:

- `id` matches `^[a-z][a-z0-9_]*(\.[a-z0-9_]+){0,3}$`, is at most 64 chars, is never reused and
  never changes.
- `level` ∈ {A1, A2}. `topic` ∈ the `WordCategory.stableID` values.
- `pos` ∈ {noun, verb, adjective, adverb, pronoun, numeral, preposition, conjunction, phrase, other}.
- `rank` is a positive integer; ties break by id.
- `term`/`gloss` are trimmed, non-empty and at most 500 chars. `example` is optional, but when
  present it is non-empty and at most 500 chars.
- Examples are parallel: one shared meaning per concept, each language writes it in its own
  language. See Open question Q1.

Sample content (27 concepts; the implementer writes one short A1 example per concept, parallel in
pl/de/en/ru/uk). This is not the real dataset:

| id | topic | pos | rank | pl | de | en | ru | uk |
|---|---|---|---|---|---|---|---|---|
| good.adjective | other | adjective | 10 | dobry | gut | good | хороший | добрий |
| thanks.phrase | other | phrase | 15 | dziękuję | danke | thank you | спасибо | дякую |
| water.noun | food | noun | 20 | woda | das Wasser | water | вода | вода |
| house.noun | home | noun | 30 | dom | das Haus | house | дом | будинок |
| mother.noun | people | noun | 40 | mama | die Mutter | mother | мама | мама |
| eat.verb | food | verb | 50 | jeść / zjeść | essen | to eat | есть, кушать | їсти |
| work.noun | work | noun | 60 | praca | die Arbeit | work | работа | робота |
| child.noun | people | noun | 70 | dziecko | das Kind | child | ребёнок | дитина |
| city.noun | travel | noun | 80 | miasto | die Stadt | city | город | місто |
| bread.noun | food | noun | 90 | chleb | das Brot | bread | хлеб | хліб |
| friend.noun | people | noun | 100 | przyjaciel | der Freund | friend | друг | друг |
| book.noun | work | noun | 110 | książka | das Buch | book | книга | книжка |
| street.noun | travel | noun | 120 | ulica | die Straße | street | улица | вулиця |
| father.noun | people | noun | 130 | tata | der Vater | father | папа | тато |
| room.noun | home | noun | 140 | pokój | das Zimmer | room | комната | кімната |
| dog.noun | nature | noun | 150 | pies | der Hund | dog | собака | собака |
| cat.noun | nature | noun | 160 | kot | die Katze | cat | кот | кіт |
| sun.noun | nature | noun | 170 | słońce | die Sonne | sun | солнце | сонце |
| table.noun | home | noun | 180 | stół | der Tisch | table | стол | стіл |
| window.noun | home | noun | 190 | okno | das Fenster | window | окно | вікно |
| train.noun | travel | noun | 200 | pociąg | der Zug | train | поезд | потяг |
| coffee.noun | food | noun | 210 | kawa | der Kaffee | coffee | кофе | кава |
| milk.noun | food | noun | 220 | mleko | die Milch | milk | молоко | молоко |
| apple.noun | food | noun | 230 | jabłko | der Apfel | apple | яблоко | яблуко |
| kitchen.noun | home | noun | 240 | kuchnia | die Küche | kitchen | кухня | кухня |
| ticket.noun | travel | noun | 250 | bilet | die Fahrkarte | ticket | билет | квиток |
| doctor.noun | health | noun | 260 | lekarz | der Arzt | doctor | врач | лікар |

The en glosses equal the en terms (used by pl→en and de→en).

### Model

- `Models/Word.swift`: `var catalogEntryID: String? = nil`, with the comment "concept id of the
  catalog entry this word came from; nil = user word".
- `Models/WordFolder.swift`: `var catalogSetRawValue: String? = nil`, with the comment
  "`<level>.<topic>` for an auto set folder; nil = user folder". Extension: `var catalogSet:
  CatalogSetKey?` and `var isUserFolder: Bool { catalogSetRawValue == nil }`.
- `Models/Workspace.swift`: `var catalogTopicIDs: [String] = []`; extend `init` with
  `catalogTopicIDs: [String] = []`.
- `Models/AppSchema.swift`: no new model.

### Services/Catalog (new)

- `CatalogModels.swift`:
  - `enum CatalogLevel: String, CaseIterable, Comparable { case a1 = "A1", a2 = "A2" }`, with
    `var key` ("a1").
  - `enum PartOfSpeech: String, CaseIterable` with the localized `title` ("noun" / «существительное»,
    and so on for all 10).
  - `struct CatalogSetKey: Hashable { level; topic; rawValue "a1.food"; init?(rawValue:) }`.
  - `struct CatalogEntry: Identifiable, Equatable, Sendable { id, level, topic: WordCategory,
    partOfSpeech, rank, term, example: String?, gloss, exampleTranslation: String? ; var set:
    CatalogSetKey }`.
  - `struct PairCatalog { termCode, translationCode, entries (sorted level, rank, id); func
    entries(topic:); var topics: [WordCategory] (present, excluding .other, allCases order) }`.
  - `enum CatalogFolderID { static let namespace = UUID(<new fixed UUID>); static func
    make(workspaceID:set:) -> UUID }` (v5 of `"<workspace lowercased>/<set raw>"`).
  - `extension WordCategory { var catalogSymbol: String }`: SF Symbol names. They are data; the views
    read them.
- `CatalogLoader.swift`:
  - Decodable DTOs mirroring the schema, decoded strictly: a custom `init(from:)` rejects unknown
    keys, unknown level/topic/pos and duplicate ids.
  - `struct CatalogBundle { concepts: [String: Concept]; terms: [lang: [id: TermEntry]]; glosses:
    [lang: [id: GlossEntry]] }`.
  - `protocol CatalogSource { func load() throws -> CatalogBundle }`, implemented by
    `BundleCatalogSource(bundle: .main)`, which reads the 7 files and treats a missing language file
    as no data for that language, and by `StaticCatalogSource(bundle:)`, an empty bundle for tests and
    `UITEST_CATALOG=none`.
  - `static func join(_ bundle:, term:, translation:) -> PairCatalog?`: only concepts present in
    concepts **and** terms[term] **and** glosses[translation]. Returns nil when nothing joins.
    `exampleTranslation` is used only when the term example exists.
- `CatalogPlanner.swift` (pure, `enum`):
  - `struct Presence { blockedIDs: Set<String>; activeTermKeys: Set<String> }`, built by
    `presence(workspaceWords: [Word], termCode:)` from **all** rows of the workspace (active and
    deleted) for ids, and from active rows only for term keys (D-C, D-D). It applies German article
    stripping when `termCode == "de"`.
  - `isAvailable(_ entry, presence) -> Bool`.
  - `ordered(_ catalog, topics: Set<WordCategory>) -> [CatalogEntry]`: by level, then
    selected-topic entries before the rest (empty selection means all equal), then rank, then id.
  - `next(_ catalog, presence, topics, excluding: Set<String>, limit: Int) -> [CatalogEntry]`.
  - `metCount(_ catalog, topic:, presence) -> Int`, the entries of the topic that are not available
    because of an **active** Word (by id or term), for "N of M in dictionary".
  - `static func topics(from ids: [String]) -> Set<WordCategory>` (known ids, excluding .other).
- `CatalogWordStore.swift` (`@MainActor enum`, like `ScanWordStore`, own `ModelContext`,
  `autosaveEnabled = false`):
  - `struct CatalogAddResult { let wordID: UUID; let modelID: PersistentIdentifier; let
    folderChanged: Bool }`. `folderChanged` is true when a set folder was inserted or a membership
    was added.
  - `static func add(_ entry: CatalogEntry, known: Bool, workspace: WorkspaceContext, container:,
    now:) throws -> CatalogAddResult`. `modelID` is read after the save, when it is permanent. Steps
    in one context with one save and `rollback()` on failure:
    1. Look at all words of the workspace. If an **active** word has this `catalogEntryID`, return
       its uuid (idempotent, no change).
    2. Else, if an active word `matches` the (term, gloss) entry, adopt it: set `catalogEntryID` if
       nil and set `updatedAt = now` only if it changed.
    3. Else create `Word(entry: WordEntry(term: entry.term, translation: entry.gloss, enteredSide:
       .term), pair: workspace.pair, workspaceID: workspace.id, createdAt: now, category:
       entry.topic)` and set `catalogEntryID`. If `known` (new words only, never an adopted one), call
       `SRSEngine.knownState(now:).write(to:)` and `KnowledgeProgressService.setTier(from: .easy,
       on:)`.
    4. Find the set folder by `CatalogFolderID.make`. If it is active, use it. If it is soft-deleted,
       revive it (`deletedAt = nil`, `updatedAt = now`; D-H). If it is missing, insert `WordFolder(name: set.rawValue)` with that id,
       `workspaceID`, `catalogSetRawValue`, `createdAt`/`updatedAt = now` and `sortOrder 0`.
    5. Add the membership with `FolderStore.setMembership(wordID:folderID:workspaceID:included:true,
       among:context:now:undo:)`.
    6. Save.
- `FlashcardQueue.swift` (pure value type, the session state machine; the view keeps it in
  `@State`):
  - `enum Item: Equatable { case word(PersistentIdentifier), intro(CatalogEntry) }`. A Learn recall
    card is a plain `.word(modelID)`, so a uuid rekey cannot break it (finding 13).
  - Fields: `items`, `index`, `unresolvedIntroIDs: Set<String>`, and `lastKnown: (entryID: String,
    replacementIndex: Int?)?`, which is overwritten by every Known. The queue holds no pending
    entry; `CatalogUndoController` owns it.
  - `init(words:, intros:)`: intros first, then the words (shuffling is done by the caller, not in
    the queue).
  - `var total: Int { items.count + unresolvedIntroIDs.count }`.
  - `mutating func learn(modelID: PersistentIdentifier)`: resolve the current intro, append
    `.word(modelID)`, advance.
  - `mutating func markKnown(replacement: CatalogEntry?)`: resolves the current intro, appends the
    replacement intro (also counted as unresolved), records `lastKnown` and advances.
  - `mutating func undoKnown(_ entry: CatalogEntry)`: called only with the entry that
    `CatalogUndoController.undo()` returned. If `lastKnown` matches, it removes the replacement when
    that was not reached yet. It then re-inserts `.intro(entry)` at `index` (the user sees it again)
    and restores it as unresolved.
  - `mutating func advance()` and `appendAgain(_ item)` (for an "Again" grade).
  - `var currentItem: Item?`, `var introEntryIDs: Set<String>` (all intros ever queued, so planner
    replacements exclude them).

### Services (existing)

- `Services/Practice/SRSEngine.swift`: `static func knownState(now: Date) -> SRSState` per D-A, with
  the doc comment "'I already know this': learned with a 21-day interval; no review is logged".
- `Services/Practice/DailyPlan.swift`: no change.
- `Services/Data/DataRepositories.swift`:
  - `WorkspaceRecord.catalogTopicIDs: [String] = []`.
  - `WorkspaceRepository`: `ensure(term:translation:dailyMinutes:catalogTopicIDs:)`, with the existing
    3-argument extension forwarding `nil`, plus `setCatalogTopics(_ ids: [String], id: UUID)`.
  - `VocabularyRepository.addCatalogWord(_ entry: CatalogEntry, known: Bool, workspace:
    WorkspaceContext) throws -> CatalogAddResult`.
  - `FolderRecord.catalogSet: CatalogSetKey? = nil`.
- `Services/Data/SwiftDataRepositories.swift`: implement the above (workspace → `WorkspaceCatalog`;
  vocabulary → `CatalogWordStore.add`; folders map `catalogSet`).
- `Services/Data/LoggingRepositories.swift`: forward the new methods (no extra logs; storage
  failures are logged as today).
- `Services/Workspaces/WorkspaceCatalog.swift`:
  - `ensure(…, catalogTopicIDs: [String]? = nil, …)`. When non-nil and different, it is set with
    `updatedAt = now` (active rows), or set on revive. The semantics mirror `dailyMinutes`.
  - `setCatalogTopics(_:id:container:now:)` mirrors `setDailyMinutes`: it rejects ids that are not
    known topic ids (`StoreError.invalidTopics`, en/ru message "Couldn’t save the topics" /
    «Не удалось сохранить темы»), normalizes to `allCases` order, and saves only on change.
  - `workspaces()` maps `catalogTopicIDs`.
- `Services/Data/FolderStore.swift`:
  - `validatedName`/`scoped` for name checks use user folders only (`isUserFolder`), so a user
    folder may be named like a set.
  - `rename` throws `StoreError.setFolderManaged` (en "This folder is managed automatically" / ru
    «Эта папка ведётся автоматически») for set folders.
  - `reorder` validates against and reorders **user** folders only.
  - `folders(in:)` returns user folders by `sortOrder` (unchanged), then set folders by (level,
    `WordCategory.allCases` index).
  - `delete` throws a new `StoreError.setFolderManaged` (same message) for set folders. User folders keep
    today's behaviour.
  - New `requireUserFolder(_:in:workspaceID:)` throws `StoreError.setFolderManaged` (same en/ru
    message) for a set id. It is used by the manual paths: `setMembership(wordID:folderID:included:
    context:)` (the static used by `VocabularyStore.setMembership`) and `ScanWordStore.add`/`toggle`
    when a `folderID` is given.
  - `removeFromAllFolders` tombstones memberships of **user** folders only.
  - The low-level `setMembership(wordID:folderID:workspaceID:included:among:…)` used inside
    `CatalogWordStore` and the `ScanWordStore` internals stays unguarded.
  - `tombstoneMemberships(ofWord:)` (word deletion) still covers all memberships, because a deleted
    word leaves every folder.
- `Services/Workspaces/WorkspaceGate.swift`: `enum WizardStep` adds `.topics`;
  `WorkspaceWizardSteps.steps(offersSignIn:includesTopics:)` inserts `.topics` before `.dailyLoad`.
- `Services/Logging/AppLog.swift`: `LogEvent.studyPlanTopicsChanged = "study_plan.topics_changed"`,
  `LogKey.known`.

### Backend and sync

- `Backend/RemoteRecords.swift`:
  - `RemoteWorkspaceRecord.catalogTopics: [String?]? = nil` (`catalog_topics`). It is decoded as
    optional elements, so one bad row can never fail the decode of the whole workspaces page
    (RemoteRecords.swift:12-13). A missing key or null means `[]`.
    `ValidatedRemoteWorkspace.catalogTopicIDs: [String]`. Validation throws `.invalidPlan` (skip the
    row, keep local, same as daily_minutes) for a NULL element, more than 16 items, or any item
    failing `^[a-z][a-z0-9_]{0,31}$`. Well-formed unknown ids are kept verbatim; duplicates are
    removed.
  - `RemoteWordRecord.catalogEntryID: String? = nil` (`catalog_entry_id`).
    `ValidatedRemoteWord.catalogEntryID: String? = nil`. A value that fails the id regex or is longer
    than 64 throws the new `RemoteRecordError.invalidCatalogEntry`. An unknown well-formed id is
    accepted.
  - `RemoteFolderRecord.catalogSet: String? = nil` (`catalog_set`). `ValidatedRemoteFolder.catalogSet:
    String?`. Must match `^[a-z][a-z0-9]{0,3}\.[a-z][a-z0-9_]{0,31}$`, else `.invalidText`. When
    set, `record.id` must equal `CatalogFolderID.make(workspaceID: record.workspaceID, set:
    catalogSet)`, else `.invalidID` (finding 14).
  - Upserts: `RemoteWorkspaceUpsert.catalogTopics` (always encoded), `RemoteWordUpsert.catalogEntryID`
    (encode null when nil), `RemoteFolderUpsert.catalogSet` (encode null when nil). Add the columns to
    each `selectColumns`.
  - `RemoteRecordValidator.validate(_ RemoteFolderRecord…)` must not apply the name rules
    differently for sets; the name is still 1–200 chars.
- `Backend/SupabaseSyncRemote.swift`: no logic change; it uses `selectColumns`.
- `Services/Sync/SwiftDataSyncStore.swift`:
  - `applyWorkspaces` sets `catalogTopicIDs` on insert and update.
  - `applyFolders` sets `catalogSetRawValue` on insert and update. For `.update` with a remote
    `deletedAt` and for `.softDelete`, when the local row is a set folder, it keeps the row active,
    sets `updatedAt = now` (dirty) and skips the membership cascade (D-H). For `.acknowledge` of a
    remote tombstone on an active local set, it does the same. The adoption key becomes
    `workspaceID + catalogSet ?? "" + nameKey`, so a user folder is never adopted as a set or the
    reverse.
  - `apply(_ remote:to:)` for words sets `catalogEntryID`.
  - The pending builders pass the new fields into the records and upserts.
  - `reason(for:)` maps `invalidCatalogEntry` to a log reason name `catalog_entry`.
- `Services/UITestSupport/UITestSyncRemote.swift`: carry the new fields through stored rows (the
  push → pull echo). Constructor helpers default to nil or [], so the scripted states are unchanged.

### Stores

- `Stores/CatalogStore.swift` (new, `@MainActor @Observable`, injected once at the root through the
  environment):
  - `init(source: any CatalogSource, logger:, undoWindow: Duration = .seconds(4))`. The source is
    loaded once in `init`, from `AppResources` before any view exists. The bundle and the per-pair
    `PairCatalog` cache are `@ObservationIgnored`, so no observed state is written during a view body
    (finding 9). `undoWindow` comes from `UITEST_UNDO_SECONDS` in UI-test mode.
  - A load failure logs `.storageFailed` with `operation: catalog_load`, domain and code only, and
    the store behaves as having no catalog.
  - API:
    - `catalog(term:translation:) -> PairCatalog?`
    - `hasCatalog(_ pair: LanguagePair) -> Bool`
    - `entries(for workspace: WorkspaceStore.Option, storedWords: [Word], excluding: Set<String>,
      limit: Int) -> [CatalogEntry]`. It takes the **raw** `@Query` rows (all workspaces, active
      and soft-deleted), scopes them to `workspace.id` itself and builds the presence set, so Today
      and FlashcardsView always agree on D-C (finding 10). It wraps `CatalogPlanner.next` with the
      workspace topics.
    - `topicSummaries(for option:, storedWords:) -> [(topic, met, total)]`, with the same input rule.
  - Read-only: it never writes SwiftData.
- `Stores/VocabularyStore.swift`: `@discardableResult func addCatalogWord(_ entry: CatalogEntry,
  known: Bool) throws -> CatalogAddResult`. It calls the repository, `changeSignal?.notify()`, and
  calls `onFoldersChanged?()` when `result.folderChanged` (new `@ObservationIgnored var
  onFoldersChanged: (() -> Void)?`, finding 1). It logs `.wordAdded` with `[.source: "catalog",
  .language: termCode, .category: topic.stableID, .inFolder: true, .known: known]`.
- `Stores/CatalogUndoController.swift` (new, `@MainActor @Observable`, finding 3). Created by
  FlashcardsView per session (`@State`).
  - `init(window: Duration, voiceOverWindow: Duration = .seconds(10), isVoiceOverRunning: @escaping ()
    -> Bool, sleep: @escaping (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
    commit: @escaping (CatalogEntry) throws -> Void)`.
  - `private(set) var bannerEntry: CatalogEntry?` and `private(set) var lastError: String?`.
  - `markKnown(_ entry:)`: first `commitPending()` (it commits the previous entry and hides its
    banner), then set pending and banner, then start `timer = Task { try? await sleep(window);
    guard !Task.isCancelled, pending?.id == entry.id else { return }; commitPending() }`.
  - `@discardableResult undo() -> CatalogEntry?`: cancels the timer. It returns nil when nothing is
    pending; otherwise it clears pending and banner and returns the entry.
  - `commitPending()`: cancels the timer and hides the banner. If an entry is pending, it clears it
    and calls `commit(entry)`; on error it sets `lastError`. It is idempotent and used by the timer,
    replacement, `onDisappear` and the scene phase.
  - `dismissBanner()` (swipe) equals `commitPending()`.
- `Stores/WorkspaceStore.swift`:
  - `Option.catalogTopicIDs: [String] = []` and `var catalogTopics: Set<WordCategory>`.
  - `create(term:translation:dailyMinutes:catalogTopics: Set<WordCategory>? = nil)` logs
    `.studyPlanTopicsChanged` (`count`, `source: wizard`) when the topics changed.
  - `setCatalogTopics(_ topics: Set<WordCategory>, for id:, source:)`: no-op when unchanged; then the
    repository call, `notify`, the log, and `load()`.
- `Stores/FolderLibraryStore.swift`:
  - `Option` gets `catalogSet: CatalogSetKey?`. For sets, `name` is the display name
    `"\(level) · \(topic.title)"`; an unknown set shows `"\(LEVEL) · \(topicID)"` with the generic
    symbol.
  - Add `var userOptions` and `var setOptions` (grouped by level).
  - `reorder(ids:)` takes user folder ids.
  - `rename` and `delete` on a set throw (from FolderStore). The UI never offers them.
- `Stores/DailyStudyStore.swift` (D-E). New methods, all pure over the inputs:
  - `catalogSlots(for words: [Word], plannedNewWords: Int?, now:) -> Int`: planned minus the
    never-reviewed words that `reviewWords` would keep; 0 when planned is nil.
  - `progress(for:plannedNewWords:catalogNewWords: Int = 0, now:)`: `remaining += catalogNewWords`.
  - `planSplit(for:plannedNewWords:catalogNewWords: Int = 0, now:)`: `newWords += catalogNewWords`.
  - `extraCatalogSlots(for:plannedNewWords:goalMinutes:now:) -> Int`: `goalLimit −
    extraNewWords.prefix(goalLimit).count`.
  - `offersKeepGoing(for words:, plannedNewWords: Int?, catalogHasMoreBeyondPlan: Bool, now:) ->
    Bool`: `plannedNewWords != nil && progress(…).remaining == 0 && (hasExtraNewWords(…) ||
    catalogHasMoreBeyondPlan)` (finding 4). Today calls only this.

### Views

- `MojSlownikApp.swift` (`AppResources`):
  - Add `let catalog: CatalogStore`: production and unit-test host use `BundleCatalogSource()`; UI
    test mode uses `configuration.catalog.makeSource()` and `undoWindow:
    .seconds(configuration.undoSeconds ?? 4)`; the preview uses the bundle.
  - Wire `vocabulary.onFoldersChanged = { [folders] in try? folders.load() }` next to
    `onActiveChange` (finding 1).
  - Add `.environment(catalog)` at the root next to the other stores.
- `Views/Components/WholeWordText.swift` (new): moved out of FlashcardsView, unchanged.
- `Views/Components/CatalogIntroCard.swift` (new): the intro card view (spec above). Inputs: entry,
  pair, and the `learn` and `known` closures.
- `Views/Components/UndoBanner.swift` (new): the banner (spec). Inputs: the message text and the
  `undo` closure.
- `Views/Components/CatalogTopicList.swift` (new): `mode: .account | .wizard`, `summaries`,
  `selection: Set<WordCategory>`, `toggle(WordCategory?)` (nil means All).
- `Views/Practice/FlashcardsView.swift`:
  - Replace `sessionWords` with `@State queue: FlashcardQueue`; add `@Environment(CatalogStore.self)`
    and `@Environment(VocabularyStore.self)`.
  - `startSession`, for `.review`/`.keepGoing` with `folderID == nil` and an active workspace:
    1. Compute `planned` as today.
    2. Compute `slots = dailyStudy.catalogSlots(...)`, plus `extraCatalogSlots` for `.keepGoing`.
    3. Get `intros = catalog.entries(…, limit: slots)`.
    4. Build the plan words as today, shuffled.
    5. `queue = FlashcardQueue(words:intros:)`.
    The session starts when either list is non-empty. The fallback "10 random words" applies only
    when both are empty and words exist. `.hardWords` is unchanged.
  - Add `@State undoController: CatalogUndoController?`, created in `startSession` with
    `catalog.undoWindow` and `commit: { try vocabulary.addCatalogWord($0, known: true) }`.
  - Rendering: `.word(id)` resolves to a `Word` in `allWords` by `persistentModelID`. An item that
    does not resolve (deleted meanwhile) is skipped by calling `queue.advance()` in `.onChange`.
    `.intro(entry)` renders `CatalogIntroCard`.
  - Learn: `let result = try vocabulary.addCatalogWord(entry, known: false)`, then
    `queue.learn(modelID: result.modelID)`, then `reviewedCount += 1`. On error: `reviewError`
    (existing alert) and the card stays.
  - Known:
    1. `replacement = catalog.entries(…, storedWords: storedAllWords, excluding: queue.introEntryIDs,
       limit: 1).first`. `introEntryIDs` includes the current entry.
    2. `queue.markKnown(replacement:)`.
    3. `undoController.markKnown(entry)`.
    4. `reviewedCount += 1`.
  - Undo: `if let entry = undoController.undo() { queue.undoKnown(entry); reviewedCount -= 1 }`.
    Otherwise nothing happens, because the commit already landed.
  - Commit triggers in the view: `.onDisappear { undoController?.commitPending() }` and
    `.onChange(of: scenePhase) { if scenePhase != .active { undoController?.commitPending() } }`.
    `undoController.lastError` feeds `reviewError`.
  - Banner: `.safeAreaInset(edge: .bottom) { if let entry = undoController?.bannerEntry {
    UndoBanner(…) } }` (finding 12).
  - Haptic: `.sensoryFeedback(.selection, trigger: gradedCount)`, where only grade buttons increment
    `gradedCount` (finding 11).
  - The grade flow is unchanged and appends `.word` again on "Again", through
    `queue.appendAgain(current)`. `SessionProgress(completed: reviewedCount, total: queue.total)`.
  - Completed view: "Words reviewed" counts distinct resolved word items (intros excluded).
  - Empty view is unchanged.
- `Views/Today/TodayView.swift`:
  - Add `@Environment(CatalogStore.self)`.
  - In the timeline: `slots = selectedFolderID == nil ? dailyStudy.catalogSlots(for: allWords,
    plannedNewWords: planned, now: now) : 0`.
  - `candidates = active.map { catalog.entries(for: $0, storedWords: storedAllWords, excluding: [],
    limit: slots + 1) } ?? []`, then `catalogCount = min(slots, candidates.count)` and
    `catalogHasMore = selectedFolderID == nil && candidates.count > slots`.
  - Pass `catalogNewWords: catalogCount` to `progress` and `planSplit`.
  - `keepGoing = dailyStudy.offersKeepGoing(for: words, plannedNewWords: planned,
    catalogHasMoreBeyondPlan: catalogHasMore, now: now)`. This replaces today's inline
    `hasExtraNewWords` expression (finding 4).
  - Layout per the Design spec (empty card only when `allWords.isEmpty && catalogCount == 0`).
  - `practiceButton`: `.disabled(words.isEmpty && catalogCount == 0)`, plus the D-M label.
- `Views/Components/FolderPicker.swift`:
  - New parameter `showsSets: Bool = false`; Today and Dictionary pass `true`.
  - Two sections (user, then "Sets · <level>" when `showsSets`); set rows are read-only (spec).
  - The Sets section is hidden in edit mode, and `moveFolders` works over `library.userOptions`.
  - Use `option.catalogSet` for the identifier `set-<raw>`.
  - `reconcileSelection` treats a set id as valid only when `showsSets`.
- `Views/Dictionary/WordListView.swift`:
  - The word-row folder menu lists `folderLibrary.userOptions` only. Its "in a folder" state uses
    user memberships only.
  - The "Delete folder" toolbar button is hidden when the selected folder is a set.
- `Views/Today/TodayView.swift` and `Views/Dictionary/WordListView.swift`: when opening Add Word,
  pass `initialFolderID` only if it is a user folder (a set selection passes nil). The same applies
  to any scan entry that forwards the selected folder.
- `Services/Achievements/Achievements.swift`: `AchievementMetrics.userFolderCount(_ folders:
  [WordFolder]) -> Int` (active and `isUserFolder`).
- `Views/Components/AchievementTracker.swift` and `Views/Practice/AchievementsView.swift` (line 14):
  both pass `folderCount: AchievementMetrics.userFolderCount(storedFolders)` (D-L, finding 7).
- `Views/Account/AccountView.swift`: in `studyPlanSection`, one card with Per day + hairline + Topics
  row (when `catalog.hasCatalog(pair)`). The value formatter lives in `WorkspaceLabels.topicsValue(_
  topics: Set<WordCategory>) -> String` (Services, unit-tested).
- `Views/Account/StudyPlanTopicsView.swift` (new): the spec. Its summaries come from
  `catalog.topicSummaries` with a `@Query` of words filtered to the active workspace. A tap calls
  `workspaces.setCatalogTopics(newSet, for: id, source: .account)`.
- `Views/Workspaces/WorkspaceWizardView.swift`:
  - Store `offersSignIn`; make `steps` computed as `WorkspaceWizardSteps.steps(offersSignIn:,
    includesTopics: hasCatalog)`, where `hasCatalog = translation.map { catalog.hasCatalog(
    LanguagePair(term: studied, translation: $0)) } ?? false`.
  - Add `@State topics: Set<WordCategory> = []`.
  - The translation step's Next calls `showTopics()` when `hasCatalog` (preselects the stored topics
    of that pair from an active row, or a deleted one that will return, as `showDailyLoad` does),
    otherwise `showDailyLoad()`.
  - Add the `.topics` case in `stepView` (spec); its Next calls `showDailyLoad()`.
  - `start()` passes `catalogTopics: hasCatalog ? topics : nil`.
- `Services/Workspaces/WorkspaceLabels.swift`: `topicsValue(_:)`, which gives "All topics", one or
  two titles joined with ", ", or "%lld topics".

### UI-test support

- `Services/UITestSupport/UITestLaunchConfiguration.swift`:
  - `catalogKey = "UITEST_CATALOG"` and `enum UITestCatalog: String, CaseIterable { case none,
    sample }` with `makeSource() -> any CatalogSource`.
  - Parse it like `sync`; an unknown name throws. Setting it alone implies the `.empty` fixture.
  - `undoSecondsKey = "UITEST_UNDO_SECONDS"`: a positive integer from 1 to 600, else
    `ParseError.invalidUndoSeconds`; it sets `undoSeconds: Int?` (finding 2).
- `Services/UITestSupport/UITestCatalog.swift` (new, `#if DEBUG`, the whole JSON in a `//
  l10n:data` region):
  - `sample`: 7 concepts in pl and ru only, ranks 1–7: water.noun food (woda/вода), house.noun home
    (dom/дом), bread.noun food (chleb/хлеб), cat.noun nature (kot/кот), mother.noun people
    (mama/мама), train.noun travel (pociąg/поезд), apple.noun food (jabłko/яблоко). Each has an
    example and its translation.
  - Decoded through `CatalogLoader`, so the parser is exercised. Any other pair has no catalog.
- `Services/UITestSupport/UITestFixtures.swift`: new fixture `catalogStart`: pl ← ru with
  `dailyMinutes = 5`, no words and no folders. It is meant for use with `UITEST_CATALOG=sample`.
- `MojSlownikUITests/E2ETestCase.swift`: `Fixture.catalogStart`, an `enum CatalogState: String {
  case none, sample }`, and a `launch(…, catalog: CatalogState? = nil, undoSeconds: Int? = nil)` that
  sets `UITEST_CATALOG` / `UITEST_UNDO_SECONDS`. Add a named constant `static let
  catalogUndoSeconds = 120`, documented as "longer than any CI tap latency (4–5 s per tap), so undo
  is never raced by the commit timer".

### Scripts, CI, database

- `scripts/check-catalog.sh [dir]` (new, bash plus `python3 -I`, default dir
  `MojSlownik/Resources/Catalog`). It fails with a line per error on:
  - invalid JSON, duplicate JSON keys (`object_pairs_hook`), or unknown or missing keys
  - `version != 1`, or a file `language` that does not match its file name or is outside {pl, de,
    en} (terms) / {ru, uk, en} (glosses)
  - a bad id pattern, or duplicate ids in any file
  - a term or gloss entry that references a missing concept
  - a level not in {A1, A2}, a topic not in the WordCategory stable ids, a pos not in the list, or a
    non-positive or non-integer rank
  - an empty or whitespace-only, or over-500-char, `term`, `gloss` or `example`, or an `example` key
    present with an empty value
  On success it prints the coverage per pair (joined count). The allowed sets are listed at the top
  of the script with a comment "keep in sync with Services/Catalog/CatalogModels.swift"; a unit test
  (`CatalogScriptSyncTests`) reads the script and compares them.
- `scripts/test-check-catalog.sh` (new): copies the real catalog into a temp dir, applies one
  mutation per error class with `python3 -I`, and asserts a non-zero exit; it also asserts zero on the
  untouched copy.
- `.github/workflows/ci.yml`:
  - Backend job: add steps "Check word catalog" (`scripts/check-catalog.sh`) and its self-test
    (`scripts/test-check-catalog.sh`).
  - E2E shard `study`: add `-only-testing:MojSlownikUITests/CatalogFlowTests`, and
    `-skip-testing:MojSlownikUITests/CatalogFlowTests` to `dictionary`.
- `supabase/migrations/20261129120000_word_catalog.sql` (new; `begin; … commit;`; header comment in
  the style of `workspaces_daily_minutes`):
  - `alter table public.workspaces add column catalog_topics text[] not null default '{}' constraint
    workspaces_catalog_topics_valid check (cardinality(catalog_topics) <= 16 and
    array_position(catalog_topics, null) is null and catalog_topics <@
    array['food','home','travel','nature','people','work','health','other']::text[]);`
  - Finding 5 note: Postgres does not allow subqueries in CHECK, so per-element validation through
    `unnest` is impossible without a function. The allowlist containment validates every element
    (`{"a,b"}` and `{NULL}` are rejected) without adding a function. A future topic needs a new
    migration that replaces the constraint; the client adds the topic in the same change.
  - `alter table public.words add column catalog_entry_id text constraint words_catalog_entry_id_valid
    check (catalog_entry_id is null or (char_length(catalog_entry_id) <= 64 and catalog_entry_id ~
    '^[a-z][a-z0-9_]*(\.[a-z0-9_]+){0,3}$'));`
  - `alter table public.folders add column catalog_set text constraint folders_catalog_set_valid check
    (catalog_set is null or catalog_set ~ '^[a-z][a-z0-9]{0,3}\.[a-z][a-z0-9_]{0,31}$');`
  - A `comment on column` for each. No index, trigger change or function. RLS and grants are
    table-level, so the existing owner policies cover the columns. Adding the columns fires no
    UPDATE trigger, so there is no sync churn.
- `supabase/tests/word_catalog.sql` (new, rolled back), modelled on `workspaces_daily_minutes.sql`.
  Two users:
  - defaults: '{}' and null
  - each column is updatable; an update that omits a column keeps it
  - CHECK violations: 17 topics, `{'Food'}`, `{'a,b'}`, `{NULL}`, `{'food',NULL}`, `{'sport'}` (not
    in the allowlist), an entry id with spaces or uppercase or 65 chars, a set like `'food'`,
    `'A1.food'` or `'a1.'`
  - accepted: `'{}'`, `{'food','home'}`, a valid entry id and `'a1.food'`
  - user B can neither read nor change A's rows
  - column privileges: anon has none; authenticated has select/insert/update
- After applying the migration to the project, run the Supabase security advisors (AGENTS.md).

### Docs

- `DESIGN.md`: the updates listed in the Design spec.
- `docs/architecture.md`:
  - Source layout: `Services/Catalog/`, `Resources/Catalog/`.
  - Data flows: a new "Word catalog" paragraph covering the format, the join, the planner, plan math
    D-E, the session queue D-G, the known path D-A, deferred undo D-B and rules D-C/D-D.
  - Workspaces: topics.
  - Study Folders: set folders D-H.
  - Sync: the three columns and their validation. The topics column is a server allowlist. A set
    folder id must equal `CatalogFolderID.make`. Note that two synced devices learning the same
    entry concurrently can produce two Words with the same `catalogEntryID` when their text
    differs; identical text is merged by the existing pair-key adoption. This is the existing
    duplicate behaviour and is accepted (finding 14).
  - The deferred-commit undo controller and the `onFoldersChanged` reload path.
  - Tests and CI: `UITEST_CATALOG`, `check-catalog.sh`.
- `AGENTS.md` › Verification: one line, "After changing catalog data run `scripts/check-catalog.sh`
  (CI runs it)."
- `.codex/plans/feedback-todo.md`: Phase 4 "`/ios-feature-flow` plan:" links to this file.

## Reuse

- Writes: `VocabularyStore`, then the repository, then a new `CatalogWordStore` built on
  `FolderStore.setMembership`/`MembershipUndo` (the same pattern as `ScanWordStore`). Folder reads go
  through `FolderLibraryStore`; workspace writes through `WorkspaceStore` and `WorkspaceCatalog`
  (mirroring `setDailyMinutes`).
- Scheduling: `SRSEngine` plus `FSRSMigration.derive`; `KnowledgeProgressService.setTier`;
  `StudyProgress.learnedThresholdDays`.
- Plan: `DailyPlan`, and `DailyStudyStore.plannedNewWordCount` / `reviewWords` / `extraNewWords`.
- Ids: `UUID.v5` (DeterministicUUID.swift), as for `WorkspaceID`/`MembershipID`.
- UI: `PrimaryButtonStyle`, `PronounceButton`, `SessionProgress`, `WholeWordText` (moved),
  `cardStyle`, `TileButtonStyle`, the `WizardPage` pattern, the `DailyLoadPicker` row pattern for
  `CatalogTopicList`, the `AchievementBanner` look for `UndoBanner`, `errorAlert`, and the Theme
  tokens.
- Existing keys: "New word", "All topics", "Next", "%lld of %lld", "Couldn’t save the study plan",
  "Delete", "Learn more".
- Sync: the `RemoteRecordValidator` patterns (`invalidPlan`, `unsupportedCategory`) and the
  `UITestSyncRemote` record helpers.

## Data compatibility

- SwiftData additions: `Word.catalogEntryID: String? = nil`, `WordFolder.catalogSetRawValue:
  String? = nil` and `Workspace.catalogTopicIDs: [String] = []`. All are defaulted, so lightweight
  migration needs no migration code. Existing rows read as user words, user folders and "all topics".
  No property is renamed or removed. `LegacySchemaMigrationTests` gets assertions that an old store
  opens with these defaults.
- Server: three additive columns with defaults or null. Existing rows are unchanged and their
  `updated_at` is not bumped. The app is not in production, so old-client compatibility is not
  required, but the migration is additive anyway.
- Never lose words: the catalog never deletes or overwrites user words. D-D does not touch matching
  manual words, except a nil → id link in the write-time race of D-D. Undo writes nothing (D-B).
  Deleting a set folder only tombstones memberships. RemoteMergePolicy is unchanged (still no hard
  delete).
- `DailyActivity` JSON is unchanged.

## Verification

### Unit tests to add (MojSlownikTests)

- `CatalogLoaderTests`:
  - Decode the bundled catalog. All 8 selectable pairs (pl/de/en × ru/uk/en minus en→en) join with
    ≥ 20 entries and the same concept order for pl/de/en with the same translation language.
  - A concept missing in the terms or the glosses is skipped. Unknown key, level, topic or pos
    throws, and so do duplicate ids. `exampleTranslation` is dropped when the term has no example.
  - A missing language file means no catalog for that pair. `UITestCatalog.sample` decodes.
- `CatalogPlannerTests`:
  - Rank order; selected topics first; empty set means all; level before topic.
  - `.other` is never selectable but is included in the rest.
  - Blocked by an active and by a deleted `catalogEntryID`.
  - Skipped by an active manual term match (case and NFC) and by the German article-insensitive
    match. A deleted manual word does not block.
  - `excluding`, `limit`, and `metCount`.
- `DailyStudyStoreTests` (catalog):
  - `catalogSlots`: goal 5 with 0, 3 and 6 existing new words gives 5, 2 and 0. The backlog rule
    gives 0. A word introduced today reduces the slots; a known word does not.
  - `progress`/`planSplit` with `catalogNewWords`, with reviews + new = total.
  - `extraCatalogSlots`.
  - `offersKeepGoing`. Day 1 (goal 5, 7 catalog entries, nothing done) is false. When remaining is
    0 it is true with only catalog entries left, and false when the catalog is exhausted and there
    are no extra words. A nil plan is false.
- `SRSEngineTests`: `knownState` gives interval 21, due +21 d, a valid memory with state 2, stage
  `.learned` and `DailyPlan.isNew == false`. `ScheduleNormalizer.normalized == nil` and
  `RemoteRecordValidator` accepts the resulting word row. A following Good review via
  `SRSEngine.transition` gives an interval of at least 21.
- `CatalogWordStoreTests`:
  - Learn creates a Word with `catalogEntryID`, category, the term-side entry, the new schedule, the
    set folder at the deterministic id with `catalogSetRawValue`, and the membership.
  - Known writes the D-A state.
  - A second call is idempotent. An exact match adopts the existing word without touching its
    schedule.
  - A soft-deleted set folder is revived and gets the membership.
  - The user word count is unchanged on a forced save failure (rollback).
- `FlashcardQueueTests`:
  - Intros come first and `total` counts reserved recall slots.
  - Learn appends `.word(modelID)` at the end and keeps the total. Known appends the replacement
    (net +1).
  - `undoKnown` re-shows the card, removes an unreached replacement and keeps a reached one. Again
    re-appends. `introEntryIDs` covers the current entry and the replacements.
- `CatalogUndoControllerTests` (injected sleeper backed by a continuation the test resumes; fake
  commit recorder):
  - The timer fires and commits once and hides the banner.
  - Known A then Known B: A is committed immediately, and A's resumed timer does not commit B. B
    commits only on its own timer.
  - After `undo()` the timer resumes but commits nothing (cancellation and id check). `undo()`
    returns the entry, and returns nil after a commit.
  - `commitPending()` (disappear) and scene phase commit once, hide the banner, and are idempotent.
  - A commit error sets `lastError`.
  - The VoiceOver window is chosen when `isVoiceOverRunning` is true.
- `CatalogFolderReloadTests` (finding 1): build `AppResources(configuration: in-memory)` with a
  static catalog source, ensure pl ← ru, and call `resources.vocabulary.addCatalogWord(entry, known:
  false)`. `resources.folders.options` then contains the `a1.food` set option without any explicit
  `load()`.
- `FolderStoreTests` / `FolderLibraryStoreTests`:
  - Rename on a set throws. Reorder ignores sets and requires exactly the user ids.
  - A user folder named like a set display name is allowed.
  - `delete` and `rename` on a set throw, and nothing changes.
  - Manual `setMembership` (add and remove) with a set id throws `setFolderManaged`, and so does
    `ScanWordStore.add`/`toggle`.
  - `removeFromAllFolders` keeps set memberships. Word deletion still tombstones all of its
    memberships.
  - `FolderPicker` input: `userOptions` excludes sets.
  - Options order (user folders, then sets in topic order) and display names.
- `WorkspaceStoreTests` / `WorkspaceCatalogTests`:
  - `setCatalogTopics` persists, normalizes order, does nothing when unchanged, rejects unknown ids,
    and logs `study_plan.topics_changed` with count and source.
  - `create(…catalogTopics:)` sets the topics on a new and on a revived workspace; nil leaves them
    unchanged.
- `WorkspaceGateTests`: `steps(offersSignIn:includesTopics:)` gives 5, 4 and 3 steps, with `.topics`
  before `.dailyLoad`.
- `WorkspaceLabelsTests`: `topicsValue` for 0, 1, 2 and 3 topics (en, plus a ru runtime check through
  the existing localization runtime helper).
- `RemoteRecordValidatorTests`:
  - Topics: missing key means [], a JSON `[null]` decodes and rejects with `.invalidPlan` (the page
    still decodes), 17 items reject, a bad pattern rejects, an unknown well-formed id is kept,
    duplicates are dropped.
  - `catalog_entry_id`: valid, malformed (reject), 65 chars (reject), unknown well-formed (accept).
  - `catalog_set`: valid and malformed; a valid set with a non-deterministic id rejects with
    `.invalidID`.
- `SupabaseAdapterTests`: decode rows with and without the new columns; encode upserts with
  null/array; check the `selectColumns` contents.
- `SwiftDataSyncStoreTests`:
  - apply and push carry topics, the entry id and the set.
  - A local unsynced set folder and a remote set row with the same deterministic id merge into one
    row. A user folder is never adopted for a remote set with the same name key.
  - A remote tombstone for an active local set folder keeps it active, marks it dirty and keeps its
    memberships. With no local row, nothing is inserted. A user-folder tombstone behaves as before.
- `UITestSupportTests`: parse `UITEST_CATALOG` (none, sample, unknown throws, alone implies
  `.empty`); parse `UITEST_UNDO_SECONDS` (valid, 0, a non-number, and 601 throws); `catalogStart`
  seeds pl ← ru with goal 5 and no words.
- `StoreLoggingTests`: `addCatalogWord` logs `.wordAdded` with source `catalog` and `known` and
  without text.
- `CatalogScriptSyncTests`: the allowed levels, topics and pos in `scripts/check-catalog.sh` equal the
  Swift enums.
- `LegacySchemaMigrationTests`: the new defaults.
- `AchievementEvaluatorTests`: `AchievementMetrics.userFolderCount` ignores set folders and deleted
  folders. Both views use it (D-L).
- SourceHygiene and Localization tests must stay green. The new Swift data (UITestCatalog) sits in
  `// l10n:data` regions.

### E2E (MojSlownikUITests, new class `CatalogFlowTests: E2ETestCase`, shard `study`)

All tests launch `catalogStart` (or `freshInstall`) with `catalog: .sample`. They query by
identifier, wait with the helpers and `E2ETestCase.defaultTimeout`, and use no sleeps.

1. `testDayOneWithCatalogShowsNewWordsPlan`: launch catalogStart/sample. `todaySplitNew` label is
   "5 новых", `todayEmptyTitle` does not exist, and `practiceStartButton` is enabled with the label
   «Начать».
2. `testLearnAddsWordToTopicSet`:
   - Tap Start. `catalogIntroCard` label contains "woda". Tap `catalogLearnButton`, then wait for the
     intro card label to contain "dom".
   - Go back, open the Dictionary tab, then `folderPickerButton`, and confirm `folderOption-set-a1.food` exists with no swipe action (`swipeLeft`, then assert that no
     `Delete` button appears).
     Tap it and confirm a word row "woda" is shown.
3. `testIKnowItUndoRestoresTheCard` (launch with `undoSeconds: E2ETestCase.catalogUndoSeconds`, so
   the timer cannot race the taps on CI): Start, then `catalogKnownButton`. `catalogUndoBanner`
   appears and the card shows "dom". Tap `catalogUndoButton`. The banner disappears and the card
   shows "woda" again.
4. `testIKnowItCommitsWhenLeavingTheSession` (same long window, so the commit comes only from
   leaving the session, i.e. `onDisappear`, not from the timer): Start, then `catalogKnownButton`,
   then wait for `catalogUndoBanner`. Tap Back. Open the Dictionary tab and confirm "woda" is
   listed. "Known is not new" and the refilled slot are covered by `SRSEngineTests` and
   `DailyStudyStoreTests`, not here (finding 2).
5. `testAccountTopicsRowSavesSelection`: launch catalogStart/sample. Open `accountButton`, then
   `studyPlanTopics`, whose value is "Все темы". Tap `catalogTopic-home`; it becomes selected. Go
   back and confirm the `studyPlanTopics` value is "Дом".
6. `testWizardShowsTopicsStepForPairWithCatalog`: launch freshInstall/sample. Tap
   `wizardContinueWithoutAccount`, then `wizardNextButton`, then `wizardTranslationNextButton`. The
   page shows "Шаг 4 из 5". Tap `catalogTopic-food`, then `wizardTopicsNextButton`. Daily load shows
   "Шаг 5 из 5". Tap `wizardStartButton`, then Account › `studyPlanTopics` shows "Еда и напитки".

Existing classes stay green unchanged, because their catalog is `none`: WorkspaceFlowTests still sees
the 4/3-step wizard, and TodayFlowTests still sees the empty state on `.empty`. Run locally only
`-only-testing:MojSlownikUITests/CatalogFlowTests` plus `TodayFlowTests` and `FoldersFlowTests`
(folder sheet changes), on one simulator.

### Build and checks

```sh
xcodegen generate
scripts/check-catalog.sh && scripts/test-check-catalog.sh
xcodebuild -project MojSlownik.xcodeproj -scheme MojSlownik -onlyUsePackageVersionsFromResolvedFile \
  -destination 'platform=iOS Simulator,name=<device>' build   # zero warnings
scripts/check-localization.sh <DerivedData>
xcodebuild … -scheme MojSlownikUnitTests -parallel-testing-enabled NO … test   # totals from xcresult
xcodebuild … -scheme MojSlownikE2E -parallel-testing-enabled NO … test \
  -only-testing:MojSlownikUITests/CatalogFlowTests -only-testing:MojSlownikUITests/TodayFlowTests \
  -only-testing:MojSlownikUITests/FoldersFlowTests
scripts/test-db.sh <empty Postgres URL>
bash .github/scripts/check-e2e-shards.sh .github/workflows/ci.yml MojSlownikUITests
```

Then apply the migration to the Supabase project and run the security advisors.

### Manual checks (not automatable here)

- Two devices signed in to the same account, offline, learn the same entry. After sync there is one
  set folder, two Words adopted into one or kept per the existing pair-key adoption, and no data
  loss.
- VoiceOver on the intro card, banner (10 s, announcement, Undo reachable) and topic lists.
- AX5 layout of the intro card, the topics list and the Account card.
- Dark mode.
- Pronounce on a physical device.
- Simulator screenshots of the intro card, banner, Sets section, Topics screen and wizard step for
  design approval (mobile-ios-design step 4).

## Risks

- **Sample content quality.** Generated ru/uk glosses and examples need the user's review before
  merge. "есть, кушать" for eat.verb is deliberately disambiguated. The real ~400-word data comes
  from the content track.
- **Session state complexity.** The queue, deferred commit and timers are a new state machine. This
  is mitigated by a pure `FlashcardQueue` and a `CatalogUndoController` with an injected sleeper,
  both exhaustively tested, and by keeping the view thin. `commitPending` is synchronous on the main
  actor and idempotent, so the `onDisappear`/navigation-pop race is safe.
- **Today recomputation cost.** The planner runs on every timeline tick and every word change. It is
  O(words + entries) with a cached `PairCatalog`; fine for ~400 entries. Avoid rebuilding the
  presence sets more than once per body evaluation.
- **WordSavedHaptic timing.** A known word's haptic fires when the deferred commit lands (up to 4 s
  later). This is accepted; note it in docs/architecture.md.
- **Folder adoption by name key.** Sync adoption must include the set key, or a user folder could be
  re-keyed into a set. This is covered by a unit test.
- **Wizard step count can change mid-flow** when the user goes back and picks a pair without a
  catalog. All shipped pairs have the sample catalog, so it is rare; the step count updates
  correctly.
- **Concept id stability.** Ids are slugs. Renaming one in content later would re-offer the word, so
  `check-catalog.sh` documents "never change an id". A future cross-version id diff check could be
  added.
- **Server topic allowlist** (finding 5): a new topic needs a migration together with the app change.
  This is acceptable while topics map to `WordCategory`.
- **Concurrent learning on two devices** can leave two Words with the same `catalogEntryID` when the
  text differs (the existing duplicate behaviour, documented in docs/architecture.md). Neither is
  ever deleted.
- **Polish aspect pairs and D-D** (known limit): a manual "jeść" does not match the catalog term
  "jeść / zjeść", so that entry can still be offered, as a near-duplicate of the user's word. This is
  accepted for now; a later rule could split terms on " / ".
- **Existing E2E** depend on the catalog defaulting to `none` in UI-test mode. If someone flips the
  default, many tests change.

## Open questions

None open. Q1–Q6 were answered by the user on 2026-11-29 (see Decisions); Q2 and Q5 took the
non-recommended options.

## Future: admin-updatable catalog (not in scope)

The user wants to extend the system word sets later as an admin, for example through migrations or
another storage. This plan keeps that open:

- Catalog loading stays behind `CatalogSource` (only `BundleCatalogSource` now).
- Concept ids are stable and never reused.
- `Word.catalogEntryID` and the set-folder ids (`CatalogFolderID.make(workspace, set)`) depend only
  on those ids and the set key, never on storage.

A later server-side read-only catalog could add a `RemoteCatalogSource`. It might be built on
Supabase tables seeded by migrations, readable by `authenticated` with RLS select-only and no client
writes. It would merge with or replace the bundle without changing words, folders or sync. Nothing of
it is implemented now.

## Revision 1 (critique findings, 2026-11-29)

All 14 findings were checked against the source and applied:

1. **Set folders never show.** Confirmed (MojSlownikApp.swift:130-134, SyncStore.swift:250).
   `CatalogAddResult.folderChanged` drives `VocabularyStore.onFoldersChanged`, which `AppResources`
   wires to `folders.load()`. Covered by `CatalogFolderReloadTests`.
2. **Undo E2E races on CI.** Applied. `UITEST_UNDO_SECONDS` and `E2ETestCase.catalogUndoSeconds`
   make the window long. The undo and commit tests are split, and the commit is tested through
   leaving the session. "Known is not new" moved to unit tests.
3. **Timer issues.** Applied. `CatalogUndoController` in Stores/ has an injected sleeper and keys
   the timer by the pending id with a cancellation check. Every commit path hides the banner.
   `undo()` returns the entry and the counts change only then. Unit tests added.
4. **Keep-going gate.** Applied. `DailyStudyStore.offersKeepGoing` has the remaining == 0 gate, with
   a test.
5. **`catalog_topics` CHECK.** Applied, with a deviation. CHECK cannot contain subqueries, so
   instead of per-element `unnest` validation it uses `array_position(…, null) is null` plus an
   allowlist containment (`<@`). The client decodes `[String?]` and rejects NULL elements. DB tests
   cover `{NULL}` and `{"a,b"}`.
6. **Sample scope.** All pairs kept; the question is Q6.
7. **Achievements folder count.** Confirmed (AchievementsView.swift:14). There is one shared
   `AchievementMetrics.userFolderCount`, with a test.
8. **Today CTA.** «Начать» with no count; it reuses the existing "Start" key.
9. **Observed state written during body.** The catalog is loaded in `CatalogStore.init`, with
   `@ObservationIgnored` caches.
10. **Presence inputs.** The `CatalogStore` API takes the raw stored words and scopes them itself.
11. **Haptic trigger.** The selection haptic moves to `gradedCount`.
12. **Banner placement.** The banner uses `.safeAreaInset(edge: .bottom)`.
13. **Recall key.** Confirmed (SwiftDataSyncStore.swift:259-266). Recall items use
    `PersistentIdentifier` (`.word(modelID)`); `.recall(UUID)` is removed.
14. **Docs and folder id check.** docs/architecture.md notes the concurrent-duplicate behaviour. The
    validator rejects a set folder whose id is not `CatalogFolderID.make`.

## Revision 2 (final plan review, 2026-11-29)

1. **Recall card skipped (MEDIUM).** Confirmed: `allWords` is a `@Query` (FlashcardsView.swift:27)
   and lags behind `CatalogWordStore`'s separate-context save.
   - Queue items now resolve through `modelContext.model(for: id) as? Word` with an `isActive` check
     and the active-workspace check, not through `allWords`.
   - An item is skipped only when that lookup returns nil or an inactive word.
   - Factor the resolve step into a testable `FlashcardQueue.resolveCurrent(using: (PersistentIdentifier)
     -> Word?)` that advances past unresolved items.
   - New `FlashcardQueueTests` case: the only item left is a just-learned `.word(modelID)` and the
     resolver returns the word (`CatalogWordStore` save, then `mainContext.model(for:)`). It is
     shown, not skipped, and the session does not end.
   - New `CatalogWordStoreTests` case: after `add`, `container.mainContext.model(for:
     result.modelID)` returns the active Word.
2. **Set row id (MEDIUM).** Confirmed (FolderPicker.swift:273). The id is `folderOption-set-<raw>`,
   e.g. `folderOption-set-a1.food`, in every picker. The Design spec and E2E 2 are updated.
3. **AC-1 numbers (LOW).** AC-1 is now K = min(goal, available entries): K = 5 for
   `catalogStart`/`sample`, as E2E 1 asserts.
4. **E2E helpers (LOW).** Move `openAccount()` (with its one retry) and `kicker(_:)` from the private
   copies in AccountFlowTests, StudyPlanFlowTests, SyncFlowTests and WorkspaceFlowTests into
   `E2ETestCase`, delete the copies, and use them in CatalogFlowTests (E2E 5 and 6 use `openAccount`;
   E2E 6 checks the step kicker with `kicker("Шаг 4 из 5")`).
5. **Haptic line (LOW).** The haptic is at FlashcardsView.swift:111; the reference is corrected.
6. **User folder rows (LOW).** They stay without a glyph or tile; only set rows get the topic tile.
   The Design spec is updated.
7. **Known limit.** D-D does not match "jeść" against "jeść / zjeść"; this is listed in Risks.

## Revision 3 (user decisions, 2026-11-29)

- **Q1, Q3, Q4, Q6:** the recommendations are accepted and recorded under Decisions; the body is
  unchanged.
- **Q2, set folders are system folders:**
  - D-H, AC-9 and the Design spec are updated: no delete or rename, no swipe or edit controls, and
    the Sets section is hidden in edit mode.
  - `FolderStore.delete` throws for sets, and the Dictionary "Delete folder" button is hidden for
    sets.
  - `CatalogWordStore` revives a tombstoned set folder.
  - Sync ignores remote set tombstones: the local row stays active and is marked dirty so the push
    undeletes the server row, there is no membership cascade, and words are untouched. Tests are
    updated.
- **Q5, auto-only membership:**
  - `FolderPicker(showsSets:)` is used only by the Today and Dictionary filters, and the word-row
    menu lists user folders only.
  - Guards `requireUserFolder` / `setFolderManaged` cover manual `setMembership` and the
    `ScanWordStore` folder paths. `removeFromAllFolders` skips set memberships.
  - Add Word gets no set id as its initial folder.
  - Unit tests and the DESIGN.md notes are updated.
- **Future note:** the "admin-updatable catalog" section is added.
- **New strings (en and ru):** "This folder is managed automatically" / «Эта папка ведётся
  автоматически». The rename error now uses this message too; the earlier "This folder is named after
  its topic" string is dropped.


## Approval

2026-11-29 — approved by user.
