import SwiftUI

/// The Apple and Google sign-in buttons (Account sheet and the first-launch wizard).
struct SignInButtons: View {
    @Environment(AuthStore.self) private var auth
    @ScaledMetric(relativeTo: .body) private var providerLogoSize: CGFloat = 20

    var body: some View {
        VStack(spacing: AppSpacing.m) {
            button(.apple, title: "Sign in with Apple", kind: .ink) {
                Image(systemName: "apple.logo")
            }
            button(.google, title: "Sign in with Google", kind: .card) {
                // Official multicolour "G" (Google sign-in branding), never tinted.
                Image("GoogleLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: providerLogoSize, height: providerLogoSize)
            }
        }
    }

    private func button(_ provider: AuthProvider, title: LocalizedStringKey, kind: PrimaryButtonStyle.Kind,
                        @ViewBuilder icon: () -> some View) -> some View {
        Button {
            Task { await auth.signIn(with: provider) }
        } label: {
            HStack(spacing: AppSpacing.xs) {
                if auth.pendingProvider == provider {
                    ProgressView()
                } else {
                    icon().accessibilityHidden(true)
                }
                Text(title)
            }
        }
        .buttonStyle(PrimaryButtonStyle(kind: kind))
        .disabled(auth.isBusy)
        .accessibilityIdentifier("signIn.\(provider.rawValue)")
    }
}
