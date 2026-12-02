import SwiftUI

/// Localized strings of the games that several screens share (never logged, never persisted).
enum GameText {
    static func title(_ kind: GameKind) -> String { String(localized: kind.title) }

    /// "1 240", or "14 moves" for Memory.
    static func scoreText(_ kind: GameKind, _ score: Int) -> String {
        kind == .memory ? String(localized: "\(score) moves") : score.formatted()
    }

    /// Titles of every game as a localized list: "True or false, Timed pairs and Memory".
    static var allTitles: String {
        GameKind.allCases.map { String(localized: $0.title) }.formatted(.list(type: .and))
    }

    /// "True or false · Timed pairs · Memory" (a plain separator, no conjunction).
    static var titlesLine: String {
        GameKind.allCases.map { String(localized: $0.title) }.joined(separator: " · ")
    }

    /// The Today card status line, also its VoiceOver value.
    static func status(_ status: GamesEntryStatus) -> String {
        switch status {
        case .minimum(let have):
            String(localized: "At least \(GameRules.minimumWords) words needed · now \(have)")
        case .noDistinctWords:
            String(localized: "Not enough different words for this game yet")
        case .lastResult(let kind, let score):
            String(localized: "Last result: \(title(kind)) · \(scoreText(kind, score))")
        case .intro:
            String(localized: "Three one-minute games on your words")
        }
    }

    static func mmss(_ seconds: TimeInterval) -> String {
        let whole = Int(max(0, seconds).rounded(.up))
        return "\(whole / 60):" + String(format: "%02d", whole % 60)
    }
}
