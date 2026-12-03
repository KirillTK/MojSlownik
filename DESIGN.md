# DESIGN.md — «Маркер»

## 1. Purpose and how to use it

This file is the single source of truth for the visual design of Mój Słownik: warm paper,
ink type, highlighter yellow used only as a fill. Read it before any UI or visual work.
Plan files in `.codex/plans/` are history; this file is current. Values here equal
`MojSlownik/Theme/Theme.swift` exactly (`ThemeTests` enforces the colour table).
Views use semantic tokens only: no hex, `Color.yellow`, `.white` or `.black` (the only exceptions are
camera-overlay colours in ScannerView and shadow colours of floating elements).

## 2. Colour

| Token | Role | Light | Dark |
|---|---|---|---|
| `appBackground` | page/paper | #FAF8F2 | #141310 |
| `cardBackground` | grouped cards, rating/option buttons | #FFFFFF | #1F1E1A |
| `appInk` | primary text/icons | #1C1B17 | #F4F1E8 |
| `subtleText` | secondary text/metadata | #6B675C | #A8A293 |
| `appBorder` | hairline dividers, card edge | #E7E2D5 | #2E2C26 |
| `appSecondarySurface` | neutral fill: unselected chips, category capsules, inputs, pronounce button | #F0ECE1 | #2A2823 |
| `appAccent` | accent fill only: primary button, Today hero, game result hero, selected chip, unlocked tile, Add FAB, scan-photo selection | #FFD43B | #FFD43B |
| `appOnAccent` | on-accent: text/icons on appAccent | #1C1B17 | #1C1B17 |
| `appAccentText` | accent foreground: accent-coloured text/icons on paper/card | #8A6A00 | #FFD43B |
| `appAccentStrong` | control tint: TabView, progress fill, checkmarks | #1C1B17 | #FFD43B |
| `appAccentSoft` | soft yellow surface: mode-icon tiles, camera/action card tiles, saved scan chips, replay button, language pill | #FFF3BF | #3A3318 |
| `appInverseSurface` | ink surface: CTA inside Today hero, Achievements hero, banner, games entry card, record pill | #1C1B17 | #1C1B17 |
| `appOnInverse` | text on appInverseSurface (appAccent also allowed) | #F4F1E8 | #F4F1E8 |
| `appCardEdge` | 1 pt card edge stroke (not a shadow) | #E7E2D5 | #2E2C26 |
| `appRingTrack` | knowledge ring track (graphic) | #CDC5B0 | #46423A |
| `appInverseEdge` | 1 pt edge of inverse surfaces (hero, banner) | #1C1B17 | #3A372F |
| `appMastery` | Легко / success | #25704C | #8BD3A8 |
| `appMasterySurface` | correct-answer surface | #E3F1E8 | #1C3125 |
| `appError` | errors, Не помню | #B3261E | #FF8A80 |
| `appErrorSurface` | wrong-answer surface | #FCE8E6 | #3B1D1A |
| `appWarning` | warning text | #7C4C17 | #F4C787 |
| `appWarningSurface` | warning surface | #FBEFDB | #43311D |
| `appCaution` | amber, graphics only (Трудно ring arc), never text | #C77700 | #FFA94D |
| `appLearning` | learning bucket (Progress bar, legend dot, folder mini-bar) and knowledge ring tier 2; graphics only, never text | #B8860B | #FFD43B |
| `appSuccess` | alias of `appMastery` (never the brand yellow) | — | — |

Dynamic pairs are defined as `Palette` `UIColor` constants; `Color` statics wrap them.

### Verified contrast (WCAG)

| Pair | Ratio | Use |
|---|---|---|
| ink #1C1B17 on yellow #FFD43B | 12.1 | on-accent text |
| yellow #FFD43B on paper #FAF8F2 | 1.34 | forbidden as text, tint or thin stroke |
| ochre #8A6A00 on paper / white / soft #FFF3BF | 4.77 / 5.07 / 4.54 | accent foreground |
| subtle #6B675C on paper | 5.32 | secondary text |
| dark: yellow on bg / card | 13.0 / 11.7 | dark accent foreground |
| dark: subtle #A8A293 on card | 6.56 | secondary text |
| error #B3261E on white | 6.54 | error text |
| mastery #25704C on paper / masterySurface / secondarySurface | 5.65 / 5.15 / 5.08 | success text |
| amber #C77700 on paper | 3.26 | ring graphic only, never text |
| honey #B8860B on card / paper | 3.25 / 3.06 | learning graphics only, never text |
| dark: honey #FFD43B on card | 11.7 | learning graphics |

Text pairs must reach 4.5:1, graphics 3:1 (ring track and inverse edge 1.5:1), in both appearances.
Ochre on `appSecondarySurface` is below 4.5: icons and large text only.

### Colour usage rules

1. `appAccent` is fill or background only. Never `.foregroundStyle`, `.tint`, an SF Symbol colour or a thin stroke on light surfaces. Single exception: ScannerView's selection stroke over the camera photo.
2. Content on `appAccent` uses `appOnAccent`. Content on `appInverseSurface` uses `appOnInverse` or `appAccent`.
3. Accent-coloured text and icons use `appAccentText`.
4. Controls, progress fills, checkmarks and tab selection use `appAccentStrong`.
5. One accent. At most one `appAccent` primary button per screen state; selected chips and the FAB are selection/floating actions. Content text stays ink.
6. State is never colour-only: ring fill amount, ✓/✕ icons and text, lock glyph and "Получено", `.isSelected` trait and weight.
7. `appCaution` only for the ring arc; `appLearning` graphics only (its light value is 3.06–3.25:1, so never text). The `appRingTrack` "new" segment of the Progress bar is a track-like graphic: the counts beside it are text. Semantic colours keep their meaning everywhere; success is `appMastery`, never the brand yellow.

Forbidden pairs: `appAccent` as text/icon on paper or card; `appInk` or `subtleText` on `appAccent` in dark mode (use `appOnAccent`); `appCaution` or `appLearning` as text.

## 3. Typography

SF Pro, text styles only. Custom sizes use `@ScaledMetric`. No fixed text point sizes.

