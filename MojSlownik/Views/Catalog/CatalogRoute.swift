import SwiftUI

/// Every catalog screen a tab's stack can push. Today and Dictionary keep these in their
/// `NavigationPath` and register one `catalogDestinations()` at the stack root: on iOS 17 a second
/// `navigationDestination` inside a pushed catalog screen (set → session) hung the app in an endless
/// layout pass, so pushed screens only append routes (`NavigationLink(value:)`).
enum CatalogRoute: Hashable {
    case set(CatalogSetKey)
    case allSets
    case session(CatalogSetKey)
}

extension View {
    func catalogDestinations() -> some View {
        navigationDestination(for: CatalogRoute.self) { route in
            switch route {
            case .set(let key): CatalogSetView(set: key)
            case .allSets: CatalogSetListView()
            case .session(let key): FlashcardsView(session: .set(key))
            }
        }
    }
}
