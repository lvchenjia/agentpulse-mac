import Foundation
import AgentPulseCore

@MainActor
final class AppViewModel: ObservableObject {
    @Published var snapshot: UsageSnapshot = .empty
    @Published var licenseKey: String = ""
    @Published var isPro: Bool = UserDefaults.standard.bool(forKey: "agentpulse_pro_active")
    @Published var licenseMessage: String = ""
    @Published var isActivating: Bool = false

    private let scanner = LogScanner()
    private var timer: Timer?

    init() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }

    func refresh() {
        let scanner = self.scanner
        Task.detached(priority: .utility) {
            let next = scanner.scan(includeDemoIfEmpty: true)
            await MainActor.run {
                self.snapshot = next
            }
        }
    }

    func exportCSV() -> URL? {
        var lines = ["date,tokens,cost_usd"]
        for b in snapshot.dailyTrend {
            lines.append("\(b.id),\(b.totalTokens),\(String(format: "%.4f", b.costUSD))")
        }
        let content = lines.joined(separator: "\n")
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop/agentpulse-7day-usage.csv")
        do {
            try content.write(to: url, atomically: true, encoding: .utf8)
            licenseMessage = "Exported CSV to Desktop/agentpulse-7day-usage.csv"
            return url
        } catch {
            licenseMessage = "Export failed: \(error.localizedDescription)"
            return nil
        }
    }

    func activateLicense() async {
        isActivating = true
        defer { isActivating = false }
        let res = await LicenseClient.activate(key: licenseKey)
        licenseMessage = res.message
        if res.isActive {
            isPro = true
            UserDefaults.standard.set(true, forKey: "agentpulse_pro_active")
        }
    }
}
