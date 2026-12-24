#!/usr/bin/env bash
# Install the libraries, tool packages, wordlists and files that the Kali Linux
# Mobile tool catalog needs on a Kali Linux host or inside the Kali container.
#
# Usage:
#   sudo bash scripts/install-kali-deps.sh [options]
#
# Options:
#   --profile arsenal     Default. Headless Kali + curated category metapackages,
#                         explicit catalog tools, runtime/build libraries, wordlists.
#   --profile core        Runtime libraries + bridge dependencies only (smallest).
#   --profile everything  kali-linux-everything (all Kali tools; very large, GUI included)
#                         plus the runtime/build libraries and wordlists.
#   --extras "PKGS"       Extra apt packages to install, for example
#                         "golang-go cargo default-jre-headless ghidra"
#   --no-update           Skip apt-get update (useful when the index is already fresh)
#   -h, --help            Show this help
#
# On a Kali host this can also be run as a normal user; the script uses sudo
# internally when needed. Inside the Docker container run it with sudo:
#   docker compose exec kali sudo bash /opt/kali-mobile/install-kali-deps.sh --profile everything
set -euo pipefail

PROFILE="arsenal"
EXTRAS=""
SKIP_UPDATE=0

usage() {
    cat <<'EOF'
Install Kali Linux Mobile's server-side dependencies on Kali Linux.

Usage:
  sudo bash scripts/install-kali-deps.sh [options]

Options:
  --profile arsenal     Default: headless Kali + curated Kali category
                        metapackages, explicit catalog tools, build/runtime
                        libraries, Python libraries, seclists and wordlists.
  --profile core        Only runtime libraries and the bridge dependency
                        (python3-aiohttp). Smallest install.
  --profile everything  kali-linux-everything plus libraries and wordlists.
                        Very large (tens of GB) and includes GUI tools.
  --extras "PKGS"       Extra apt packages, e.g. "golang-go cargo default-jre-headless"
  --no-update           Do not run apt-get update first.
  -h, --help            Show this help.

The "arsenal" profile includes:
  * Kali metapackages for information gathering, vulnerability, web, passwords,
    wireless, sniffing/spoofing, post-exploitation, exploitation, forensics,
    reverse engineering, reporting, fuzzing, and crypto/steganography
  * Explicit tool packages for every catalog entry (Nmap, Metasploit, sqlmap,
    Hydra, Hashcat, ffuf, Gobuster, Nikto, WPScan, Nuclei, tshark, tcpdump,
    BetterCAP, Responder, aircrack-ng, Reaver, Binwalk, radare2, and more)
  * Build and runtime libraries for Python, Ruby, Perl, C/C++, packet capture,
    TLS, XML, YAML, SQLite, PostgreSQL, netfilter and netlink tooling
  * Common Python libraries used by security tools (requests, scapy, paramiko,
    cryptography, impacket, ldap3, dnspython, pwntools, and more)
  * seclists, wordlists and dirb wordlists; rockyou.txt.gz is decompressed to
    rockyou.txt and the standard /usr/share/wordlists paths are linked.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            PROFILE="${2:?--profile needs a value}"
            shift 2
            ;;
        --profile=*)
            PROFILE="${1#*=}"
            shift
            ;;
        --extras)
            EXTRAS="${2:?--extras needs a value}"
            shift 2
            ;;
        --extras=*)
            EXTRAS="${1#*=}"
            shift
            ;;
        --no-update)
            SKIP_UPDATE=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "error: unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

case "$PROFILE" in
    core|arsenal|everything) ;;
    *)
        echo "error: --profile must be core, arsenal or everything (got: $PROFILE)." >&2
        exit 1
        ;;
esac

if ! command -v apt-get >/dev/null 2>&1; then
    echo "error: apt-get was not found. This installer targets Kali Linux and Debian-based hosts." >&2
    exit 1
fi

if [[ "${EUID}" -eq 0 ]]; then
    SUDO=""
else
    if ! command -v sudo >/dev/null 2>&1; then
        echo "error: run this script as root or install sudo." >&2
        exit 1
    fi
    SUDO="sudo"
fi

IS_KALI=0
if [[ -r /etc/os-release ]] && grep -qi 'kali' /etc/os-release; then
    IS_KALI=1
fi

