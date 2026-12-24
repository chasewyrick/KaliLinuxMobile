import Foundation
import Combine
import CryptoKit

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
    private var persistenceDisabled = false

    // MARK: Init

    init() {
#if DEBUG
        // Debug-only hooks used by the simulator screenshot job. They are
        // compiled out of Release/TestFlight builds.
        let debugEnvironment = ProcessInfo.processInfo.environment
        let uiTestAcceptOnly = debugEnvironment["KALI_UI_TEST_ACCEPT_ONLY"] == "1"
        if !uiTestAcceptOnly, let overrides = Self.uiTestOverrides() {
            self.authorizationAccepted = overrides.accepted
            self.profiles = overrides.profiles
            self.selectedProfileID = overrides.selectedProfileID
            self.storageError = nil
            self.lastConnectedAt = nil
            self.selectedTab = overrides.tab
            self.persistenceDisabled = true
            return
        }
#else
        let uiTestAcceptOnly = false
#endif

        let defaults = UserDefaults.standard
#if DEBUG
        let accepted = uiTestAcceptOnly ? true : defaults.bool(forKey: StorageKeys.accepted)
#else
        let accepted = defaults.bool(forKey: StorageKeys.accepted)
#endif

        var loadedProfiles: [ServerProfile] = []
        var loadError: String?
        do {
            if let data = try KeychainStore.load() {
                loadedProfiles = try JSONDecoder().decode([ServerProfile].self, from: data)
            }
        } catch {
            loadError = "Saved servers could not be loaded: \(error.localizedDescription)"
        }

        var selected: UUID?
        if let stored = defaults.string(forKey: StorageKeys.selectedProfile),
           let storedID = UUID(uuidString: stored),
           loadedProfiles.contains(where: { $0.id == storedID }) {
            selected = storedID
        } else {
            selected = loadedProfiles.first?.id
        }

        // Builds from CI can embed one or more preconfigured lab endpoints and a
        // shared access token. On first launch they become normal saved servers
        // (Keychain-backed, editable, deletable) and the first endpoint is
        // selected so the app connects automatically.
        let seed = Self.seedBuildDefaults(profiles: loadedProfiles, defaults: defaults)
        if seed.changed {
            loadedProfiles = seed.profiles
            if selected == nil || !loadedProfiles.contains(where: { $0.id == selected }) {
                selected = seed.preferredProfileID
            }
            if !uiTestAcceptOnly, let data = try? JSONEncoder().encode(loadedProfiles) {
                do {
                    try KeychainStore.save(data)
                } catch {
                    loadError = "Could not save the preconfigured servers to the Keychain: \(error.localizedDescription)"
                }
            }
            if !uiTestAcceptOnly, let selected {
                defaults.set(selected.uuidString, forKey: StorageKeys.selectedProfile)
            }
        }
        if !uiTestAcceptOnly, let markerKey = seed.markerKey, loadError == nil {
            defaults.set(true, forKey: markerKey)
        }

        self.authorizationAccepted = accepted
        self.profiles = loadedProfiles
        self.selectedProfileID = selected
        self.storageError = loadError
        self.lastConnectedAt = loadedProfiles.first(where: { $0.id == selected })?.lastConnectedAt
        self.persistenceDisabled = uiTestAcceptOnly

#if DEBUG
        if uiTestAcceptOnly {
            let tab = AppTab(rawValue: (debugEnvironment["KALI_UI_TEST_TAB"] ?? "dashboard").lowercased()) ?? .dashboard
            self.selectedTab = tab
        }
#endif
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
        let initialSelection = selectedProfileID
        await connect()

        // If the selected lab profile is unreachable, probe the other
        // preconfigured endpoints (for example Wi-Fi and Ethernet when
        // Tailscale is off) concurrently and connect to the first one that
        // answers. This keeps failover quick instead of waiting on each
        // unreachable address in turn. Skip failover if the user picked a
        // different server or started another connection in the meantime.
        if !isConnected, !connectionState.isConnecting, selectedProfileID == initialSelection,
           !KaliBuildDefaults.endpoints.isEmpty,
           let fallback = await findReachableFallbackProfile(),
           !isConnected, !connectionState.isConnecting, selectedProfileID == initialSelection {
            await connect(to: fallback.id)
        }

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
            _ = try await api.health(timeout: 6)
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

    /// Probes the other preconfigured endpoints in parallel with a short
    /// timeout and returns the first reachable one, if any.
    private func findReachableFallbackProfile() async -> ServerProfile? {
        let selectedID = selectedProfileID
        let defaultHosts = Set(KaliBuildDefaults.endpoints.compactMap { ServerProfile.normalizeHost($0.host) })
        let candidates = profiles.filter { profile in
            guard let host = profile.normalizedHost, defaultHosts.contains(host) else { return false }
            return profile.id != selectedID && !profile.token.isEmpty && profile.baseURL != nil
        }
        guard !candidates.isEmpty else { return nil }

        return await withTaskGroup(of: ServerProfile?.self) { group in
            for candidate in candidates {
                group.addTask {
                    guard let baseURL = candidate.baseURL else { return nil }
                    let api = KaliAPIClient(baseURL: baseURL, token: candidate.token)
                    do {
                        _ = try await api.health(timeout: 5)
                        return candidate
                    } catch {
                        return nil
                    }
                }
            }
            for await result in group {
                if let reachable = result {
                    group.cancelAll()
                    return reachable
                }
            }
            return nil
        }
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
        guard !persistenceDisabled else { return }
        do {
            let data = try JSONEncoder().encode(profiles)
            try KeychainStore.save(data)
            storageError = nil
        } catch {
            storageError = "Could not save servers to the Keychain: \(error.localizedDescription)"
        }
    }

    private func persistSelection() {
        guard !persistenceDisabled else { return }
        if let id = selectedProfileID {
            UserDefaults.standard.set(id.uuidString, forKey: StorageKeys.selectedProfile)
        } else {
            UserDefaults.standard.removeObject(forKey: StorageKeys.selectedProfile)
        }
    }

    // MARK: Build-time lab defaults

    private struct BuildDefaultsSeed {
        let profiles: [ServerProfile]
        let changed: Bool
        let markerKey: String?
        let preferredProfileID: UUID?
    }

    /// Adds the endpoints embedded at build time (if any) to the saved profiles.
    /// A hashed marker in UserDefaults makes this a one-time seed per
    /// configuration, so deleting a preconfigured server is respected.
    private static func seedBuildDefaults(
        profiles: [ServerProfile],
        defaults: UserDefaults
    ) -> BuildDefaultsSeed {
        let token = KaliBuildDefaults.accessToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let endpoints = KaliBuildDefaults.endpoints
        guard !token.isEmpty, !endpoints.isEmpty else {
            return BuildDefaultsSeed(profiles: profiles, changed: false, markerKey: nil, preferredProfileID: nil)
        }

        let signature = token + "|" + endpoints.map { "\($0.name)=\($0.host)" }.joined(separator: ";")
        let digest = SHA256.hash(data: Data(signature.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        let markerKey = "kali.buildDefaultsSeed.v1.\(digest)"
        if defaults.bool(forKey: markerKey) {
            return BuildDefaultsSeed(profiles: profiles, changed: false, markerKey: markerKey, preferredProfileID: nil)
        }

        var updated = profiles
        var preferred: UUID?

        for endpoint in endpoints {
            guard let normalized = ServerProfile.normalizeHost(endpoint.host) else { continue }
            if let index = updated.firstIndex(where: { $0.normalizedHost == normalized }) {
                if updated[index].name == endpoint.name {
                    if updated[index].token != token {
                        updated[index].token = token
                    }
                    if preferred == nil {
                        preferred = updated[index].id
                    }
                }
            } else {
                let profile = ServerProfile(
                    name: endpoint.name,
                    host: normalized,
                    token: token,
                    note: "Preconfigured lab endpoint"
                )
                updated.append(profile)
                if preferred == nil {
                    preferred = profile.id
                }
            }
        }

        return BuildDefaultsSeed(
            profiles: updated,
            changed: updated != profiles,
            markerKey: markerKey,
            preferredProfileID: preferred
        )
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
