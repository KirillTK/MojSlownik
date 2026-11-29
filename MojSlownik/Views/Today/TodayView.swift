import SwiftUI
import SwiftData

/// The Today tab: the day card with the next action, the camera card, progress, practice modes and achievements.
struct TodayView: View {
    let openScanner: () -> Void

    @Environment(WorkspaceStore.self) private var workspaces
    @Environment(DailyStudyStore.self) private var dailyStudy
    @Environment(AchievementStore.self) private var achievements
    @Environment(FolderLibraryStore.self) private var folders
    @Environment(CatalogStore.self) private var catalog
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var storedAllWords: [Word]
    @Query private var storedMemberships: [FolderMembership]
    private var memberships: MembershipIndex { MembershipIndex(storedMemberships) }
    private var allWords: [Word] { WorkspaceScope.words(storedAllWords, workspaceID: workspaces.activeID) }
    @State private var selectedFolderID: UUID?
    @State private var openedSet: CatalogSetKey?
    @State private var showAddSheet = false
    @State private var refreshDate = Date.now
    @ScaledMetric(relativeTo: .largeTitle) private var heroNumber: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var modeTile: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var achievementTile: CGFloat = 40
    @ScaledMetric(relativeTo: .body) private var setTileWidth: CGFloat = 128

    private var words: [Word] { FolderStore.words(allWords, in: selectedFolderID, memberships: memberships) }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { timeline in
                let now = max(timeline.date, refreshDate)
                // One plan for the hero and the session: the 50/50 quota and the catalog intros
                // (whole workspace only).
                let plan = dailyStudy.todayPlan(
                    goalMinutes: workspaces.active?.goalMinutes, workspaceWords: allWords,
                    includesCatalog: selectedFolderID == nil && workspaces.active != nil,
                    catalogEntries: { limit in
                        workspaces.active.map {
                            catalog.entries(for: $0, storedWords: storedAllWords, excluding: [], limit: limit)
                        } ?? []
                    }, now: now)
                let catalogCount = plan.catalogCount
                let progress = dailyStudy.progress(for: words, plannedNewWords: plan.planned, quota: plan.quota,
                                                   catalogNewWords: catalogCount, now: now)
                let hasExtraNewWords = dailyStudy.offersKeepGoing(
                    for: words, plannedNewWords: plan.planned, quota: plan.quota, catalogNewWords: catalogCount,
                    catalogHasMoreBeyondPlan: selectedFolderID == nil && plan.catalogHasMoreBeyondPlan, now: now)
                let split = dailyStudy.planSplit(for: words, plannedNewWords: plan.planned, quota: plan.quota,
                                                 catalogNewWords: catalogCount, now: now)
                let sets = workspaces.active.map { catalog.setSummaries(for: $0, storedWords: storedAllWords) } ?? []
                let breakdown = StudyProgress.breakdown(words)
                let forecast = StudyProgress.forecast(words, now: now, calendar: .autoupdatingCurrent)
                let hardWordCount = StudyProgress.hardWords(words).count
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.l) {
                        Text("Today")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(Color.appInk)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("todayTitle")
                        if allWords.isEmpty && catalogCount == 0 {
                            emptyDayCard
                            if !sets.isEmpty { setsSection(sets) }
                            TodayActionRow(icon: "plus", title: "Add a word manually",
                                           subtitle: "The translation fills in by itself",
                                           identifier: "todayAddManuallyRow") { showAddSheet = true }
                        } else {
                            // Day 1 with a catalog: the plan card and the camera card only.
                            if !allWords.isEmpty {
                                FolderPicker(selectedFolderID: $selectedFolderID, allowsAll: true, compact: true,
                                             progress: { StudyProgress.breakdown(FolderStore.words(allWords, in: $0, memberships: memberships)) },
                                             sets: sets, openSet: { openedSet = $0 })
                            }
                            todayHero(progress: progress, split: split, keepGoing: hasExtraNewWords,
                                      catalogCount: catalogCount)
                            if selectedFolderID == nil, !sets.isEmpty { setsSection(sets) }
                            TodayActionRow(icon: "text.viewfinder", title: "Point the camera at text",
                                           subtitle: "Sign, menu, book page — words straight into the dictionary",
                                           identifier: "todayCameraCard") { openScanner() }
                            if !allWords.isEmpty {
                                if !words.isEmpty {
                                    StudyProgressCard(breakdown: breakdown, forecast: forecast,
                                                      hardWordCount: hardWordCount, folderID: selectedFolderID)
                                }
                                modeList
                            }
                        }
                        achievementsRow(now: now)
                    }
                    .padding(.horizontal, AppSpacing.l)
                    .padding(.top, AppSpacing.xs)
                }
                .floatingActionsBottomMargin()
            }
            .floatingActionButtons(.today, onScan: openScanner, onAdd: { showAddSheet = true })
            .navigationDestination(item: $openedSet) { CatalogSetView(set: $0) }
            .background(Color.appBackground)
            // The ScrollView sits inside a TimelineView, so the classic tab bar does not track it and
            // would stay transparent over the content; keep the system bar material visible.
            .toolbarBackground(.visible, for: .tabBar)
            .foregroundStyle(Color.appInk)
            .workspaceTitleMenu(words: storedAllWords)
            .accountToolbarButton()
            .sheet(isPresented: $showAddSheet) {
                AddWordView(initialFolderID: userFolderSelection, pair: workspaces.pair,
                            inputSide: workspaces.activeInputSide)
            }
            .onChange(of: workspaces.activeID) {
                selectedFolderID = nil
                openedSet = nil
                showAddSheet = false
            }
            .onAppear { refreshClock() }
            .onChange(of: scenePhase) {
                if scenePhase == .active { refreshClock() }
            }
        }
        .tint(.appAccentText)
    }

    /// The selected folder when it is a user folder; a set folder is never a manual target.
    private var userFolderSelection: UUID? {
        folders.userOptions.contains { $0.id == selectedFolderID } ? selectedFolderID : nil
    }

    private func refreshClock() {
        refreshDate = .now
        dailyStudy.refresh(now: refreshDate)
    }

    // MARK: Today hero

    private func sectionHeader(_ title: LocalizedStringKey, color: Color = .subtleText) -> some View {
        Text(title)
            .font(.footnote.weight(.bold))
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(color)
    }

    private func todayHero(progress: DailyStudyStore.Summary, split: DailyStudyStore.PlanSplit,
                           keepGoing: Bool, catalogCount: Int) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppSpacing.s))
        let secondary = Color.appOnAccent.opacity(0.75)
        return VStack(alignment: .leading, spacing: AppSpacing.s) {
            layout {
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    sectionHeader("Plan for today", color: secondary)
                    heroLine(progress: progress)
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                statusView(progress: progress, secondary: secondary)
            }
            if split.total > 0 {
                splitLine(split)
            }
            MarkerProgressBar(value: progress.fraction, track: Color.appOnAccent.opacity(0.12), fill: .appOnAccent)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Reviewed today")
                .accessibilityValue("\(progress.completed) of \(progress.total). Remaining: \(progress.remaining)")
                .accessibilityIdentifier("todayProgress")
            practiceButton(progress: progress, split: split, keepGoing: keepGoing, catalogCount: catalogCount)
        }
        .foregroundStyle(Color.appOnAccent)
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appAccent, in: RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
        .animation(reduceMotion ? nil : .snappy, value: progress.completed)
    }

    @ViewBuilder
    private func statusView(progress: DailyStudyStore.Summary, secondary: Color) -> some View {
        if progress.remaining > 0 {
            Text("Remaining: \(progress.remaining)")
                .font(.subheadline)
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("todayStatus")
        } else if progress.isDone {
            Label("Completed", systemImage: "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.appOnAccent)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("todayStatus")
        }
    }

    private func splitLine(_ split: DailyStudyStore.PlanSplit) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(spacing: AppSpacing.xs))
        return layout {
            if split.reviews > 0 {
                splitCapsule(Text("\(split.reviews) reviews"), identifier: "todaySplitReviews")
            }
            if split.newWords > 0 {
                splitCapsule(Text("\(split.newWords) new"), identifier: "todaySplitNew")
            }
        }
    }

    private func splitCapsule(_ text: Text, identifier: String) -> some View {
        text
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(Color.appOnAccent)
            .padding(.horizontal, AppSpacing.s)
            .padding(.vertical, AppSpacing.xxs)
            .background(Color.appOnAccent.opacity(0.12), in: Capsule())
            .accessibilityIdentifier(identifier)
    }

    private var emptyDayCard: some View {
        VStack(alignment: .leading, spacing: AppSpacing.s) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                sectionHeader("Plan for today", color: Color.appOnAccent.opacity(0.75))
                Text("Let’s start with the first words")
                    .font(.title2.weight(.bold))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("todayEmptyTitle")
            }
            Text("Scan any text \(workspaces.pair.term.names.adverb) or add a word manually — the words will appear in your plan.")
                .font(.subheadline)
                .foregroundStyle(Color.appOnAccent.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Button { openScanner() } label: {
                Label("Scan text", systemImage: "text.viewfinder")
            }
            .buttonStyle(PrimaryButtonStyle(kind: .inverse))
            .accessibilityIdentifier("todayEmptyScanButton")
        }
        .foregroundStyle(Color.appOnAccent)
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appAccent, in: RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
    }

    private func heroLine(progress: DailyStudyStore.Summary) -> some View {
        Group {
            if progress.total > 0 {
                Text("\(progress.completed)")
                    .font(.system(size: heroNumber, weight: .heavy))
                    .monospacedDigit()
                + Text(" of \(progress.total)")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.appOnAccent.opacity(0.75))
            } else {
                Text("No reviews")
                    .font(.title2.weight(.bold))
            }
        }
        .monospacedDigit()
        .contentTransition(.numericText())
        .fixedSize(horizontal: false, vertical: true)
    }

    private func practiceButton(progress: DailyStudyStore.Summary, split: DailyStudyStore.PlanSplit,
                                keepGoing: Bool, catalogCount: Int) -> some View {
        // Only new words remain and nothing is done yet: "Start" without a count.
        let startsNewWordsOnly = progress.remaining > 0 && progress.completed == 0 && split.reviews == 0
        return NavigationLink {
            FlashcardsView(folderID: selectedFolderID, session: keepGoing ? .keepGoing : .review)
        } label: {
            if startsNewWordsOnly {
                Text("Start")
            } else {
                Text(progress.remaining > 0
                     ? progress.completed == 0 ? "Start review · \(progress.remaining)" : "Continue · \(progress.remaining)"
                     : keepGoing ? "Learn more" : "Free practice")
            }
        }
        .buttonStyle(PrimaryButtonStyle(kind: .inverse))
        .disabled(words.isEmpty && catalogCount == 0)
        .accessibilityHint(progress.remaining > 0 ? "Open flashcards for review"
                           : keepGoing ? "Learn more new words" : "Practice up to ten random words")
        .accessibilityIdentifier("practiceStartButton")
    }

    // MARK: Sets carousel

    /// Header with "All" and the set tiles (a horizontal row), or a card of set rows at accessibility
    /// sizes where tile titles would clip. Order: selected topics, started sets, the rest.
    private func setsSection(_ sets: [CatalogSetSummary]) -> some View {
        let ordered = CatalogSetProgress.carouselOrder(sets, selected: workspaces.active?.catalogTopics ?? [])
        let isAX = dynamicTypeSize.isAccessibilitySize
        let headerLayout = isAX
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppSpacing.s))
        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            headerLayout {
                // The level shows only while every set shares it (the catalog is A1-only for now).
                let levels = Set(ordered.map(\.set.level))
                if levels.count == 1, let level = levels.first {
                    sectionHeader("Sets · \(level.rawValue)")
                } else {
                    sectionHeader("Sets")
                }
                if !isAX { Spacer(minLength: 0) }
                NavigationLink {
                    CatalogSetListView()
                } label: {
                    HStack(spacing: AppSpacing.xxs) {
                        Text("See all")
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.appAccentText)
                    .frame(minWidth: 44, minHeight: 44, alignment: isAX ? .leading : .trailing)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("todaySetsAllButton")
            }
            if isAX {
                VStack(spacing: 0) {
                    ForEach(Array(ordered.enumerated()), id: \.element.id) { offset, summary in
                        if offset > 0 {
                            Rectangle().fill(Color.appBorder).frame(height: 1).accessibilityHidden(true)
                        }
                        CatalogSetRow(summary: summary, identifier: "todaySetTile-\(summary.set.rawValue)") {
                            openedSet = summary.set
                        }
                        .padding(.vertical, AppSpacing.s)
                        .padding(.horizontal, AppSpacing.m)
                    }
                }
                .cardStyle()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppSpacing.s) {
                        ForEach(ordered) { summary in
                            SetTile(summary: summary, width: min(setTileWidth, 220)) { openedSet = summary.set }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .contentMargins(.horizontal, AppSpacing.l, for: .scrollContent)
                .padding(.horizontal, -AppSpacing.l)
            }
        }
    }

    // MARK: Modes

    private var modeList: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            sectionHeader("Other practice")
            VStack(spacing: 0) {
                NavigationLink {
                    FlashcardsView(folderID: selectedFolderID)
                } label: {
                    ModeRow(title: "Flashcards", subtitle: "Recall the translation", icon: "rectangle.on.rectangle")
                }
                .disabled(words.isEmpty)
                .accessibilityIdentifier("flashcardsModeRow")
                modeDivider(isAX: isAX)
                NavigationLink {
                    QuizView(folderID: selectedFolderID)
                } label: {
                    ModeRow(title: "Quiz", subtitle: words.count >= 4 ? "Choose the correct answer" : "At least 4 words needed",
                            icon: "checklist")
                }
                .disabled(words.count < 4)
                .accessibilityIdentifier("quizModeRow")
                modeDivider(isAX: isAX)
                NavigationLink {
                    ListeningPracticeView(folderID: selectedFolderID)
                } label: {
                    ModeRow(title: "Listening", subtitle: "Listen and write \(workspaces.pair.term.names.adverb)", icon: "ear")
                }
                .disabled(words.isEmpty)
                .accessibilityIdentifier("listeningModeRow")
            }
            .buttonStyle(TileButtonStyle())
            .cardStyle()
        }
    }

    private func modeDivider(isAX: Bool) -> some View {
        Rectangle()
            .fill(Color.appBorder)
            .frame(height: 1)
            .padding(.leading, isAX ? 0 : AppSpacing.m + modeTile + AppSpacing.s)
            .accessibilityHidden(true)
    }

    // MARK: Achievements row

    private func achievementsRow(now: Date) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AppSpacing.s))
        return NavigationLink {
            AchievementsView()
        } label: {
            layout {
                Image(systemName: "trophy")
                    .font(.title3)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.appInk)
                    .frame(width: achievementTile, height: achievementTile)
                    .background(Color.appAccentSoft, in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text("Achievements").font(.headline).foregroundStyle(Color.appInk)
                    Text(verbatim: "\(String(localized: "\(achievements.totalPoints) points")) · \(String(localized: "Streak: \(achievements.currentStreak(now: now)) days"))")
                        .font(.subheadline)
                        .foregroundStyle(Color.subtleText)
                }
                if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                HStack(spacing: AppSpacing.xs) {
                    Text("\(achievements.unlockedCount) of \(achievements.catalog.count)")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.subtleText)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.subtleText)
                        .accessibilityHidden(true)
                }
            }
            .padding(AppSpacing.s)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .cardStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("achievementsRow")
    }
}

