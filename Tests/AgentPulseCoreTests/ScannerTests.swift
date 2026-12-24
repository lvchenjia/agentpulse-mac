import XCTest
@testable import AgentPulseCore

final class ScannerTests: XCTestCase {
    func testParseClaudeStyleJSONL() {
        let line = """
        {"timestamp":"2026-12-23T12:00:00Z","message":{"model":"claude-sonnet-4.5","usage":{"input_tokens":10000,"output_tokens":2000,"cache_read_input_tokens":50000}}}
        """
        let ev = LogScanner.parseJSONLLine(line, source: .claudeCode)
        XCTAssertNotNil(ev)
        XCTAssertEqual(ev?.inputTokens, 10000)
        XCTAssertEqual(ev?.outputTokens, 2000)
        XCTAssertEqual(ev?.cacheReadTokens, 50000)
        XCTAssertEqual(ev?.totalTokens, 62000)
        XCTAssertGreaterThan(ev?.estimatedCostUSD ?? 0, 0)
    }

    func testAggregationAndCacheHitRate() {
        let now = Date()
        let ev1 = UsageEvent(source: .claudeCode, model: "claude-sonnet-4.5", timestamp: now, inputTokens: 1000, outputTokens: 500, cacheReadTokens: 3000, estimatedCostUSD: 0.05)
        let ev2 = UsageEvent(source: .antigravity, model: "gemini-4-neon", timestamp: now, inputTokens: 2000, outputTokens: 1000, cacheReadTokens: 1000, estimatedCostUSD: 0.02)
        let snap = LogScanner.aggregate(events: [ev1, ev2], now: now)

        XCTAssertEqual(snap.todayTokens, 8500)
        XCTAssertEqual(snap.last7DaysTokens, 8500)
        XCTAssertEqual(snap.bySource.count, 2)
        XCTAssertEqual(snap.dailyTrend.count, 7)
        // cache = 4000, input + cache = 7000 -> ~0.5714
        XCTAssertEqual(snap.cacheHitRate, 4.0 / 7.0, accuracy: 0.001)
    }

    func testDemoSnapshotIsPopulated() {
        let snap = LogScanner.demoSnapshot()
        XCTAssertTrue(snap.isDemoData)
        XCTAssertGreaterThan(snap.todayTokens, 0)
        XCTAssertGreaterThan(snap.last7DaysCostUSD, 0)
        XCTAssertEqual(snap.dailyTrend.count, 7)
    }

    func testCreemLicenseResponseParsing() throws {
        let activeJSON = """
        {"id":"lic_123","key":"ABC-123","status":"active","activation_limit":3,"instances":[]}
        """.data(using: .utf8)!
        let ok = LicenseClient.parseCreemResponse(activeJSON)
        XCTAssertTrue(ok.isActive)

        let inactiveJSON = """
        {"status":"disabled","message":"License disabled"}
        """.data(using: .utf8)!
        let bad = LicenseClient.parseCreemResponse(inactiveJSON)
        XCTAssertFalse(bad.isActive)
        XCTAssertEqual(bad.message, "License disabled")

        let body = try LicenseClient.buildRequestBody(key: "  ABC-123  ", instanceName: "M4-Mini")
        let decoded = try JSONSerialization.jsonObject(with: body) as? [String: String]
        XCTAssertEqual(decoded?["key"], "ABC-123")
        XCTAssertEqual(decoded?["instance_name"], "M4-Mini")
    }
}
