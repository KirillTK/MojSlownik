import SwiftUI
import SwiftData

/// Every set of the pair's catalog, grouped by level ("All ›" on Today). Each row pushes the Set screen.
struct CatalogSetListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(WorkspaceStore.self) private var workspaces
    @Environment(CatalogStore.self) private var catalog
    @Query private var storedWords: [Word]
    @ScaledMetric(relativeTo: .body) private var tile: CGFloat = 32

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let summaries = workspaces.active.map { catalog.setSummaries(for: $0, storedWords: storedWords) } ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.l) {
                ForEach(CatalogLevel.allCases, id: \.self) { level in
                    let inLevel = summaries.filter { $0.set.level == level }
                    if !inLevel.isEmpty {
                        section(level: level, summaries: inLevel)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.l)
            .padding(.top, AppSpacing.xs)
            .padding(.bottom, AppSpacing.l)
        }
        .background(Color.appBackground)
        .foregroundStyle(Color.appInk)
        .navigationTitle("Sets")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: workspaces.activeID) { dismiss() }
    }

    private func section(level: CatalogLevel, summaries: [CatalogSetSummary]) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text("Sets · \(level.rawValue)")
                .font(.footnote.weight(.bold))
                .textCase(.uppercase)
                .tracking(0.6)
                .foregroundStyle(Color.subtleText)
            VStack(spacing: 0) {
                ForEach(Array(summaries.enumerated()), id: \.element.id) { offset, summary in
                    if offset > 0 {
                        Rectangle()
                            .fill(Color.appBorder)
                            .frame(height: 1)
                            .padding(.leading, isAX ? 0 : AppSpacing.m + tile + AppSpacing.s)
                            .accessibilityHidden(true)
                    }
                    NavigationLink {
                        CatalogSetView(set: summary.set)
                    } label: {
                        CatalogSetRowLabel(summary: summary)
                            .padding(.vertical, AppSpacing.s)
                            .padding(.horizontal, AppSpacing.m)
                    }
                    .buttonStyle(TileButtonStyle())
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(summary.set.topic.title)
                    .accessibilityValue(summary.accessibilityValueText)
                    .accessibilityHint("Open the set")
                    .accessibilityIdentifier("setListRow-\(summary.set.rawValue)")
                }
            }
            .cardStyle()
        }
    }
}