| Use | Spec |
|---|---|
| Root screen titles | system large title; pushed screens inline; the workspace screens (Сегодня, Словарь) use an inline title (the workspace menu) because the large-title menu shows no chevron on iOS 26. Сегодня adds an in-content heading «Сегодня» (`.largeTitle.weight(.bold)`, `.isHeader`, id `todayTitle`) as its first scroll item |
| Hero number | `@ScaledMetric(relativeTo: .largeTitle)` 40, heavy, `.monospacedDigit()`, `.contentTransition(.numericText())` |
| Hero "из N слов" suffix | `.title3.weight(.semibold)`, opacity 0.75; the caption «за сегодня» below it is `.subheadline`, opacity 0.75 |
| Flashcard word | `@ScaledMetric(relativeTo: .largeTitle)` 38, heavy, centered, wraps |
| Quiz/listening prompt | `.largeTitle.weight(.bold)`, wraps |
| Achievements points | `.largeTitle.weight(.heavy)`, monospaced digits, numericText |
| List word (Polish) | `.title3.weight(.bold)`, wraps |
| List translation / metadata | `.subheadline`, `subtleText` |
| Card/tile title | `.headline` |
| Section header | `.footnote.weight(.bold)`, uppercase, tracking 0.6, `subtleText` |
| Hero kicker | section header, `appOnAccent.opacity(0.75)` |
| Buttons | `.body.weight(.bold)` |
| Chips | `.subheadline.weight(.semibold)`; selected chip `.bold` |
| Counts | `.monospacedDigit()` |

Hierarchy comes from weight and size; metadata uses `subtleText`; no coloured body text.

## 4. Spacing and radii

`AppSpacing` (4-pt grid): xxs 4, xs 8, s 12, m 16, l 20, xl 24, xxl 32.
`AppRadius`: control 12 (icon tiles, inputs, option rows), button 16 (primary buttons, FAB),
card 18 (grouped cards, mode tiles), hero 24 (Today/Achievements hero, prompt cards), flashcard 28.

- Shapes use `RoundedRectangle(style: .continuous)`; chips use `Capsule()`.
- Side margin 20, section gap 20.
- `cardStyle` = `cardBackground` + 1 pt `appCardEdge` stroke, no shadow. Shadows only for floating elements (FAB, banner).
- Open lists (Словарь) keep hairline `appBorder` separators; cards are for groups and hero blocks.
- Touch targets are at least 44x44 pt.
- At accessibility sizes: the hero status and split stack, mode rows and action cards stack the tile above the text, the rating grid becomes one column, WordRow actions go under the word, chip rows scroll horizontally.

## 5. Components

