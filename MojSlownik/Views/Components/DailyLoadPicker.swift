import SwiftUI

/// The daily-load list (5/10/20/30 minutes): one card of rows with a minutes badge, a title, the daily
/// new-word goal and a tone. Used by wizard step 4, the plan sheet and Account › Per day. Callers set
/// the initial selection before the picker first appears, so no haptic fires without a tap.
struct DailyLoadPicker: View {
    let selection: Int?
    let footnote: LocalizedStringKey
    let select: (Int) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var badgeWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .subheadline) private var badgeHeight: CGFloat = 32

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.l) {
            VStack(spacing: 0) {
                ForEach(Array(DailyPlan.minuteOptions.enumerated()), id: \.element) { index, minutes in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.appBorder)
                            .frame(height: 1)
                            .padding(.leading, AppSpacing.m + badgeWidth + AppSpacing.s)
                            .accessibilityHidden(true)
                    }
                    row(minutes)
                }
            }
            .cardStyle(cornerRadius: AppRadius.card)
            infoLine
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func subtitle(_ minutes: Int) -> String {
        let count = String(localized: "\(minutes) new words a day")
        switch DailyPlan.tone(minutes: minutes) {
        case .typical:
            return count
        case .relaxed:
            let tone = String(localized: "relaxed")
            return String(localized: "\(count) · \(tone)")
        case .serious:
            let tone = String(localized: "serious")
            return String(localized: "\(count) · \(tone)")
        case .intensive:
            let tone = String(localized: "intensive")
            return String(localized: "\(count) · \(tone)")
        }
    }

    private func row(_ minutes: Int) -> some View {
        let isSelected = selection == minutes
        let isTypical = minutes == DailyPlan.typicalMinutes
        let title = String(localized: "\(minutes) minutes")
        let detail = subtitle(minutes)
        let typical = String(localized: "typical")
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xs))
            : AnyLayout(HStackLayout(spacing: AppSpacing.s))
        return Button {
            select(minutes)
        } label: {
            HStack(spacing: AppSpacing.s) {
                layout {
                    Text(verbatim: "\(minutes)")
                        .font(.subheadline.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(isSelected ? Color.appOnAccent : Color.appInk)
                        .frame(width: badgeWidth, height: badgeHeight)
                        .background(isSelected ? Color.appAccent : Color.appSecondarySurface,
                                    in: RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: AppSpacing.xs) {
                            Text(title)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.appInk)
                            if isTypical {
                                Text(typical)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color.appInk)
                                    .padding(.horizontal, AppSpacing.xs)
                                    .padding(.vertical, AppSpacing.xxs / 2)
                                    .background(Color.appAccentSoft, in: Capsule())
                            }
                        }
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(Color.subtleText)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: AppSpacing.xs)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.body.bold())
                        .foregroundStyle(Color.appAccentStrong)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, AppSpacing.m)
            .padding(.vertical, AppSpacing.xs)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title + ", " + detail + (isTypical ? ", " + typical : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("dailyLoad-\(minutes)")
    }

    private var infoLine: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppSpacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppSpacing.xs))
        return layout {
            Image(systemName: "info.circle")
                .accessibilityHidden(true)
            Text(footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(Color.subtleText)
    }
}