# ---------------------------------------------------------------------------
# Package groups (verified against the Kali rolling amd64 + arm64 indexes).
# ---------------------------------------------------------------------------

BASE_PACKAGES=(
    ca-certificates curl wget git jq unzip zip tar xz-utils 7zip
    tree tmux screen file less vim-tiny nano procps psmisc lsof strace
    sudo tini iproute2 iputils-ping net-tools
)

BRIDGE_PACKAGES=(
    python3 python3-aiohttp python3-pip python3-venv pipx python3-dev
)

BUILD_LIBRARIES=(
    ruby ruby-dev perl build-essential gcc g++ make cmake pkg-config
    libpcap-dev libssl-dev libffi-dev zlib1g-dev
    libxml2-dev libxslt1-dev libyaml-dev libreadline-dev libsqlite3-dev
    libncurses-dev libpq-dev libcurl4-openssl-dev libjson-c-dev
    libnetfilter-queue-dev libnl-3-dev libnl-genl-3-dev
)

PYTHON_LIBRARIES=(
    python3-requests python3-scapy python3-paramiko python3-cryptography
    python3-ldap3 python3-dnspython python3-netaddr python3-yaml
    python3-bs4 python3-lxml python3-tqdm python3-rich
    python3-pwntools python3-impacket
)

WORDLIST_PACKAGES=(
    seclists wordlists dirb
)

ARSENAL_METAPACKAGES=(
    kali-linux-headless
    kali-tools-information-gathering
    kali-tools-vulnerability
    kali-tools-web
    kali-tools-passwords
    kali-tools-wireless
    kali-tools-sniffing-spoofing
    kali-tools-post-exploitation
    kali-tools-exploitation
    kali-tools-forensics
    kali-tools-reverse-engineering
    kali-tools-reporting
    kali-tools-fuzzing
    kali-tools-crypto-stego
)

# Every tool binary referenced by KaliMobile/Models/ToolCatalog.swift, plus the
# CLI tools from the catalog categories. nikto and wpscan live in Kali's
# non-free component (enabled in the official Kali sources and Docker image).
REQUIRED_TOOLS=(
    bind9-dnsutils whois dnsrecon theharvester amass sublist3r fierce netdiscover
    netcat-openbsd socat openssh-client openssl iputils-ping traceroute
    whatweb nikto gobuster ffuf feroxbuster dirb sqlmap wpscan nuclei httpx-toolkit
    hydra medusa john hashcat crunch cewl fcrackzip
    metasploit-framework exploitdb
    enum4linux-ng smbclient netexec bloodhound.py ldap-utils evil-winrm python3-impacket
    tcpdump tshark bettercap responder ettercap-text-only macchanger
    aircrack-ng reaver
    binwalk foremost libimage-exiftool-perl steghide sleuthkit
    radare2 binutils
)

PACKAGES=("${BASE_PACKAGES[@]}" "${BRIDGE_PACKAGES[@]}")

if [[ "$PROFILE" == "arsenal" || "$PROFILE" == "everything" ]]; then
    PACKAGES+=("${BUILD_LIBRARIES[@]}" "${PYTHON_LIBRARIES[@]}")
fi

if [[ "$PROFILE" == "core" ]]; then
    PACKAGES+=("python3-aiohttp")
fi

if [[ "$IS_KALI" -eq 1 ]]; then
    case "$PROFILE" in
        arsenal)
            PACKAGES+=("${WORDLIST_PACKAGES[@]}" "${ARSENAL_METAPACKAGES[@]}" "${REQUIRED_TOOLS[@]}")
            ;;
        everything)
            PACKAGES+=("${WORDLIST_PACKAGES[@]}" "kali-linux-everything" "${REQUIRED_TOOLS[@]}")
            ;;
        core)
            ;;
    esac
else
    echo "warning: this host does not identify as Kali Linux." >&2
    if [[ "$PROFILE" != "core" ]]; then
        echo "         Skipping Kali metapackages/tools and Kali wordlists; installing generic libraries only." >&2
        echo "         Use Kali Linux (host or Docker) for the full toolset." >&2
    fi
fi

if [[ -n "$EXTRAS" ]]; then
    # shellcheck disable=SC2206
    EXTRA_PACKAGES=($EXTRAS)
    PACKAGES+=("${EXTRA_PACKAGES[@]}")
