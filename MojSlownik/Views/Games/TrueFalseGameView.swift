import SwiftUI

/// True/false: the card shows "term = translation". The two buttons are always there; swiping is an
/// accelerator. After an answer the answered card turns green (a short "Correct") or red with the correct pair;
/// any tap skips to the next prompt, and the round timer keeps running meanwhile.
struct TrueFalseGameView: View {
    let session: GameRoundSession
    let round: TrueFalseRound

    private struct Feedback {
        let isCorrect: Bool
        /// The prompt that was answered (the engine has already moved on).
        let prompt: TrueFalseRound.Prompt
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize: CGFloat = 38
    @State private var feedback: Feedback?
    @State private var feedbackTask: Task<Void, Never>?
    @State private var drag: CGFloat = 0

    private static let answerThreshold: CGFloat = 100
    private static let correctDuration: Duration = .milliseconds(600)
    private static let wrongDuration: Duration = .milliseconds(1500)
    private static let maxCardHeight: CGFloat = 420

    private var shownPrompt: TrueFalseRound.Prompt? { feedback?.prompt ?? round.prompt }
    /// Identity of the card on screen: the answered card keeps it while its feedback shows.
    private var cardKey: Int { round.answers - (feedback == nil ? 0 : 1) }

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        Group {
            if isAX {
                ScrollView {
                    VStack(spacing: AppSpacing.s) {
                        cardArea(fills: false)
                        hint
                        buttons(isAX: true)
                    }
                    .padding(.horizontal, AppSpacing.l)
                    .padding(.top, AppSpacing.xs)
                    .padding(.bottom, AppSpacing.m)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                // The card fills the free height up to a cap and is centred in it; the buttons sit in the thumb zone.
                VStack(spacing: AppSpacing.s) {
                    Spacer(minLength: 0)
                    cardArea(fills: true)
                        .frame(maxHeight: Self.maxCardHeight)
                        .layoutPriority(1)
                    Spacer(minLength: 0)
                    hint
                    buttons(isAX: false)
                }
                .padding(.horizontal, AppSpacing.l)
                .padding(.top, AppSpacing.xs)
                .padding(.bottom, AppSpacing.m)
            }
        }
        .overlay {
            if feedback != nil {
                // Any tap on the card, the buttons or the background skips to the next prompt.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: skipFeedback)
                    .accessibilityHidden(true)
            }
        }
        .sensoryFeedback(trigger: session.feedbackCount) { _, _ in
            if case .correct = session.feedback { .success } else { .error }
        }
        .onDisappear { feedbackTask?.cancel() }
    }

