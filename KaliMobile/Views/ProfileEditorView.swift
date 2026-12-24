import SwiftUI

struct ProfileEditorView: View {
    @EnvironmentObject private var app: AppViewModel
    @Environment(\.dismiss) private var dismiss

    let profile: ServerProfile?

    @State private var name: String
    @State private var host: String
    @State private var token: String
    @State private var note: String
    @State private var showToken = false
    @State private var validationError: String?

    init(profile: ServerProfile?) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        _host = State(initialValue: profile?.host ?? "")
        _token = State(initialValue: profile?.token ?? "")
        _note = State(initialValue: profile?.note ?? "")
    }

    private var isEditing: Bool { profile != nil }

    var body: some View {
        NavigationStack {
            ZStack {
                KaliBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        introCard
                        detailsCard
                        tokenHelpCard
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
            }
            .navigationTitle(isEditing ? "Edit Server" : "Add Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(KaliTheme.backgroundElevated, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(KaliTheme.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                saveBar
            }
        }
    }

    // MARK: Sections

    private var introCard: some View {
        HStack(alignment: .top, spacing: 12) {
            KaliMark(size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(isEditing ? "Update your bridge connection" : "Connect a Kali Mobile Bridge")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                Text("The bridge runs on your Kali Linux host or in the Kali Docker container. The token stays in this device's Keychain.")
                    .font(.system(size: 12))
                    .foregroundStyle(KaliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .kaliCard(padding: 14, cornerRadius: 20)
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader("Connection details") {
                EmptyView()
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Server name", required: false, hint: "optional")
                TextField("My Kali Lab", text: $name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .modifier(EditorFieldStyle())
                Text("A label just for you, for example Home Lab or Work Tailnet.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Server address", required: true, hint: nil)
                TextField("http://192.168.1.50:8787", text: $host)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .modifier(EditorFieldStyle(monospaced: true))
                Text("IP address or hostname of the Kali host running the bridge (default port 8787). http:// is added automatically if you leave out the scheme.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Access token", required: true, hint: nil)
                HStack(spacing: 8) {
                    Group {
                        if showToken {
                            TextField("Paste access token", text: $token)
                        } else {
                            SecureField("Paste access token", text: $token)
                        }
                    }
                    .font(KaliTheme.mono(13, .medium))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(KaliTheme.textPrimary)
                    .tint(KaliTheme.accentBright)

                    Button {
                        showToken.toggle()
                    } label: {
                        Image(systemName: showToken ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(KaliTheme.accentBright)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showToken ? "Hide token" : "Show token")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(KaliTheme.backgroundElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(KaliTheme.border, lineWidth: 1)
                )
                Text("Paste the token generated by the bridge. It is sent only to the server address above.")
                    .font(.system(size: 11))
                    .foregroundStyle(KaliTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Note", required: false, hint: "optional")
                TextField("Tailscale address, lab VLAN, etc.", text: $note, axis: .vertical)
                    .lineLimit(1...3)
                    .textInputAutocapitalization(.sentences)
                    .modifier(EditorFieldStyle())
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private var tokenHelpCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("Find your token", subtitle: "Run one of these on the machine hosting the bridge.") {
                EmptyView()
            }
            commandRow(label: "Docker", command: "docker compose exec kali cat /data/token")
            commandRow(label: "Kali host", command: "cat ~/.config/kali-mobile/token")
            Text("Prefer a private network such as Tailscale instead of exposing port 8787 to the public internet.")
                .font(.system(size: 11))
                .foregroundStyle(KaliTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }

    private func commandRow(label: String, command: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(KaliTheme.textTertiary)
            Text(command)
                .font(KaliTheme.mono(12, .medium))
                .foregroundStyle(KaliTheme.accentBright)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(11)
        .background(KaliTheme.consoleBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(KaliTheme.border, lineWidth: 1)
        )
    }

    private func fieldLabel(_ title: String, required: Bool, hint: String?) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(KaliTheme.textSecondary)
            if required {
                Text("*")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(KaliTheme.accentBright)
            }
            if let hint {
                Text(hint)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(KaliTheme.textTertiary)
            }
        }
    }

    // MARK: Save bar

    private var saveBar: some View {
        VStack(spacing: 8) {
            if let validationError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 12))
                        .padding(.top, 1)
                    Text(validationError)
                        .font(.system(size: 12, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(KaliTheme.danger)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                save()
            } label: {
                Label(isEditing ? "Save & Reconnect" : "Save & Connect", systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(KaliPrimaryButtonStyle())
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(KaliTheme.backgroundElevated.opacity(0.97))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(KaliTheme.border)
                .frame(height: 1)
        }
    }

    // MARK: Saving

    private func save() {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty else {
            validationError = "Enter the address of the machine running the Kali Mobile Bridge."
            return
        }
        guard let normalized = ServerProfile.normalizeHost(trimmedHost), URL(string: normalized)?.host != nil else {
            validationError = "That server address is not valid. Use a full address such as http://192.168.1.50:8787."
            return
        }

        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else {
            validationError = "Paste the access token from your Kali bridge."
            return
        }
        guard trimmedToken.count >= 16 else {
            validationError = "That token looks too short. Paste the full token generated by the bridge."
            return
        }

        var updated = profile ?? ServerProfile(name: "", host: normalized, token: trimmedToken)
        updated.name = name
        updated.host = normalized
        updated.token = trimmedToken
        updated.note = note

        let saved = app.upsertProfile(updated)
        dismiss()
        Task {
            await app.connect(to: saved.id)
        }
    }
}

private struct EditorFieldStyle: ViewModifier {
    var monospaced = false

    func body(content: Content) -> some View {
        content
            .font(monospaced ? KaliTheme.mono(13, .medium) : Font.system(size: 14, weight: .medium))
            .foregroundStyle(KaliTheme.textPrimary)
            .tint(KaliTheme.accentBright)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(KaliTheme.backgroundElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(KaliTheme.border, lineWidth: 1)
            )
    }
}
