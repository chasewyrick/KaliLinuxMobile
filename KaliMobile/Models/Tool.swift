import SwiftUI

// MARK: - Categories

enum ToolCategory: String, CaseIterable, Identifiable, Codable, Hashable {
    case recon = "Recon & OSINT"
    case network = "Network & Utils"
    case web = "Web"
    case passwords = "Passwords"
    case exploitation = "Exploitation"
    case postExploitation = "Post-Exploitation"
    case sniffing = "Sniffing & Spoofing"
    case wireless = "Wireless"
    case forensics = "Forensics"
    case reverseEngineering = "Reverse Engineering"

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .recon: return "Recon"
        case .network: return "Network"
        case .web: return "Web"
        case .passwords: return "Passwords"
        case .exploitation: return "Exploit"
        case .postExploitation: return "Post-Ex"
        case .sniffing: return "Sniffing"
        case .wireless: return "Wireless"
        case .forensics: return "Forensics"
        case .reverseEngineering: return "Reverse Eng."
        }
    }

    var icon: String {
        switch self {
        case .recon: return "binoculars.fill"
        case .network: return "network"
        case .web: return "globe"
        case .passwords: return "key.fill"
        case .exploitation: return "bolt.fill"
        case .postExploitation: return "server.rack"
        case .sniffing: return "eye.fill"
        case .wireless: return "wifi"
        case .forensics: return "magnifyingglass.circle.fill"
        case .reverseEngineering: return "cpu"
        }
    }

    var tint: Color {
        switch self {
        case .recon: return Color(hex: 0x5CE1E6)
        case .network: return KaliTheme.accent
        case .web: return Color(hex: 0x4FD1C5)
        case .passwords: return Color(hex: 0xFFB224)
        case .exploitation: return Color(hex: 0xFF5D6C)
        case .postExploitation: return KaliTheme.violet
        case .sniffing: return Color(hex: 0xFFD166)
        case .wireless: return Color(hex: 0x32E08B)
        case .forensics: return Color(hex: 0x7FB8FF)
        case .reverseEngineering: return Color(hex: 0xFF8FC7)
        }
    }

    var tagline: String {
        switch self {
        case .recon: return "Discover hosts, DNS records, and public information."
        case .network: return "Connect, probe, and inspect network services."
        case .web: return "Map web apps, content, and known weaknesses."
        case .passwords: return "Audit credential strength on authorized systems."
        case .exploitation: return "Frameworks and exploit references for scoped tests."
        case .postExploitation: return "Enumerate and move through authorized environments."
        case .sniffing: return "Inspect traffic and test network trust assumptions."
        case .wireless: return "Assess Wi-Fi networks with a compatible adapter."
        case .forensics: return "Examine artifacts, binaries, and captured data."
        case .reverseEngineering: return "Inspect, disassemble, and understand binaries."
        }
    }
}

// MARK: - Parameters

enum ToolParameterKind: Hashable {
    case text
    case target
    case extra
    case choice(options: [String])
}

struct ToolParameter: Identifiable, Hashable {
    let key: String
    let label: String
    let kind: ToolParameterKind
    let defaultValue: String
    let placeholder: String
    let help: String?
    let isRequired: Bool

    var id: String { key }

    init(
        key: String,
        label: String,
        kind: ToolParameterKind = .text,
        defaultValue: String = "",
        placeholder: String = "",
        help: String? = nil,
        isRequired: Bool = false
    ) {
        self.key = key
        self.label = label
        self.kind = kind
        self.defaultValue = defaultValue
        self.placeholder = placeholder
        self.help = help
        self.isRequired = isRequired
    }

    var choiceOptions: [String] {
        if case .choice(let options) = kind {
            return options
        }
        return []
    }
}

// MARK: - Tool

struct ToolExample: Identifiable, Hashable {
    let name: String
    let values: [String: String]

    var id: String { name }
}

struct Tool: Identifiable, Hashable {
    let id: String
    let name: String
    let binary: String
    let category: ToolCategory
    let summary: String
    let commandTemplate: String
    let parameters: [ToolParameter]
    let examples: [ToolExample]
    let notes: [String]
    let caution: String?
    let icon: String