    private var hint: some View {
        Text("Swipe ← no · → yes")
            .font(.footnote)
            .foregroundStyle(Color.subtleText)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func cardArea(fills: Bool) -> some View {
        if let prompt = shownPrompt {
            card(prompt, fills: fills)
                .id(cardKey)
                .transition(.asymmetric(insertion: reduceMotion ? .opacity
                                            : .move(edge: .trailing).combined(with: .opacity),
                                        removal: .identity))
                .animation(reduceMotion ? .linear(duration: 0.15) : .snappy(duration: 0.3), value: cardKey)
        }
    }

    private func card(_ prompt: TrueFalseRound.Prompt, fills: Bool) -> some View {
        // A wrong answer shows the correct pair; a right one confirms the pair as shown.
        let translation = feedback?.isCorrect == false ? prompt.word.translation : prompt.shownTranslation
        return VStack(spacing: AppSpacing.s) {
            if let feedback {
                feedbackLabel(isCorrect: feedback.isCorrect)
            }
            WholeWordText(text: prompt.word.term, baseSize: wordSize)
            Text(verbatim: "=")
                .font(.title2)
                .foregroundStyle(Color.subtleText)
            Text(translation)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, minHeight: fills ? 200 : 260, maxHeight: fills ? .infinity : nil)
        .background(surface, in: RoundedRectangle(cornerRadius: AppRadius.flashcard, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: AppRadius.flashcard, style: .continuous)
                .strokeBorder(Color.appCardEdge, lineWidth: 1)
        }
        .animation(.linear(duration: reduceMotion ? 0.15 : 0.2), value: feedback?.isCorrect)
        // A half swipe only moves the card: no stamp, no tint until the answer is committed.
        .offset(x: reduceMotion ? 0 : drag)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(max(-12, min(12, drag / 20)))))
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    // Horizontal-dominant only, so vertical pans keep scrolling at large text sizes.
                    guard feedback == nil, abs(value.translation.width) > abs(value.translation.height) else { return }
                    drag = value.translation.width
                }
                .onEnded { value in
                    guard feedback == nil, abs(value.translation.width) > abs(value.translation.height) else {
                        if drag != 0 { withAnimation(.snappy(duration: 0.3)) { drag = 0 } }
                        return
                    }
                    if abs(value.translation.width) > Self.answerThreshold {
                        answer(value.translation.width > 0)
                    } else {
                        withAnimation(.snappy(duration: 0.3)) { drag = 0 }
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(prompt.word.term) = \(translation)"))
        .accessibilityValue(feedbackValue)
        .accessibilityHint(Text("Is this the right translation?"))
        .accessibilityAction(named: Text("Yes")) { answer(true) }
        .accessibilityAction(named: Text("No")) { answer(false) }
        .accessibilityIdentifier("trueFalseCard")
    }

    private var surface: Color {
        guard let feedback else { return .cardBackground }
        return feedback.isCorrect ? .appMasterySurface : .appErrorSurface
    }

    private var feedbackValue: Text {
        guard let feedback else { return Text(verbatim: "") }
        return feedback.isCorrect ? Text("Correct") : Text("Wrong")
    }

    @ViewBuilder
    private func feedbackLabel(isCorrect: Bool) -> some View {
        if isCorrect {
            Label("Correct", systemImage: "checkmark.circle.fill")
                .font(.headline.weight(.heavy))
                .foregroundStyle(Color.appMastery)
        } else {
            Label("Wrong", systemImage: "xmark.circle.fill")
                .font(.headline.weight(.heavy))
                .foregroundStyle(Color.appError)
        }
    }

    private func buttons(isAX: Bool) -> some View {
        let layout = isAX
            ? AnyLayout(VStackLayout(spacing: AppSpacing.s))
            : AnyLayout(HStackLayout(spacing: AppSpacing.s))
        return layout {
            answerButton(yes: false)
            answerButton(yes: true)
        }
    }

    private func answerButton(yes: Bool) -> some View {
        Button { answer(yes) } label: {
            Group {
                if yes {
                    Label("Yes", systemImage: "checkmark")
                } else {
                    Label("No", systemImage: "xmark")
                }
            }
            .frame(minHeight: 64)
        }
        .buttonStyle(PrimaryButtonStyle(kind: .card))
        .accessibilityIdentifier(yes ? "trueFalseYesButton" : "trueFalseNoButton")
    }

    private func answer(_ yes: Bool) {
        guard feedback == nil, let prompt = round.prompt else { return }
        drag = 0
        let count = session.feedbackCount
        session.answer(yes)
        guard session.feedbackCount != count, !session.isFinished else { return }
        let isCorrect: Bool
        if case .correct = session.feedback { isCorrect = true } else { isCorrect = false }
        feedback = Feedback(isCorrect: isCorrect, prompt: prompt)
        AccessibilityNotification.Announcement(String(localized: isCorrect ? "Correct" : "Wrong")).post()
        feedbackTask?.cancel()
        let duration = isCorrect ? Self.correctDuration : Self.wrongDuration
        feedbackTask = Task {
            try? await Task.sleep(for: duration)
            if !Task.isCancelled { feedback = nil }
        }
    }

    private func skipFeedback() {
        feedbackTask?.cancel()
        feedback = nil
    }
}
