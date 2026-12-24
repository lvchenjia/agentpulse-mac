import SwiftUI

@main
struct AgentPulseApp: App {
    @StateObject private var vm = AppViewModel()

    var body: some Scene {
        MenuBarExtra {
            DashboardView(vm: vm)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "bolt.circle.fill")
                Text(vm.snapshot.formattedMenuBarLabel)
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}