| Component | Spec |
|---|---|
| Primary button | `PrimaryButtonStyle(kind:)`: full width, min height 50, radius button, `.body.bold`. `.accent`: yellow + `appOnAccent`; `.inverse` (inside the yellow hero only): ink + yellow; `.ink` (Apple sign-in): `appInverseSurface` + `appOnInverse` + 1 pt `appInverseEdge`; `.card` (Google sign-in, True/false answer buttons): `cardBackground` + `appInk` + 1 pt `appCardEdge`; `.ink`/`.card` disabled: opacity 0.5. Disabled `.accent`: `appSecondarySurface` + `subtleText`. Pressed: scale 0.97 + opacity 0.9 (opacity only with Reduce Motion) |
| Floating buttons | `FloatingActionButtons` (Views/Components), overlaid bottom trailing on both tabs (Сегодня and Словарь), always visible; spacing `AppSpacing.s`, radius button, floating shadow, trailing `l`, bottom `m`. Add: `fabSize` square (`@ScaledMetric` 56, max 72), yellow + `appOnAccent` `plus`, VoiceOver «Добавить слово». Scan: icon only (no text), `fabSize - 4` square, `cardBackground` with a 1 pt `appCardEdge` stroke, ink `text.viewfinder` (`.title2.medium`), VoiceOver «Сканировать текст». Ids: `scanButton` / `addWordButton` on Словарь, `todayScanButton` / `todayAddWordButton` on Сегодня. Scroll content gets `.floatingActionsBottomMargin()` (applied directly to the scroll view) so the last row clears them |
| Secondary actions | No custom secondary button; text actions are system `Button` with `appAccentText` tint |
| Chip | `chipStyle(isSelected:)`: padding 14, visible capsule min height 36, 44 pt hit frame. Selected yellow + `appOnAccent`, else `appSecondarySurface` + `appInk`. Callers set no colours on the label |
| Progress bar | `MarkerProgressBar(value:track:fill:height:animated:)`: capsule, value clamped 0…1, `.snappy` change (none with Reduce Motion or `animated: false`, used by the game timer), hidden from accessibility; callers supply label/value |
| Card | `cardStyle()` |
| Segmented progress bar | `ProgressSegmentsBar(segments:track:height:spacing:)`: non-zero segments in an `HStack` (spacing 2), width proportional to value, clipped to a capsule over an `appSecondarySurface` track; `.snappy(0.3)` change (none with Reduce Motion), hidden from accessibility; callers supply label/value. Callers always pass the `new` segment (`ProgressSegmentsBar.Segment.knowledge(learned:learning:new:)`, `appRingTrack`): the bar sizes segments against the sum of the visible ones, so learned and learning alone would fill it |
| Progress card | Сегодня, between the camera card and «Другие тренировки»; section header «ПРОГРЕСС», then one `cardStyle()` card (padding `AppSpacing.m`). Segmented bar (12 pt `@ScaledMetric`: learned `appMastery`, learning `appLearning`, new `appRingTrack`), legend of three columns (count `.title2.heavy` monospaced `numericText`, 8 pt dot, `.footnote` `subtleText` label «выучено / учу / новые»; stacks as rows at AX), 1 pt `appBorder` hairlines, forecast row (32 pt `appAccentSoft` tile with ink `calendar`, «Завтра N · за неделю M» `.body`, «Повторения по расписанию» `.footnote`; not interactive) and, when N > 0, a hard-words row (`appWarningSurface` tile with `appWarning` `exclamationmark.triangle`, «Трудные слова», «Забыты 6 раз и больше», trailing N and `chevron.right`; `NavigationLink` with `TileButtonStyle`, min height 44). Bar + legend are one VoiceOver element; hidden when the scope has no words |
| Folder progress row | Сегодня folder sheet only: name `.body`, «выучено 18 из 40» (`.footnote` `subtleText`, monospaced) and a 4 pt `ProgressSegmentsBar` (learned `appMastery`, learning `appLearning`, track = new); section footer explains «Выучено»; `.accessibilityValue` carries the count. The new-word segment (`appRingTrack`) is always passed, so 1 learned word out of 40 no longer fills the bar. The sheet lists user folders (select-as-filter, checkmark, swipe, edit mode), then a «Наборы» section of `CatalogSetRow`s: every set of the pair's catalog is listed, empty ones too (virtual rows, no `WordFolder` is needed), «Other» last, ids `folderOption-set-a1.food`, section id `folderSetsSection`. A set row shows no checkmark and is never a filter: a tap closes the sheet and pushes the Set screen (after dismissal). The set section is hidden while the sheet is in edit mode, shown only by the Today and Dictionary filters and never by the Add Word or scanner pickers or the word folder menu |
| Guided step header | `TodaySessionView`, `.safeAreaInset(edge: .top)` on `appBackground`, outside the stage content so it persists across stages (hidden on the done screen): padding `AppSpacing.l` / `xs`, `VStack(spacing: xs)` of `StepCapsules(step:total:)` and a kicker «Шаг 2 из 4 · Викторина» (`.footnote.bold`, uppercase, tracking 0.6, `subtleText`, Dynamic Type capped at `accessibility2` so the stage name never truncates mid-word); one VoiceOver element with the plain label, id `guidedStepHeader`. Total 4, or 3 without the quiz. Stages: Карточки, Викторина, Написание, На слух. The stage content changes with the flashcard transition (`.move(trailing)` + `.opacity`, removal `.opacity`, `.snappy(0.3)`; `.opacity` only with Reduce Motion), the capsules animate `.snappy(0.3)`, VoiceOver gets an announcement, and the navigation title follows the stage |
| Step capsules | `StepCapsules(step:total:)`: 4 pt capsules in an `HStack(spacing: xs)`, `appAccentStrong` up to the step, else `appSecondarySurface`, `.snappy(0.3)` change (none with Reduce Motion), hidden from accessibility; pair with a text. Used by the language wizard and the guided header |
| Guided done | `TodaySessionView` summary, the flashcards completed layout: `flag.checkered` tile, «Тренировка завершена» (`.title.bold`, `.isHeader`, id `guidedDone`), «Повторено слов: N» (`.title3.medium`), the «Сегодня» card (below), capsules «Викторина: X из Y» (`checklist`, only if the quiz ran), «Написание: X из Y» (`pencil`), «На слух: X из Y» (`ear`) on `cardBackground` + 1 pt `appCardEdge` (`ViewThatFits`, stacked at AX), primary «Назад к «Сегодня»» (id `backToPracticeButton`) |
| Guided done: «Сегодня» card | `cardStyle()`, padding `m`, full width, `VStack(alignment: .leading, spacing: xs)`: kicker «Сегодня» (section-header style, hidden from VoiceOver); `MarkerProgressBar` of the whole workspace's plan (one VoiceOver element, label «Сегодня», value «N из M. Осталось: R», id `guidedDayProgress`); the count «24 из 60 слов» (one concatenated `Text`, `.headline` monospaced, `numericText`, id `guidedDayCount`); the result (id `guidedDayStatus`): `Label` «Дневная цель выполнена» with `checkmark` (`.subheadline.semibold`, `appMastery`) in the session that completes the plan, «+N за эту тренировку» (`.subheadline`, `subtleText`) otherwise when N > 0, «+K сверх плана» (same style) on a full bar when K words were graded after the plan was complete, nothing otherwise. The bar fills from its start value to the end value (`DailyPlan.dayCard`: start is the before fraction, never above the end, so it never drops; a session after the plan shows a full bar) after a 0.3 s delay; with Reduce Motion the final values at once. No ring |
| Hard-word pill | Flashcard face header, after the knowledge ring: `Label` «Трудное слово» with `exclamationmark.triangle`, `.caption.semibold`, `appWarning` on an `appWarningSurface` capsule (padding 8 / 4); hidden from VoiceOver (the card value says «трудное слово») |
| Flashcard word | `WholeWordText`: picks the first of five scales (1.0 … 0.4) at which the longest word fits on one line, so a word is never split mid-word and phrases wrap between words; the smallest scale adds `minimumScaleFactor(0.8)` |
| Today hero | yellow fill, radius hero, content `appOnAccent`, `VStack(spacing: s)`: kicker «План на сегодня» above the big "N из M"; trailing status (`.subheadline`, 0.75): «Осталось: N», or a `Label` «Выполнен» with `checkmark` (`.subheadline.semibold`, full `appOnAccent`) when the plan is done; id `todayStatus`; then the split line (capsules «N повторений» / «K новых», `.footnote.semibold` monospaced on `appOnAccent` 0.12 capsules, a zero count is hidden, stacked at AX, ids `todaySplitReviews` / `todaySplitNew`); progress; inverse CTA. The CTA opens the guided session (flashcards, then quiz, spelling and listening with the same words; hint «Карточки, потом викторина, написание и «На слух» с теми же словами»). No ✓/✕ badges and no answer count. The hero line is the big N plus « из M слов» (plural-correct) with the caption «за сегодня». The numbers are always the whole workspace's plan, whichever folder is selected; a folder only narrows the session: M = the pinned review slots + new slots, at most the load N in total (half each, the spare of a short side goes to the other; `DailyStudyStore.dayStatus`, fixed for the day), reviews + new = M, and only plan slots fill the bar. Off-plan work never moves it: after the plan the hero stays «M из M · Выполнен». M == 0 (nothing due, no new words) shows «Нет повторений» with no caption, status or fill (the empty bar stays as a track only and is still one VoiceOver element «0 из 0», which the E2E checks read); the CTA still follows the next batch. CTA labels, with no count: «Начать» (nothing completed today), «Продолжить», «Учить ещё» (plan done, or the folder's batch is further new words) and «Свободная практика»; one tap serves at most 10 words (`DailyPlan.sessionSize`). A pair with a word catalog shows the plan card on day 1 (no empty variant while catalog entries are available; only the camera card and the Achievements row follow). Empty variant (no words in the workspace and no catalog entries for the pair): kicker, title «Начнём с первых слов» (`.title2.bold`), body (`.subheadline`, 0.75) and the inverse CTA «Сканировать текст» with `text.viewfinder`; no status, split or bar |
| Mode list | Section header «ДРУГИЕ ТРЕНИРОВКИ», one `cardStyle()` with three `NavigationLink` rows (Карточки, Тест, Слушание), min height 48: 32 pt `@ScaledMetric` `appAccentSoft` tile with ink glyph, `.headline` title, `.footnote` `subtleText` subtitle, `chevron.right`; 1 pt `appBorder` hairlines inset `AppSpacing.m + 32 + AppSpacing.s` (none at AX); disabled rows dim only the tile and the title; ids `flashcardsModeRow` / `quizModeRow` / `listeningModeRow` |
| Action card | Camera card «Наведите камеру на текст» (`text.viewfinder`, id `todayCameraCard`) and «Добавить слово вручную» (`plus`, id `todayAddManuallyRow`): one `Button`, `cardStyle()`, padding `AppSpacing.m`, min height 44; 48 pt `@ScaledMetric` `appAccentSoft` tile with an ink `.title2.medium` glyph, `.headline` title, `.subheadline` `subtleText` subtitle, trailing `chevron.right`; the tile stacks above the text at AX; one combined VoiceOver element |
| Achievements entry row | card, 40 pt soft tile with ink `trophy`, points and streak subtitle, "N из M", chevron; id `achievementsRow` |
| List row | line 1: Polish word (`.title3.bold`, at least 160 pt), ring, pronounce; line 2: translation, category capsule, folder menu |
| Knowledge ring | `@ScaledMetric` 22, line width 0.2x size, `appRingTrack` track, arc filled 25/50/75/100 % for tiers 0–3 in error / `appCaution` / `appLearning` / `appMastery`; labels unchanged |
| Achievement tile | unlocked: yellow + `appOnAccent` filled glyph; locked: `appSecondarySurface` + `subtleText` outline glyph + `lock`; radius 0.32x size, default 40 |
| Games entry card | `GamesEntryCard` on Сегодня, right after the camera card, any folder scope, only when the workspace has words: one `Button` (`TileButtonStyle`) and one VoiceOver element (label «Разминка: …», value = the status line, id `todayGamesCard`). `appInverseSurface` + 1 pt `appInverseEdge`, radius hero, padding `m`, no shadow: kicker «РАЗМИНКА · 1 МИНУТА», `.title3.bold` title, one line of game titles «Верно или нет · Пары на время · Память» (`.subheadline.semibold`, `appOnInverse`, wraps as text, hidden from VoiceOver), the status line (last result, intro, «Нужно минимум 6 слов · сейчас N» or «Пока мало разных слов для этой игры»; `appOnInverse` 0.75) and the CTA «Выбрать игру ›» in `appAccent` (allowed on inverse) |
| Game picker card | `GamePickerView` (pushed, inline «Игры»): `NavigationLink` + `TileButtonStyle` + `cardStyle()`, padding `m`, min 44: 48 pt `@ScaledMetric` `appAccentSoft` tile with the game glyph (tile above the text at AX), `.headline` title, `.subheadline` `subtleText` description and a best capsule (`appSecondarySurface`, `trophy` + score, «N ходов» for Memory, or «Ещё не играли»); a game whose board cannot be filled is disabled (0.45 opacity) with «Пока мало разных слов для этой игры». One element: label title, value «Рекорд: …», hint description, id `gameCard-<kind>`. |
| Game chrome | `GameChrome`, `.safeAreaInset(edge: .top)` of a round on `appBackground`, padding `l`/`xs`: the score `.headline` monospaced `numericText` (id `gameScore`), the multiplier pill (`appAccentSoft` capsule, «×3», id `gameMultiplier`) and «Серия N» for True/false, «Пар: N» for Timed pairs, «Найдено N из M» (`gameProgress`) and the move count for Memory; timed games add the time «0:35» (id `gameTimer`) and a 6 pt `MarkerProgressBar(animated: false)`. The round view owns the xmark close item (`gameCloseButton`) and hides the back button |
| True/false card | Flashcard geometry (`cardBackground`, radius flashcard) that fills the free height up to 420 pt, centred above the buttons (leftover space splits above and below; a 260 pt minimum and a scrolling stack at AX): the term in `WholeWordText`, «=» in `subtleText`, the translation `.title2.semibold`. Always two `.card` buttons «Нет»/«Да» (min height 64, ids `trueFalseNoButton`/`trueFalseYesButton`) at the bottom; swipe is an accelerator: the card only moves (offset and ≤12° tilt, no stamp or tint) and answers past 100 pt. There is no per-prompt time limit, only the round timer. After an answer the answered card turns `appMasterySurface` with `checkmark.circle.fill` «Верно» (0.6 s) or `appErrorSurface` with `xmark.circle.fill` «Неверно» and the correct pair (1.5 s); any tap skips to the next prompt and the timer keeps running (Reduce Motion: crossfade). One element (id `trueFalseCard`, value «Верно»/«Неверно» during feedback) with «Да»/«Нет» named actions |
| Pair tile | Timed pairs, a `Button` (min 52, radius control, `.body.semibold`, ids `pairsTerm-N`/`pairsTranslation-N`): idle `cardBackground`; selected `appAccentSoft` + 2 pt `appAccentStrong` + «Выбрано»; matched `appMasterySurface` + `checkmark` (0.35 s); wrong `appErrorSurface` + `xmark` + a 6 pt shake (0.5 s). Tiles grow to fill the free height up to 96 pt each, the board centred vertically (min 52); at AX the columns stack under «Слова»/«Переводы» headers |
| Memory card | A vertically centred 3-column board whose cards grow to fill the free height up to 120 pt (a scrolling `LazyVGrid` of 2 columns from `.xxxLarge`), min 88, radius card: face down `appSecondarySurface` + `questionmark` («Карточка N», «Закрыта»); face up `cardBackground` + `appCardEdge`; matched `appMasterySurface` + `checkmark`, 0.7 opacity, «Пара найдена», disabled. Ids `memoryCard-N` |
| Game result hero | `GameResultView`: `appAccent`, radius hero, kicker with the game title, the score (`@ScaledMetric` 56 heavy; Memory adds the «ходов» suffix), «Прошлый рекорд N» / «Первый результат», the «Рекорд» pill (`appInverseSurface` + `appAccent`, `star.fill`), the decorative chart of the last results (shown from 2 results, 24 pt wide bars), and «Ещё раз» (`PrimaryButtonStyle(kind: .inverse)`). Ids `gameResultCard`, `gameResultScore`, `gameResultPreviousBest`, `gameResultRecord`, `gamePlayAgainButton` |
| Game result cards | `cardStyle()` cards below the hero: stats (3 values, rows at AX, id `gameResultStats`), «Изучили N слов» (plural; ring at tier 3, up to 3 words, «+K к плану дня» / «+K сверх плана» footer, ids `gameResultKnowledge`/`gameResultPlanCredit`) and «На повтор: N» (up to 5 rows, `sun.max`; «Без ошибок в словах» when empty; id `gameResultMissed`), then the «Другая игра» text action (`gameOtherGameButton`) |
| Banner | always `appInverseSurface` in both themes, radius 20, 1 pt `appInverseEdge`, `appOnInverse` text, yellow badge and "+N" pill, shadow black 0.25 r15 y6 |
| Rating buttons | `cardBackground` + `appBorder`, radius control, min height 50; one-line label (title `.body.semibold`), no next-interval caption and no VoiceOver value; only Не помню is red text and Легко a yellow fill; 2x2 grid, one column at AX |
| New-word card | `CatalogIntroCard` inside the flashcard session; its face is `CatalogEntryFace` (also used by the word preview, with a status pill instead of «Новое слово»): flashcard geometry (`cardBackground`, radius flashcard, 1 pt `appCardEdge`, min height 300), not a button and no flip. Pills «Новое слово» (`sparkles`, ink on `appAccentSoft`) and «Еда и напитки» (ink on `appSecondarySurface`), `.caption.bold`, stacked at AX, hidden from VoiceOver; pronounce overlay top trailing; `WholeWordText` term, gloss `.title3.semibold`, part of speech `.footnote` `subtleText`; example block (1 pt `appBorder` hairline, `.body` example, `.subheadline` `subtleText` translation). Below: «Учить» (`PrimaryButtonStyle(.accent)`, the only accent button; id `catalogLearnButton`) and «Я уже знаю это» (text button, `appAccentText`, min 44; id `catalogKnownButton`). One VoiceOver element (label «Новое слово, Еда и напитки: term — gloss, part of speech», example as value), id `catalogIntroCard`; no haptic |
| Undo banner | `UndoBanner`, the Banner look; `.safeAreaInset(edge: .bottom)` of the session, so it never covers the next card; «„term“ — уже знаете» `.subheadline` `appOnInverse` and a trailing «Отменить» (`.subheadline.bold`, `appAccent`, min 44×44; ids `catalogUndoBanner` / `catalogUndoButton`); 4 s (10 s with VoiceOver, announced with «Можно отменить»); a swipe down or the timer dismisses and commits; bottom move + opacity (opacity only with Reduce Motion) |
| Listening feedback | `ListeningPracticeView`, after every answer (regular and guided, all modes): the mastery/error surface (id `listeningFeedback`, one VoiceOver element) shows `term — translation`: wrong «Правильный ответ: sześć — шесть» (plus «Ваш ответ: …» for typed answers), right «Верно!» with «sześć — шесть» under it (`.subheadline`, `appInk`). The translation is domain data (not localized). After the answer the screen scrolls «Дальше» into view (`.smooth(0.25)`, none with Reduce Motion) |
| Topics list | `CatalogTopicList`: one `cardStyle(.card)` card of rows (min 56) with 1 pt `appBorder` hairlines inset `AppSpacing.m + 40 + s` (none at AX): 40 pt `@ScaledMetric` `appAccentSoft` tile (radius control) with the ink topic symbol, `.body.semibold` title, `.footnote` `subtleText` monospaced subtitle, trailing `checkmark` `appAccentStrong` + `.isSelected`; ids `catalogTopic-<stableID>`. Account mode starts with «Все темы» (`square.grid.2x2`, «по частотности», id `catalogTopic-all`) and shows «N из M в словаре»; wizard mode shows «N слов». `.selection` haptic |
| Set row | `CatalogSetRow` (folder sheet, Today at AX sizes) / `CatalogSetRowLabel` (sets list): `HStack(spacing: s)`: 32 pt `@ScaledMetric` `appAccentSoft` tile (radius control) with the ink topic symbol (hidden), the topic title `.body` `appInk` (no «A1 ·» prefix), «3 из 6 в словаре» (`.footnote` `subtleText`, monospaced; also «0 из 5 в словаре»), a 4 pt `ProgressSegmentsBar` with known `appMastery` / learning `appLearning` / not met `appRingTrack` (`CatalogSetSummary.barSegments`), `chevron.right`; min height 44; the tile stacks above the text at AX. One VoiceOver element: label = title, value «3 из 6 в словаре, знаю: 1, учу: 2», hint «Открыть набор»; ids set by the caller |
| Set screen | `CatalogSetView`, pushed, empty inline title. `cardStyle()` header: 36 pt tile + title `.title3.bold` (`.isHeader`, id `catalogSetTitle`) and the subtitle «2 из 3 в словаре · 1 знаю» (`.footnote` `subtleText`; stacked at AX), a 6 pt knowledge bar (one element, id `catalogSetProgress`), then the action: the accent `NavigationLink` «Учить набор» (hint «Сначала новые слова набора, потом повторение»), «Повторить набор · N» when only due words remain (its own hint), or the done line `Label` «В наборе сейчас нечего повторять» with `checkmark.circle` (`.subheadline` `subtleText`, id `catalogSetDoneLine`); ids `catalogSetLearnButton`. Below, «СЛОВА · 3» (section-header style) and one `cardStyle()` card of word rows (min 52, 1 pt `appBorder` hairlines inset `AppSpacing.m`, none at AX): term `.headline` (`appInk` when met, `subtleText` when new), translation `.subheadline` `subtleText`, and a text status pill (`.caption.bold`, padding 8/4): «новое» `subtleText` on `appSecondarySurface`, «учу» `appInk` on `appAccentSoft`, «знаю» `appMastery` with a 1 pt `appMastery` capsule stroke; the pill moves under the text at AX. Each row is one button/element (label «woda, вода», value = status, hint «Показать слово», id `catalogSetWord-<entry id>`) opening the preview. Read-only; no haptics |
| Word preview | `.sheet(item:)` from the Set screen (`.medium`/`.large`, drag indicator, `appBackground`), inline NavigationStack with a trailing «Закрыть» (`appAccentText`, id `catalogWordPreviewClose`). Content: `CatalogEntryFace` (the new-word card face) with the status pill + «Еда и напитки» pills, the stored term and translation for a met word, example, pronounce; no buttons. One element, label «Еда и напитки, знаю: woda — вода, существительное», id `catalogWordPreview` |
| Today sets carousel | Сегодня, after the plan card (day 1 too), whole-workspace scope only and only for a pair with a catalog: header «НАБОРЫ» with a trailing «Все ›» link (`.subheadline.semibold`, `appAccentText`, min 44×44, id `todaySetsAllButton`; stacked under the title at AX) and a horizontal `ScrollView` of an eager `HStack(spacing: s)` of equal-height `SetTile`s bleeding to the screen edge (`contentMargins` `AppSpacing.l`). Tile: width `@ScaledMetric` 128 (max 220), padding `s`, `cardStyle()`, 32 pt tile, title `.headline` (up to 3 lines), «3 из 6» (`.footnote`, monospaced) and a 4 pt knowledge bar; one element (label title, value as the set row, hint «Открыть набор», id `todaySetTile-<raw>`); the push uses `navigationDestination(item:)`. Order: selected topics, started sets, the rest, «Other» always last. At AX sizes the carousel is replaced by one `cardStyle()` card of `CatalogSetRow`s in the same order (same ids) so titles never clip |
| Sets list | `CatalogSetListView`, pushed from «Все ›», inline title «Наборы»: one `cardStyle()` card per level (no level header) of `CatalogSetRowLabel` rows as `NavigationLink`s to the Set screen (hairlines inset `AppSpacing.m + 32 + s`, none at AX; ids `setListRow-<raw>`) |
| Search field | native `.searchable` |
| Pronounce button | 44 pt circle, `appSecondarySurface`, ink `speaker.wave.2` |
| Flip card | one `Button` with two faces; the pronounce button is a sibling overlay |
| Workspace title menu | `.workspaceTitleMenu(words:)`: inline title «🇵🇱 Польский» (flag + studied language; «🇩🇪 Немецкий ← 🇷🇺» when two workspaces study the same language) with the system `toolbarTitleMenu` chevron. Menu: inline `Picker` «Язык» (each option «🇵🇱 Польский ← 🇷🇺» and the word count on a second line of the same `Text`; the system checkmark marks the active one), `Divider`, «Новый язык…» (`plus`), «Управлять языками» (`gearshape`). Switching dismisses sheets built for the previous pair |
| Language wizard | `NavigationStack(path:)` of 4 steps on first launch while signed out (sign-in → studied → translation → daily load; 5 with the topics step); 3 steps when signed in, after a sign-in from step 1, or from «Новый язык…» (a sheet with «Отмена»). Full-screen cover on first launch. `WizardPage`: capsules (4 pt, `appAccentStrong` / `appSecondarySurface`, one per step, hidden from accessibility), section-style kicker «Шаг N из M», `.title.heavy` title, `.subheadline` `subtleText` body, a bottom-inset action on `appBackground`, an optional `info.circle` footnote (stacks at AX). Sign-in step: a 64 pt `appAccentSoft` tile (radius card) with ink `person.crop.circle`, then `SignInButtons`, then «Продолжить без аккаунта» (text button, `appAccentText`, min 44 pt), then `AuthErrorLine`; no yellow button; a successful sign-in hands over to the loading gate. Language steps: one `cardStyle` card of rows (min 56 pt, flag `.title2`, name `.body.semibold`, endonym/status `.footnote` `subtleText`, `checkmark` `appAccentStrong` + `.isSelected`; the studied language is disabled at 0.45 on the translation step); the translation step ends with «Далее» and keeps its info line. Optional step «Темы» (only for a pair with a word catalog, step 4 of 5 / 3 of 4): `CatalogTopicList(.wizard)`, «Далее» (always enabled, id `wizardTopicsNextButton`), footnote «Без выбора — все темы». Last step: `DailyLoadPicker` + the accent «Начать — 🇩🇪 ← 🇷🇺» button. Back is a custom «Назад» toolbar button |
| Sign-in buttons | `SignInButtons` (Views/Components): Apple `PrimaryButtonStyle(kind: .ink)` with `apple.logo`, Google `.card` with `GoogleLogo` at body size; a `ProgressView` replaces the icon while that provider is pending; both disabled while `auth.isBusy`; ids `signIn.apple` / `signIn.google`. Used by the Account sheet and the wizard |
| Auth error line | `AuthErrorLine`: the calm `info.circle` footnote (`subtleText`) showing `auth.errorMessage`, id `accountError`. Used by Account (signed out and signed in) and the wizard |
| Daily load list | `DailyLoadPicker`: one `cardStyle(cornerRadius: AppRadius.card)` card of four rows (5/10/20/30), 1 pt `appBorder` hairlines inset `AppSpacing.m + 40`. Row (min 56): `@ScaledMetric` 40×32 minutes badge (radius control, `.subheadline.heavy` monospaced; selected `appAccent` + `appOnAccent`, else `appSecondarySurface` + `appInk`), «10 минут» `.body.semibold` (row 10 adds a «обычно» capsule, `appInk` on `appAccentSoft`), `.footnote` `subtleText` «N слов в день · спокойно/серьёзно/интенсивно», trailing `checkmark` `appAccentStrong`; one combined element with `.isSelected`, id `dailyLoad-<minutes>`; the badge stacks above the texts at AX. Selection haptic only, callers set the initial value before display. Footnote: the goal is not a limit. Used by wizard step 4, the plan sheet and Account › «В день» |
| Account button | `.accountToolbarButton()` (Views/Components): trailing toolbar `person.crop.circle`, `appAccentText`, VoiceOver «Аккаунт», id `accountButton`; opens the Account sheet. Shown on Сегодня and Словарь |
| Loading gate | `appBackground`, centred `ProgressView` and «Загружаем словарь…» (`.subheadline` `subtleText`), no tab bar; shown while the session is restored or the first pull runs (10 s limit) |
| Languages sheet | `.sheet` + inline «Языки»; leading «Править» (reads «Готово» `.bold` while editing), trailing «Готово» (`appAccentText`, hidden while editing). Inset-grouped `List` on `appBackground`, rows on `cardBackground`: flag `.title2`, «Польский ← Русский» `.body.semibold`, «248 слов · 4 папки» `.footnote` `subtleText` `.monospacedDigit()`, `checkmark` `appAccentStrong` on the active row. Delete through `.onDelete` + `confirmationDialog` (`.deleteDisabled` for the only workspace), reorder through `.onMove`. «Добавить язык» (`plus`, `appAccentText`, min 44 pt) opens the wizard sheet; calm `info.circle` footnote below |
| Input-side control | Same-script pairs only, above the Add Word card: section header «Ввожу на» and a segmented `Picker` («🇺🇦 Украинском» / «🇷🇺 Русском»), plus a calm `info.circle` footnote under the card; remembered per workspace |
| Account sheet | `.sheet` + inline "Аккаунт", "Готово" (`appAccentText`). Signed out: 64 pt `appAccentSoft` tile, `.title3.bold` title, Apple (`PrimaryButtonStyle(kind: .ink)`, `apple.logo`) and Google (`.card`, official multicolour `GoogleLogo` asset at body size, never tinted) buttons, no yellow; failure is the calm `info.circle` footnote; a successful sign-in closes the sheet. Signed in: card with email and provider (`subtleText`), then the sync card, then "Выйти" text button and, below it, the red (`appError`) "Удалить аккаунт" text row (min height 44, id `deleteAccountButton`, signed in only; a `confirmationDialog` «Удалить аккаунт?» with the message that the account and its synced data are deleted from the server permanently, words stay on this iPhone and the app continues without an account; actions «Удалить навсегда» (destructive) / «Отмена»). While the request runs the row shows a `ProgressView` (VoiceOver «Удаляем аккаунт»), sign-in/out and delete are disabled and the sheet cannot be swiped away or closed. After success the sheet stays open signed out with the calm `info.circle` footnote «Аккаунт удалён.» (id `accountDeletedNotice`, announced to VoiceOver); a failure is the calm error line and the row stays enabled for a retry. Sync card (`cardStyle`, `AppSpacing.m` padding, hidden when the build has no sync): "Синхронизация" header (`.subheadline.weight(.semibold)`, `appInk`, one line, scales down to 0.6), a `.footnote` `subtleText` status line («Синхронизировано: сегодня, 12:14», date without year) with a small `ProgressView` while a cycle runs (label «Идёт синхронизация»), and the «Синхронизировать сейчас» text button (`appAccentText`, min height 44, disabled while a cycle runs). A failed cycle and the paused state use the calm `info.circle` footnote (no red; the icon stacks above the text at accessibility sizes). Paused (data linked to another account): explanation plus the «Объединить словари» text button, which opens a `confirmationDialog` «Объединить словари?» (message: both directions, nothing is deleted; actions «Объединить» / «Отмена»); no manual sync while paused. A manual sync announces its result to VoiceOver. Study plan section (both states, when a workspace is active; signed in: between the account card and the sync card, signed out: below the sign-in buttons): header «Учебный план · 🇵🇱 ← 🇷🇺» in section-header style, one `cardStyle()` card with a «В день» `NavigationLink` row (min 44, value «10 мин · 10 слов» (a pair without a stored plan shows the 10-minute default), `chevron.right`, id `studyPlanPerDay`), a 1 pt `appBorder` hairline inset `AppSpacing.m` and, for a pair with a word catalog, a «Темы» row of the same layout (value «Все темы», one or two titles, or «N темы», id `studyPlanTopics`; it pushes the topics screen: lead text and `CatalogTopicList(.account)`, a tap saves immediately) and the calm footnote «План у каждой языковой пары свой.»; the pushed «В день» screen is the daily-load list and a tap saves immediately |

