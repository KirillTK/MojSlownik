import SwiftUI

/// Calm, recoverable-state note (DESIGN.md): an icon plus text, never red. `.info` is a quiet footnote;
/// `.warning` sits on the warning surface. The icon stacks above the text at accessibility sizes.
struct CalmNote: View {
    enum Style { case info, warning }

    let text: String
    var style: Style = .info
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var systemImage: String { style == .info ? "info.circle" : "exclamationmark.triangle" }

    var body: some View {
        content
            .font(.footnote)
            .foregroundStyle(style == .info ? Color.subtleText : Color.appWarning)
            .fixedSize(horizontal: false, vertical: true)
            .padding(style == .warning ? AppSpacing.s : 0)
            .frame(maxWidth: style == .warning ? .infinity : nil, alignment: .leading)
            .background {
                if style == .warning {
                    RoundedRectangle(cornerRadius: AppRadius.control, style: .continuous).fill(Color.appWarningSurface)
                }
            }
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Image(systemName: systemImage)
                Text(text)
            }
        } else {
            Label(text, systemImage: systemImage)
        }
    }
}