    init(
        id: String,
        name: String,
        binary: String,
        category: ToolCategory,
        summary: String,
        commandTemplate: String,
        parameters: [ToolParameter] = [],
        examples: [ToolExample] = [],
        notes: [String] = [],
        caution: String? = nil,
        icon: String = "terminal.fill"
    ) {
        self.id = id
        self.name = name
        self.binary = binary
        self.category = category
        self.summary = summary
        self.commandTemplate = commandTemplate
        self.parameters = parameters
        self.examples = examples
        self.notes = notes
        self.caution = caution
        self.icon = icon
    }

    /// True when the command is launched through sudo.
    var usesSudo: Bool {
        commandTemplate.hasPrefix("sudo ")
    }

    func initialValues() -> [String: String] {
        var values: [String: String] = [:]
        for parameter in parameters {
            values[parameter.key] = parameter.defaultValue
        }
        return values
    }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return true }
        return name.lowercased().contains(needle)
            || summary.lowercased().contains(needle)
            || binary.lowercased().contains(needle)
            || category.rawValue.lowercased().contains(needle)
            || id.lowercased().contains(needle)
    }
}

// MARK: - Command building

enum CommandBuildError: LocalizedError, Equatable {
    case missing(String)
    case invalid(String)

    var errorDescription: String? {
        switch self {
        case .missing(let field):
            return "\(field) is required."
        case .invalid(let message):
            return message
        }
    }
}

enum ShellQuote {
    /// Quotes a single shell argument using POSIX single-quote rules.
    static func quote(_ value: String) -> String {
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_@%+=:,./-")
        if !value.isEmpty, value.unicodeScalars.allSatisfy({ safe.contains($0) }) {
            return value
        }
        return "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

enum CommandBuilder {
    /// Fills a tool's template with validated, shell-quoted values.
    ///
    /// Target and text values are always quoted. "Extra arguments" are inserted
    /// verbatim (without line breaks) because they are flags typed by the user;
    /// the resulting command is shown in a preview before it is sent to Kali.
    static func build(tool: Tool, values: [String: String]) throws -> String {
        var resolved: [String: String] = [:]
        for parameter in tool.parameters {
            let raw = (values[parameter.key] ?? parameter.defaultValue)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if raw.contains("\n") || raw.contains("\r") {
                throw CommandBuildError.invalid("\(parameter.label) cannot contain line breaks.")
            }
            let limit = parameter.kind == .extra ? 2048 : 512
            if raw.count > limit {
                throw CommandBuildError.invalid("\(parameter.label) is too long.")
            }
            if raw.isEmpty && parameter.isRequired {
                throw CommandBuildError.missing(parameter.label)
            }
            resolved[parameter.key] = raw
        }

        // Remove empty placeholders and tidy the template before inserting any
        // user values, so whitespace inside quoted arguments is preserved.
        var template = tool.commandTemplate
        for parameter in tool.parameters where (resolved[parameter.key] ?? "").isEmpty {
            template = template.replacingOccurrences(of: "{\(parameter.key)}", with: "")
        }
        template = template
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)

        // Validate placeholders on the template, before user values are
        // inserted. Extra arguments (for example awk programs or JSON payloads)
        // may legitimately contain braces and must not be mistaken for fields.
        let knownKeys = Set(tool.parameters.map(\.key))
        if let unknown = placeholderNames(in: template).first(where: { !knownKeys.contains($0) }) {
            throw CommandBuildError.invalid("This tool has an unresolved field in its command template: {\(unknown)}.")
        }

        for parameter in tool.parameters {
            let raw = resolved[parameter.key] ?? ""
            guard !raw.isEmpty else { continue }
            let replacement: String
            if case .extra = parameter.kind {
                replacement = raw
            } else {
                replacement = ShellQuote.quote(raw)
            }
            template = template.replacingOccurrences(of: "{\(parameter.key)}", with: replacement)
        }

        var command = template.trimmingCharacters(in: .whitespaces)
        for parameter in tool.parameters where parameter.kind == .extra {
            let raw = resolved[parameter.key] ?? ""
            if !raw.isEmpty, !tool.commandTemplate.contains("{\(parameter.key)}") {
                command += " " + raw
            }
        }

        return command
    }

    private static func placeholderNames(in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "\\{([A-Za-z_][A-Za-z0-9_]*)\\}") else {
            return []
        }
        let fullRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: fullRange).compactMap { match in
            guard let range = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[range])
        }
    }
}
