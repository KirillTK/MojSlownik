import SwiftUI

/// The "already known" banner of the flashcard session. Same look as `AchievementBanner`: an
/// inverse surface with a hairline edge and the floating shadow.
struct UndoBanner: View {
    let term: String
    let undo: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 20, style: .continuous) }

    var body: some View {
        HStack(spacing: AppSpacing.s) {
            Text("“\(term)” — already known")
                .font(.subheadline)
                .foregroundStyle(Color.appOnInverse)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: undo) {
                Text("Undo")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.appAccent)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("catalogUndoButton")
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.appInverseSurface, in: shape)
        .overlay { shape.strokeBorder(Color.appInverseEdge, lineWidth: 1) }
        .shadow(color: .black.opacity(0.25), radius: 15, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("catalogUndoBanner")
    }
}
