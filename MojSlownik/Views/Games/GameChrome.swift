import SwiftUI

/// The top inset of a round: score, multiplier/streak/pairs/progress and, for timed games, the clock.
struct GameChrome: View {
    let session: GameRoundSession
    let state: GameRoundState

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xxs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppSpacing.s))
            layout { lineOne }
            if session.kind.isTimed, let seconds = session.config.roundSeconds, let remaining = session.remainingSeconds {
                timer(remaining: remaining, total: seconds)
            }
        }
        .padding(.horizontal, AppSpacing.l)
        .padding(.vertical, AppSpacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appBackground)
    }

    @ViewBuilder
    private var lineOne: some View {
        switch state {
        case .trueFalse(let round):
            score(Text("\(round.score) points"), value: round.score)
            Text("×\(round.multiplier)")
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Color.appInk)
                .padding(.horizontal, AppSpacing.xs)
                .padding(.vertical, AppSpacing.xxs)
                .background(Color.appAccentSoft, in: Capsule())
                .contentTransition(.numericText())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Multiplier \(round.multiplier)"))
                .accessibilityIdentifier("gameMultiplier")
            Text("Streak \(round.streak)")
                .font(.footnote)
                .foregroundStyle(Color.subtleText)
        case .timedPairs(let round):
            score(Text("\(round.score) points"), value: round.score)
            Text("Pairs: \(round.matches)")
                .font(.footnote)
                .foregroundStyle(Color.subtleText)
        case .memory(let round):
            score(Text("\(round.moves) moves"), value: round.moves)
            Text("Found \(round.pairsFound) of \(round.cards.count / 2)")
                .font(.footnote)
                .foregroundStyle(Color.subtleText)
                .accessibilityIdentifier("gameProgress")
        }
    }

    private func score(_ text: Text, value: Int) -> some View {
        text
            .font(.headline)
            .monospacedDigit()
            .contentTransition(.numericText())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Score"))
            .accessibilityValue(text)
            .accessibilityIdentifier("gameScore")
    }

    private func timer(remaining: TimeInterval, total: TimeInterval) -> some View {
        let secondsLeft = Int(max(0, remaining).rounded(.up))
        return VStack(alignment: .leading, spacing: AppSpacing.xxs) {
            Text(verbatim: GameText.mmss(remaining))
                .font(.subheadline)
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Time left"))
                .accessibilityValue(Text("\(secondsLeft) seconds"))
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityIdentifier("gameTimer")
            MarkerProgressBar(value: total > 0 ? remaining / total : 0, track: .appSecondarySurface,
                              fill: .appAccentStrong, height: 6, animated: false)
        }
    }
}
