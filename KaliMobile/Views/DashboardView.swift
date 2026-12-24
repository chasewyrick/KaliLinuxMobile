import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var app: AppViewModel
    @State private var showAddServer = false

    private let twoColumns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        ZStack {
            KaliBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    if let profile = app.currentProfile {
                        connectionCard(profile)
                        if app.isConnected, let status = app.status {
                            if !status.isKali {
                                nonKaliNotice(status)
                            }
                            overviewSection(status)
                            resourcesSection(status)
                            toolsSection(status)
                            quickActions
                        } else if app.connectionState.isConnecting {
                            connectingCard(profile)
                        } else if let message = app.connectionState.failureMessage {
                            failureCard(message)
                        } else {
                            readyToConnectCard(profile)
                        }
                    } else {
                        welcomeCard
                        gettingStartedCard
                    }

                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .refreshable {
                await app.refresh()
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showAddServer) {
            ProfileEditorView(profile: nil)
                .environmentObject(app)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            KaliMark(size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("KALI LINUX MOBILE")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(KaliTheme.accentBright)
                Text("Command Center")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)
            Button {
                app.selectedTab = .settings
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(KaliTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(KaliTheme.surface, in: Circle())
                    .overlay(Circle().stroke(KaliTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open servers and settings")
        }
    }

    // MARK: Connection card

    private func connectionCard(_ profile: ServerProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(profile.name)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(profile.displayHost)
                        .font(KaliTheme.mono(12, .medium))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 6)
                Menu {
                    ForEach(app.profiles) { item in
                        Button {
                            app.selectProfile(item.id)
                        } label: {
                            Label(
                                item.name,
                                systemImage: item.id == profile.id ? "checkmark.circle.fill" : "circle"
                            )
                        }
                    }
                    Divider()
                    Button {
                        app.selectedTab = .settings
                    } label: {
                        Label("Manage servers", systemImage: "server.rack")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(KaliTheme.textTertiary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Switch or manage servers")
            }

            HStack(spacing: 8) {
                dashboardStatusPill(app.connectionState)
                if app.isConnected, let checked = app.toolsCheckedAt {
                    Text("Checked \(KaliFormat.relative(checked))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(KaliTheme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }

            if app.isConnected, let status = app.status {
                HStack(spacing: 8) {
                    Label("\(status.user)@\(status.hostname)", systemImage: "person.fill")
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 4)
                    if let firstAddress = status.addresses.first {
                        Label(firstAddress, systemImage: "network")
                            .lineLimit(1)
                    }
                }
                .font(KaliTheme.mono(11, .medium))
                .foregroundStyle(KaliTheme.textSecondary)
            }

            HStack(spacing: 10) {
                Button {
                    app.selectedTab = .terminal
                } label: {
                    Label("Open Terminal", systemImage: "terminal.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KaliPrimaryButtonStyle())
                .disabled(!app.isConnected)
                .opacity(app.isConnected ? 1 : 0.45)

                Button {
                    Task { await app.reconnect() }
                } label: {
                    HStack(spacing: 7) {
                        if app.connectionState.isConnecting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(KaliTheme.textPrimary)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(app.connectionState.isConnecting ? "Connecting" : "Reconnect")
                    }
                }
                .buttonStyle(KaliSecondaryButtonStyle())
                .disabled(app.connectionState.isConnecting)
            }
        }
        .kaliCard(padding: 17, cornerRadius: 24, glow: app.isConnected)
    }

    private func dashboardStatusPill(_ state: ConnectionState) -> KaliPill {
        switch state {
        case .connected:
            return KaliPill(text: "Connected", icon: "checkmark.circle.fill", color: KaliTheme.success)
        case .connecting:
            return KaliPill(text: "Connecting", icon: "arrow.triangle.2.circlepath", color: KaliTheme.warning)
        case .failed:
            return KaliPill(text: "Connection failed", icon: "exclamationmark.triangle.fill", color: KaliTheme.danger)
        case .disconnected:
            return KaliPill(text: "Not connected", icon: "circle", color: KaliTheme.textSecondary)
        }
    }

    private func connectingCard(_ profile: ServerProfile) -> some View {
        HStack(spacing: 14) {
            ProgressView()
                .tint(KaliTheme.accent)
                .scaleEffect(1.1)
            VStack(alignment: .leading, spacing: 3) {
                Text("Opening a channel to \(profile.name)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text("Checking the bridge, host status, and installed Kali tools.")
                    .font(.system(size: 12))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func failureCard(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(KaliTheme.warning)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Could not reach your Kali bridge")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 9) {
                Button {
                    Task { await app.reconnect() }
                } label: {
                    Label("Try Again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(KaliPrimaryButtonStyle())

                Button {
                    app.selectedTab = .guide
                } label: {
                    Label("Troubleshoot", systemImage: "book.fill")
                }
                .buttonStyle(KaliSecondaryButtonStyle())

                Spacer(minLength: 0)
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func readyToConnectCard(_ profile: ServerProfile) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ready when you are")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text("Connect to \(profile.name) to check host status, detect installed tools, and unlock the interactive terminal.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                Task { await app.connect(to: profile.id) }
            } label: {
                Label("Connect to Kali", systemImage: "bolt.fill")
            }
            .buttonStyle(KaliPrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func nonKaliNotice(_ status: ServerStatus) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(KaliTheme.accentBright)
                .padding(.top, 1)
            Text("Connected to \(status.os), which does not identify as Kali Linux. Tools will still launch if their binaries are installed on this host.")
                .font(.system(size: 12))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(13)
        .background(KaliTheme.accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(KaliTheme.accent.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: Welcome (no servers yet)

    private var welcomeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 13) {
                KaliMark(size: 50)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Kali lab, in your pocket.")
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("A real Kali shell, a live status dashboard, and \(ToolCatalog.all.count) tool launch profiles — controlled from your iPhone.")
                        .font(.system(size: 13))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 9) {
                Button {
                    showAddServer = true
                } label: {
                    Label("Add Kali Server", systemImage: "plus.circle.fill")
                }
                .buttonStyle(KaliPrimaryButtonStyle())
                Spacer(minLength: 0)
            }
            Button {
                app.selectedTab = .guide
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "book.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text("See how to run Kali on your computer")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(KaliTheme.accentBright)
            }
            .buttonStyle(.plain)
        }
        .kaliCard(padding: 18, cornerRadius: 24, glow: true)
    }

    private var gettingStartedCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            SectionHeader("How it works", subtitle: "Three steps to a working pocket Kali lab") {
                EmptyView()
            }
            stepRow(
                number: "1",
                title: "Run Kali somewhere",
                text: "Start the included Docker container on a PC or NAS, or install the bridge on a Kali VM, laptop, or VPS. A Kali NetHunter device is not required."
            )
            stepRow(
                number: "2",
                title: "Copy the bridge address and token",
                text: "Docker prints the token the first time it starts. With Docker Desktop, run: docker compose exec kali cat /data/token"
            )
            stepRow(
                number: "3",
                title: "Add the server and connect",
                text: "Enter the address and token, then open the Terminal tab or launch any tool from Tools."
            )
            Text("Apple's iOS sandbox does not allow a full Kali Linux OS to run inside a normal app. Kali Linux Mobile is the native client and launcher for a real Kali host that you control.")
                .font(.system(size: 11))
                .foregroundStyle(KaliTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func stepRow(number: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text(number)
                .font(KaliTheme.mono(12, .bold))
                .foregroundStyle(Color(hex: 0x04111F))
                .frame(width: 24, height: 24)
                .background(KaliTheme.accentGradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: System overview

    private func overviewSection(_ status: ServerStatus) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionHeader("System", subtitle: "Live from your Kali bridge") {
                EmptyView()
            }
            LazyVGrid(columns: twoColumns, spacing: 10) {
                DashboardStatTile(
                    icon: "desktopcomputer",
                    tint: KaliTheme.accent,
                    title: "Host",
                    value: status.hostname,
                    detail: status.addresses.first ?? "No IPv4 address"
                )
                DashboardStatTile(
                    icon: "shippingbox.fill",
                    tint: KaliTheme.cyan,
                    title: "System",
                    value: systemTitle(status),
                    detail: status.kernel
                )
                DashboardStatTile(
                    icon: "clock.fill",
                    tint: KaliTheme.violet,
                    title: "Uptime",
                    value: KaliFormat.uptime(status.uptimeSeconds),
                    detail: "User \(status.user)"
                )
                DashboardStatTile(
                    icon: "cpu",
                    tint: KaliTheme.warning,
                    title: "Platform",
                    value: status.cpuCount.map { "\($0) vCPU" } ?? "Linux",
                    detail: "\(status.architecture) · \(shellName(status.shell))"
                )
            }
        }
    }

    private func systemTitle(_ status: ServerStatus) -> String {
        if status.isKali {
            if let version = status.kaliVersion, !version.isEmpty {
                return "Kali \(version)"
            }
            return "Kali Linux"
        }
        return status.os
    }

    private func shellName(_ path: String) -> String {
        let name = URL(fileURLWithPath: path).lastPathComponent
        return name.isEmpty ? path : name
    }

    // MARK: Resources

    private func resourcesSection(_ status: ServerStatus) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader("Resources", subtitle: "Memory, storage, and network on \(status.hostname)") {
                EmptyView()
            }
            if let memory = status.memory {
                resourceRow(
                    icon: "memorychip",
                    title: "Memory",
                    detail: "\(KaliFormat.bytes(memory.usedBytes)) of \(KaliFormat.bytes(memory.totalBytes)) used",
                    percent: memory.percent,
                    tint: usageTint(memory.percent, normal: KaliTheme.accent)
                )
            }
            if status.memory != nil && status.disk != nil {
                Rectangle()
                    .fill(KaliTheme.border)
                    .frame(height: 1)
            }
            if let disk = status.disk {
                resourceRow(
                    icon: "internaldrive.fill",
                    title: "Disk",
                    detail: "\(KaliFormat.bytes(disk.used)) of \(KaliFormat.bytes(disk.total)) used · \(KaliFormat.bytes(disk.free)) free",
                    percent: disk.percent,
                    tint: usageTint(disk.percent, normal: KaliTheme.cyan)
                )
            }
            if status.memory == nil && status.disk == nil {
                Text("This host did not report memory or disk statistics.")
                    .font(.system(size: 12))
                    .foregroundStyle(KaliTheme.textSecondary)
            }
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "network")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(KaliTheme.accentBright)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Addresses")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(KaliTheme.textSecondary)
                    Text(status.addresses.isEmpty ? "No non-loopback IPv4 address reported" : status.addresses.joined(separator: "  ·  "))
                        .font(KaliTheme.mono(11, .medium))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func resourceRow(icon: String, title: String, detail: String, percent: Double, tint: Color) -> some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tint.opacity(0.14))
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                Spacer(minLength: 4)
                Text(KaliFormat.percent(percent))
                    .font(KaliTheme.mono(14, .bold))
                    .foregroundStyle(tint)
            }
            KaliProgressBar(value: percent / 100.0, tint: tint)
        }
    }

    private func usageTint(_ percent: Double, normal: Color) -> Color {
        if percent >= 92 {
            return KaliTheme.danger
        }
        if percent >= 82 {
            return KaliTheme.warning
        }
        return normal
    }

    // MARK: Toolbox

    private func toolsSection(_ status: ServerStatus) -> some View {
        let installed = app.installedToolCount
        let total = app.toolCount
        let fraction = total > 0 ? Double(installed) / Double(total) : 0

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Toolbox")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text("Installed tools detected on \(status.hostname)")
                        .font(.system(size: 12))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 6)
                Text("\(installed)/\(total)")
                    .font(KaliTheme.mono(17, .bold))
                    .foregroundStyle(KaliTheme.accentBright)
            }

            KaliProgressBar(value: fraction, tint: KaliTheme.accent)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ToolCatalog.categories) { category in
                        categoryPill(category)
                    }
                }
                .padding(.vertical, 1)
            }

            if installed < total {
                Text(status.isKali
                     ? "Need more tools? On Kali run: sudo apt install kali-linux-headless — or install individual packages, then pull to refresh."
                     : "This host is not Kali, so most Kali tools are unavailable here. Connect a Kali host or run the Docker container for the full toolset.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                app.selectedTab = .tools
            } label: {
                Label("Browse Tools", systemImage: "wrench.and.screwdriver.fill")
            }
            .buttonStyle(KaliPrimaryButtonStyle())
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func categoryPill(_ category: ToolCategory) -> some View {
        let tools = ToolCatalog.tools(in: category)
        let installed = tools.filter { app.isToolInstalled($0) }.count
        return HStack(spacing: 5) {
            Image(systemName: category.icon)
                .font(.system(size: 9, weight: .bold))
            Text("\(category.shortName) \(installed)/\(tools.count)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(category.tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(category.tint.opacity(0.10), in: Capsule())
        .overlay(Capsule().stroke(category.tint.opacity(0.22), lineWidth: 1))
    }

    // MARK: Quick actions

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionHeader("Shortcuts") {
                EmptyView()
            }
            LazyVGrid(columns: twoColumns, spacing: 10) {
                DashboardQuickAction(icon: "terminal.fill", title: "Terminal", subtitle: "Interactive PTY shell", tint: KaliTheme.accent) {
                    app.selectedTab = .terminal
                }
                DashboardQuickAction(icon: "wrench.and.screwdriver.fill", title: "Tools", subtitle: "\(app.toolCount) launch profiles", tint: KaliTheme.cyan) {
                    app.selectedTab = .tools
                }
                DashboardQuickAction(icon: "book.fill", title: "Field Guide", subtitle: "Setup, Tailscale, safety", tint: KaliTheme.violet) {
                    app.selectedTab = .guide
                }
                DashboardQuickAction(icon: "server.rack", title: "Servers", subtitle: "Manage connections", tint: KaliTheme.warning) {
                    app.selectedTab = .settings
                }
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 5) {
            Text("Kali Linux Mobile 1.0.0 · Independent project, not affiliated with Offensive Security.")
                .font(.system(size: 10))
                .foregroundStyle(KaliTheme.textTertiary)
                .multilineTextAlignment(.center)
            Text("Use only on systems and networks you own or are explicitly authorized to test.")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(KaliTheme.textTertiary.opacity(0.9))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}

// MARK: - Supporting views

private struct DashboardStatTile: View {
    let icon: String
    let tint: Color
    let title: String
    let value: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tint.opacity(0.15))
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 27, height: 27)
                Text(title.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(KaliTheme.textTertiary)
            }
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
            Text(detail)
                .font(.system(size: 11))
                .foregroundStyle(KaliTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(KaliTheme.surface.opacity(0.94))
                .overlay(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .stroke(KaliTheme.border, lineWidth: 1)
                )
        )
    }
}

private struct DashboardQuickAction: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(0.15))
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .fill(KaliTheme.surface.opacity(0.94))
                    .overlay(
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(KaliTheme.border, lineWidth: 1)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
