import SwiftUI

struct TerminalScreen: View {
    @EnvironmentObject private var app: AppViewModel
    @StateObject private var terminal = TerminalViewModel()
    @State private var overlayDismissed = false
    @State private var isVisible = false

    private struct AccessoryKey: Identifiable {
        let label: String
        let send: String
        var id: String { label }
    }

    private let accessoryKeys: [AccessoryKey] = [
        AccessoryKey(label: "esc", send: "\u{1B}"),
        AccessoryKey(label: "tab", send: "\t"),
        AccessoryKey(label: "ctrl-c", send: "\u{03}"),
        AccessoryKey(label: "ctrl-d", send: "\u{04}"),
        AccessoryKey(label: "ctrl-l", send: "\u{0C}"),
        AccessoryKey(label: "ctrl-z", send: "\u{1A}"),
        AccessoryKey(label: "↑", send: "\u{1B}[A"),
        AccessoryKey(label: "↓", send: "\u{1B}[B"),
        AccessoryKey(label: "←", send: "\u{1B}[D"),
        AccessoryKey(label: "→", send: "\u{1B}[C"),
        AccessoryKey(label: "|", send: "|"),
        AccessoryKey(label: "~", send: "~"),
        AccessoryKey(label: "/", send: "/"),
        AccessoryKey(label: "-", send: "-")
    ]

    var body: some View {
        ZStack {
            KaliTheme.consoleBackground
                .ignoresSafeArea()

            if let client = app.client, let profile = app.currentProfile {
                terminalContent(client: client, profile: profile)
            } else if app.connectionState.isConnecting {
                connectingState
            } else if let message = app.connectionState.failureMessage {
                failedState(message: message)
            } else {
                offlineState
            }
        }
        .onAppear {
            guard app.selectedTab == .terminal else { return }
            isVisible = true
            syncSession(force: false)
        }
        .onDisappear {
            isVisible = false
        }
        .onChange(of: app.selectedTab) { _, newTab in
            if newTab == .terminal {
                isVisible = true
                syncSession(force: false)
            } else {
                isVisible = false
            }
        }
        .onChange(of: app.terminalEpoch) { _, _ in
            // TabView keeps off-screen tabs alive. Only attach the terminal
            // when this tab is actually selected, otherwise every app launch
            // would start a hidden WebView load and watchdog cycle.
            guard isVisible, app.selectedTab == .terminal else { return }
            syncSession(force: true)
        }
        .onChange(of: app.connectionState) { _, newState in
            if app.client == nil {
                terminal.reset()
                if newState.isConnecting {
                    overlayDismissed = false
                }
            }
        }
        .onChange(of: app.terminalRequest) { _, request in
            guard let request else { return }
            guard let client = app.client else { return }
            if !terminal.state.isActive {
                overlayDismissed = false
                terminal.attach(client: client)
            }
            terminal.deliver(request)
        }
        .onChange(of: terminal.state) { _, newState in
            if newState.isActive {
                overlayDismissed = false
            }
        }
    }

    // MARK: Connected content