### Patterns

- **Copy:** copy quoted in this file is the Russian localization; the English source strings live in `Localizable.xcstrings`. English uses “…” quotes and Russian «…». Every new string gets both languages in the same change.
- **Recoverable service errors (e.g. auto-translation failed):** a calm `subtleText` `.footnote` line with `info.circle` under the field ("Автоперевод недоступен — впишите перевод вручную"). No red: the user can continue manually. The raw service message goes only into the accessibility label. Red `appError` is reserved for failed saves/destructive problems (system alert via `errorAlert`).
- **Secondary actions on chips/cards (e.g. scan word chips):** tap does the primary action; long press opens a native `.contextMenu` (edit, add/remove, topic submenu). Every context-menu action is also exposed as a named `accessibilityAction`, and the screen hint mentions the long press ("Удерживайте слово, чтобы исправить или выбрать тему").
- **Practice screens** (guided session, flashcards, quiz, listening, hard words, set sessions) hide the tab bar (`.toolbar(.hidden, for: .tabBar)`); bottom actions must clear the home indicator only.
- **Games empty state:** the standard empty state (`gamecontroller`, «Пока мало слов для игр», the minimum and the current count, id `gamesEmptyState`) with «Открыть наборы» (`gamesOpenSetsButton`) only when the pair has a catalog; the same view says «Пока мало разных слов для этой игры» when a game's board cannot be filled.
- **Empty states:** 64 pt `appAccentSoft` tile with an ink outline symbol, `.title3.bold` title, `subtleText` body, optional `appAccentText` text action. Root-screen empty states fill the available height (a `ScrollView` with `containerRelativeFrame(.vertical)`, so they scroll instead of clipping at AX sizes) and stay clear of floating buttons.
- **Today empty (no words and no catalog entries for the pair):** the yellow day card in its empty variant (title «Начнём с первых слов», CTA «Сканировать текст»), then the «Добавить слово вручную» action card and the Achievements row. No folder picker, camera card, progress card or modes.
- **Dictionary empty:** the standard empty state (`character.book.closed`, «Здесь будут ваши слова», text pointing to the camera button, «+» and the Сегодня tab) with the text action «Открыть «Сегодня»» (id `openTodayButton`) that selects the Сегодня tab; both floating buttons stay visible.

