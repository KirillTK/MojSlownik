import SwiftUI

/// "Set up your plan" card on Practice, shown while the active workspace has no plan. The ✕ hides it
/// until the next launch (the caller keeps that state).
struct StudyPlanCard: View {
    let onSetUp: () -> Void
    let onDismiss: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var planTile: CGFloat = 40

    var body: some View {
        let isAX = dynamicTypeSize.isAccessibilitySize
        let body = String(localized: "Choose your time per day, and the app will plan new words for each day.")
        HStack(alignment: .top, spacing: AppSpacing.s) {
            Button(action: onSetUp) {
                let layout = isAX
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
                    : AnyLayout(HStackLayout(alignment: .top, spacing: AppSpacing.s))
                layout {
                    Image(systemName: "target")
                        .font(.title3)
                        .fontWeight(.medium)
                        .foregroundStyle(Color.appInk)
                        .frame(width: planTile, height: planTile)
                        .background(Color.appAccentSoft, in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("Set up your plan")
                            .font(.headline)
                            .foregroundStyle(Color.appInk)
                        Text(body)
                            .font(.subheadline)
                            .foregroundStyle(Color.subtleText)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: AppSpacing.xxs) {
                            Text("Set up")
                            Image(systemName: "chevron.right")
                                .accessibilityHidden(true)
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.appAccentText)
                    }
                    .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(TileButtonStyle())
            .accessibilityElement(children: .combine)
            .accessibilityLabel(String(localized: "Set up your plan. \(body)"))
            .accessibilityHint("Choose the time per day")
            .accessibilityIdentifier("planCardSetUp")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.subtleText)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hide plan card")
            .accessibilityHint("Shows again the next time you open the app")
            .accessibilityIdentifier("planCardDismiss")
        }
        .padding(AppSpacing.m)
        .cardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("planCard")
    }
}
