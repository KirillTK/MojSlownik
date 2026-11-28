import SwiftUI

/// The plan sheet opened from the Practice card: pick the daily load and save.
struct StudyPlanSheet: View {
    let workspaceID: UUID

    @Environment(WorkspaceStore.self) private var workspaces
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Int? = DailyPlan.defaultMinutes
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.l) {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("How much time per day?")
                            .font(.title.weight(.heavy))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text("Sets your daily goal for new words.")
                            .font(.subheadline)
                            .foregroundStyle(Color.subtleText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    DailyLoadPicker(selection: selection,
                                    footnote: "This is a goal, not a limit: you can always learn more. Scheduled reviews come on top.") {
                        selection = $0
                    }
                }
                .padding(.horizontal, AppSpacing.l)
                .padding(.top, AppSpacing.xs)
                .padding(.bottom, AppSpacing.l)
            }
            .background(Color.appBackground)
            .foregroundStyle(Color.appInk)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(Color.appAccentText)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button("Save") { save() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(selection == nil)
                    .accessibilityIdentifier("studyPlanSaveButton")
                    .padding(.horizontal, AppSpacing.l)
                    .padding(.vertical, AppSpacing.s)
                    .background(Color.appBackground)
            }
        }
        .tint(.appAccentText)
        .errorAlert(title: "Couldn’t save the study plan", error: $errorMessage)
    }

    private func save() {
        guard let selection else { return }
        do {
            try workspaces.setDailyMinutes(selection, for: workspaceID, source: .planCard)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
