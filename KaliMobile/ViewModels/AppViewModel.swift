import Foundation
import Combine

enum AppTab: String, Hashable {
    case dashboard
    case terminal
    case tools
    case guide
    case settings
}

enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case connected
    case failed(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var isConnecting: Bool {
        if case .connecting = self { return true }
        return false
    }

    var label: String {
        switch self {
        case .disconnected: return "Not connected"
        case .connecting: return "Connecting…"
        case .connected: return "Connected"
        case .failed: return "Connection failed"
        }
    }

    var failureMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}

/// A command queued for the interactive terminal.
struct TerminalRequest: Identifiable, Equatable {
    let id: UUID
    let command: String

    init(command: String) {
        self.id = UUID()
        self.command = command
    }
}

@MainActor
final class AppViewModel: ObservableObject {
    private enum StorageKeys {
        static let accepted = "kali.authorizationAccepted.v1"
        static let selectedProfile = "kali.selectedProfileID.v1"
    }

    // Authorization gate
    @Published var authorizationAccepted: Bool

    // Saved servers (stored in the Keychain)
    @Published var profiles: [ServerProfile]
    @Published var selectedProfileID: UUID?
    @Published var storageError: String?

    // Connection
    @Published private(set) var client: KaliAPIClient?
    @Published var connectionState: ConnectionState = .disconnected
    @Published var status: ServerStatus?
    @Published var toolAvailability: [String: ToolAvailability] = [:]
    @Published var toolsCheckedAt: Date?
    @Published var isRefreshing: Bool = false
    @Published var lastConnectedAt: Date?

    // Navigation
    @Published var selectedTab: AppTab = .dashboard
    @Published var terminalRequest: TerminalRequest?
    @Published var terminalEpoch: Int = 0

    private var connectGeneration = 0
    private var bootstrapDone = false

    // MARK: Init

    init() {
#if DEBUG
        // Debug-only hook used by the simulator screenshot job. It is compiled
        // out of Release/TestFlight builds and bypasses the Keychain entirely.
        if let overrides = Self.uiTestOverrides() {
            self.authorizationAccepted = overrides.accepted
            self.profiles = overrides.profiles
            self.selectedProfileID = overrides.selectedProfileID
            self.storageError = nil
            self.lastConnectedAt = nil
            self.selectedTab = overrides.tab
            return
        }
#endif

        let defaults = UserDefaults.standard
        let accepted = defaults.bool(forKey: StorageKeys.accepted)

        var loadedProfiles: [ServerProfile] = []
        var loadError: String?
        do {
            if let data = try KeychainStore.load() {
                loadedProfiles = try JSONDecoder().decode([ServerProfile].self, from: data)
            }
        } catch {
            loadError = "Saved servers could not be loaded: \(error.localizedDescription)"
        }

        let selected: UUID?
        if let stored = defaults.string(forKey: StorageKeys.selectedProfile),
           let storedID = UUID(uuidString: stored),
           loadedProfiles.contains(where: { $0.id == storedID }) {
            selected = storedID
        } else {
            selected = loadedProfiles.first?.id
        }

        self.authorizationAccepted = accepted
        self.profiles = loadedProfiles
        self.selectedProfileID = selected
        self.storageError = loadError
        self.lastConnectedAt = loadedProfiles.first(where: { $0.id == selected })?.lastConnectedAt
    }

    // MARK: Derived state

    var currentProfile: ServerProfile? {
        if let id = selectedProfileID, let match = profiles.first(where: { $0.id == id }) {
            return match
        }
        return profiles.first
    }

    var isConnected: Bool {
        connectionState.isConnected && client != nil
    }

    var toolCount: Int {
        ToolCatalog.all.count
    }

    var installedToolCount: Int {
        ToolCatalog.all.reduce(0) { partial, tool in
            partial + (isToolInstalled(tool) ? 1 : 0)
        }
    }

    func isToolInstalled(_ tool: Tool) -> Bool {
        toolAvailability[tool.binary]?.installed == true
    }

