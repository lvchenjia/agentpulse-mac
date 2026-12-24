import Foundation

public struct LicenseStatus: Sendable, Equatable {
    public let isActive: Bool
    public let message: String

    public init(isActive: Bool, message: String) {
        self.isActive = isActive
        self.message = message
    }
}

/// Validates Pro license keys against Lemon Squeezy's official public license API.
public enum LicenseClient {
    public static let activateURL = URL(string: "https://api.lemonsqueezy.com/v1/licenses/activate")!

    public static func activate(key: String, instanceName: String = Host.current().localizedName ?? "Mac") async -> LicenseStatus {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return LicenseStatus(isActive: false, message: "Enter your license key from Lemon Squeezy.")
        }

        var req = URLRequest(url: activateURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        let encodedKey = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        let encodedName = instanceName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Mac"
        req.httpBody = "license_key=\(encodedKey)&instance_name=\(encodedName)".data(using: .utf8)

        do {
            let (data, _) = try await URLSession.shared.data(for: req)
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let activated = (json["activated"] as? Bool) ?? false
                if activated {
                    return LicenseStatus(isActive: true, message: "Pro unlocked. Thank you for supporting AgentPulse!")
                }
                let err = (json["error"] as? String) ?? "License key could not be activated."
                return LicenseStatus(isActive: false, message: err)
            }
            return LicenseStatus(isActive: false, message: "Unexpected response from license server.")
        } catch {
            return LicenseStatus(isActive: false, message: "Network error: \(error.localizedDescription)")
        }
    }
}
