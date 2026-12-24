import SwiftUI
import UIKit

struct GuideView: View {
    @EnvironmentObject private var app: AppViewModel

    var body: some View {
        ZStack {
            KaliBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    architectureCard

                    GuideCard(
                        icon: "bolt.fill",
                        tint: KaliTheme.accent,
                        title: "Quick start with Docker",
                        subtitle: "The fastest way to get a real Kali host running on your computer or NAS.",
                        initiallyExpanded: true
                    ) {
                        quickStartContent
                    }

                    GuideCard(
                        icon: "shippingbox.fill",
                        tint: KaliTheme.cyan,
                        title: "Install directly on Kali",
                        subtitle: "For a Kali VM, laptop, VPS, or a wireless testing rig with a USB adapter.",
                        initiallyExpanded: false
                    ) {
                        hostInstallContent
                    }

                    GuideCard(
                        icon: "lock.shield.fill",
                        tint: KaliTheme.violet,
                        title: "Tailscale & remote access",
                        subtitle: "Reach your Kali lab from anywhere without exposing port 8787 to the internet.",
                        initiallyExpanded: false
                    ) {
                        remoteContent
                    }

                    GuideCard(
                        icon: "wrench.and.screwdriver.fill",
                        tint: KaliTheme.warning,
                        title: "Troubleshooting",
                        subtitle: "Fixes for the most common connection, token, terminal, and missing-tool issues.",
                        initiallyExpanded: false
                    ) {
                        troubleshootingContent
                    }

                    GuideCard(
                        icon: "checkmark.shield.fill",
                        tint: KaliTheme.success,
                        title: "Safety, scope & limitations",
                        subtitle: "What this app can and cannot do, and how to stay on the right side of authorization.",
                        initiallyExpanded: false
                    ) {
                        safetyContent
                    }

                    footer
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("FIELD GUIDE")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.8)
                        .foregroundStyle(KaliTheme.accentBright)
                    Text("Setup Guide")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                        .foregroundStyle(KaliTheme.textPrimary)
                }
                Spacer()
                if app.isConnected {
                    KaliPill(text: "Bridge online", icon: "checkmark.circle.fill", color: KaliTheme.success)
                        .padding(.top, 4)
                }
            }
            Text("From zero to a working pocket Kali lab: run Kali on a machine you control, start the bridge, and connect this app.")
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Architecture

    private var architectureCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 6) {
                architectureNode(icon: "iphone", title: "This iPhone", subtitle: "Kali Linux Mobile", tint: KaliTheme.accent)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(KaliTheme.textTertiary)
                architectureNode(icon: "lock.shield.fill", title: "Bridge", subtitle: ":8787 + token", tint: KaliTheme.cyan)
                Image(systemName: "arrow.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(KaliTheme.textTertiary)
                architectureNode(icon: "terminal.fill", title: "Kali Linux", subtitle: "shell + tools", tint: KaliTheme.success)
            }

            Text("The iPhone app is the screen, keyboard, dashboard, and tool launcher. The real work — shells, scans, wordlists, and tools — happens on your Kali host. iOS does not allow a full Kali Linux OS to run inside a normal App Store-style app, so the bridge is what makes the full Kali toolset usable from your phone.")
                .font(.system(size: 12))
                .foregroundStyle(KaliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .kaliCard(padding: 15, cornerRadius: 20, glow: true)
    }

    private func architectureNode(icon: String, title: String, subtitle: String, tint: Color) -> some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 38, height: 38)
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(KaliTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(subtitle)
                .font(.system(size: 9))
                .foregroundStyle(KaliTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Quick start

    @ViewBuilder
    private var quickStartContent: some View {
        GuideStep(number: "1", title: "Start Kali in Docker") {
            GuideParagraph("On a computer with Docker Desktop or Docker Engine, clone the project and build the Kali container. The first build downloads the Kali rolling base and the headless toolset, so it can take several minutes.")
            GuideCodeBlock(command: "git clone https://github.com/chasewyrick/KaliLinuxMobile.git\ncd KaliLinuxMobile\ndocker compose up -d --build")
        }

        GuideStep(number: "2", title: "Copy the access token") {
            GuideParagraph("The bridge generates a random token on first start and keeps it in the kali-mobile-data volume. Read it with:")
            GuideCodeBlock(command: "docker compose exec kali cat /data/token")
            GuideParagraph("To confirm the container started and see the bridge banner, check its logs:")
            GuideCodeBlock(command: "docker compose logs kali | head -n 20")
        }

        GuideStep(number: "3", title: "Find your Kali address") {
            GuideParagraph("Use the LAN IP of the machine running Docker (for example 192.168.1.50) or its Tailscale IP (100.x.y.z). Your server address is:")
            GuideCodeBlock(command: "http://<that-ip>:8787")
            GuideParagraph("Keep the iPhone and the Kali host on the same trusted Wi-Fi, or connect both to the same Tailscale tailnet.")
        }

        GuideStep(number: "4", title: "Add the server in this app") {
            GuideParagraph("Open the Servers tab, tap +, paste the address and token, and tap Save & Connect. When the dashboard turns green, open the Terminal tab and try:")
            GuideCodeBlock(command: "uname -a && nmap --version")
            GuideParagraph("If nmap is not installed yet, install the default Kali toolset inside the container:")
            GuideCodeBlock(command: "docker compose exec kali sudo apt update\ndocker compose exec kali sudo apt install -y kali-linux-headless")
            GuideParagraph("Then pull down on the Home tab to refresh the installed-tool check.")
        }
    }

    // MARK: Host install

    @ViewBuilder
    private var hostInstallContent: some View {
        GuideParagraph("If you already have Kali Linux (a VM, bare-metal laptop, VPS, or WSL2), install the bridge and the default headless tools directly on it. Run these commands on the Kali host:")
        GuideCodeBlock(command: "git clone https://github.com/chasewyrick/KaliLinuxMobile.git\ncd KaliLinuxMobile\nbash scripts/setup-kali.sh")
        GuideParagraph("The script installs python3-aiohttp and kali-linux-headless, copies the bridge to ~/.local/share/kali-mobile, generates ~/.config/kali-mobile/token, and enables a systemd user service named kali-mobile-bridge. It prints the exact server URL and token at the end.")
        GuideBullet("Skip the large tool install with: bash scripts/setup-kali.sh --no-tools")
        GuideBullet("Add extra packages with: bash scripts/setup-kali.sh --extras \"kali-tools-web seclists wordlists\"")
        GuideBullet("Choose another port with: bash scripts/setup-kali.sh --port 9000")
        GuideParagraph("Prefer to run the bridge by hand? Install python3-aiohttp, then start it as your user:")
        GuideCodeBlock(command: "sudo apt install -y python3-aiohttp\npython3 bridge/kali_bridge.py --host 0.0.0.0 --port 8787")
        GuideParagraph("The token is created at ~/.config/kali-mobile/token if it does not exist. To use a built-in wireless adapter or capture real Wi-Fi traffic, install the bridge on the Kali machine that has the adapter; Docker containers on macOS/Windows cannot see host Wi-Fi radios.")
    }

    // MARK: Remote access

    @ViewBuilder
    private var remoteContent: some View {
        GuideParagraph("The bridge speaks plain HTTP and WebSocket with bearer-token authentication. That is fine on a trusted LAN. For access from cellular data or untrusted networks, put both devices on a private Tailscale tailnet so traffic is encrypted by WireGuard.")
        GuideStep(number: "1", title: "Install Tailscale") {
            GuideParagraph("Install Tailscale on the Kali host (or the Docker host) and on your iPhone, then sign both in to the same tailnet.")
        }
        GuideStep(number: "2", title: "Use the Tailscale IP") {
            GuideParagraph("On the host, run `tailscale ip -4` and use that 100.x.y.z address in the app:")
            GuideCodeBlock(command: "http://100.x.y.z:8787")
            GuideParagraph("No router port forwarding is needed. MagicDNS names such as http://kali-lab:8787 also work if your tailnet uses MagicDNS.")
        }
        GuideStep(number: "3", title: "Optional HTTPS with Tailscale Serve") {
            GuideParagraph("For a trusted HTTPS certificate on the tailnet, serve the local bridge port through Tailscale Serve on the host:")
            GuideCodeBlock(command: "tailscale serve --bg 8787\ntailscale serve status")
            GuideParagraph("Then enter the https://<machine>.<tailnet>.ts.net address in the app. The terminal automatically switches to secure WebSockets (wss://).")
        }
        GuideParagraph("Do not expose port 8787 directly to the public internet. The token is the only authentication gate; anyone who has it can run commands as your Kali user.")
    }

    // MARK: Troubleshooting

    @ViewBuilder
    private var troubleshootingContent: some View {
        GuideTroubleshootingItem(
            icon: "wifi.exclamationmark",
            title: "The app cannot connect",
            text: "Confirm the bridge is running: `docker compose ps`. On the Docker host, `curl http://127.0.0.1:8787/` should return a small JSON banner. From the iPhone, the address must use the host's LAN or Tailscale IP — not 127.0.0.1. Check that port 8787 is allowed through the host firewall (UFW, firewalld, Windows Defender, or Docker Desktop settings). Guest Wi-Fi and some VPNs enable client isolation; put both devices on the same Tailscale tailnet if needed."
        )
        GuideTroubleshootingItem(
            icon: "key.slash.fill",
            title: "The access token was rejected",
            text: "Copy the token again with `docker compose exec kali cat /data/token` (or `cat ~/.config/kali-mobile/token` on a host install). The app trims spaces, but make sure you copied the whole line. If you deliberately reset the token with `docker compose down -v`, update it in the app's server settings too."
        )
        GuideTroubleshootingItem(
            icon: "terminal.fill",
            title: "Terminal error or keeps reconnecting",
            text: "The terminal uses a one-time ticket and a WebSocket at /ws/terminal. Check that nothing between the phone and the bridge blocks WebSocket upgrades (reverse proxies must forward Upgrade and Connection headers). Pull the bridge logs with `docker compose logs kali`. If the shell exits immediately, confirm /bin/bash exists in the container and check the disk is not full."
        )
        GuideTroubleshootingItem(
            icon: "shippingbox.fill",
            title: "A tool is marked Missing",
            text: "The container starts with `kali-linux-headless`, which covers the default command-line toolset. For extra categories, install packages on the Kali host — for example `kali-tools-web`, `kali-tools-wireless`, `seclists`, or `wordlists` — then pull to refresh on the Home tab. With Docker, add packages to KALI_PACKAGES and rebuild so they survive container recreation."
        )
        GuideTroubleshootingItem(
            icon: "doc.on.doc.fill",
            title: "Wordlists are missing",
            text: "Kali ships rockyou.txt.gz compressed. On a host install run `sudo gunzip /usr/share/wordlists/rockyou.txt.gz`. In Docker run `docker compose exec kali sudo gunzip /usr/share/wordlists/rockyou.txt.gz`. Install wordlists and seclists with apt if the directories do not exist."
        )
        GuideTroubleshootingItem(
            icon: "wifi",
            title: "Monitor mode or packet capture does not see traffic",
            text: "Docker Desktop on macOS and Windows runs in a VM and cannot access the host's Wi-Fi radio or arbitrary LAN broadcast traffic. For wireless, ARP, and sniffing labs, run the bridge directly on a Kali machine with a compatible USB adapter, or pass the adapter through to Docker on Linux. Tools that need root should be run with sudo in the terminal (most profiles already include it)."
        )
        GuideTroubleshootingItem(
            icon: "keyboard.fill",
            title: "Typing in the terminal",
            text: "Tap inside the terminal to bring up the iOS keyboard. The key row above the tab bar sends Esc, Tab, Ctrl+C, Ctrl+D, Ctrl+L, Ctrl+Z, and arrows without leaving the keyboard. For commands that prompt for a password (sudo, ssh, hydra), type it in the terminal and press Enter; the prompt stays inside the terminal."
        )
    }

    // MARK: Safety

    @ViewBuilder
    private var safetyContent: some View {
        GuideParagraph("Kali Linux Mobile is a remote client for a Kali host that you run. It does not contain Kali Linux, and no tool runs on the iPhone itself.")
        GuideBullet("Only test systems, accounts, applications, and networks that you own or have explicit written authorization to test.")
        GuideBullet("Use the right engagement scope: scanning and exploitation modules can be logged, disrupt services, or lock accounts.")
        GuideBullet("Wireless monitoring, ARP spoofing, poisoning, and traffic interception require extra care and usually an isolated lab network.")
        GuideBullet("Prefer a trusted LAN or a private tailnet. Use HTTPS (Tailscale Serve or a reverse proxy you control) when traffic leaves a network you trust.")
        GuideBullet("Server details and tokens are stored in this iPhone's Keychain. The app has no account system or analytics backend.")
        GuideParagraph("Kali Linux Mobile is an independent project and is not affiliated with or endorsed by Offensive Security or the Kali Linux project. Kali is a trademark of Offensive Security.")
        Button {
            app.selectedTab = .settings
        } label: {
            Label("Open Servers & legal notice", systemImage: "server.rack")
        }
        .buttonStyle(KaliSecondaryButtonStyle())
        .padding(.top, 2)
    }

    private var footer: some View {
        Text("Kali Linux Mobile 1.0.0 · Setup guide")
            .font(.system(size: 10))
            .foregroundStyle(KaliTheme.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
    }
}

// MARK: - Guide building blocks

private struct GuideCard<Content: View>: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    let content: () -> Content

    @State private var expanded: Bool

    init(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        initiallyExpanded: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.icon = icon
        self.tint = tint
        self.title = title
        self.subtitle = subtitle
        self.content = content
        _expanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    expanded.toggle()
                }
            } label: {
                HStack(spacing: 11) {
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
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(KaliTheme.textPrimary)
                        Text(subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(KaliTheme.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(KaliTheme.textTertiary)
                        .frame(width: 24, height: 24)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 13) {
                    Rectangle()
                        .fill(KaliTheme.border)
                        .frame(height: 1)
                    content()
                }
                .padding(.top, 13)
            }
        }
        .kaliCard(padding: 16, cornerRadius: 20)
    }
}

