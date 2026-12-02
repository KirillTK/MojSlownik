import SwiftUI

/// Timed pairs: two columns of 5 tiles. A match is shown for a moment (the engine has already refilled the
/// slots) and a mismatch flashes; the next tap resolves either at once.
struct TimedPairsGameView: View {
    let session: GameRoundSession
    let round: TimedPairsRound

    private struct Flash {
        enum Kind { case matched, wrong }
        let kind: Kind
        let termSlot: Int
        let translationSlot: Int
        /// The tiles as they were before the match, so the matched pair stays visible during the delay.
        let termTile: TimedPairsRound.Tile
        let translationTile: TimedPairsRound.Tile
    }

    private enum TileState { case idle, selected, matched, wrong }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flash: Flash?
    @State private var flashTask: Task<Void, Never>?
    @State private var shake: CGFloat = 0

    private static let maxTileHeight: CGFloat = 96

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        header("Words")
                        column(.term, fills: false)
                        header("Translations").padding(.top, AppSpacing.s)
                        column(.translation, fills: false)
                    }
                    .padding(AppSpacing.l)
                }
            } else {
                // The tiles grow to fill the free height up to a cap; the board is centred in the leftover.
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    HStack(alignment: .top, spacing: AppSpacing.s) {
                        column(.term, fills: true)
                        column(.translation, fills: true)
                    }
                    .frame(maxHeight: Self.maxTileHeight * 5 + AppSpacing.xs * 4)
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, AppSpacing.l)
                .padding(.top, AppSpacing.xs)
                .padding(.bottom, AppSpacing.m)
            }
        }
        .sensoryFeedback(trigger: session.feedbackCount) { _, _ in
            if case .mismatch = session.feedback { .error } else { .success }
        }
        .onDisappear { flashTask?.cancel() }
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.footnote.weight(.bold))
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(Color.subtleText)
            .accessibilityAddTraits(.isHeader)
    }

    private func column(_ side: GameSide, fills: Bool) -> some View {
        let tiles = side == .term ? round.terms : round.translations
        return VStack(spacing: AppSpacing.xs) {
            ForEach(Array(tiles.indices), id: \.self) { slot in
                let tile = displayedTile(side, slot: slot)
                tileButton(tile, side: side, slot: slot, fills: fills)
                    .id(tile.wordID)
                    .transition(.asymmetric(insertion: reduceMotion ? .opacity
                                                : .move(edge: .trailing).combined(with: .opacity),
                                            removal: .identity))
            }
        }
        .frame(maxHeight: fills ? .infinity : nil)
        .animation(reduceMotion ? .snappy(duration: 0.2) : .snappy(duration: 0.3),
                   value: tiles.map(\.wordID))
    }

    /// The matched pair stays on screen during its flash; every other slot shows the engine's tile.
    private func displayedTile(_ side: GameSide, slot: Int) -> TimedPairsRound.Tile {
        let tiles = side == .term ? round.terms : round.translations
        if let flash, flash.kind == .matched {
            if side == .term, slot == flash.termSlot { return flash.termTile }
            if side == .translation, slot == flash.translationSlot { return flash.translationTile }
        }
        return tiles[slot]
    }

    private func state(_ side: GameSide, slot: Int) -> TileState {
        if let flash {
            let isFlashed = side == .term ? slot == flash.termSlot : slot == flash.translationSlot
            if isFlashed { return flash.kind == .matched ? .matched : .wrong }
        }
        let selected = side == .term ? round.selectedTerm : round.selectedTranslation
        return selected == slot ? .selected : .idle
    }

    private func tileButton(_ tile: TimedPairsRound.Tile, side: GameSide, slot: Int, fills: Bool) -> some View {
        let state = state(side, slot: slot)
        let identifier = side == .term ? "pairsTerm-\(slot)" : "pairsTranslation-\(slot)"
        return Button { tap(side, slot: slot) } label: {
            HStack(spacing: AppSpacing.xxs) {
                switch state {
                case .matched: Image(systemName: "checkmark").accessibilityHidden(true)
                case .wrong: Image(systemName: "xmark").accessibilityHidden(true)
                case .idle, .selected: EmptyView()
                }
                Text(tile.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(foreground(state))
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 52, maxHeight: fills ? .infinity : nil)
            .background(background(state), in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous)
                    .strokeBorder(stroke(state), lineWidth: state == .selected ? 2 : 1)
            }
            .contentShape(Rectangle())
            .modifier(ShakeEffect(progress: state == .wrong ? shake : 0))
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tile.text)
        .accessibilityValue(value(state))
        .accessibilityAddTraits(state == .selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(identifier)
    }

    private func foreground(_ state: TileState) -> Color {
        switch state {
        case .matched: .appMastery
        case .wrong: .appError
        case .idle, .selected: .appInk
        }
    }

    private func background(_ state: TileState) -> Color {
        switch state {
        case .idle: .cardBackground
        case .selected: .appAccentSoft
        case .matched: .appMasterySurface
        case .wrong: .appErrorSurface
        }
    }

    private func stroke(_ state: TileState) -> Color {
        switch state {
        case .selected: .appAccentStrong
        case .idle: .appCardEdge
        case .matched: .appMastery
        case .wrong: .appError
        }
    }

    private func value(_ state: TileState) -> Text {
        switch state {
        case .idle: Text(verbatim: "")
        case .selected: Text("Selected")
        case .matched: Text("Pair found")
        case .wrong: Text("Not a pair")
        }
    }

    private func tap(_ side: GameSide, slot: Int) {
        flashTask?.cancel()
        flash = nil
        guard case .timedPairs(let before) = session.state else { return }
        let counterpart = side == .term ? before.selectedTranslation : before.selectedTerm
        let termSlot = side == .term ? slot : counterpart
        let translationSlot = side == .term ? counterpart : slot
        let oldTerm = termSlot.flatMap { before.terms.indices.contains($0) ? before.terms[$0] : nil }
        let oldTranslation = translationSlot.flatMap {
            before.translations.indices.contains($0) ? before.translations[$0] : nil
        }
        let count = session.feedbackCount
        session.select(side, slot: slot)
        guard session.feedbackCount != count, let termSlot, let translationSlot, let oldTerm, let oldTranslation
        else { return }
        let matched: Bool
        if case .match = session.feedback { matched = true } else { matched = false }
        flash = Flash(kind: matched ? .matched : .wrong, termSlot: termSlot, translationSlot: translationSlot,
                      termTile: oldTerm, translationTile: oldTranslation)
        if matched {
            AccessibilityNotification.Announcement(String(localized: "Pair found")).post()
        } else {
            AccessibilityNotification.Announcement(String(localized: "Not a pair")).post()
            if !reduceMotion {
                shake = 0
                withAnimation(.linear(duration: 0.2)) { shake = 1 }
            }
        }
        let delay: Duration = matched ? .milliseconds(350) : .milliseconds(500)
        flashTask = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { flash = nil }
        }
    }
}

/// A 6 pt horizontal shake over `progress` 0...1 (two swings).
private struct ShakeEffect: GeometryEffect {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 6 * sin(progress * .pi * 4), y: 0))
    }
}
