import SwiftUI

/// One running round, host-agnostic: pool + config + clock in, `GameResult` out through `onFinish` (exactly
/// once) or `GameAbandon` through `onClose` (only while playing). It owns its session, the scene-phase
/// pause/resume, the xmark close item and the hidden back button, and knows nothing about the picker,
/// `GameStore` or `DailyStudyStore`. The host decides what to do with the result and with a close.
struct GameRoundView: View {
    let kind: GameKind
    private let onClose: (GameAbandon) -> Void
    @State private var session: GameRoundSession
    @Environment(\.scenePhase) private var scenePhase

    init(kind: GameKind, pool: GamePool, config: GameConfig, clock: any GameClock,
         onFinish: @escaping (GameResult) -> Void, onClose: @escaping (GameAbandon) -> Void) {
        self.kind = kind
        self.onClose = onClose
        _session = State(initialValue: GameRoundSession(kind: kind, pool: pool, config: config, clock: clock) { result in
            AccessibilityNotification.Announcement(String(localized: "Round over")).post()
            onFinish(result)
        })
    }

    var body: some View {
        Group {
            if let error = session.setupError {
                GamesEmptyStateView(reason: Self.reason(error))
            } else if let state = session.state {
                content(state)
                    .safeAreaInset(edge: .top, spacing: 0) { GameChrome(session: session, state: state) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground)
        .foregroundStyle(Color.appInk)
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: close) {
                    Image(systemName: "xmark")
                }
                .foregroundStyle(Color.appAccentText)
                .accessibilityLabel("Close")
                .accessibilityIdentifier("gameCloseButton")
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { session.resume() } else { session.pause() }
        }
        .onAppear { session.activate() }
        .onDisappear { session.suspend() }
    }

    @ViewBuilder
    private func content(_ state: GameRoundState) -> some View {
        switch state {
        case .trueFalse(let round): TrueFalseGameView(session: session, round: round)
        case .timedPairs(let round): TimedPairsGameView(session: session, round: round)
        case .memory(let round): MemoryGameView(session: session, round: round)
        }
    }

    private func close() {
        if let abandon = session.abandon() { onClose(abandon) }
    }

    static func reason(_ error: GameSetupError) -> GamesEmptyStateView.Reason {
        switch error {
        case .notEnoughWords(let have, _): .notEnoughWords(have: have)
        case .boardIncomplete: .boardIncomplete
        }
    }
}