private struct GuideStep<Content: View>: View {
    let number: String
    let title: String
    let content: () -> Content

    init(number: String, title: String, @ViewBuilder content: @escaping () -> Content) {
        self.number = number
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Text(number)
                    .font(KaliTheme.mono(11, .bold))
                    .foregroundStyle(Color(hex: 0x04111F))
                    .frame(width: 22, height: 22)
                    .background(KaliTheme.accentGradient, in: Circle())
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
            }
            VStack(alignment: .leading, spacing: 9) {
                content()
            }
            .padding(.leading, 31)
        }
    }
}

private struct GuideParagraph: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(.init(text))
            .font(.system(size: 13))
            .foregroundStyle(KaliTheme.textSecondary)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GuideBullet: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(KaliTheme.accent)
                .frame(width: 5, height: 5)
                .padding(.top, 6)
            Text(.init(text))
                .font(.system(size: 13))
                .foregroundStyle(KaliTheme.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct GuideCodeBlock: View {
    let command: String
    @State private var copied = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(command)
                .font(KaliTheme.mono(11.5, .medium))
                .foregroundStyle(KaliTheme.accentBright)
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 2)
            Button {
                UIPasteboard.general.string = command
                copied = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    copied = false
                }
            } label: {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(copied ? KaliTheme.success : KaliTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copied ? "Copied" : "Copy command")
        }
        .padding(12)
        .background(KaliTheme.consoleBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(KaliTheme.border, lineWidth: 1)
        )
    }
}

private struct GuideTroubleshootingItem: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(KaliTheme.warning)
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
            }
            Text(.init(text))
                .font(.system(size: 12))
                .foregroundStyle(KaliTheme.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 19)
        }
    }
}
