import SwiftUI

/// Account › Study plan › Per day: the daily-load list; a tap saves immediately.
struct StudyPlanPerDayView: View {
    @Environment(WorkspaceStore.self) private var workspaces
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            DailyLoadPicker(selection: workspaces.active?.goalMinutes,
                            footnote: "This is a goal, not a limit: you can always learn more. Scheduled reviews come on top.") { minutes in
                guard let id = workspaces.activeID, workspaces.active?.dailyMinutes != minutes else { return }
                do {
                    try workspaces.setDailyMinutes(minutes, for: id, source: .account)
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, AppSpacing.l)
            .padding(.vertical, AppSpacing.m)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .foregroundStyle(Color.appInk)
        .navigationTitle("Per day")
        .navigationBarTitleDisplayMode(.inline)
        .errorAlert(title: "Couldn’t save the study plan", error: $errorMessage)
    }
}
