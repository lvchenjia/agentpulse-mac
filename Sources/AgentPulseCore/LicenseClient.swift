import Foundation

public struct LicenseStatus: Sendable, Equatable {
    public let isActive: Bool
    public let message: String

    public init(isActive: Bool, message: String) {
        self.isActive = isActive
        self.message = message
    }
}

/// Validates Pro license keys against a Creem-compatible activation proxy.
/// IMPORTANT: Never embed your Creem merchant `x-api-key` inside a distributed macOS app.
/// Host a tiny server-side proxy (e.g., Cloudflare Worker or FastAPI on Mac mini behind Cloudflare Tunnel)
/// that forwards `{ "key", "instance_name" }` to `https://api.creem.io/v1/licenses/activate` with `x-api-key`.
public enum LicenseClient {
    public static let checkoutURL = URL(string: "https://www.creem.io/product/prod_6OuSgQIlyRvPYdwKPbGrHH")!

    /// Resolved activation endpoint (reads Info.plist `AgentPulseLicenseEndpoint` or env `AGENTPULSE_LICENSE_ENDPOINT`).
    public static var activationEndpoint: URL? {
        if let env = ProcessInfo.processInfo.environment["AGENTPULSE_LICENSE_ENDPOINT"],
           !env.isEmpty,
           let u = URL(string: env) {
            return u
        }
        if let plist = Bundle.main.object(forInfoDictionaryKey: "AgentPulseLicenseEndpoint") as? String,
           !plist.isEmpty,
           let u = URL(string: plist) {
            return u
        }
        return nil
    }

    /// Parses a Creem `/v1/licenses/activate` JSON response payload.
    public static func parseCreemResponse(_ data: Data) -> LicenseStatus {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return LicenseStatus(isActive: false, message: "Unexpected response from license server.")
        }
        if let status = (json["status"] as? String)?.lowercased(), status == "active" {
            return LicenseStatus(isActive: true, message: "Pro unlocked via Creem. Thank you for supporting AgentPulse!")
        }
        if let activated = json["activated"] as? Bool, activated {
            return LicenseStatus(isActive: true, message: "Pro unlocked. Thank you for supporting AgentPulse!")
        }
        let err = (json["message"] as? String)
            ?? (json["error"] as? String)
            ?? "License key is not active or has reached its activation limit."
        return LicenseStatus(isActive: false, message: err)
    }

    /// Builds the JSON request body expected by Creem `/v1/licenses/activate`.
    public static func buildRequestBody(key: String, instanceName: String) throws -> Data {
        let payload: [String: String] = [
            "key": key.trimmingCharacters(in: .whitespacesAndNewlines),
            "instance_name": instanceName,
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    public static func activate(
        key: String,
        instanceName: String = Host.current().localizedName ?? "Mac",
        endpoint: URL? = nil
    ) async -> LicenseStatus {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return LicenseStatus(isActive: false, message: "Enter your license key from Creem.")
        }
        guard let targetURL = endpoint ?? activationEndpoint else {
            return LicenseStatus(
                isActive: false,
                message: "License endpoint not configured in this build yet. Purchase via SiliconDesk or configure AgentPulseLicenseEndpoint."
            )
        }

        var req = URLRequest(url: targetURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let body = try? buildRequestBody(key: trimmed, instanceName: instanceName) else {
            return LicenseStatus(isActive: false, message: "Could not encode activation request.")
        }
        req.httpBody = body

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            return parseCreemResponse(data)
        } catch {
            return LicenseStatus(isActive: false, message: "Network error: \(error.localizedDescription)")
        }
    }
}
