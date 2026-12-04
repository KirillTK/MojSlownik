import SwiftUI
import SwiftData

/// Mounted once at the root: a light haptic when a word is saved (the active workspace's word count grows).
/// A workspace switch changes the count too and stays silent. Renders nothing.
struct WordSavedHaptic: View {
    @Query private var storedWords: [Word]
    @Environment(WorkspaceStore.self) private var workspaces
    @State private var lastWorkspaceID: UUID?

    var body: some View {
        let count = WorkspaceScope.words(storedWords, workspaceID: workspaces.activeID).count
        Color.clear
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .sensoryFeedback(trigger: count) { old, new in
                (new > old && workspaces.activeID == lastWorkspaceID) ? .impact(weight: .light) : nil
            }
            .onChange(of: workspaces.activeID, initial: true) { lastWorkspaceID = workspaces.activeID }
    }
}
