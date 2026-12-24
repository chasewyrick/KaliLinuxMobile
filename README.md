# Kali Linux Mobile

A native SwiftUI iOS app that turns your iPhone into a console, dashboard, and
tool launcher for **your own Kali Linux host**. Real Kali tools run on the Kali
machine or in the included Kali Docker container — the app gives you the
terminal, quick-launch profiles, host status, and installed-tool detection.

> **What this is — and what it isn't**
>
> Apple's iOS sandbox does not allow a full Kali Linux OS, Linux binaries, or
> arbitrary code to run inside a normal iPhone app. Kali Linux Mobile is
> therefore a **native remote client for a real Kali host that you control**.
> It is not Kali installed on the iPhone, and it does not include a fake or
> emulated Kali. You run the small **Kali Mobile Bridge** on a Kali machine,
> VM, VPS, or the provided Docker container; the app connects to it over your
> LAN or a private tailnet.
>
> Use Kali Linux Mobile **only** on systems, accounts, applications, and
> networks that you own or have explicit written permission to test.

---

## Features

- **Interactive terminal** — bundled [xterm.js](https://xtermjs.org/) talking to
  a real PTY on your Kali host over an authenticated WebSocket. Colors, tab
  completion, curses tools, `sudo` prompts, and full-screen programs work.
  A key row adds Esc, Tab, Ctrl+C, Ctrl+D, Ctrl+L, Ctrl+Z, arrows, and common
  symbols on iPhone.
- **Command Center dashboard** — hostname, OS/Kali version, kernel, architecture,
  uptime, user, IP addresses, memory, disk usage, and installed-tool readiness.
  Pull to refresh.
- **63 tool launch profiles** across 10 categories. Each profile has a
  structured form, shell-safe quoting, example presets, field notes, an
  authorization reminder, a live command preview, copy, and **Run in Terminal**.
- **Installed / missing badges** for every tool binary, checked live on the
  connected Kali host.
- **Saved servers** with Keychain-protected tokens, multiple profiles, and one-tap
  switching.
- **Setup guide** built into the app: Docker quick start, direct Kali install,
  Tailscale remote access, troubleshooting, and safety notes.
- **Authorized-use gate** on first launch and an authorization reminder on every
  tool profile.
- Dark Kali-inspired UI with an original app icon and no third-party Swift
  dependencies.
- **Server provisioning** — the Docker image and installer scripts add Kali
  category metapackages, explicit packages for every catalog tool, build/runtime
  and Python libraries, seclists/wordlists, and decompressed `rockyou.txt`.
- **Unsigned IPA** and **signed TestFlight** GitHub Actions workflows.

### Tool categories (63 profiles)

| Category | Examples |
|---|---|
| Recon & OSINT | Nmap, Nmap SYN + OS, Masscan, whois, dig, DNSRecon, theHarvester, Amass, Sublist3r, Fierce, Netdiscover |
| Network & Utils | ping, traceroute, Netcat connect/listen, Socat, OpenSSL TLS check, SSH |
| Web | WhatWeb, Nikto, Gobuster, ffuf, Feroxbuster, Dirb, sqlmap, WPScan, Nuclei, httpx |
| Passwords | Hydra, Medusa, John the Ripper, Hashcat, Crunch, CeWL, fcrackzip |
| Exploitation | Metasploit Console, msfvenom, SearchSploit |
| Post-Exploitation | enum4linux-ng, smbclient, NetExec, BloodHound collector, ldapsearch, Evil-WinRM |
| Sniffing & Spoofing | tcpdump, tshark, BetterCAP, Responder, Ettercap, MAC Changer |
| Wireless | airmon-ng, airodump-ng, aircrack-ng, Reaver |
| Forensics | Binwalk, Foremost, ExifTool, Steghide, The Sleuth Kit `fls` |
| Reverse Engineering | radare2, rabin2, objdump, `strings` |

The catalog is a convenience layer, not a limitation: anything installed on
Kali can be run by typing it into the Terminal tab. Tools that need root use
`sudo`; in the Docker container the `kali` user has passwordless sudo.

---

## Architecture

```
┌──────────────────────────┐        HTTP + WebSocket         ┌─────────────────────────────┐
│  Kali Linux Mobile      │  Bearer token, one-time ticket  │  Kali Mobile Bridge :8787   │
│  (SwiftUI app on iPhone) │ ──────────────────────────────▶ │  (Python + aiohttp)         │
│  • xterm.js terminal     │                                 │  • PTY shell (bash -l)      │
│  • tool launcher         │ ◀────────────────────────────── │  • status + tool checks     │
│  • dashboard             │        terminal bytes           │  • command runner           │
└──────────────────────────┘                                 └──────────────┬──────────────┘
                                                                            │
                                                                 ┌──────────▼──────────┐
                                                                 │  Kali Linux host    │
                                                                 │  (VM, laptop, VPS,  │
                                                                 │   or Docker)        │
                                                                 └─────────────────────┘
```

The bridge binds port `8787`, requires a strong bearer token for every API
call, and issues single-use, 60-second tickets for terminal WebSockets. The
token is generated automatically and stored with mode `600`.

---

## Quick start (Docker)

**Requirements:** Docker Desktop or Docker Engine with Compose v2, an iPhone on
iOS 17+, and **10+ GB of free disk space** for the curated default image. The
first build downloads Kali rolling, the curated tool categories, libraries, and
wordlists, so it can take a while depending on your connection.

```bash
git clone https://github.com/chasewyrick/KaliLinuxMobile.git
cd KaliLinuxMobile
docker compose up -d --build
```

1. **Read the token.** The container creates it on first start and keeps it in
   the `kali-mobile-data` volume; the first-run banner in `docker compose logs
   kali` explains where it is, and this command prints it:

   ```bash
   docker compose exec kali cat /data/token
   ```

2. **Find the host address.** Use the LAN IP of the Docker machine (for example
   `192.168.1.50`) or its Tailscale IP. Your server URL is
   `http://<that-ip>:8787`.

3. **Connect the app.** Open **Servers → +**, paste the URL and token, then tap
   **Save & Connect**. When the Home tab shows **Connected**, open **Terminal**
   and try:

   ```bash
   uname -a && nmap --version
   ```

4. **Need more tools?** The default image already includes the curated arsenal
   described below. To add everything Kali ships (tens of GB, GUI tools too):

   ```bash
   KALI_PACKAGES="kali-linux-everything" docker compose up -d --build
   ```

   To add just a few extras (toolchains, Ghidra, Wireshark, etc.):

   ```bash
   KALI_EXTRA_PACKAGES="golang-go cargo default-jre-headless wireshark" \
     docker compose up -d --build
   ```

   To make the image smaller while keeping every catalog tool:

   ```bash
   KALI_PACKAGES="kali-linux-headless" docker compose up -d --build
   ```

   You can also install packages inside the running container for an immediate
   effect (`docker compose exec kali sudo apt install ...`), but rebuilding with
   `KALI_PACKAGES` / `KALI_EXTRA_PACKAGES` makes it permanent. Pull to refresh on
   the Home tab after installing tools.

5. **Stop or reset:**

   ```bash
   docker compose down        # stop; keeps the token in the kali-mobile-data volume
   docker compose down -v     # stop and delete the volume, including the token
   ```

### Docker notes

- The container runs the bridge as the non-root `kali` user with passwordless
  sudo. Its only published port is `8787`.
- Docker Desktop on macOS/Windows cannot see the host's Wi-Fi radio or arbitrary
  LAN broadcast traffic. For monitor mode, ARP, and sniffing labs, run the bridge
  directly on a Kali machine with a compatible USB adapter.
- The bridge is HTTP + token auth. Use it on a trusted LAN or put both devices on
  the same Tailscale tailnet; see [Remote access](#remote-access-with-tailscale).

### Kali server dependencies (libraries, tools, wordlists)

The Docker image is a complete, curated Kali workspace — not just the bridge. The
default build installs:

- **Kali metapackages:** `kali-linux-headless`,
  `kali-tools-information-gathering`, `kali-tools-vulnerability`,
  `kali-tools-web`, `kali-tools-passwords`, `kali-tools-wireless`,
  `kali-tools-sniffing-spoofing`, `kali-tools-post-exploitation`,
  `kali-tools-exploitation`, `kali-tools-forensics`,
  `kali-tools-reverse-engineering`, `kali-tools-reporting`,
  `kali-tools-fuzzing`, and `kali-tools-crypto-stego`.
- **Explicit packages for every catalog tool:** `bind9-dnsutils` (`dig`), `whois`,
  `dnsrecon`, `theharvester`, `amass`, `sublist3r`, `fierce`, `netdiscover`,
  `netcat-openbsd`, `socat`, `openssh-client`, `openssl`, `iputils-ping`,
  `traceroute`, `whatweb`, `nikto`, `gobuster`, `ffuf`, `feroxbuster`, `dirb`,
  `sqlmap`, `wpscan`, `nuclei`, `httpx-toolkit`, `hydra`, `medusa`, `john`,
  `hashcat`, `crunch`, `cewl`, `fcrackzip`, `metasploit-framework` (`msfconsole`
  and `msfvenom`), `exploitdb` (`searchsploit`), `enum4linux-ng`, `smbclient`,
  `netexec`, `bloodhound.py`, `ldap-utils` (`ldapsearch`), `evil-winrm`,
  `python3-impacket`, `tcpdump`,
  `tshark`, `bettercap`, `responder`, `ettercap-text-only`, `macchanger`,
  `aircrack-ng` (`airmon-ng`, `airodump-ng`, `aircrack-ng`), `reaver`, `binwalk`,
  `foremost`, `libimage-exiftool-perl` (`exiftool`), `steghide`, `sleuthkit`
  (`fls`), `radare2` (`r2`, `rabin2`), and `binutils` (`objdump`, `strings`).
- **Build/runtime libraries:** `build-essential`, `gcc`, `g++`, `make`, `cmake`,
  `pkg-config`, `ruby`, `ruby-dev`, `perl`, `python3-dev`, `libpcap-dev`,
  `libssl-dev`, `libffi-dev`, `zlib1g-dev`, `libxml2-dev`, `libxslt1-dev`,
  `libyaml-dev`, `libreadline-dev`, `libsqlite3-dev`, `libncurses-dev`,
  `libpq-dev`, `libcurl4-openssl-dev`, `libjson-c-dev`,
  `libnetfilter-queue-dev`, `libnl-3-dev`, and `libnl-genl-3-dev`.
- **Python libraries:** `requests`, `scapy`, `paramiko`, `cryptography`, `ldap3`,
  `dnspython`, `netaddr`, `PyYAML`, `beautifulsoup4`, `lxml`, `tqdm`, `rich`,
  `pwntools`, and `impacket` (via their `python3-*` packages).
- **CLI utilities:** `git`, `curl`, `wget`, `jq`, `unzip`, `zip`, `tar`, `xz-utils`,
  `7zip`, `tree`, `tmux`, `screen`, `file`, `less`, `vim-tiny`, `nano`, `procps`,
  `psmisc`, `lsof`, `strace`, `sudo`, `tini`, `iproute2`, `iputils-ping`, and
  `net-tools`.
- **Wordlists and shared files:** `seclists`, `wordlists`, and `dirb`;
  `/usr/share/wordlists/rockyou.txt.gz` is decompressed to `rockyou.txt`;
  `/usr/share/wordlists/seclists` links to `/usr/share/seclists`; and
  `/usr/share/wordlists/dirb` links to `/usr/share/dirb/wordlists` so
  `/usr/share/wordlists/dirb/common.txt` works out of the box. Paths are made
  world-readable.

Build-time controls (Dockerfile / Compose):

| Variable | Default | Use |
|---|---|---|
| `KALI_PACKAGES` | Curated category metapackages | Set `kali-linux-everything` for all Kali tools, or `kali-linux-headless` for a smaller image |
| `KALI_EXTRA_PACKAGES` | empty | Extra apt packages, e.g. `golang-go cargo default-jre-headless ghidra` |
| `KALI_REQUIRED_PACKAGES` | 57 explicit tool/wordlist packages | Set to empty only for a minimal bridge |
| `KALI_LIBRARY_PACKAGES` | 45 Python/build/runtime packages | Set to `python3 python3-aiohttp python3-pip ca-certificates` only for a minimal bridge |

Copy `.env.example` to `.env` to set any of these (plus `KALI_MOBILE_PORT`)
for `docker compose` without long command lines.

The same dependency installer works on a running container or host:

```bash
# Inside the container: add every Kali tool (optional, very large)
docker compose exec kali sudo bash /opt/kali-mobile/install-kali-deps.sh --profile everything

# Or add optional toolchains/extras to the running container
docker compose exec kali sudo bash /opt/kali-mobile/install-kali-deps.sh --profile core \
  --extras "golang-go cargo default-jre-headless"

# Verify every catalog binary, wordlist and Python library (exit 0 = all present)
docker compose exec kali /opt/kali-mobile/check-kali-tools.sh
```

On a Kali host, the same checker lives at `scripts/check-kali-tools.sh`:

```bash
bash scripts/check-kali-tools.sh
```

It checks all 61 catalog binaries, the default wordlists/seclists files and the
14 Python security modules, then exits non-zero with install hints if anything
is missing.

`nikto` and `wpscan` come from Kali's `non-free` component, which is enabled in
the official image and default Kali apt sources. Packages were checked against
the Kali rolling `amd64` and `arm64` package indexes.

---

## Install directly on Kali Linux

Use this for a Kali VM, laptop, VPS, or a wireless testing rig with an adapter.
On the Kali host:

```bash
git clone https://github.com/chasewyrick/KaliLinuxMobile.git
cd KaliLinuxMobile
bash scripts/setup-kali.sh
```

The script:

1. runs `scripts/install-kali-deps.sh --profile arsenal`, which installs the
   curated Kali metapackages, explicit catalog tools, build/runtime and Python
   libraries, seclists/wordlists, and decompresses `rockyou.txt` (skip with
   `--no-tools`),
2. copies the bridge to `~/.local/share/kali-mobile/`,
3. generates `~/.config/kali-mobile/token` (mode `600`),
4. creates `~/.local/bin/kali-mobile-bridge`, and
5. installs and starts the `kali-mobile-bridge` systemd **user** service.

Options:

```text
--port PORT        Bridge port (default 8787)
--profile PROFILE  Dependency profile: arsenal (default), core, everything
--no-tools         Install only the bridge runtime (python3 + aiohttp)
--extras "PKGS"    Extra apt packages, e.g. "golang-go cargo default-jre-headless"
--no-service       Do not create/start the systemd user service
```

You can also run the dependency installer by itself on Kali:

```bash
sudo bash scripts/install-kali-deps.sh                 # curated arsenal (default)
sudo bash scripts/install-kali-deps.sh --profile core  # libraries + bridge only
sudo bash scripts/install-kali-deps.sh --profile everything  # all Kali tools (very large)
sudo bash scripts/install-kali-deps.sh --extras "golang-go cargo default-jre-headless"
```

Useful service commands:

```bash
systemctl --user status kali-mobile-bridge
journalctl --user -u kali-mobile-bridge -f
sudo loginctl enable-linger "$USER"   # start at boot without an interactive login
```

Manual run without systemd:

```bash
sudo apt install -y python3-aiohttp
sudo bash scripts/install-kali-deps.sh   # optional: full tool/library/wordlist dependencies
python3 bridge/kali_bridge.py --host 0.0.0.0 --port 8787
```

The bridge generates the token at `~/.config/kali-mobile/token` if it is
missing. Open port `8787` in the host firewall only for the networks you trust
(for example `sudo ufw allow from 192.168.1.0/24 to any port 8787 proto tcp`).

---

## Remote access with Tailscale

Plain HTTP/WebSocket with a bearer token is appropriate on a trusted LAN. For
cellular or untrusted networks, use [Tailscale](https://tailscale.com/) on both
the Kali host and the iPhone:

1. Install Tailscale on the Kali/Docker host and on the iPhone, and sign both
   in to the same tailnet.
2. On the host run `tailscale ip -4` and use that `100.x.y.z` address:
   `http://100.x.y.z:8787`. No router port forwarding is needed.
3. Optional HTTPS with a trusted certificate from Tailscale Serve:

   ```bash
   tailscale serve --bg 8787
   tailscale serve status
   ```

   Enter the `https://<machine>.<tailnet>.ts.net` address in the app. The
   terminal automatically uses secure WebSockets (`wss://`).

**Do not expose port 8787 directly to the internet.** Anyone with the token can
run commands as your Kali user.

---

## Using the app

| Tab | What it does |
|---|---|
| **Home** | Connection status, server switcher, live system/resource cards, installed-tool progress, shortcuts, pull-to-refresh |
| **Terminal** | Full interactive xterm.js terminal with accessory keys, paste, clear, keyboard focus, and reconnect |
| **Tools** | Searchable/filterable catalog; tap a tool for parameters, examples, command preview, notes, and **Run in Terminal** |
| **Guide** | Docker quick start, host install, Tailscale, troubleshooting, and safety notes |
| **Servers** | Add/edit/delete/switch bridge profiles, reconnect/disconnect, privacy and legal notices |

**First run:** read the authorized-use notice, check the acknowledgment, and tap
**I Understand — Continue**. You can review or reset it under **Servers → Legal
& safety**.

**Running a tool:** open **Tools**, pick a profile, choose an example or fill in
the fields, review the generated command, then tap **Run in Terminal**. The app
switches to the Terminal tab, opens a shell if needed, and types the command.
Some tools are interactive (`msfconsole`, `radare2`, `bettercap`, `ssh`,
`sudo` password prompts); continue typing in the terminal.

**Terminal tips**

- Tap inside the terminal to bring up the iOS keyboard.
- Use the key row above the tab bar for Esc, Tab, Ctrl+C, Ctrl+D, Ctrl+L,
  Ctrl+Z, arrows, `|`, `~`, `/`, and `-`.
- Use the header buttons to clear the local screen, paste from the clipboard,
  focus the keyboard, or reconnect.
- The shell survives tab switches while the app is open. After the app is
  suspended or a shell exits, tap **Reconnect** (or launch a tool) to start a
  new shell.

**Wordlists:** the Docker image, `setup-kali.sh`, and `install-kali-deps.sh`
install `seclists`, `wordlists`, and `dirb`, decompress `rockyou.txt.gz` to
`/usr/share/wordlists/rockyou.txt`, and create the standard
`/usr/share/wordlists/seclists` and `/usr/share/wordlists/dirb` links. If you
installed tools manually without those scripts, run
`sudo gunzip /usr/share/wordlists/rockyou.txt.gz` and install
`seclists`, `wordlists`, and `dirb` with apt.

### Preconfigured lab defaults (build-time)

Builds can include one or more lab endpoints and a shared access token so the
app connects without any typing. Two optional repository secrets control this:

| Secret | Value |
|---|---|
| `KALI_DEFAULT_TOKEN` | Access token that the preconfigured bridge(s) use |
| `KALI_DEFAULT_ENDPOINTS` | JSON array, e.g. `[{"name":"Kali Lab (Tailscale)","host":"http://100.x.y.z:8787"},{"name":"Kali Lab (Wi-Fi)","host":"http://192.168.1.50:8787"}]` |

Behavior:

- On first launch after installing such a build, the endpoints become normal
  saved servers (Keychain-backed, editable, deletable) with the shared token.
  The first endpoint is selected automatically and the app tries to connect.
- If that endpoint is unreachable during launch, the app probes the remaining
  preconfigured endpoints (for example Wi-Fi and Ethernet when Tailscale is off)
  in parallel and keeps whichever answers first, so failover stays quick. The
  initial health check times out after 6 seconds and fallback probes after 5
  seconds.
- Seeding is one-time per configuration (tracked by a hash marker), so deleting
  a preconfigured server is respected.
- Without those secrets (forks, local builds), the committed
  `BuildDefaults.generated.swift` is empty and the app starts with no servers,
  exactly as in the manual setup flow.
- Because the token is embedded in the signed app for TestFlight testers, treat
  that build like any credential. Keep the bridge on a private tailnet or
  trusted LAN, and rotate the token (and update the secret) if a build is shared
  outside your testers.

### Run the bridge on a Windows PC (optional)

For development or a quick demo host, the bridge also runs on Windows 10/11:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup-windows-bridge.ps1
```

It installs `aiohttp` and `pywinpty` (ConPTY for a real interactive terminal),
copies the bridge to `%LOCALAPPDATA%\KaliMobile`, creates or keeps
`%LOCALAPPDATA%\KaliMobile\token`, adds a hidden logon launcher, starts the
bridge on port 8787, and prints the reachable URLs. This is a **Windows host**:
the app shows the non-Kali notice, most Kali tools are missing, and tools such
as Nmap, Metasploit, or wireless utilities are only available if you run them
on a Kali/Docker host instead.

---

## Building the app

| | |
|---|---|
| Building | Xcode 16 or newer on macOS, or the included GitHub Actions workflows |
| Running | iPhone on iOS 17.0 or newer |
| Bundle ID | `com.chasewyrick.kalilinuxmobile` |
| Version | `1.0.0` (build number set automatically for TestFlight) |
| Swift dependencies | None |

### Unsigned IPA (no Mac needed)

The **Build IPA** workflow (`.github/workflows/build-ipa.yml`) runs on every push
to `main` and on manual dispatch. It builds an unsigned device build and uploads
the artifact **`KaliLinuxMobile-unsigned-ipa`** containing
`KaliLinuxMobile-unsigned.ipa`.

On a Mac you can build the same IPA locally:

```bash
bash scripts/make_ipa.sh   # writes build/KaliLinuxMobile-unsigned.ipa
```

The unsigned IPA must be signed with your own Apple ID / certificate before
installation (for example with Sideloadly, AltStore, or ESign). A free Apple ID
works for sideloading; the install expires after 7 days unless refreshed.

### TestFlight

The **Upload to TestFlight** workflow (`.github/workflows/testflight.yml`) uses
App Store Connect API-key signing and uploads the signed build to TestFlight.

Repository secrets required (Settings → Secrets and variables → Actions):

| Secret | Meaning |
|---|---|
| `APPLE_API_KEY_P8` | Contents of the App Store Connect API `.p8` key |
| `APPLE_KEY_ID` | Key ID (for example `YF3NHR2LG7`) |
| `APPLE_ISSUER_ID` | App Store Connect issuer ID (UUID) |
| `APPLE_TEAM_ID` | Apple Developer Team ID |
| `KALI_DEFAULT_TOKEN` | Optional — token embedded into preconfigured lab profiles |
| `KALI_DEFAULT_ENDPOINTS` | Optional — JSON array of preconfigured server names/URLs |

The unsigned **Build IPA** workflow reads the same two optional `KALI_DEFAULT_*`
secrets, so sideloaded unsigned builds also get the automatic lab profiles.

What the workflow does:

1. Registers `com.chasewyrick.kalilinuxmobile` if it is missing.
2. Looks up the App Store Connect app record.
3. Writes `BuildDefaults.generated.swift` from the optional `KALI_DEFAULT_*`
   secrets.
4. Archives and exports an App Store-signed IPA using automatic signing and the
   API key (build number is the current Unix timestamp).
5. Uploads the IPA with `xcrun altool` and polls App Store Connect until the
   build reaches `VALID`.
6. Uploads the signed IPA and its SHA-256 as the artifact
   **`KaliLinuxMobile-TestFlight-ipa`**.

> **One-time app record:** App Store Connect does not allow API clients to
> create the app record itself. If this bundle ID has no app record in your
> account yet, create it once at
> [App Store Connect](https://appstoreconnect.apple.com) → **Apps → + → New App**:
> platform **iOS**, name **Kali Linux Mobile**, bundle ID
> **`com.chasewyrick.kalilinuxmobile`**, and any unique SKU (for example
> `kali-linux-mobile-001`). The workflow still builds and uploads the signed IPA
> artifact when the record is missing; after the record exists, re-run it
> (Actions → Upload to TestFlight → Run workflow) and it uploads to TestFlight
> and waits for processing. Add yourself under TestFlight → Internal Testing to
> install it.

Tags matching `v*` also trigger the TestFlight workflow.

### Simulator smoke test

The **iOS Simulator Smoke Test** workflow (`.github/workflows/ui-smoke.yml`)
builds a Debug simulator app, starts a local bridge on the runner, launches the
app, and captures screenshots of the authorization gate, dashboard, tools,
tool detail, guide, servers, and live terminal. The screenshots and logs are
uploaded as the artifact **`ios-simulator-screenshots`**. Debug builds support a
small set of `KALI_UI_TEST_*` environment variables used only by this job; they
are compiled out of Release and TestFlight builds.

---

## Project layout

```
KaliLinuxMobile/
├── KaliMobile/                      # iOS app target (synchronized folder)
│   ├── KaliMobileApp.swift          # @main entry point
│   ├── terminal.html                # self-contained xterm.js terminal page
│   ├── PrivacyInfo.xcprivacy        # privacy manifest (UserDefaults CA92.1)
│   ├── Assets.xcassets/             # app icon, accent color, launch color
│   ├── Support/BuildDefaults.generated.swift  # CI overwrites with lab defaults
│   ├── Models/
│   │   ├── ServerProfile.swift      # normalized bridge profile
│   │   ├── ServerStatus.swift       # bridge DTOs + display formatters
│   │   ├── Tool.swift               # tool/category models, quoting, command builder
│   │   └── ToolCatalog.swift        # 63 built-in tool profiles
│   ├── Services/
│   │   └── KaliAPIClient.swift      # async/await HTTP client + error mapping
│   ├── Support/
│   │   ├── Theme.swift              # palette, cards, buttons, logo mark
│   │   ├── KeychainStore.swift      # Keychain profile storage
│   │   └── SafetyText.swift         # shared authorized-use wording
│   ├── ViewModels/
│   │   ├── AppViewModel.swift       # connection, profiles, status, navigation
│   │   └── TerminalViewModel.swift  # ticket flow, xterm.js bridge, key input
│   └── Views/
│       ├── RootView.swift, AuthorizationView.swift, MainTabView.swift
│       ├── DashboardView.swift, TerminalScreen.swift, XTermView.swift
│       ├── ToolsView.swift, ToolDetailView.swift
│       ├── GuideView.swift, SettingsView.swift, ProfileEditorView.swift
├── Config/Info.plist                # display name, ATS/local-network usage, dark UI
├── KaliMobile.xcodeproj/            # Xcode 16 project (synchronized folders)
├── bridge/
│   ├── kali_bridge.py               # aiohttp bridge (HTTP API + WebSocket PTY)
│   ├── smoke_test.py                # end-to-end bridge test (also runs on Linux CI)
│   ├── entrypoint.sh                # container entrypoint (token + exec bridge)
│   └── requirements.txt             # aiohttp
├── scripts/
│   ├── install-kali-deps.sh         # tools, libraries, Python libs, wordlists
│   ├── check-kali-tools.sh          # verifies every catalog binary/wordlist/lib
│   ├── setup-kali.sh                # host installer + systemd user service
│   ├── setup-windows-bridge.ps1     # optional Windows ConPTY host + autostart
│   ├── make_ipa.sh                  # local unsigned IPA build
│   ├── smoke_bridge.sh              # local bridge smoke test wrapper
│   ├── build_terminal_html.py       # inlines pinned xterm.js into terminal.html
│   ├── generate_icon.py             # re-encodes icon_master.png into AppIcon.png
│   ├── icon_master.png              # approved 1024x1024 icon master artwork
│   └── vendor/                      # pinned xterm.js 5.3.0 + addon-fit 0.8.0
├── Dockerfile, docker-compose.yml   # Kali rolling host container
├── .env.example                     # optional Compose settings template
├── .dockerignore, .gitattributes    # lean/safe context + consistent LF scripts
├── .github/workflows/
│   ├── build-ipa.yml                # unsigned IPA artifact
│   ├── testflight.yml               # signed TestFlight upload
│   ├── bridge-tests.yml             # Linux bridge smoke test (real PTY)
│   └── ui-smoke.yml                 # simulator screenshots + logs
├── THIRD_PARTY_NOTICES.md
└── README.md
```

---

## Bridge API reference

All `/api/v1/*` routes and `/ws/terminal` require authentication. Responses are
JSON. `Authorization: Bearer <token>` is required for the HTTP API. WebSocket
clients first request a single-use ticket.

| Method | Path | Auth | Purpose |
|---|---|---|---|
| `GET` | `/` | none | Service banner (used by container health checks) |
| `GET` | `/api/v1/health` | Bearer | Verify token and reachability |
| `GET` | `/api/v1/status` | Bearer | Host, OS, kernel, uptime, user, addresses, disk, memory |
| `POST` | `/api/v1/tools/check` | Bearer | Check which binaries exist: `{"binaries": ["nmap", ...]}` |
| `POST` | `/api/v1/run` | Bearer | One-shot non-interactive command (timeout 1–120 s, 512 KiB output cap) |
| `POST` | `/api/v1/terminal/ticket` | Bearer | Create a single-use terminal ticket (valid 60 s) |
| `GET` | `/ws/terminal?ticket=...` | Ticket | Upgrade to a WebSocket-backed PTY session |

### Terminal WebSocket protocol

Server → client:

- **Binary frames:** raw PTY output bytes (feed directly into xterm.js).
- **Text frames:** JSON events — `{"type":"ready","shell":"/bin/bash","cwd":"...","pid":123,"pty":true}`,
  `{"type":"exit","code":0}`, `{"type":"error","message":"..."}`, `{"type":"pong"}`.

Client → server (text frames, JSON):

- `{"type":"input","data":"ls -la\r"}` — keyboard input (JSON-encoded so control
  characters survive).
- `{"type":"resize","cols":100,"rows":30}` — updates the PTY window size.
- `{"type":"ping"}` — keepalive, answered with `pong`.

The WebSocket closes when the shell exits, the client disconnects, or the PTY
reader reaches EOF; the bridge terminates the child process group in every case.

---

## Security model and limitations

- **Remote control, not local Kali.** The iPhone never runs Linux binaries. The
  bridge executes commands as the user that started it (`kali` in Docker, your
  user on a host install, with passwordless sudo in Docker).
- **Token = command execution.** The bearer token is the only gate for the HTTP
  API; terminal tickets are short-lived and single-use. Keep the token secret
  and stored only in the app's Keychain and the bridge's token file. If a build
  embeds `KALI_DEFAULT_TOKEN`, treat that signed app as a credential: anyone who
  extracts the token and can reach the bridge can run commands.
- **Transport encryption is your responsibility off-LAN.** On a trusted LAN,
  `http://` + token is convenient. On untrusted networks, use Tailscale (or
  Tailscale Serve HTTPS, or your own TLS reverse proxy that forwards WebSocket
  upgrades).
- **Plain HTTP is allowed in the app** (`NSAllowsArbitraryLoads`) so self-hosted
  bridges on LAN IPs and private tailnets work without certificates. Use HTTPS
  when you can.
- **ANSI/terminal input is untrusted output.** Terminal output from tools is
  rendered by xterm.js; treat it like any terminal output.
- **Docker networking** limits raw-packet, wireless, and broadcast-heavy tools.
  Run the bridge directly on Kali for those labs.
- **Interactive prompts** (sudo, ssh, hydra, msfconsole, vim, htop, etc.) work in
  the Terminal tab. **Clipboard:** tool commands and guide snippets have Copy
  buttons, and the terminal header has Paste. Copying arbitrary terminal output
  is not a dedicated button yet; save results to a file on Kali (for example
  `nmap ... -oN scan.txt`) if you need to keep or move them. There is no
  system-wide keyboard extension.
- **Background limits:** iOS may suspend the app or close WebSockets in the
  background. Long-running scans keep running on the Kali host, but the app
  reconnects to a new shell when you return; use `tmux`/`screen`/`nohup` on Kali
  if you need sessions to survive.
- **Not affiliated with Offensive Security.** Kali is a trademark of Offensive
  Security. This is an independent project.

---

## Testing

- `python3 bridge/smoke_test.py` (or `bash scripts/smoke_bridge.sh`) exercises
  auth, health, status, tool checks, one-shot execution, timeouts, ticket
  issuance, WebSocket terminal I/O, exit reporting, and single-use tickets.
- `.github/workflows/bridge-tests.yml` runs the same test on Ubuntu with a real
  PTY.
- `.github/workflows/ui-smoke.yml` builds the app in the iOS Simulator, starts a
  local bridge, launches every main screen, captures screenshots, and collects
  simulator/bridge logs.
- `python3 scripts/build_terminal_html.py` regenerates `terminal.html` from the
  vendored xterm.js files.
- `python3 scripts/generate_icon.py` re-encodes the approved master artwork
  (`scripts/icon_master.png`) into an opaque 1024×1024 `AppIcon.png` without
  changing its pixels.

---

## License and notices

App code and bridge code in this repository are provided as-is for authorized
security testing and learning. xterm.js and xterm-addon-fit are MIT-licensed; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The Dockerfile pulls the
official `kalilinux/kali-rolling` image and installs packages at build time.
