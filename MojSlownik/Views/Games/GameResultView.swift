import SwiftUI

/// The result screen (direction R2): a yellow hero with the score and the last results, then the stats, the knowledge and the
/// missed-word cards, then "Another game".
struct GameResultView: View {
    let result: GameResult
    let finish: GameFinish
    let onPlayAgain: () -> Void
    let onOtherGame: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 56
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 44
    @State private var barsGrown = false

    private var kind: GameKind { result.kind }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.l) {
                hero
                statsCard
                if !finish.greenWords.isEmpty, kind != .memory { knowledgeCard }
                if kind != .memory { missedCard }
                Button(action: onOtherGame) {
                    Text("Another game")
                        .font(.body.bold())
                        .foregroundStyle(Color.appAccentText)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("gameOtherGameButton")
            }
            .padding(AppSpacing.l)
        }
        .background(Color.appBackground)
        .foregroundStyle(Color.appInk)
        .task {
            guard !reduceMotion else {
                barsGrown = true
                return
            }
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(.snappy(duration: 0.3)) { barsGrown = true }
        }
    }

    // MARK: Hero

    private var hero: some View {
        let secondary = Color.appOnAccent.opacity(0.75)
        return VStack(alignment: .leading, spacing: AppSpacing.s) {
            Text(kind.title)
                .font(.footnote.weight(.bold))
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(secondary)
            scoreLine
            if let previous = finish.previousBest {
                Text("Previous best \(GameText.scoreText(kind, previous))")
                    .font(.subheadline)
                    .foregroundStyle(secondary)
                    .accessibilityIdentifier("gameResultPreviousBest")
            } else {
                Text("First result")
                    .font(.subheadline)
                    .foregroundStyle(secondary)
                    .accessibilityIdentifier("gameResultPreviousBest")
            }
            if finish.isNewRecord {
                Label("Record", systemImage: "star.fill")
                    .font(.footnote.bold())
                    .foregroundStyle(Color.appAccent)
                    .padding(.horizontal, AppSpacing.s)
                    .padding(.vertical, AppSpacing.xxs)
                    .background(Color.appInverseSurface, in: Capsule())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("New record"))
                    .accessibilityIdentifier("gameResultRecord")
            }
            chart
            Button(action: onPlayAgain) {
                Text("Play again")
            }
            .buttonStyle(PrimaryButtonStyle(kind: .inverse))
            .accessibilityIdentifier("gamePlayAgainButton")
        }
        .foregroundStyle(Color.appOnAccent)
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.appAccent, in: RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameResultCard")
    }

    @ViewBuilder
    private var scoreLine: some View {
        if kind == .memory {
            (Text(verbatim: result.score.formatted())
                .font(.system(size: scoreSize, weight: .heavy))
                + Text(verbatim: " ")
                + Text(movesSuffix).font(.title3.weight(.semibold)))
                .monospacedDigit()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(result.score) moves"))
                .accessibilityIdentifier("gameResultScore")
        } else {
            Text(verbatim: result.score.formatted())
                .font(.system(size: scoreSize, weight: .heavy))
                .monospacedDigit()
                .contentTransition(.numericText())
                .accessibilityLabel(Text("Score"))
                .accessibilityValue(Text(verbatim: result.score.formatted()))
                .accessibilityIdentifier("gameResultScore")
        }
    }

    /// "moves" without the number: the plural form of the score text minus its digits.
    private var movesSuffix: String {
        String(localized: "\(result.score) moves")
            .replacingOccurrences(of: "\(result.score)", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    /// The last results, oldest first; the current one is the last bar. Decorative.
    @ViewBuilder
    private var chart: some View {
        if GameRecord.showsChart(historyCount: finish.history.count) { barChart }
    }

    private var barChart: some View {
        let scores = finish.history
        let best: Double = {
            if kind == .memory { return Double(scores.min() ?? 1) }
            return Double(max(scores.max() ?? 1, 1))
        }()
        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(scores.indices, id: \.self) { index in
                let score = Double(scores[index])
                let fraction: Double = kind == .memory
                    ? (score > 0 ? best / score : 0)
                    : score / best
                let isCurrent = index == scores.count - 1
                Capsule()
                    .fill(isCurrent ? Color.appOnAccent : Color.appOnAccent.opacity(0.25))
                    .frame(width: 24)
                    .frame(height: max(6, chartHeight * (barsGrown ? min(1, fraction) : 0.15)))
            }
        }
        .frame(maxWidth: .infinity, minHeight: chartHeight, alignment: .bottomLeading)
        .accessibilityHidden(true)
    }

    // MARK: Stats

    private struct Stat: Identifiable {
        let id: Int
        let caption: LocalizedStringKey
        let value: String
        let captionText: String
    }

    private var stats: [Stat] {
        switch result.stats {
        case .trueFalse(let answers, _, _, let maxMultiplier):
            [Stat(id: 0, caption: "Answers", value: answers.formatted(), captionText: String(localized: "Answers")),
             Stat(id: 1, caption: "Accuracy", value: percent(result.stats.accuracyPercent),
                  captionText: String(localized: "Accuracy")),
             Stat(id: 2, caption: "Best multiplier", value: String(localized: "×\(maxMultiplier)"),
                  captionText: String(localized: "Best multiplier"))]
        case .timedPairs(let matches, let mistakes, let average):
            [Stat(id: 0, caption: "Pairs", value: matches.formatted(), captionText: String(localized: "Pairs")),
             Stat(id: 1, caption: "Mistakes", value: mistakes.formatted(), captionText: String(localized: "Mistakes")),
             Stat(id: 2, caption: "Per pair",
                  value: String(localized: "\(average.formatted(.number.precision(.fractionLength(1)))) s"),
                  captionText: String(localized: "Per pair"))]
        case .memory(let moves, let pairs):
            [Stat(id: 0, caption: "Moves", value: moves.formatted(), captionText: String(localized: "Moves")),
             Stat(id: 1, caption: "Pairs", value: pairs.formatted(), captionText: String(localized: "Pairs")),
             Stat(id: 2, caption: "Accuracy", value: percent(result.stats.accuracyPercent),
                  captionText: String(localized: "Accuracy"))]
        }
    }

    private func percent(_ value: Int) -> String { String(localized: "\(value)%") }

    private var statsCard: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: AppSpacing.s))
        return layout {
            ForEach(stats) { stat in
                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                    Text(verbatim: stat.value)
                        .font(.title2.weight(.heavy))
                        .monospacedDigit()
                    Text(stat.caption)
                        .font(.footnote)
                        .foregroundStyle(Color.subtleText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: "\(stat.captionText): \(stat.value)"))
            }
        }
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameResultStats")
    }

    // MARK: Knowledge and misses

    private var knowledgeCard: some View {
        let words = finish.greenWords
        return VStack(alignment: .leading, spacing: AppSpacing.xs) {
            HStack(spacing: AppSpacing.xs) {
                GreenRing()
                Text("Learned \(words.count) words").font(.headline)
            }
            ForEach(Array(words.prefix(3).enumerated()), id: \.offset) { _, word in
                Text(verbatim: "\(word.term) — \(word.translation)").font(.body)
            }
            if words.count > 3 {
                Text("and \(words.count - 3) more").font(.footnote).foregroundStyle(Color.subtleText)
            }
            if let line = planCreditLine {
                Text(line)
                    .font(.subheadline)
                    .foregroundStyle(Color.subtleText)
                    .accessibilityIdentifier("gameResultPlanCredit")
            }
        }
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Learned \(words.count) words"))
        .accessibilityIdentifier("gameResultKnowledge")
    }

    /// "+K to today's plan", "+K beyond the plan", or both; nil when there is no goal or nothing to say.
    private var planCreditLine: String? {
        var parts: [String] = []
        if let credit = finish.planCredit, credit > 0 { parts.append(String(localized: "+\(credit) to today’s plan")) }
        if let beyond = finish.beyondPlan, beyond > 0 { parts.append(String(localized: "+\(beyond) beyond the plan")) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var missedCard: some View {
        let words = finish.missedWords
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            if words.isEmpty {
                Label("No word mistakes", systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.appMastery)
            } else {
                Label("For review: \(words.count)", systemImage: "sun.max")
                    .font(.headline)
                ForEach(Array(words.prefix(5).enumerated()), id: \.offset) { index, word in
                    if index > 0 { Divider().overlay(Color.appBorder) }
                    Text(verbatim: "\(word.term) — \(word.translation)").font(.body)
                        .accessibilityIdentifier("gameResultMissedWord-\(index)")
                }
                if words.count > 5 {
                    Text("and \(words.count - 5) more").font(.footnote).foregroundStyle(Color.subtleText)
                }
            }
        }
        .padding(AppSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameResultMissed")
    }
}

/// The knowledge ring at tier 3 (decorative: the text next to it carries the state).
private struct GreenRing: View {
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 22

    var body: some View {
        let presentation = KnowledgeTierBadge.presentation(for: 3)
        let lineWidth = size * 0.2
        ZStack {
            Circle().stroke(Color.appRingTrack, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: presentation.fillFraction)
                .stroke(presentation.color.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
