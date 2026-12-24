import Foundation

/// A saved Kali Mobile Bridge endpoint. The access token is stored with the
/// profile in the Keychain, never in UserDefaults.
struct ServerProfile: Identifiable, Codable, Equatable, Hashable {
    var id: UUID
    var name: String
    var host: String
    var token: String
    var createdAt: Date
    var lastConnectedAt: Date?
    var note: String

    init(
        id: UUID = UUID(),
        name: String,
        host: String,
        token: String,
        createdAt: Date = Date(),
        lastConnectedAt: Date? = nil,
        note: String = ""
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.token = token
        self.createdAt = createdAt
        self.lastConnectedAt = lastConnectedAt
        self.note = note
    }

    /// Normalized base URL (for example `http://192.168.1.50:8787`).
    var normalizedHost: String? {
        ServerProfile.normalizeHost(host)
    }

    var baseURL: URL? {
        guard let normalizedHost else { return nil }
        return URL(string: normalizedHost)
    }

    /// Human-friendly server address without the scheme.
    var displayHost: String {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: "://") {
            return String(trimmed[range.upperBound...])
        }
        return trimmed
    }

    /// Adds `http://` when no scheme is supplied and validates the result.
    /// Returns `nil` when the address cannot be used as an HTTP(S) base URL.
    static func normalizeHost(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: { $0.isWhitespace }) else { return nil }
        if !text.contains("://") {
            text = "http://" + text
        }
        guard var components = URLComponents(string: text) else { return nil }
        guard let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return nil
        }
        guard let host = components.host, !host.isEmpty else { return nil }
        components.scheme = scheme
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        while components.path.hasSuffix("/") {
            components.path.removeLast()
        }
        guard let url = components.url else { return nil }
        return url.absoluteString
    }
}
