# TODO: guided learning (tester feedback 2026-11-28)

Tracker for the work from [feedback-roadmap.md](feedback-roadmap.md) (feedback, decisions, phase
details). Tasks are done in separate chats; this file is the shared context. Update it in the same chat
that changes a task's state (tick boxes, add branch/PR/plan links, note new decisions).

**Starting a new chat:** "Read .codex/plans/feedback-todo.md and feedback-roadmap.md, take task <N>."

## Process

- **Small tasks** (Phase 0, Phase 1, content scripts): implement directly, no `/ios-feature-flow`.
  Write unit tests where logic changes, build with zero warnings, run unit tests locally, run
  `/code-review`, open a PR. **Do not run E2E locally**: CI runs the full suite on the PR; watch it.
- **Large tasks** (Phases 2, 3, 4): first design with `/mobile-ios-design` (HTML mockups, then the user
  approves), then `/ios-feature-flow <link to this task + approved design>`. Its plan goes into
  `.codex/plans/<slug>.md` and is linked below.
- Branches `feature/<slug>` / `fix/<slug>` from `main` (after `feature/fsrs-review-log` is merged).
- Every new string: en + ru. Never lose stored words.

Status: `[ ]` todo · `[~]` in progress · `[x]` done.

## Phase 0 — Camera access (small) · branch `feature/camera-access` · [x] merged

- [x] Scan button: `camera.viewfinder` icon + visible "Scan" / «Сканировать» label (44 pt, VoiceOver)
- [x] Home Screen quick action "Scan text" → opens the scanner (unit test for routing; E2E via
      `UITEST_QUICK_ACTION`). Dynamic item: appears after the first launch; skipped while a sheet is open
- [x] Count taps from scan to saved word: scan button → tap a line → tap word chip (saves) → Done =
      4 taps for one word, +1 per extra word. Already minimal; no change
- [x] /code-review (done, fixes applied) → PR → CI green → merged
- Manual: camera/OCR on a device; long-press icon → "Scan text" on a device. PR: #17

## Phase 1 — Narrow languages (small) · branch `feature/narrow-languages` · [x] merged

- [x] Selectable studied languages: pl, en, de. Translation: ru, uk, en. No same-language pairs
      (`Language.studyOrder` / `translationOrder`; en ← en stays disabled in the wizard)
- [x] Sync validation still accepts every existing code; legacy workspaces load and keep their words
      (`Language.all` / `LanguageCodes.supported` unchanged, so no provider mapping is removed)
- [x] Legacy pairs cannot be created anew: the wizard is the only create path (the workspace manager
      opens it too). A soft-deleted legacy pair keeps its languages listed so its words can come back
      (`WorkspaceWizardChoices.studyLanguages` / `translationLanguages(for:)`)
- [x] Unit tests + E2E picker check (CI) → /code-review (done, fixes applied) → PR → CI green → merged
- PR: #18 (base: feature/camera-access)

## Phase 2 — Onboarding wizard and study plan (large) · branch `feature/onboarding-plan` · [x] merged

- [x] Design (`/mobile-ios-design`): wizard sign-in (skippable) → studied → translation → daily load;
      Account "Study plan" (one row "Per day"). Approved 2026-11-28 (direction A):
      [onboarding-plan/mockups.html](onboarding-plan/mockups.html)
- [x] `/ios-feature-flow` plan: [onboarding-plan.md](onboarding-plan.md) (approved 2026-11-28)
- [x] Implementation: `dailyMinutes` on Workspace + migration/RLS/DB test; gate with sign-in step; daily
      new-word goal (not a cap, D9) + backlog rule; Account section. Existing pairs without a stored plan use the 10-minute default (no plan card; user 2026-11-28). Migration applied to Supabase 2026-11-28 (advisors: no new issues)
- [x] PR → CI green → merged. PR: #19

## Phase 3 — Today home screen (large) · branch `feature/today-screen` · [x] merged

- [x] Design: tabs Today · Dictionary (Practice merges into Today), one Start button, progress,
      achievements; Dictionary empty state. Approved 2026-11-29: direction A as drawn (day card, camera
      card under it, modes as a compact list, empty and done states; ✓/✕ badges leave the hero) plus
      floating + and icon-only scan (`text.viewfinder`) on both tabs, always visible. [today-screen/mockups.html](today-screen/mockups.html)
- [x] `/ios-feature-flow` plan: [today-screen.md](today-screen.md) (approved 2026-11-29); final design
      [today-screen/final.html](today-screen/final.html)
- [x] Implementation + E2E (TodayFlowTests on existing fixtures; "no plan" fixture obsolete since Phase 2).
      Build clean, 839 unit tests green, affected E2E classes green locally, reviews done
- [x] PR → CI green → merged. PR: #21

## Phase 4 — Word-set catalog (large) · branch `feature/word-catalog` · [x]

