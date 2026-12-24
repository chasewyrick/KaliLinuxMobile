import Foundation

// MARK: - Bridge responses

struct HealthResponse: Codable, Equatable {
    let status: String
    let service: String
    let version: String
    let hostname: String
    let isKali: Bool
}

struct ServerStatus: Codable, Equatable {
    var hostname: String
    var os: String
    var osId: String?
    var kernel: String
    var architecture: String
    var uptimeSeconds: Double?
    var user: String
    var home: String
    var shell: String
    var isKali: Bool
    var kaliVersion: String?
    var addresses: [String]
    var disk: DiskUsage?
    var memory: MemoryUsage?
    var cpuCount: Int?
    var bridgeVersion: String?
    var platform: String?
}

struct DiskUsage: Codable, Equatable {
    var total: Int64
    var used: Int64
    var free: Int64
    var percent: Double
}

struct MemoryUsage: Codable, Equatable {
    var totalBytes: Int64
    var usedBytes: Int64
    var percent: Double
}

struct ToolAvailability: Codable, Equatable, Hashable {
    let installed: Bool
    let path: String?
}

struct ToolsCheckRequest: Codable {
    let binaries: [String]
}

struct ToolsCheckResponse: Codable {
    let tools: [String: ToolAvailability]
}

struct RunCommandRequest: Codable {
    let command: String
    let timeoutSeconds: Int
}

struct CommandResult: Codable, Equatable {
    let stdout: String
    let stderr: String
    let exitCode: Int
    let timedOut: Bool
    let truncated: Bool
    let durationMs: Int
    let command: String?
}

struct TerminalTicket: Codable, Equatable {
    let ticket: String
    let expiresIn: Int
}

// MARK: - Display helpers

enum KaliFormat {
    static func bytes(_ value: Int64?) -> String {
        guard let value else { return "—" }
        return ByteCountFormatter.string(fromByteCount: value, countStyle: .binary)
    }

    static func uptime(_ seconds: Double?) -> String {
        guard let seconds, seconds >= 0 else { return "—" }
        let total = Int(seconds)
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        if days > 0 {
            return "\(days)d \(hours)h \(minutes)m"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    static func relative(_ date: Date?) -> String {
        guard let date else { return "Never" }
        let interval = Date().timeIntervalSince(date)
        if interval < 5 { return "just now" }
        if interval < 60 { return "\(Int(interval))s ago" }
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        let days = hours / 24
        if days < 7 { return "\(days)d ago" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value)
    }
}