    func availability(for binary: String) -> ToolAvailability? {
        toolAvailability[binary]
    }

    // MARK: Authorization gate

    func acceptAuthorization() {
        authorizationAccepted = true
        UserDefaults.standard.set(true, forKey: StorageKeys.accepted)
    }

    func resetAuthorization() {
        authorizationAccepted = false
        UserDefaults.standard.set(false, forKey: StorageKeys.accepted)
        disconnect(clearStatus: true)
        bootstrapDone = false
    }

    // MARK: Lifecycle

    /// Called when the main interface appears after the authorization gate.
    func bootstrap() async {
        guard !bootstrapDone else { return }
        bootstrapDone = true
        guard authorizationAccepted, currentProfile != nil else { return }
        await connect()

#if DEBUG
        // Debug-only: optionally queue a command so simulator screenshots can
        // show the live xterm.js PTY session.
        if connectionState.isConnected, terminalRequest == nil,
           let command = ProcessInfo.processInfo.environment["KALI_UI_TEST_COMMAND"],
           !command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            launchInTerminal(command: command)
        }
#endif
    }

    // MARK: Connection

    func connect(to profileID: UUID? = nil) async {
        if let profileID, let match = profiles.first(where: { $0.id == profileID }) {
            if selectedProfileID != match.id {
                selectedProfileID = match.id
                persistSelection()
            }
        }

        guard let profile = currentProfile else {
            connectGeneration += 1
            client = nil
            connectionState = .disconnected
            return
        }

        connectGeneration += 1
        let generation = connectGeneration
        client = nil
        status = nil
        toolAvailability = [:]
        toolsCheckedAt = nil
        isRefreshing = false

        guard let baseURL = profile.baseURL else {
            connectionState = .failed("The server address is not valid. Use a full URL such as http://192.168.1.50:8787.")
            return
        }
        let token = profile.token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            connectionState = .failed("This server has no access token. Edit the server and paste the token from your Kali bridge.")
            return
        }

        connectionState = .connecting
        let api = KaliAPIClient(baseURL: baseURL, token: token)

        do {
            _ = try await api.health()
            let newStatus = try await api.status()
            let tools = try await api.checkTools(binaries: ToolCatalog.binaries)
            guard generation == connectGeneration else { return }

            client = api
            status = newStatus
            toolAvailability = tools
            toolsCheckedAt = Date()
            connectionState = .connected
            terminalEpoch += 1
            lastConnectedAt = Date()
            markConnected(profile.id)
        } catch is CancellationError {
            return
        } catch let error as KaliAPIError {
            guard generation == connectGeneration else { return }
            connectionState = .failed(error.errorDescription ?? "Connection failed.")
        } catch {
            guard generation == connectGeneration else { return }
            connectionState = .failed(error.localizedDescription)
        }
    }

    func reconnect() async {
        await connect(to: selectedProfileID)
    }

    /// Refreshes status and installed-tool information from the bridge.
    func refresh() async {
        guard let api = client, connectionState.isConnected else {
            await connect(to: selectedProfileID)
            return
        }
        guard !isRefreshing else { return }

        let generation = connectGeneration
        isRefreshing = true
        defer {
            if generation == connectGeneration {
                isRefreshing = false
            }
        }

        do {
            let newStatus = try await api.status()
            let tools = try await api.checkTools(binaries: ToolCatalog.binaries)
            guard generation == connectGeneration else { return }
            status = newStatus
            toolAvailability = tools
            toolsCheckedAt = Date()
        } catch is CancellationError {
            return
        } catch let error as KaliAPIError {
            guard generation == connectGeneration else { return }
            client = nil
            connectionState = .failed(error.errorDescription ?? "The connection to Kali was lost.")
        } catch {
            guard generation == connectGeneration else { return }
            client = nil
            connectionState = .failed(error.localizedDescription)
        }
    }

    func disconnect(clearStatus: Bool = true) {
        connectGeneration += 1
        client = nil
        connectionState = .disconnected
        isRefreshing = false
        if clearStatus {
            status = nil
            toolAvailability = [:]
            toolsCheckedAt = nil
        }
    }

    // MARK: Profiles

    func selectProfile(_ id: UUID) {
        guard profiles.contains(where: { $0.id == id }) else { return }
        if selectedProfileID == id, connectionState.isConnected {
            return
        }
        selectedProfileID = id
        persistSelection()
        lastConnectedAt = profiles.first(where: { $0.id == id })?.lastConnectedAt
        disconnect(clearStatus: true)
        guard authorizationAccepted else { return }
        Task { await connect(to: id) }
    }

    @discardableResult
    func upsertProfile(_ profile: ServerProfile) -> ServerProfile {
        var cleaned = profile
        cleaned.host = profile.normalizedHost ?? profile.host.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.token = profile.token.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.note = profile.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned.name = trimmedName.isEmpty
            ? (cleaned.displayHost.isEmpty ? "Kali Server" : cleaned.displayHost)
            : trimmedName

        if let index = profiles.firstIndex(where: { $0.id == cleaned.id }) {
            cleaned.createdAt = profiles[index].createdAt
            profiles[index] = cleaned
        } else {
            profiles.append(cleaned)
        }

        if selectedProfileID == nil {
            selectedProfileID = cleaned.id
            persistSelection()
        }
        lastConnectedAt = profiles.first(where: { $0.id == selectedProfileID })?.lastConnectedAt
        persistProfiles()
        return cleaned
    }

    func deleteProfile(_ id: UUID) {
        profiles.removeAll { $0.id == id }
        persistProfiles()

        if selectedProfileID == id {
            let nextID = profiles.first?.id
            selectedProfileID = nextID
            persistSelection()
            lastConnectedAt = profiles.first(where: { $0.id == nextID })?.lastConnectedAt
            disconnect(clearStatus: true)
            if let nextID, authorizationAccepted {
                Task { await connect(to: nextID) }
            }
        }
    }

    // MARK: Terminal

    func launchInTerminal(command: String) {
        terminalRequest = TerminalRequest(command: command)
        selectedTab = .terminal
    }

    // MARK: Persistence

    private func markConnected(_ profileID: UUID) {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        profiles[index].lastConnectedAt = Date()
        persistProfiles()
    }

    private func persistProfiles() {
        do {
            let data = try JSONEncoder().encode(profiles)
            try KeychainStore.save(data)
            storageError = nil
        } catch {
            storageError = "Could not save servers to the Keychain: \(error.localizedDescription)"
        }
    }

    private func persistSelection() {
        if let id = selectedProfileID {
            UserDefaults.standard.set(id.uuidString, forKey: StorageKeys.selectedProfile)
        } else {
            UserDefaults.standard.removeObject(forKey: StorageKeys.selectedProfile)
        }
    }
}