- [x] Design: approved 2026-11-29 ([word-catalog/mockups.html](word-catalog/mockups.html)): new-word
      card A (open intro card inside the Today session: word, translation, example, topic; accent
      "Learn" + text "I already know this" with a 4 s undo banner; "Learn" brings the word back as a recall
      card later in the same session); "I know it" saves the word as learned with a long interval;
      topic folders as a separate "Sets · A1" section in the folder sheet (topic icon, not renamable,
      deletable without deleting words); topic picker in Account › Study plan › "Topics" and as wizard
      step 4 of 5 (between translation and daily load, only for pairs with a catalog, empty = all topics)
- [x] `/ios-feature-flow` plan: [word-catalog.md](word-catalog.md) (approved 2026-11-29)
- [x] Implementation: concept-based bundled catalog (27-concept sample, all pl/de/en × ru/uk/en pairs),
      planner + intro cards + deferred-undo "I know it", `catalogEntryID` / set folders / workspace topics
      (+ migration and DB test), system topic folders (auto-filled, not deletable), topics in Account and
      wizard, `scripts/check-catalog.sh` in CI. Build clean, 918 unit tests green, 40 affected E2E green
      locally, reviews done. Level step + Account row still wait for A2 content
- [x] PR → CI green → merged 2026-11-29. PR: #23
- [x] Migration `20261129120000_word_catalog` applied to Supabase (history version aligned with the
      file); security/performance advisors: nothing new
- [ ] User reviews the sample ru/uk glosses and examples (Resources/Catalog) — moved to the follow-up

## Phase 4b — Catalog sets follow-up (large) · branch `feature/catalog-sets` · [x] merged

- [x] Design: chosen 2026-11-29 ([catalog-sets/mockups.html](catalog-sets/mockups.html)): every topic
      set is always visible ("Sets · A1" in the folder sheet, "3 of 6 in dictionary", empty ones too);
      a set opens its own screen (A: header with progress + "Learn set", all words with text status
      new / learning / known); "Learn set" runs intro cards of that topic, then its due words; a
      Today carousel of set tiles under the plan card (T1: selected topics first, "All ›")
- [x] Plan split: new-word slots of the daily plan are shared 50/50 between catalog entries and the
      user's own never-reviewed words; a side that runs short gives its slots to the other
- [x] `/ios-feature-flow` plan: [catalog-sets.md](catalog-sets.md) (approved 2026-11-29)
- [x] Implementation + E2E: virtual set rows, Set screen + preview, «Наборы» list, Today carousel (list at AX
      sizes), "Learn set" sessions, 50/50 split via `DailyStudyStore.todayPlan`/`sessionPlan`, full-bar fix in
      folder progress. Build clean, 986 unit tests green, 27 affected E2E green locally, reviews done
- [x] PR → CI green → merged. PR: #24

## Content track · branch `feature/catalog-a1-content` (merged, PR #25) · [~]

- [x] Catalog JSON format agreed (concept-based, see decision log 2026-11-29)
- [x] A1 for every pair at once (user 2026-11-30): 391 concepts, pl/de/en terms × ru/uk/en glosses,
      parallel examples; the 27 sample ids kept. Four new topics: basics, time, shopping, leisure
      (WordCategory + icons + en/ru titles, `check-catalog.sh`, migration
      `20261130120000_catalog_topics_more` + DB test). Ranks spread every topic evenly over the order.
      Build clean, unit tests green, catalog/localization/DB checks pass
- [~] A1 translation review (`/catalog-translation-review`, branch `fix/catalog-a1-review`, 2026-12-01):
      all 391 concepts × 6 files read; 0 high, 4 medium + 1 low applied (ru `есть, съесть`,
      `уставший, усталый`; uk `добрий, хороший` + its example, `Ці ліки дуже хороші`). Native-speaker
      pass by the user is still the final gate
