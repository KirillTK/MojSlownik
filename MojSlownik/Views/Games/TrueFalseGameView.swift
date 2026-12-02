import SwiftUI

/// True/false: the card shows «term = translation». The two buttons are always there; swiping is an accelerator.
struct TrueFalseGameView: View {
    let session: GameRoundSession
    let round: TrueFalseRound

    private enum Badge: Equatable { case right, wrong, timeout }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var wordSize: CGFloat = 38
    @State private var badge: Badge?
    @State private var badgeTask: Task<Void, Never>?
    @State private var drag: CGFloat = 0

    private static let stampThreshold: CGFloat = 30
    private static let answerThreshold: CGFloat = 100

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        ScrollView {
            VStack(spacing: AppSpacing.s) {
                if let prompt = round.prompt {
                    card(prompt)
                        .id(round.answers)
                        .transition(.asymmetric(insertion: reduceMotion ? .opacity
                                                    : .move(edge: .trailing).combined(with: .opacity),
                                                removal: .identity))
                }
                Text("Swipe ← no · → yes")
                    .font(.footnote)
                    .foregroundStyle(Color.subtleText)
                    .accessibilityHidden(true)
                let layout = isAX
                    ? AnyLayout(VStackLayout(spacing: AppSpacing.s))
                    : AnyLayout(HStackLayout(spacing: AppSpacing.s))
                layout {
                    answerButton(yes: false)
                    answerButton(yes: true)
                }
            }
            .padding(.horizontal, AppSpacing.l)
            .padding(.top, AppSpacing.xs)
            .animation(reduceMotion ? .snappy(duration: 0.2) : .snappy(duration: 0.3), value: round.answers)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(trigger: session.feedbackCount) { _, _ in
            if case .correct = session.feedback { .success } else { .error }
        }
        .onChange(of: session.feedbackCount) { announce() }
        .onDisappear { badgeTask?.cancel() }
    }

    private func card(_ prompt: TrueFalseRound.Prompt) -> some View {
        let stamp = abs(drag) > Self.stampThreshold ? (drag > 0 ? true : false) : nil
        return ZStack(alignment: .top) {
            VStack(spacing: AppSpacing.s) {
                WholeWordText(text: prompt.word.term, baseSize: wordSize)
                Text(verbatim: "=")
                    .font(.title2)
                    .foregroundStyle(Color.subtleText)
                Text(prompt.shownTranslation)
                    .font(.title2.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(AppSpacing.m)
            .frame(maxWidth: .infinity, minHeight: 260)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: AppRadius.flashcard, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.flashcard, style: .continuous)
                    .strokeBorder(Color.appCardEdge, lineWidth: 1)
            }
            overlayLabel(stamp: stamp)
                .padding(AppSpacing.s)
                .allowsHitTesting(false)
        }
        .offset(x: reduceMotion ? 0 : drag)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(max(-12, min(12, drag / 20)))))
        .gesture(
            DragGesture(minimumDistance: 12)
                .onChanged { value in
                    // Horizontal-dominant only, so vertical pans keep scrolling at large text sizes.
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    drag = value.translation.width
                }
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else {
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
        .accessibilityLabel(Text(verbatim: "\(prompt.word.term) = \(prompt.shownTranslation)"))
        .accessibilityHint(Text("Is this the right translation?"))
        .accessibilityAction(named: Text("Yes")) { answer(true) }
        .accessibilityAction(named: Text("No")) { answer(false) }
        .accessibilityIdentifier("trueFalseCard")
    }

    /// The swipe stamp, or the feedback badge of the last answer; always an icon and text.
    @ViewBuilder
    private func overlayLabel(stamp: Bool?) -> some View {
        if let stamp {
            if stamp {
                Label("Yes", systemImage: "checkmark")
                    .stampStyle(foreground: .appMastery, background: .appMasterySurface)
            } else {
                Label("No", systemImage: "xmark")
                    .stampStyle(foreground: .appError, background: .appErrorSurface)
            }
        } else if let badge {
            switch badge {
            case .right:
                Label("Right", systemImage: "checkmark.circle.fill")
                    .stampStyle(foreground: .appMastery, background: .appMasterySurface)
            case .wrong:
                Label("Wrong", systemImage: "xmark.circle.fill")
                    .stampStyle(foreground: .appError, background: .appErrorSurface)
            case .timeout:
                Label("Time’s up", systemImage: "clock")
                    .stampStyle(foreground: .appError, background: .appErrorSurface)
            }
        }
    }

    private func answerButton(yes: Bool) -> some View {
        Button { answer(yes) } label: {
            if yes {
                Label("Yes", systemImage: "checkmark")
            } else {
                Label("No", systemImage: "xmark")
            }
        }
        .buttonStyle(PrimaryButtonStyle(kind: .card))
        .accessibilityIdentifier(yes ? "trueFalseYesButton" : "trueFalseNoButton")
    }

    private func answer(_ yes: Bool) {
        // A pending badge never blocks the next answer: it is gone before the answer is given.
        badgeTask?.cancel()
        badge = nil
        drag = 0
        session.answer(yes)
    }

    private func announce() {
        let text: String
        switch session.feedback {
        case .correct:
            badge = .right
            text = String(localized: "Right")
        case .timeout:
            badge = .timeout
            text = String(localized: "Time’s up")
        default:
            badge = .wrong
            text = String(localized: "Wrong")
        }
        AccessibilityNotification.Announcement(text).post()
        badgeTask?.cancel()
        badgeTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { badge = nil }
        }
    }
}

private extension View {
    func stampStyle(foreground: Color, background: Color) -> some View {
        self
            .font(.headline.weight(.heavy))
            .textCase(.uppercase)
            .foregroundStyle(foreground)
            .padding(.horizontal, AppSpacing.s)
            .padding(.vertical, AppSpacing.xs)
            .background(background, in: Capsule())
    }
}