## 6. Iconography

SF Symbols only, outline names. Weight `.fontWeight(.medium)` on standalone images; `Label` icons follow
their text style. Sizes come from text styles or `@ScaledMetric`. Default monochrome rendering; palette
only for the scanner's selected-block checkmark. Filled variants are for state only: selected tab,
unlocked achievement glyph (`symbolVariant(.fill)`), answer result and scanner checkmarks.
Mode and achievements icons sit on `appAccentSoft` tiles with an ink glyph.

| Purpose | Symbol |
|---|---|
| Tab Сегодня / Словарь | `sun.max` / `character.book.closed` |
| Add word / Scan text (floating buttons, camera card, empty-state CTA, Home Screen quick action) | `plus` / `text.viewfinder` |
| Scanner: translate all text | `translate` |
| Scan result «Оригинал» label (the scanned text) | `text.viewfinder` |
| Add a word manually (Today row) | `plus` |
| Scan chip add / remove (chip + menu) | `plus.circle` / `minus.circle` |
| Switch camera | `camera.rotate` |
| Recoverable service error hint | `info.circle` |
| Secret achievement | `questionmark` |
| Flashcards empty state | `rectangle.on.rectangle.slash` |
| Folder (none / member) | `folder.badge.plus` / `folder` |
| Remove from folders / delete folder | `folder.badge.minus` |
| Dictate idle / recording / unavailable | `mic` / `waveform` (variableColor unless Reduce Motion) / `mic.slash` |
| Pronounce / replay | `speaker.wave.2` |
| Category | `tag` |
| Flashcards / Quiz / Listening | `rectangle.on.rectangle` / `checklist` / `ear` |
| Achievements / Streak / Locked | `trophy` / `flame` / `lock` |
| Review forecast | `calendar` |
| New-word pill | `sparkles` |
| Catalog topics (outline) | food `fork.knife`, home `house`, travel `airplane`, nature `leaf`, people `person.2`, work `briefcase`, health `cross.case`; All topics / Other: `square.grid.2x2` |
| Hard words (row, pill) | `exclamationmark.triangle` |
| Correct / wrong badges | `checkmark` / `xmark` |
| Games entry / games empty state | `gamecontroller` |
| True/false · Timed pairs · Memory | `arrow.left.arrow.right` · `timer` · `rectangle.grid.3x2` |
| Game best capsule / new-record pill | `trophy` / `star.fill` (state) |
| Memory face-down card | `questionmark` |
| Game close · answer feedback | `xmark` · `checkmark.circle.fill`/`xmark.circle.fill` |
| Set screen done state | `checkmark.circle` |
| Correct / wrong answer state | `checkmark.circle.fill` / `xmark.circle.fill` |
| Session result | `flag.checkered` (perfect: `trophy`) |
| Navigation / menu affordance | `chevron.right` / `chevron.down` |
| Close camera / retry / edit / delete | `xmark` / `arrow.clockwise` / `pencil` / `trash` |
| Account (toolbar on Сегодня and Словарь) / Sign in with Apple | `person.crop.circle` / `apple.logo` |
| Network error / inline error | `wifi.exclamationmark` / `exclamationmark.circle` |
| Manage languages / new language / selected language row | `gearshape` / `plus` / `checkmark` |
| Search empty / camera unavailable / translate selection | `magnifyingglass` / `camera` / `text.magnifyingglass` |

