import Foundation

/// Per-1M token pricing estimates used when logs do not report explicit USD cost.
public struct ModelRate: Sendable, Equatable {
    public let inputPerM: Double
    public let outputPerM: Double
    public let cacheReadPerM: Double

    public init(inputPerM: Double, outputPerM: Double, cacheReadPerM: Double) {
        self.inputPerM = inputPerM
        self.outputPerM = outputPerM
        self.cacheReadPerM = cacheReadPerM
    }

    public func estimateCost(input: Int, output: Int, cacheRead: Int) -> Double {
        let m = 1_000_000.0
        return (Double(input) / m) * inputPerM
            + (Double(output) / m) * outputPerM
            + (Double(cacheRead) / m) * cacheReadPerM
    }
}

public enum PricingCatalog {
    public static func rate(for model: String) -> ModelRate {
        let m = model.lowercased()
        if m.contains("opus") {
            return ModelRate(inputPerM: 15.0, outputPerM: 75.0, cacheReadPerM: 1.5)
        }
        if m.contains("sonnet") || m.contains("claude") {
            return ModelRate(inputPerM: 3.0, outputPerM: 15.0, cacheReadPerM: 0.3)
        }
        if m.contains("haiku") {
            return ModelRate(inputPerM: 0.8, outputPerM: 4.0, cacheReadPerM: 0.08)
        }
        if m.contains("codex") || m.contains("o3") || m.contains("gpt-5") {
            return ModelRate(inputPerM: 2.5, outputPerM: 10.0, cacheReadPerM: 0.25)
        }
        if m.contains("gemini") || m.contains("neon") || m.contains("carbon") {
            return ModelRate(inputPerM: 1.25, outputPerM: 5.0, cacheReadPerM: 0.15)
        }
        if m.contains("helium") || m.contains("hydrogen") || m.contains("flash") {
            return ModelRate(inputPerM: 0.35, outputPerM: 1.4, cacheReadPerM: 0.05)
        }
        return ModelRate(inputPerM: 2.0, outputPerM: 8.0, cacheReadPerM: 0.2)
    }
}
