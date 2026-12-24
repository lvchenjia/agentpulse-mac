import Foundation

public enum AgentSource: String, CaseIterable, Codable, Sendable, Identifiable {
    case claudeCode = "Claude Code"
    case codex = "Codex CLI"
    case antigravity = "Antigravity"

    public var id: String { rawValue }

    public var symbolName: String {
        switch self {
        case .claudeCode: return "sparkles"
        case .codex: return "terminal"
        case .antigravity: return "bolt.fill"
        }
    }
}

public struct UsageEvent: Sendable, Codable, Equatable {
    public let source: AgentSource
    public let model: String
    public let timestamp: Date
    public let inputTokens: Int
    public let outputTokens: Int
    public let cacheReadTokens: Int
    public let estimatedCostUSD: Double

    public var totalTokens: Int {
        inputTokens + outputTokens + cacheReadTokens
    }

    public init(
        source: AgentSource,
        model: String,
        timestamp: Date,
        inputTokens: Int,
        outputTokens: Int,
        cacheReadTokens: Int,
        estimatedCostUSD: Double
    ) {
        self.source = source
        self.model = model
        self.timestamp = timestamp
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheReadTokens = cacheReadTokens
        self.estimatedCostUSD = estimatedCostUSD
    }
}

public struct DailyBucket: Identifiable, Sendable, Equatable {
    public let id: String
    public let date: Date
    public let label: String
    public let totalTokens: Int
    public let costUSD: Double

    public init(id: String, date: Date, label: String, totalTokens: Int, costUSD: Double) {
        self.id = id
        self.date = date
        self.label = label
        self.totalTokens = totalTokens
        self.costUSD = costUSD
    }
}

public struct SourceBreakdown: Identifiable, Sendable, Equatable {
    public let id: AgentSource
    public let source: AgentSource
    public let eventsCount: Int
    public let inputTokens: Int
    public let outputTokens: Int
    public let cacheReadTokens: Int
    public let costUSD: Double

    public var totalTokens: Int {
        inputTokens + outputTokens + cacheReadTokens
    }
}

public struct UsageSnapshot: Sendable, Equatable {
    public let generatedAt: Date
    public let isDemoData: Bool
    public let todayTokens: Int
    public let todayCostUSD: Double
    public let last7DaysTokens: Int
    public let last7DaysCostUSD: Double
    public let cacheHitRate: Double
    public let bySource: [SourceBreakdown]
    public let dailyTrend: [DailyBucket]

    public var formattedMenuBarLabel: String {
        let cost = String(format: "$%.2f", todayCostUSD)
        return "\(TokenFormatter.compact(todayTokens)) · \(cost)"
    }

    public static let empty = UsageSnapshot(
        generatedAt: Date(),
        isDemoData: false,
        todayTokens: 0,
        todayCostUSD: 0,
        last7DaysTokens: 0,
        last7DaysCostUSD: 0,
        cacheHitRate: 0,
        bySource: [],
        dailyTrend: []
    )
}

public enum TokenFormatter {
    public static func compact(_ count: Int) -> String {
        if count >= 1_000_000 {
            return String(format: "%.1fM", Double(count) / 1_000_000.0)
        } else if count >= 1_000 {
            return String(format: "%.1fK", Double(count) / 1_000.0)
        }
        return "\(count)"
    }

    public static func usd(_ value: Double) -> String {
        String(format: "$%.2f", value)
    }
}
