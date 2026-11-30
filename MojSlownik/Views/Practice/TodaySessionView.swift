import SwiftUI
import SwiftData

/// The guided Today session: flashcards, then a quiz, spelling and listening with the words just
/// graded, as one workout under a persistent step header. Reinforcement answers never change a
/// word or today's plan (`PracticeRun`); stage rules live in `GuidedSession`.
struct TodaySessionView: View {
    let folderID: UUID?
    let session: FlashcardSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(WorkspaceStore.self) private var workspaces
    @Query private var storedAllWords: [Word]
    @Query private var storedMemberships: [FolderMembership]
    private var memberships: MembershipIndex { MembershipIndex(storedMemberships) }
    private var scopeWords: [Word] {
        FolderStore.words(WorkspaceScope.words(storedAllWords, workspaceID: workspaces.activeID),
                          in: folderID, memberships: memberships)
    }

    @State private var stage: GuidedSession.Stage = .cards
    @State private var results: [GuidedSession.CardResult] = []
    @State private var reinforcement: [PersistentIdentifier] = []
    @State private var remaining: [GuidedSession.Stage] = []
    @State private var quizAvailable = false
    @State private var quizScore: (correct: Int, total: Int)?
    @State private var typingScore: (correct: Int, total: Int)?
    @State private var listeningScore: (correct: Int, total: Int)?
    @AccessibilityFocusState private var doneTitleFocused: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var completedIconSize: CGFloat = 40

    var body: some View {
        ZStack {
            stageContent
                .id(stage)
                .transition(reduceMotion
                            ? .opacity
                            : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                          removal: .opacity))
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.appBackground)
            .safeAreaInset(edge: .top, spacing: 0) {
                if stage != .done { stepHeader }
            }
            .onAppear {
                if results.isEmpty {
                    quizAvailable = GuidedSession.estimatedQuizAvailable(scopeWordCount: scopeWords.count,
                                                                         plannedIntros: 0)
                }
            }
    }

    @ViewBuilder
    private var stageContent: some View {
        switch stage {
        case .cards:
            FlashcardsView(folderID: folderID, session: session,
                           onStart: { intros in
                               quizAvailable = GuidedSession.estimatedQuizAvailable(
                                   scopeWordCount: scopeWords.count, plannedIntros: intros)
                           },
                           onFinish: finishCards)
        case .quiz:
            QuizView(folderID: folderID,
                     run: PracticeRun(wordIDs: reinforcement, format: .audio) { correct, total in
                         quizScore = (correct, total)
                         advance()
                     })
        case .typing:
            ListeningPracticeView(folderID: folderID,
                                  run: PracticeRun(wordIDs: reinforcement, format: .typing) { correct, total in
                                      typingScore = (correct, total)
                                      advance()
                                  })
        case .listening:
            ListeningPracticeView(folderID: folderID,
                                  run: PracticeRun(wordIDs: reinforcement, format: .audio) { correct, total in
                                      listeningScore = (correct, total)
                                      advance()
                                  })
        case .done:
            doneView
        }
    }

    // MARK: Stages

    private func finishCards(_ cardResults: [GuidedSession.CardResult]) {
        results = cardResults
        reinforcement = GuidedSession.reinforcementWords(cardResults)
        let pool = GuidedSession.quizPoolCount(scopeWordIDs: scopeWords.map(\.persistentModelID),
                                               gradedIDs: cardResults.map(\.wordID))
        quizAvailable = GuidedSession.isQuizAvailable(poolCount: pool)
        remaining = GuidedSession.stagesAfterCards(wordCount: reinforcement.count, quizAvailable: quizAvailable)
        advance()
    }

    private func advance() {
        guard !remaining.isEmpty else { return }
        let next = remaining.removeFirst()
        if reduceMotion {
            stage = next
        } else {
            withAnimation(.snappy(duration: 0.3)) { stage = next }
        }
        if next == .done {
            doneTitleFocused = true
        } else {
            AccessibilityNotification.Announcement(headerText(for: next)).post()
        }
    }

    // MARK: Header

    private func stageName(_ stage: GuidedSession.Stage) -> String {
        switch stage {
        case .cards, .done: String(localized: "Flashcards")
        case .quiz: String(localized: "Quiz")
        case .typing: String(localized: "Spelling")
        case .listening: String(localized: "Listening")
        }
    }

    private func headerText(for stage: GuidedSession.Stage) -> String {
        let steps = GuidedSession.steps(quizAvailable: quizAvailable)
        let number = (steps.firstIndex(of: stage) ?? 0) + 1
        let total = steps.count
        return "\(String(localized: "Step \(number) of \(total)")) · \(stageName(stage))"
    }

    private var stepHeader: some View {
        let steps = GuidedSession.steps(quizAvailable: quizAvailable)
        let number = (steps.firstIndex(of: stage) ?? 0) + 1
        let text = headerText(for: stage)
        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            StepCapsules(step: number, total: steps.count)
            Text(verbatim: text)
                .font(.footnote.weight(.bold))
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(Color.subtleText)
                .fixedSize(horizontal: false, vertical: true)
                // An uppercase, tracked stage name wider than the line truncates mid-word at the largest
                // sizes; VoiceOver reads the full label from the header element.
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, AppSpacing.l)
        .padding(.vertical, AppSpacing.xs)
        .background(Color.appBackground)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(text)
        .accessibilityIdentifier("guidedStepHeader")
    }

    // MARK: Done

    private var wordsReviewed: Int {
        var distinct: [PersistentIdentifier] = []
        for result in results where !distinct.contains(result.wordID) { distinct.append(result.wordID) }
        return distinct.count
    }

    private var doneView: some View {
        ScrollView {
            VStack(spacing: AppSpacing.l) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: completedIconSize))
                    .fontWeight(.medium)
                    .foregroundStyle(Color.appInk)
                    .padding(AppSpacing.m)
                    .background(Color.appAccentSoft,
                                in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
                    .accessibilityHidden(true)
                Text("Practice complete")
                    .font(.title.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($doneTitleFocused)
                    .accessibilityIdentifier("guidedDone")
                Text("Words reviewed: \(wordsReviewed)")
                    .font(.title3.weight(.medium))
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.s) { scoreCapsules }
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(spacing: AppSpacing.s) { scoreCapsules }
                }
                Button { dismiss() } label: { Text("Back to Today") }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("backToPracticeButton")
                    .padding(.top, AppSpacing.xs)
            }
            .padding(AppSpacing.xl)
        }
        .foregroundStyle(Color.appInk)
        .tint(Color.appAccentText)
        .navigationTitle("Practice complete")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var scoreCapsules: some View {
        if let quizScore, quizScore.total > 0 {
            scoreCapsule(Text("Quiz: \(quizScore.correct) of \(quizScore.total)"), icon: "checklist")
        }
        if let typingScore, typingScore.total > 0 {
            scoreCapsule(Text("Spelling: \(typingScore.correct) of \(typingScore.total)"), icon: "pencil")
        }
        if let listeningScore, listeningScore.total > 0 {
            scoreCapsule(Text("Listening: \(listeningScore.correct) of \(listeningScore.total)"), icon: "ear")
        }
    }

    private func scoreCapsule(_ text: Text, icon: String) -> some View {
        Label { text } icon: { Image(systemName: icon) }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.subtleText)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.cardBackground, in: Capsule())
            .overlay { Capsule().strokeBorder(Color.appCardEdge, lineWidth: 1) }
            .fixedSize(horizontal: false, vertical: true)
    }
}