Achievement catalog symbols are outline names (no `.fill`, unique); unlocked badges add `.fill` via `symbolVariant`.

## 7. Motion and haptics

Every animation is 0.2–0.35 s `.snappy`/`.smooth`, never blocks the next action, and has a Reduce Motion branch.

| Where | Animation | Reduce Motion |
|---|---|---|
| Flashcard flip | `.snappy(duration: 0.35)` Y rotation, back face counter-rotated, face visibility switches at the edge-on midpoint | opacity crossfade |
| Next flashcard | move + opacity transition on card id | opacity |
| Counts | `.contentTransition(.numericText())` | none |
| Progress bars, ring trim | `.snappy(duration: 0.3)` | none |
| Done day bar | 0.3 s delay, then `MarkerProgressBar` `.snappy(0.3)` + `numericText` | final value, no animation |
| Primary button press | scale 0.97 | opacity only |
| Answer feedback | opacity + scale 0.98, `.smooth(duration: 0.25)` | opacity |
| Banner | top move + opacity | opacity |
| True/false drag | offset + rotation ≤ 12°, spring back `.snappy(0.3)` | no offset/rotation |
| True/false answer feedback | surface colour change `.linear(0.2)` | `.linear(0.15)` |
| True/false next card, pair replacement | trailing move + opacity `.snappy(0.3)` | opacity |
| Wrong pair flash | 6 pt shake 0.2 s | none (icon + surface stay) |
| Memory flip | flashcard flip `.snappy(0.35)` | opacity crossfade |
| Game result bars | 0.3 s delay, `.snappy(0.3)` grow | final values |
| Round → result | opacity `.smooth(0.25)` | no animation |