/// One set in the Today carousel: topic tile, title, "3 of 6" and a knowledge bar. Tiles in a row
/// share the tallest height.
private struct SetTile: View {
    let summary: CatalogSetSummary
    let width: CGFloat
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 32

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Image(systemName: summary.set.topic.catalogSymbol)
                    .font(.body)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.appInk)
                    .frame(width: tile, height: tile)
                    .background(Color.appAccentSoft,
                                in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                    .accessibilityHidden(true)
                Text(verbatim: summary.set.topic.title)
                    .font(.headline)
                    .foregroundStyle(Color.appInk)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .minimumScaleFactor(0.9)
                Text("\(summary.met) of \(summary.total)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Color.subtleText)
                Spacer(minLength: 0)
                ProgressSegmentsBar(segments: summary.barSegments, height: 4)
            }
            .padding(AppSpacing.s)
            .frame(width: width)
            .frame(maxHeight: .infinity, alignment: .top)
            .cardStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.set.topic.title)
        .accessibilityValue(summary.accessibilityValueText)
        .accessibilityHint("Open the set")
        .accessibilityIdentifier("todaySetTile-\(summary.set.rawValue)")
    }
}

/// Camera card and "Add a word manually": one button with a glyph tile, title, subtitle and chevron.
private struct TodayActionRow: View {
    let icon: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let identifier: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 48

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        let layout = isAX
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AppSpacing.s))
        Button(action: action) {
            layout {
                Image(systemName: icon)
                    .font(.title2)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.appInk)
                    .frame(width: tile, height: tile)
                    .background(Color.appAccentSoft, in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(title).font(.headline).foregroundStyle(Color.appInk)
                    Text(subtitle).font(.subheadline).foregroundStyle(Color.subtleText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                if !isAX { Spacer(minLength: 0) }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.subtleText)
                    .accessibilityHidden(true)
            }
            .padding(AppSpacing.m)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .cardStyle()
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}

/// One row of the "Other practice" list. Disabled rows dim only the tile and the title.
private struct ModeRow: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let icon: String
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 32

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        let layout = isAX
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AppSpacing.s))
        layout {
            Image(systemName: icon)
                .font(.body)
                .fontWeight(.medium)
                .foregroundStyle(Color.appInk)
                .frame(width: tile, height: tile)
                .background(Color.appAccentSoft, in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                .opacity(isEnabled ? 1 : 0.45)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.appInk)
                    .opacity(isEnabled ? 1 : 0.45)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.subtleText)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            if !isAX { Spacer(minLength: 0) }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.subtleText)
                .accessibilityHidden(true)
        }
        .padding(.vertical, AppSpacing.s)
        .padding(.horizontal, AppSpacing.m)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    let resources = AppResources.preview
    TodayView(openScanner: {})
        .modelContainer(resources.container)
        .environment(resources.workspaces)
        .environment(resources.folders)
        .environment(resources.vocabulary)
        .environment(resources.catalog)
        .environment(resources.dailyStudy)
        .environment(resources.achievements)
}
