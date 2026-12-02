import SwiftUI

/// Memory: a grid of cards to flip; a mismatch stays open for 0.9 s or until the next tap. No timer, no haptic
/// on flips (only on a found pair).
struct MemoryGameView: View {
    let session: GameRoundSession
    let round: MemoryRound

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        Group {
            if dynamicTypeSize >= .xxxLarge {
                let columns = Array(repeating: GridItem(.flexible(), spacing: AppSpacing.s), count: 2)
                ScrollView {
                    LazyVGrid(columns: columns, spacing: AppSpacing.s) {
                        ForEach(round.cards) { card in
                            MemoryCardView(card: card, fills: false) { flip(card.id) }
                        }
                    }
                    .padding(.horizontal, AppSpacing.l)
                    .padding(.top, AppSpacing.xs)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                filledGrid
            }
        }
        .sensoryFeedback(.success, trigger: session.feedbackCount)
        .onChange(of: round.hasOpenMismatch) {
            hideTask?.cancel()
            guard round.hasOpenMismatch else { return }
            hideTask = Task {
                try? await Task.sleep(for: .milliseconds(900))
                if !Task.isCancelled { session.hideMismatch() }
            }
        }
        .onDisappear { hideTask?.cancel() }
    }

    /// 3-column board: cards grow to fill the free height up to a cap; the board is centred in the leftover.
    private var filledGrid: some View {
        let rows = stride(from: 0, to: round.cards.count, by: 3).map { Array(round.cards[$0..<min($0 + 3, round.cards.count)]) }
        return VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: AppSpacing.s) {
                ForEach(rows.indices, id: \.self) { row in
                    HStack(spacing: AppSpacing.s) {
                        ForEach(rows[row]) { card in
                            MemoryCardView(card: card, fills: true) { flip(card.id) }
                        }
                    }
                }
            }
            .frame(maxHeight: (Self.maxCardHeight + AppSpacing.s) * CGFloat(rows.count))
            .layoutPriority(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.l)
        .padding(.top, AppSpacing.xs)
        .padding(.bottom, AppSpacing.m)
    }

    private static let maxCardHeight: CGFloat = 120

    private func flip(_ index: Int) {
        hideTask?.cancel()
        session.flip(index)
    }
}

private struct MemoryCardView: View {
    let card: MemoryRound.Card
    let fills: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var wordSize: CGFloat = 17

    private var isFaceUp: Bool { card.state != .down }

    var body: some View {
        Button(action: action) {
            ZStack {
                face(down: true).opacity(isFaceUp ? 0 : 1)
                face(down: false)
                    .opacity(isFaceUp ? 1 : 0)
                    .rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            }
            .frame(minHeight: 88, maxHeight: fills ? .infinity : nil)
            .rotation3DEffect(.degrees(reduceMotion || !isFaceUp ? 0 : 180), axis: (x: 0, y: 1, z: 0))
            .animation(reduceMotion ? .linear(duration: 0.15) : .snappy(duration: 0.35), value: card.state)
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle())
        .disabled(card.state == .matched)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.state == .down ? Text("Card \(card.id + 1)") : Text(verbatim: card.text))
        .accessibilityValue(value)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("memoryCard-\(card.id)")
    }

    private var value: Text {
        switch card.state {
        case .down: Text("Face down")
        case .up: Text(verbatim: "")
        case .matched: Text("Pair found")
        }
    }

    @ViewBuilder
    private func face(down: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
        if down {
            Image(systemName: "questionmark")
                .font(.title2)
                .fontWeight(.medium)
                .foregroundStyle(Color.appInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.appSecondarySurface, in: shape)
        } else if card.state == .matched {
            HStack(spacing: AppSpacing.xxs) {
                Image(systemName: "checkmark")
                WholeWordText(text: card.text, baseSize: wordSize, color: .appMastery)
            }
            .font(.headline)
            .foregroundStyle(Color.appMastery)
            .padding(AppSpacing.xs)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Only the surface fades, so the mastery text keeps its contrast.
            .background(Color.appMasterySurface.opacity(0.7), in: shape)
        } else {
            WholeWordText(text: card.text, baseSize: wordSize)
                .padding(AppSpacing.xs)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.cardBackground, in: shape)
                .overlay { shape.strokeBorder(Color.appCardEdge, lineWidth: 1) }
        }
    }
}
