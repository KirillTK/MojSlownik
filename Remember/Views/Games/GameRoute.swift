import SwiftUI

/// Game screens a tab's stack can push. Today keeps these in its `NavigationPath` and registers one
/// `gameDestinations()` at the stack root (pushed screens only append routes, see `CatalogRoute`).
enum GameRoute: Hashable {
    case picker
    case play(GameKind)
}

extension View {
    func gameDestinations() -> some View {
        navigationDestination(for: GameRoute.self) { route in
            switch route {
            case .picker: GamePickerView()
            case .play(let kind): GameScreen(kind: kind)
            }
        }
    }
}