- [x] Migration `20261130120000_catalog_topics_more` on Supabase (checked 2026-12-01); advisors: nothing new
- [x] PR → CI green → merged (PR #25)
- [x] A1 review merged (PR #30)
- [x] Polish/English/German A2 (branch `feature/catalog-a2-content`, merged PR #31): 381 concepts, all pairs (pl/de/en × ru/uk/en),
      small-task path. One set per topic: A2 words join the topic's `a1.<topic>` set after the A1 words
      (user 2026-12-01); the level stays in the JSON for a later split. No same-term concepts inside a pair
      (term match would mark the other one met); old A1 ones left: de `sie`, `gut`, `groß`, `morgen`.
      Level step (D7) stays a separate design task
- [~] A2 translation review (`/catalog-translation-review`, branch `fix/catalog-a2-review`, 2026-12-01):
      381 concepts × 5 files read (en is the pivot); 0 high, 6 medium + 1 low applied (ru aspect pairs
      `случаться, случиться`, `пользоваться, воспользоваться`, `изменять, изменить`; uk `користуватися,
      скористатися`, `хочеться пити` + example, `одружений, заміжня`). Open: uk `відбуватися, статися`
      (pair unverified), ru/uk gloss clashes `с`/`з` (since/with), `что`/`що` (that/what). Native-speaker
      pass by the user is still the final gate
- Sources: see roadmap › Content sources.

## Phase 5 — Later

- [ ] App Intent "Scan text" + Control Center / Lock Screen control (iOS 18, `#available`), Action button
- [ ] Placement mini-test for "I don't know my level"
- [ ] More levels/pairs; topic picker after onboarding

## Phase 6 — Word games, Elevate-style (large) · [ ] idea, not started

Short 60–90 s rounds that each train one skill, with score, personal best and rising difficulty
(reference: Elevate). Brainstorm 2026-12-01.

**First batch (chosen 2026-12-01, language-agnostic: any pl/en/de × ru/uk/en pair, current data is enough):**

- [ ] "True / false": a "word — translation" pair, swipe right/left; tempo rises, streak multiplier;
      wrong pairs come from other words' translations
- [ ] "Timed pairs": two columns of 5, a matched pair is replaced by a new one; score for speed,
      penalty for a mistake
- [ ] "Memory": flip cards, find word ↔ translation pairs; calm, no timer

Next steps: `/mobile-ios-design` mockups (entry card «Игры» on Today, the three games, result
screen with score and personal best) → approval → `/ios-feature-flow`. Timed games need an injectable
clock so E2E stays deterministic.

**Games and FSRS (decided 2026-12-01: hybrid, option 3).** (1) a game result grades the card (risk: speed answers and 50 %
guessing make noisy grades); (2) reinforcement only, schedule untouched (score, achievements, "over
plan"); (3) hybrid, recommended: no "Good" from games, but a missed word becomes pending and comes
back in the next Today batch.

**Backlog (other ideas from the brainstorm):**

- Spelling: "Diacritics" (`zolw` → `żółw`, `ż/ź/rz`; Polish-specific); "Build the word" from
  shuffled letters with diacritic decoys
- Listening: "Hear fast" (a game wrapper over Listening, shrinking answer time); "Minimal pairs"
  `sz/ś`, `cz/ć`, `rz/ż`, `ę/en` (curated lists)
- Grammar (needs data the catalog lacks): gender sort ten/ta/to; aspect pairs `robić ↔ zrobić`;
  cloze in a sentence (needs examples)
- For Russian speakers: "False friends" (`uroda` = красота, `dywan` = ковёр…; curated list)
- Meta layer: a daily workout of 3 games picked for weak skills; skill profile (recognition,
  spelling, listening, speed) with weekly growth; personal bests and adaptive difficulty per game;
  hook into Achievements

## Decision log

- 2026-12-01: A2 sets: one set per topic with A1 and A2 mixed (A1 first); levels split in the UI later.
- 2026-12-01: Content track next: A1 review first, then A2 (~400 concepts, all pairs, small-task path).
  Games vs FSRS: hybrid (no "Good" from games; a missed word becomes pending for the next Today batch).
- 2026-12-01: Word games: first batch is True/False, Timed pairs, Memory (all work for every
  language pair); Diacritics is out of the first batch as Polish-only. Games-vs-FSRS still open.

- 2026-11-30: A1 content ships for all pairs in one go; topics grow from 8 to 12 (basics, time,
  shopping, leisure). New ids only, never renamed; Other stays for user words.

- 2026-11-29: Catalog words match across languages: one shared concept list (stable concept id, level,
  topic, order) with per-language terms/examples and per-translation-language glosses; a pair joins
  them by concept id, so pl/de/en learners get the same words in the same order and `catalogEntryID`
  is the concept id. Grammar such as German articles or Polish aspect lives inside the term
  ("der Apfel"), not as extra entries.
- 2026-11-29: Phase 4b: sets show the whole catalog topic, a catalog word becomes a dictionary Word only
  when met ("Learn" / "I already know this"); nothing is copied up front. Supersedes Phase 4's
  "set folder appears with its first word" and "catalog fills only free plan slots" (now 50/50).
- 2026-11-29: Phase 4 design approved (see Phase 4). Reverses D8: the wizard gets a topics step (only
  for pairs with a catalog). Topics still only reorder new words (selected first, then the rest).

- 2026-11-28: soft sign-in; studied pl/en/de; translation ru/uk/en; plan settings per pair; daily load
  5/10/20/30 min → 5/10/20/30 new words; no new words when due > 3× limit; Practice merges into Today;
  large tasks need design approval first; small tasks skip local E2E.
- 2026-11-29: Phase 3 design A approved with floating buttons: Today keeps the camera card under the
  day card, and + / scan float on both tabs. The scan FAB drops its text label (reverses Phase 0's
  visible label; VoiceOver label stays) and uses `text.viewfinder`.
  Ready-made word sets per pair stay Phase 4 + content track.
- 2026-11-28: Phase 2 design A approved; wizard has no level and no topics step (level comes in Phase 4
  with A2 content; catalog topics reuse `WordCategory`). Plan on Workspace = `dailyMinutes` only for now.
- 2026-11-28: D9 daily load is a goal, not a cap: unlimited learning, the plan drives the day's progress
  and future notifications; "Keep going" after the goal.
