import SwiftUI

/// The trailing "Account" toolbar button and the Account sheet it opens (Dictionary and Practice).
private struct AccountToolbarButton: ViewModifier {
    @State private var showAccount = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Account", systemImage: "person.crop.circle") { showAccount = true }
                        .tint(Color.appAccentText)
                        .accessibilityIdentifier("accountButton")
                }
            }
            .sheet(isPresented: $showAccount) { AccountView() }
    }
}

extension View {
    func accountToolbarButton() -> some View { modifier(AccountToolbarButton()) }
}
