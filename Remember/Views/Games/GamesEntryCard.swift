import SwiftUI

/// The dark warm-up card on Today: one Button and one VoiceOver element whose value is the status line.
struct GamesEntryCard: View {
    let status: GamesEntryStatus
    let action: () -> Void

    var body: some View {
        let secondary = Color.appOnInverse.opacity(0.75)
        Button(action: action) {
            VStack(alignment: .leading, spacing: AppSpacing.s) {
                Text("Warm-up · 1 minute")
                    .font(.footnote.weight(.bold))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(secondary)
                Text("Test your speed on your own words")
                    .font(.title3.bold())
                    .foregroundStyle(Color.appOnInverse)
                    .fixedSize(horizontal: false, vertical: true)
                Text(GameText.titlesLine)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.appOnInverse)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                Text(GameText.status(status))
                    .font(.subheadline)
                    .foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: AppSpacing.xxs) {
                    Text("Choose a game")
                    Image(systemName: "chevron.right")
                }
                .font(.body.weight(.bold))
                .foregroundStyle(Color.appAccent)
                .frame(minHeight: 44, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .padding(AppSpacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.appInverseSurface,
                        in: RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
                    .strokeBorder(Color.appInverseEdge, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(TileButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Warm-up: \(GameText.allTitles)"))
        .accessibilityValue(GameText.status(status))
        .accessibilityHint(Text("Opens the list of games"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("todayGamesCard")
    }
}
