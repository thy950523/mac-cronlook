import SwiftUI

@main
struct TaskSchedulerApp: App {
    @State private var themeManager = ThemeManager()
    @State private var viewModel = TaskSchedulerViewModel()

    var body: some Scene {
        WindowGroup {
            MainContentView(viewModel: viewModel, themeManager: themeManager)
                .environment(\.themeColors, themeManager.isDarkMode ? .dark : .light)
                .preferredColorScheme(themeManager.colorScheme)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

struct MainContentView: View {
    @Bindable var viewModel: TaskSchedulerViewModel
    @Bindable var themeManager: ThemeManager
    @Environment(\.themeColors) var theme

    var body: some View {
        HStack(spacing: 0) {
            // Sidebar
            SidebarView(viewModel: viewModel, themeManager: themeManager)
                .frame(width: 200)

            Divider()
                .background(theme.borderSubtle)

            // Detail content
            DetailContentView(viewModel: viewModel, themeManager: themeManager)
        }
        .frame(minWidth: 900, minHeight: 600)
        .background(theme.background)
    }
}
