import SwiftUI
import Charts
import AgentPulseCore

struct DashboardView: View {
    @ObservedObject var vm: AppViewModel
    @State private var showLicenseSheet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            kpiGrid

            trendChart

            sourceList

            Divider()

            footerActions
        }
        .padding(16)
        .frame(width: 370)
        .sheet(isPresented: $showLicenseSheet) {
            licenseSheet
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg.rectangle")
                    .font(.title3)
                    .foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 1) {
                    Text("AgentPulse")
                        .font(.headline)
                    Text(vm.snapshot.isDemoData ? "Demo preview (no local logs yet)" : "Live local JSONL telemetry")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(vm.isPro ? "PRO" : "FREE")
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(vm.isPro ? Color.teal.opacity(0.2) : Color.secondary.opacity(0.15))
                .foregroundStyle(vm.isPro ? .teal : .secondary)
                .clipShape(Capsule())
        }
    }

    private var kpiGrid: some View {
        HStack(spacing: 10) {
            kpiCard(title: "Today", value: TokenFormatter.compact(vm.snapshot.todayTokens), sub: TokenFormatter.usd(vm.snapshot.todayCostUSD))
            kpiCard(title: "7-Day Spend", value: TokenFormatter.usd(vm.snapshot.last7DaysCostUSD), sub: TokenFormatter.compact(vm.snapshot.last7DaysTokens))
            kpiCard(title: "Cache Hit", value: "\(Int(vm.snapshot.cacheHitRate * 100))%", sub: "Saved input")
        }
    }

    private func kpiCard(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(sub)
                .font(.caption2)
                .foregroundStyle(.teal)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private var trendChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("7-Day Token Activity")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Chart(vm.snapshot.dailyTrend) { day in
                BarMark(
                    x: .value("Day", day.label),
                    y: .value("Tokens", day.totalTokens)
                )
                .foregroundStyle(.teal.gradient)
                .cornerRadius(4)
            }
            .chartYAxis {
                AxisMarks(position: .leading) { val in
                    if let n = val.as(Int.self) {
                        AxisValueLabel(TokenFormatter.compact(n))
                    }
                }
            }
            .frame(height: 110)
        }
    }

    private var sourceList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("By Coding Agent")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            if vm.snapshot.bySource.isEmpty {
                Text("No sessions found in the past 7 days.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.snapshot.bySource) { item in
                    HStack {
                        Image(systemName: item.source.symbolName)
                            .foregroundStyle(.teal)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.source.rawValue)
                                .font(.caption.bold())
                            Text("\(item.eventsCount) events · \(TokenFormatter.compact(item.totalTokens))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(TokenFormatter.usd(item.costUSD))
                            .font(.caption.bold())
                            .monospacedDigit()
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }

    private var footerActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !vm.licenseMessage.isEmpty {
                Text(vm.licenseMessage)
                    .font(.caption2)
                    .foregroundStyle(.teal)
            }
            HStack {
                Button {
                    vm.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.borderless)

                Button {
                    _ = vm.exportCSV()
                } label: {
                    Label("Export CSV", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderless)
                .disabled(!vm.isPro)

                Spacer()

                if !vm.isPro {
                    Button("Unlock Pro") {
                        showLicenseSheet = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.teal)
                    .controlSize(.small)
                }

                Button {
                    NSApplication.shared.terminate(nil)
                } label: {
                    Image(systemName: "power")
                }
                .buttonStyle(.borderless)
                .help("Quit AgentPulse")
            }
        }
    }

    private var licenseSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Unlock AgentPulse Pro")
                .font(.headline)
            Text("Enter your one-time Creem license key to enable CSV exports, custom budget alerts, and multi-machine history.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Link("Buy Pro License ($19 via Creem)", destination: LicenseClient.checkoutURL)
                .font(.caption.bold())
            TextField("ABC123-XYZ456-XYZ456-XYZ456", text: $vm.licenseKey)
                .textFieldStyle(.roundedBorder)
            if !vm.licenseMessage.isEmpty {
                Text(vm.licenseMessage)
                    .font(.caption)
                    .foregroundStyle(vm.isPro ? .teal : .red)
            }
            HStack {
                Button("Close") { showLicenseSheet = false }
                Spacer()
                Button(vm.isActivating ? "Activating…" : "Activate") {
                    Task { await vm.activateLicense() }
                }
                .buttonStyle(.borderedProminent)
                .tint(.teal)
                .disabled(vm.isActivating)
            }
        }
        .padding(20)
        .frame(width: 340)
    }
}