No animation under the finger in lists. Feedback and replacement delays (True/false answer feedback, matched/wrong tiles, the Memory mismatch) are cancellable view tasks and never block the next input.

| Event | Haptic (`.sensoryFeedback`) |
|---|---|
| Choosing a category chip / translation alternative | `.selection` |
| Flashcard rating | `.selection` |
| Quiz / listening answer | `.success` / `.error` |
| True/false answer, Timed pairs match / mismatch | `.success` / `.error` |
| Memory pair found (none on a flip or a mismatch) | `.success` |
| Word saved (single source: `WordSavedHaptic`, mounted once at the root; the active workspace's word count, not on a workspace switch) | light impact |
| Achievement banner (in `AchievementTracker`, mounted once) | light impact |

No haptics on scroll, flip, navigation or generic taps.

## 8. Accessibility checklist

- Dynamic Type up to AX5 without clipping; long words wrap.
- VoiceOver: localized labels (en/ru), decorative images hidden, grouped rows combined, custom controls with `.isButton`/`.isSelected` traits and named actions.
- Light and dark both designed; Increase Contrast keeps pairs readable.
- No colour-only state; touch targets at least 44 pt; reveal and answer actions are buttons, not tap gestures.
- Reduce Motion branch for every animation.

## 9. Competitors: borrow and do not copy

Borrow: one clear daily goal and next action (Lingvist), one large word per card (Vocabulary), short sessions with haptics (Drops),
visible word strength via ring (Busuu), friendly headings and bottom sheets (Promova).
Do not copy their palettes, illustrations, mascots, upsell screens, streak pressure or layouts one-to-one.

## 10. Change procedure

1. Change `Theme.swift`, this file and `ThemeTests` in the same diff.
2. New visual decisions go to the user via an HTML mockup and approval before code.
3. Finish with the review rubric in `.claude/skills/mobile-ios-design/SKILL.md` (§10).
