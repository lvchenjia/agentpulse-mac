import Foundation

public struct LogScanner: Sendable {
    public let homeDirectory: URL
    public let calendar: Calendar

    public init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser, calendar: Calendar = .current) {
        self.homeDirectory = homeDirectory
        self.calendar = calendar
    }

    /// Scans local JSONL logs from supported AI coding agents and returns a 7-day snapshot.
    public func scan(now: Date = Date(), includeDemoIfEmpty: Bool = true) -> UsageSnapshot {
        let cutoff = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)) ?? now
        var events: [UsageEvent] = []

        events.append(contentsOf: scanDirectory(
            homeDirectory.appendingPathComponent(".claude/projects"),
            source: .claudeCode,
            since: cutoff
        ))
        events.append(contentsOf: scanDirectory(
            homeDirectory.appendingPathComponent(".codex/sessions"),
            source: .codex,
            since: cutoff
        ))
        events.append(contentsOf: scanDirectory(
            homeDirectory.appendingPathComponent(".gemini/antigravity-cli/brain"),
            source: .antigravity,
            since: cutoff
        ))

        if events.isEmpty && includeDemoIfEmpty {
            return Self.demoSnapshot(now: now, calendar: calendar)
        }

        return Self.aggregate(events: events, now: now, calendar: calendar, isDemoData: false)
    }

    /// Parses a single JSONL line into a UsageEvent if token counts are present.
    public static func parseJSONLLine(_ line: String, source: AgentSource) -> UsageEvent? {
        guard let data = line.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        let usage = extractUsageDictionary(from: obj)
        guard let usage else { return nil }

        let input = intValue(usage["input_tokens"]) ?? intValue(usage["prompt_tokens"]) ?? 0
        let output = intValue(usage["output_tokens"]) ?? intValue(usage["completion_tokens"]) ?? 0
        let cacheRead = intValue(usage["cache_read_input_tokens"]) ?? intValue(usage["cached_tokens"]) ?? 0

        guard (input + output + cacheRead) > 0 else { return nil }

        let messageDict = obj["message"] as? [String: Any]
        let model = (messageDict?["model"] as? String)
            ?? (obj["model"] as? String)
            ?? source.rawValue

        let tsString = (obj["timestamp"] as? String) ?? (obj["created_at"] as? String)
        let timestamp = parseISO8601(tsString) ?? Date()

        let explicitCost = (obj["costUSD"] as? Double) ?? (usage["cost_usd"] as? Double)
        let cost = explicitCost ?? PricingCatalog.rate(for: model).estimateCost(
            input: input,
            output: output,
            cacheRead: cacheRead
        )

        return UsageEvent(
            source: source,
            model: model,
            timestamp: timestamp,
            inputTokens: input,
            outputTokens: output,
            cacheReadTokens: cacheRead,
            estimatedCostUSD: cost
        )
    }

    public static func aggregate(
        events: [UsageEvent],
        now: Date = Date(),
        calendar: Calendar = .current,
        isDemoData: Bool = false
    ) -> UsageSnapshot {
        let startToday = calendar.startOfDay(for: now)
        let start7 = calendar.date(byAdding: .day, value: -6, to: startToday) ?? startToday

        var todayTokens = 0
        var todayCost = 0.0
        var totalTokens7 = 0
        var totalCost7 = 0.0
        var totalInput7 = 0
        var totalCache7 = 0

        var sourceMap: [AgentSource: (count: Int, input: Int, output: Int, cache: Int, cost: Double)] = [:]
        var dayMap: [String: (date: Date, tokens: Int, cost: Double)] = [:]

        let dayKeyFmt = DateFormatter()
        dayKeyFmt.calendar = calendar
        dayKeyFmt.dateFormat = "yyyy-MM-dd"
        let labelFmt = DateFormatter()
        labelFmt.calendar = calendar
        labelFmt.dateFormat = "E"

        for offset in (-6)...0 {
            if let d = calendar.date(byAdding: .day, value: offset, to: startToday) {
                let key = dayKeyFmt.string(from: d)
                dayMap[key] = (d, 0, 0)
            }
        }

        for ev in events where ev.timestamp >= start7 {
            let t = ev.totalTokens
            totalTokens7 += t
            totalCost7 += ev.estimatedCostUSD
            totalInput7 += ev.inputTokens
            totalCache7 += ev.cacheReadTokens

            if calendar.isDate(ev.timestamp, inSameDayAs: now) {
                todayTokens += t
                todayCost += ev.estimatedCostUSD
            }

            let cur = sourceMap[ev.source] ?? (0, 0, 0, 0, 0)
            sourceMap[ev.source] = (
                cur.count + 1,
                cur.input + ev.inputTokens,
                cur.output + ev.outputTokens,
                cur.cache + ev.cacheReadTokens,
                cur.cost + ev.estimatedCostUSD
            )

            let key = dayKeyFmt.string(from: ev.timestamp)
            if var bucket = dayMap[key] {
                bucket.tokens += t
                bucket.cost += ev.estimatedCostUSD
                dayMap[key] = bucket
            }
        }

        let hitRate = (totalInput7 + totalCache7) > 0
            ? Double(totalCache7) / Double(totalInput7 + totalCache7)
            : 0.0

        let breakdown = sourceMap.map { src, val in
            SourceBreakdown(
                id: src,
                source: src,
                eventsCount: val.count,
                inputTokens: val.input,
                outputTokens: val.output,
                cacheReadTokens: val.cache,
                costUSD: val.cost
            )
        }.sorted { $0.costUSD > $1.costUSD }

        let trend = dayMap.keys.sorted().compactMap { key -> DailyBucket? in
            guard let b = dayMap[key] else { return nil }
            return DailyBucket(
                id: key,
                date: b.date,
                label: labelFmt.string(from: b.date),
                totalTokens: b.tokens,
                costUSD: b.cost
            )
        }

        return UsageSnapshot(
            generatedAt: now,
            isDemoData: isDemoData,
            todayTokens: todayTokens,
            todayCostUSD: todayCost,
            last7DaysTokens: totalTokens7,
            last7DaysCostUSD: totalCost7,
            cacheHitRate: hitRate,
            bySource: breakdown,
            dailyTrend: trend
        )
    }

    public static func demoSnapshot(now: Date = Date(), calendar: Calendar = .current) -> UsageSnapshot {
        var events: [UsageEvent] = []
        let counts: [(Int, AgentSource, String, Int, Int, Int)] = [
            (0, .claudeCode, "claude-sonnet-4.5", 42_000, 14_500, 110_000),
            (0, .antigravity, "gemini-4-neon", 31_000, 11_200, 68_000),
            (-1, .claudeCode, "claude-sonnet-4.5", 58_000, 19_000, 140_000),
            (-1, .codex, "codex-mini", 24_000, 9_800, 41_000),
            (-2, .antigravity, "gemini-4-helium", 65_000, 22_000, 95_000),
            (-3, .claudeCode, "claude-opus-4", 18_000, 6_400, 52_000),
            (-4, .codex, "codex-mini", 33_000, 12_100, 45_000),
            (-5, .antigravity, "gemini-4-neon", 49_000, 16_000, 77_000),
            (-6, .claudeCode, "claude-sonnet-4.5", 29_000, 10_200, 60_000),
        ]
        for (dayOffset, src, model, inp, out, cache) in counts {
            let ts = calendar.date(byAdding: .day, value: dayOffset, to: now) ?? now
            let cost = PricingCatalog.rate(for: model).estimateCost(input: inp, output: out, cacheRead: cache)
            events.append(UsageEvent(
                source: src,
                model: model,
                timestamp: ts,
                inputTokens: inp,
                outputTokens: out,
                cacheReadTokens: cache,
                estimatedCostUSD: cost
            ))
        }
        return aggregate(events: events, now: now, calendar: calendar, isDemoData: true)
    }

    private func scanDirectory(_ url: URL, source: AgentSource, since: Date) -> [UsageEvent] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return [] }
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var results: [UsageEvent] = []
        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension.lowercased() == "jsonl" else { continue }
            guard let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                  vals.isRegularFile == true else { continue }
            if let mod = vals.contentModificationDate, mod < since { continue }
            guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { continue }
            for line in content.split(whereSeparator: \.isNewline) {
                if let ev = Self.parseJSONLLine(String(line), source: source), ev.timestamp >= since {
                    results.append(ev)
                }
            }
        }
        return results
    }

    private static func extractUsageDictionary(from obj: [String: Any]) -> [String: Any]? {
        if let u = obj["usage"] as? [String: Any] { return u }
        if let msg = obj["message"] as? [String: Any], let u = msg["usage"] as? [String: Any] { return u }
        if let meta = obj["metadata"] as? [String: Any], let u = meta["usage"] as? [String: Any] { return u }
        return nil
    }

    private static func intValue(_ any: Any?) -> Int? {
        if let i = any as? Int { return i }
        if let d = any as? Double { return Int(d) }
        if let s = any as? String { return Int(s) }
        return nil
    }

    private static func parseISO8601(_ str: String?) -> Date? {
        guard let str else { return nil }
        let withFrac = ISO8601DateFormatter()
        withFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFrac.date(from: str) { return d }
        let basic = ISO8601DateFormatter()
        basic.formatOptions = [.withInternetDateTime]
        return basic.date(from: str)
    }
}
