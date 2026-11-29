import SwiftUI
import SwiftData

/// Account › Study plan › Topics: the preferred catalog topics of the active pair. A tap saves
/// immediately; nothing selected means all topics.
struct StudyPlanTopicsView: View {
    @Environment(WorkspaceStore.self) private var workspaces
    @Environment(CatalogStore.self) private var catalog
    @Query private var storedWords: [Word]
    @State private var errorMessage: String?

    var body: some View {
        let selection = workspaces.active?.catalogTopics ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.l) {
                Text("New words come from the selected topics first, then from the rest.")
                    .font(.subheadline)
                    .foregroundStyle(Color.subtleText)
                    .fixedSize(horizontal: false, vertical: true)
                CatalogTopicList(mode: .account, summaries: summaries, selection: selection, toggle: toggle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.l)
            .padding(.vertical, AppSpacing.m)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .foregroundStyle(Color.appInk)
        .navigationTitle("Topics")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert(title: "Couldn’t save the study plan", error: $errorMessage)
    }

    private var summaries: [CatalogStore.TopicSummary] {
        workspaces.active.map { catalog.topicSummaries(for: $0, storedWords: storedWords) } ?? []
    }

    /// nil is "All topics": it clears the selection.
    private func toggle(_ topic: WordCategory?) {
        guard let id = workspaces.activeID, let active = workspaces.active else { return }
        var topics = active.catalogTopics
        if let topic {
            if topics.contains(topic) { topics.remove(topic) } else { topics.insert(topic) }
        } else {
            topics = []
        }
        do {
            try workspaces.setCatalogTopics(topics, for: id, source: .account)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
