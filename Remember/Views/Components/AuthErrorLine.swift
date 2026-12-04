import SwiftUI

/// Calm recoverable sign-in error line (DESIGN.md pattern): `info.circle` footnote, no red.
struct AuthErrorLine: View {
    @Environment(AuthStore.self) private var auth

    var body: some View {
        if let message = auth.errorMessage {
            Label(message, systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(Color.subtleText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("accountError")
        }
    }
}