fi

# De-duplicate while preserving order.
DEDUPED_PACKAGES=()
declare -A SEEN_PACKAGES=()
for package in "${PACKAGES[@]}"; do
    if [[ -z "${SEEN_PACKAGES[$package]:-}" ]]; then
        SEEN_PACKAGES[$package]=1
        DEDUPED_PACKAGES+=("$package")
    fi
done
PACKAGES=("${DEDUPED_PACKAGES[@]}")

if [[ "$SKIP_UPDATE" -eq 0 ]]; then
    echo "==> Refreshing the apt package index"
    $SUDO apt-get update
fi

echo "==> Installing ${#PACKAGES[@]} packages (profile: ${PROFILE})"
echo "    This can take several minutes on the first run and several GB of disk space."
$SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${PACKAGES[@]}"

# ---------------------------------------------------------------------------
# Wordlists and shared files
# ---------------------------------------------------------------------------

echo "==> Preparing wordlists and shared data"
if [[ -f /usr/share/wordlists/rockyou.txt.gz && ! -f /usr/share/wordlists/rockyou.txt ]]; then
    echo "    Decompressing /usr/share/wordlists/rockyou.txt.gz"
    $SUDO gunzip -f /usr/share/wordlists/rockyou.txt.gz
fi

if [[ -d /usr/share/seclists && ! -e /usr/share/wordlists/seclists ]]; then
    $SUDO mkdir -p /usr/share/wordlists
    $SUDO ln -s /usr/share/seclists /usr/share/wordlists/seclists
fi

# The catalog defaults to /usr/share/wordlists/dirb/common.txt. Dirb installs
# its lists under /usr/share/dirb/wordlists, so expose them at the familiar path.
if [[ -d /usr/share/dirb/wordlists && ! -e /usr/share/wordlists/dirb ]]; then
    $SUDO mkdir -p /usr/share/wordlists
    $SUDO ln -s /usr/share/dirb/wordlists /usr/share/wordlists/dirb
fi

if [[ -d /usr/share/wordlists ]]; then
    $SUDO chmod -R a+rX /usr/share/wordlists 2>/dev/null || true
fi
if [[ -d /usr/share/seclists ]]; then
    $SUDO chmod -R a+rX /usr/share/seclists 2>/dev/null || true
fi

# Make the standard wordlist locations visible even when a package skipped them.
if [[ "$IS_KALI" -eq 1 && "$PROFILE" != "core" ]]; then
    if [[ ! -f /usr/share/wordlists/rockyou.txt ]]; then
        echo "    note: /usr/share/wordlists/rockyou.txt was not provided by the wordlists package." >&2
    fi
    if [[ ! -f /usr/share/wordlists/dirb/common.txt ]]; then
        echo "    note: /usr/share/wordlists/dirb/common.txt is still missing (check the dirb package)." >&2
    fi
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

echo
echo "=================================================================="
echo " Kali Linux Mobile server dependencies installed (${PROFILE})"
echo "=================================================================="
if [[ "$IS_KALI" -eq 1 ]]; then
    echo " Tool check:"
    for tool in nmap msfconsole searchsploit sqlmap hydra medusa john hashcat \
                ffuf gobuster feroxbuster nikto wpscan nuclei httpx \
                tshark tcpdump bettercap responder ettercap aircrack-ng \
                ldapsearch bloodhound-python enum4linux-ng netexec \
                binwalk radare2; do
        if command -v "$tool" >/dev/null 2>&1; then
            printf '   [ok]      %s\n' "$tool"
        else
            printf '   [missing] %s\n' "$tool"
        fi
    done
    if [[ -f /usr/share/wordlists/rockyou.txt ]]; then
        echo " rockyou.txt : $(du -h /usr/share/wordlists/rockyou.txt | awk '{print $1}')"
    fi
    if [[ -d /usr/share/seclists ]]; then
        echo " seclists    : installed at /usr/share/seclists"
    fi
else
    echo " Non-Kali host: generic libraries installed; Kali tools were not installed."
fi
echo
echo " Pull to refresh on the Home tab of Kali Linux Mobile to update the"
echo " installed-tool badges, or relaunch the app if it is open."
echo "=================================================================="
