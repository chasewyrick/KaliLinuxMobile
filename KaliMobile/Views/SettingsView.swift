import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var app: AppViewModel

    @State private var showAddServer = false
    @State private var editingProfile: ServerProfile?
    @State private var profileToDelete: ServerProfile?
    @State private var showResetConfirm = false
    @State private var showSafetyNotice = false

    var body: some View {
        ZStack {
            KaliBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if let storageError = app.storageError {
                        storageErrorBanner(storageError)
                    }
                    if app.profiles.isEmpty {
                        emptyCard
                    } else {
                        ForEach(app.profiles) { profile in
                            profileCard(profile)
                        }
                        addServerButton
                    }
                    privacyCard
                    safetyCard
                    aboutCard
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showAddServer) {
            ProfileEditorView(profile: nil)
                .environmentObject(app)
        }
        .sheet(item: $editingProfile) { profile in
            ProfileEditorView(profile: profile)
                .environmentObject(app)
        }
        .sheet(isPresented: $showSafetyNotice) {
            SafetyNoticeSheet()
        }
        .alert(
            "Delete server?",
            isPresented: Binding(
                get: { profileToDelete != nil },
                set: { if !$0 { profileToDelete = nil } }
            ),
            presenting: profileToDelete
        ) { profile in
            Button("Delete", role: .destructive) {
                app.deleteProfile(profile.id)
                profileToDelete = nil
            }
            Button("Cancel", role: .cancel) {
                profileToDelete = nil
            }
        } message: { profile in
            Text("Remove \(profile.name) and its saved token from this iPhone?")
        }
        .alert("Reset authorization notice?", isPresented: $showResetConfirm) {
            Button("Reset", role: .destructive) {
                app.resetAuthorization()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will need to confirm the authorized-use notice again before using the app. Your saved servers stay on this device.")
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("SERVERS")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.8)
                    .foregroundStyle(KaliTheme.accentBright)
                Text("Your Kali")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text("Saved bridge connections. Tokens live in the iOS Keychain.")
                    .font(.system(size: 12))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .padding(.top, 2)
            }
            Spacer(minLength: 8)
            Button {
                showAddServer = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color(hex: 0x04111F))
                    .frame(width: 40, height: 40)
                    .background(KaliTheme.accentGradient, in: Circle())
                    .shadow(color: KaliTheme.accent.opacity(0.35), radius: 12, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add server")
        }
    }

    private func storageErrorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(KaliTheme.warning)
                .padding(.top, 1)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(KaliTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                app.storageError = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(KaliTheme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(13)
        .background(KaliTheme.warning.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(KaliTheme.warning.opacity(0.26), lineWidth: 1)
        )
    }

    // MARK: Empty state

    private var emptyCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(KaliTheme.accent.opacity(0.14))
                    .frame(width: 68, height: 68)
                Image(systemName: "server.rack")
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundStyle(KaliTheme.accentBright)
            }
            Text("Add your first Kali server")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
            Text("Run the Kali Mobile Bridge on a Kali Linux machine or in the included Docker container, then connect the app to it.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 9) {
                Button {
                    showAddServer = true
                } label: {
                    Label("Add Kali Server", systemImage: "plus.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KaliPrimaryButtonStyle())

                Button {
                    app.selectedTab = .guide
                } label: {
                    Label("Read the Setup Guide", systemImage: "book.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(KaliSecondaryButtonStyle())
            }
            .padding(.top, 2)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .kaliCard(padding: 0, cornerRadius: 24, glow: true)
    }

    private var addServerButton: some View {
        Button {
            showAddServer = true
        } label: {
            Label("Add another server", systemImage: "plus.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(KaliSecondaryButtonStyle())
    }

    // MARK: Profile card

    private func profileCard(_ profile: ServerProfile) -> some View {
        let isSelected = app.currentProfile?.id == profile.id
        let state: ConnectionState = isSelected ? app.connectionState : .disconnected

        return VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill((isSelected ? KaliTheme.accent : KaliTheme.textTertiary).opacity(0.15))
                    Image(systemName: "server.rack")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(isSelected ? KaliTheme.accentBright : KaliTheme.textSecondary)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.name)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(KaliTheme.textPrimary)
                            .lineLimit(1)
                        if isSelected {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(KaliTheme.accentBright)
                        }
                    }
                    Text(profile.displayHost)
                        .font(KaliTheme.mono(11, .medium))
                        .foregroundStyle(KaliTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !profile.note.isEmpty {
                        Text(profile.note)
                            .font(.system(size: 11))
                            .foregroundStyle(KaliTheme.textTertiary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)

                Menu {
                    Button {
                        editingProfile = profile
                    } label: {
                        Label("Edit server", systemImage: "pencil")
                    }
                    Button(role: .destructive) {
                        profileToDelete = profile
                    } label: {
                        Label("Delete server", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(KaliTheme.textTertiary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Server actions")
            }

            HStack(spacing: 8) {
                if isSelected {
                    connectionPill(state)
                } else {
                    KaliPill(text: "Saved", icon: "bookmark.fill", color: KaliTheme.textSecondary)
                }
                Text("Last connected \(KaliFormat.relative(profile.lastConnectedAt))")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 2)
            }

            HStack(spacing: 8) {
                if isSelected {
                    selectedActions(profile: profile, state: state)
                } else {
                    smallButton("Connect", icon: "bolt.fill", tint: KaliTheme.accent, filled: true) {
                        app.selectProfile(profile.id)
                    }
                    smallButton("Edit", icon: "pencil") {
                        editingProfile = profile
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .kaliCard(padding: 16, cornerRadius: 22, glow: isSelected && state.isConnected)
    }

    @ViewBuilder
    private func selectedActions(profile: ServerProfile, state: ConnectionState) -> some View {
        switch state {
        case .connected:
            smallButton("Reconnect", icon: "arrow.clockwise") {
                Task { await app.reconnect() }
            }
            smallButton("Disconnect", icon: "xmark.circle", destructive: true) {
                app.disconnect(clearStatus: true)
            }
        case .connecting:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                    .tint(KaliTheme.accent)
                Text("Connecting…")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(KaliTheme.textSecondary)
            }
            Spacer(minLength: 0)
            smallButton("Cancel", icon: "xmark", destructive: true) {
                app.disconnect(clearStatus: true)
            }
        case .failed:
            smallButton("Retry", icon: "arrow.clockwise", tint: KaliTheme.accent, filled: true) {
                Task { await app.reconnect() }
            }
            smallButton("Edit", icon: "pencil") {
                editingProfile = profile
            }
        case .disconnected:
            smallButton("Connect", icon: "bolt.fill", tint: KaliTheme.accent, filled: true) {
                Task { await app.connect(to: profile.id) }
            }
            smallButton("Edit", icon: "pencil") {
                editingProfile = profile
            }
        }
    }

    private func connectionPill(_ state: ConnectionState) -> KaliPill {
        switch state {
        case .connected:
            return KaliPill(text: "Connected", icon: "checkmark.circle.fill", color: KaliTheme.success)
        case .connecting:
            return KaliPill(text: "Connecting", icon: "arrow.triangle.2.circlepath", color: KaliTheme.warning)
        case .failed:
            return KaliPill(text: "Failed", icon: "exclamationmark.triangle.fill", color: KaliTheme.danger)
        case .disconnected:
            return KaliPill(text: "Not connected", icon: "circle", color: KaliTheme.textSecondary)
        }
    }

    private func smallButton(
        _ title: String,
        icon: String,
        tint: Color = KaliTheme.accent,
        filled: Bool = false,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .lineLimit(1)
            }
            .foregroundStyle(filled ? Color(hex: 0x04111F) : (destructive ? KaliTheme.danger : KaliTheme.textPrimary))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(filled ? tint : KaliTheme.surfaceHigh, in: Capsule())
            .overlay(
                Capsule().stroke(
                    filled ? Color.clear : (destructive ? KaliTheme.danger.opacity(0.35) : KaliTheme.border),
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Info cards

    private var privacyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Privacy & storage") {
                EmptyView()
            }
            infoRow(
                icon: "key.fill",
                tint: KaliTheme.accent,
                title: "Keychain-protected credentials",
                text: "Server addresses, notes, and access tokens are stored in this device's Keychain and are not synced to iCloud by this app."
            )
            infoRow(
                icon: "network",
                tint: KaliTheme.cyan,
                title: "Direct to your bridge",
                text: "The app only talks to the Kali Mobile Bridge URL you configure. There is no analytics service, account, or third-party backend."
            )
            infoRow(
                icon: "lock.shield.fill",
                tint: KaliTheme.warning,
                title: "Use a private network",
                text: "Plain http:// and ws:// are convenient on a trusted LAN. For remote access, use Tailscale or put the bridge behind HTTPS with a trusted certificate."
            )
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private var safetyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("Legal & safety") {
                EmptyView()
            }
            Text("Kali Linux Mobile is for authorized security testing, labs, and learning. Always confirm you have permission before running any tool against a system or network.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                smallButton("Read authorized-use notice", icon: "doc.text.fill") {
                    showSafetyNotice = true
                }
                smallButton("Reset acknowledgment", icon: "arrow.counterclockwise", destructive: true) {
                    showResetConfirm = true
                }
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("About") {
                EmptyView()
            }
            HStack(spacing: 12) {
                KaliMark(size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Kali Linux Mobile")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                    Text("Version 1.0.0 (1)")
                        .font(KaliTheme.mono(11, .medium))
                        .foregroundStyle(KaliTheme.textSecondary)
                }
            }
            Text("A native iOS console and tool launcher for a Kali Linux host that you run. The iPhone does not run Kali Linux itself; the app controls your bridge over an authenticated connection.")
                .font(.system(size: 12))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if let repoURL = URL(string: "https://github.com/chasewyrick/KaliLinuxMobile") {
                Link(destination: repoURL) {
                    HStack(spacing: 8) {
                        Image(systemName: "link")
                            .font(.system(size: 12, weight: .bold))
                        Text("Source, setup guide & container files")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(KaliTheme.accentBright)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(KaliTheme.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(KaliTheme.accent.opacity(0.22), lineWidth: 1)
                    )
                }
            }
            Text("Independent project. Not affiliated with or endorsed by Offensive Security or the Kali Linux project. Kali is a trademark of Offensive Security.")
                .font(.system(size: 11))
                .foregroundStyle(KaliTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func infoRow(icon: String, tint: Color, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 3) {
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
}