    private func terminalContent(client: KaliAPIClient, profile: ServerProfile) -> some View {
        VStack(spacing: 0) {
            header(client: client, profile: profile)

            ZStack {
                XTermView(model: terminal)
                    .background(KaliTheme.consoleBackground)

                if terminal.state.isConnecting || terminal.state == .idle {
                    openingOverlay
                }

                if let detail = terminal.state.detailMessage, !overlayDismissed {
                    sessionOverlay(detail: detail, isError: terminal.state.isFailed, client: client)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            accessoryBar
        }
    }

    private func header(client: KaliAPIClient, profile: ServerProfile) -> some View {
        HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(stateColor)
                        .frame(width: 8, height: 8)
                        .shadow(color: stateColor.opacity(0.8), radius: 4)
                    Text(terminal.state.label)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                        .lineLimit(1)
                }
                Text("\(profile.name) · \(profile.displayHost)")
                    .font(KaliTheme.mono(10, .medium))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 4)

            headerButton(icon: "eraser.fill", label: "Clear screen") {
                terminal.clearLocalScreen()
            }
            headerButton(icon: "doc.on.clipboard", label: "Paste from clipboard") {
                terminal.pasteFromClipboard()
            }
            headerButton(icon: "keyboard.fill", label: "Focus keyboard") {
                terminal.focus()
            }
            headerButton(icon: "arrow.clockwise", label: "Reconnect terminal") {
                overlayDismissed = false
                terminal.reconnect(client: client)
                if let request = app.terminalRequest {
                    terminal.deliver(request)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(KaliTheme.backgroundElevated)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(KaliTheme.border)
                .frame(height: 1)
        }
    }

    private func headerButton(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(KaliTheme.accentBright)
                .frame(width: 34, height: 34)
                .background(KaliTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(KaliTheme.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var openingOverlay: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(KaliTheme.accent)
            Text("Opening terminal session…")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(KaliTheme.textSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(KaliTheme.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(KaliTheme.border, lineWidth: 1)
        )
    }

    private func sessionOverlay(detail: String, isError: Bool, client: KaliAPIClient) -> some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea(edges: .bottom)

            VStack(spacing: 12) {
                Image(systemName: isError ? "exclamationmark.triangle.fill" : "terminal.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(isError ? KaliTheme.danger : KaliTheme.warning)
                Text(isError ? "Terminal error" : "Session ended")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button {
                        overlayDismissed = true
                    } label: {
                        Text("View output")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliSecondaryButtonStyle())

                    Button {
                        overlayDismissed = false
                        terminal.reconnect(client: client)
                        if let request = app.terminalRequest {
                            terminal.deliver(request)
                        }
                    } label: {
                        Label("Reconnect", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(KaliPrimaryButtonStyle())
                }
                .padding(.top, 2)
            }
            .padding(20)
            .frame(maxWidth: 330)
            .background(KaliTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(KaliTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.5), radius: 24, y: 10)
            .padding(.horizontal, 20)
        }
        .transition(.opacity)
    }

    private var accessoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(accessoryKeys) { key in
                    Button {
                        terminal.sendKey(key.send)
                    } label: {
                        Text(key.label)
                            .font(KaliTheme.mono(12, .bold))
                            .foregroundStyle(KaliTheme.textPrimary)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .background(KaliTheme.surfaceHigh, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(KaliTheme.border, lineWidth: 1)
                            )
                            .frame(minWidth: 42)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Send \(key.label)")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(KaliTheme.backgroundElevated)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(KaliTheme.border)
                .frame(height: 1)
        }
    }

    private var stateColor: Color {
        switch terminal.state {
        case .ready:
            return KaliTheme.success
        case .connecting:
            return KaliTheme.warning
        case .failed:
            return KaliTheme.danger
        case .closed:
            return KaliTheme.warning
        case .idle:
            return KaliTheme.textTertiary
        }
    }

    // MARK: No-connection states

    private var connectingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(KaliTheme.accent)
            Text("Connecting to your Kali server…")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text("The interactive terminal opens as soon as the bridge answers.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
    }

    private func failedState(message: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(KaliTheme.warning)
            Text("No connection to Kali")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button {
                    app.selectedTab = .settings
                } label: {
                    Text("Servers")
                        .frame(minWidth: 90)
                }
                .buttonStyle(KaliSecondaryButtonStyle())

                Button {
                    Task { await app.reconnect() }
                } label: {
                    Label("Retry", systemImage: "arrow.clockwise")
                }
                .buttonStyle(KaliPrimaryButtonStyle())
            }
            .padding(.top, 2)
        }
        .padding(26)
        .frame(maxWidth: 360)
        .kaliCard(padding: 0, cornerRadius: 24)
        .padding(.horizontal, 22)
    }

    private var offlineState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(KaliTheme.accent.opacity(0.14))
                    .frame(width: 74, height: 74)
                Image(systemName: "terminal.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(KaliTheme.accentBright)
            }
            Text("Terminal is offline")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text("Connect to your Kali server to open a real interactive shell with a full PTY, colors, tab completion, and interactive tools.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Button {
                    app.selectedTab = .guide
                } label: {
                    Text("Setup Guide")
                }
                .buttonStyle(KaliSecondaryButtonStyle())

                Button {
                    app.selectedTab = .settings
                } label: {
                    Label("Open Servers", systemImage: "server.rack")
                }
                .buttonStyle(KaliPrimaryButtonStyle())
            }
            .padding(.top, 2)
        }
        .padding(26)
        .frame(maxWidth: 360)
        .kaliCard(padding: 0, cornerRadius: 24)
        .padding(.horizontal, 22)
    }

    // MARK: Session sync

    private func syncSession(force: Bool) {
        guard let client = app.client else {
            terminal.reset()
            return
        }
        if force {
            overlayDismissed = false
            terminal.reconnect(client: client)
        } else {
            terminal.attach(client: client)
        }
        if let request = app.terminalRequest {
            terminal.deliver(request)
        }
    }
}