#if DEBUG
extension AppViewModel {
    struct UITestOverrides {
        let accepted: Bool
        let profiles: [ServerProfile]
        let selectedProfileID: UUID?
        let tab: AppTab
    }

    /// Reads simulator-test configuration from the environment. Returns nil in
    /// normal Debug runs, so regular development and TestFlight behavior is
    /// unchanged unless the KALI_UI_TEST_BRIDGE_URL variable is set.
    static func uiTestOverrides() -> UITestOverrides? {
        let environment = ProcessInfo.processInfo.environment
        guard let rawURL = environment["KALI_UI_TEST_BRIDGE_URL"],
              !rawURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        let token = environment["KALI_UI_TEST_TOKEN"] ?? ""
        let name = environment["KALI_UI_TEST_NAME"] ?? "Lab Kali"
        let profile = ServerProfile(name: name, host: rawURL, token: token)
        let tab = AppTab(rawValue: (environment["KALI_UI_TEST_TAB"] ?? "dashboard").lowercased()) ?? .dashboard
        let accepted = (environment["KALI_UI_TEST_ACCEPTED"] ?? "1") != "0"
        return UITestOverrides(
            accepted: accepted,
            profiles: [profile],
            selectedProfileID: profile.id,
            tab: tab
        )
    }
}
#endif
