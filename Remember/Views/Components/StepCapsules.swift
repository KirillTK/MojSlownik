import SwiftUI

/// Progress capsules for a multi-step flow: filled up to `step` (1-based) of `total`. Hidden from
/// accessibility; pair it with a text such as "Step 2 of 4".
struct StepCapsules: View {
    let step: Int
    let total: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: AppSpacing.xs) {
            ForEach(1...max(total, 1), id: \.self) { index in
                Capsule()
                    .fill(index <= step ? Color.appAccentStrong : Color.appSecondarySurface)
                    .frame(height: 4)
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.3), value: step)
        .accessibilityHidden(true)
    }
}

#Preview {
    StepCapsules(step: 2, total: 4)
        .padding()
        .background(Color.appBackground)
}
