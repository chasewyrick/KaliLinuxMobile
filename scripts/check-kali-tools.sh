#!/usr/bin/env bash
# Verify that every tool binary, wordlist and Python library used by the Kali
# Linux Mobile catalog is present on this Kali host/container.
#
# Usage:
#   bash scripts/check-kali-tools.sh
#   docker compose exec kali /opt/kali-mobile/check-kali-tools.sh
#
# Exits 0 when everything is present, 1 when anything is missing.
set -uo pipefail

export PATH="$PATH:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# Keep this list in sync with the unique binaries in
# KaliMobile/Models/ToolCatalog.swift.
BINARIES=(
    aircrack-ng airmon-ng airodump-ng amass bettercap binwalk
    bloodhound-python cewl crunch dig dirb dnsrecon enum4linux-ng ettercap
    evil-winrm exiftool fcrackzip feroxbuster ffuf fierce fls foremost
    gobuster hashcat httpx hydra john ldapsearch macchanger masscan medusa
    msfconsole msfvenom nc netdiscover netexec nikto nmap nuclei objdump
    openssl ping r2 rabin2 reaver responder searchsploit smbclient socat
    sqlmap ssh steghide strings sublist3r tcpdump theHarvester traceroute
    tshark whatweb whois wpscan
)

# Default wordlists and data files referenced by the app's tool profiles.
FILES=(
    /usr/share/wordlists/rockyou.txt
    /usr/share/wordlists/dirb/common.txt
    /usr/share/wordlists/dirb
    /usr/share/wordlists/seclists
    /usr/share/seclists/Discovery/Web-Content/common.txt
    /usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt
    /usr/share/seclists/Discovery/DNS/subdomains-top1million-5000.txt
)

# Python libraries installed for security tooling and custom scripts.
PYTHON_MODULES=(
    impacket pwn scapy ldap3 dns netaddr yaml bs4 lxml tqdm rich requests
    paramiko cryptography
)

missing=()
ok=0

echo "Kali Linux Mobile - server tool check"
echo "=================================================================="

for binary in "${BINARIES[@]}"; do
    if path="$(command -v "$binary" 2>/dev/null)"; then
        printf '  [ok]      %-20s %s\n' "$binary" "$path"
        ok=$((ok + 1))
    else
        printf '  [missing] %-20s\n' "$binary"
        missing+=("binary:$binary")
    fi
done

for file in "${FILES[@]}"; do
    if [[ -e "$file" ]]; then
        printf '  [ok]      %s\n' "$file"
        ok=$((ok + 1))
    else
        printf '  [missing] %s\n' "$file"
        missing+=("file:$file")
    fi
done

if command -v python3 >/dev/null 2>&1; then
    for module in "${PYTHON_MODULES[@]}"; do
        if python3 -c "import ${module}" >/dev/null 2>&1; then
            printf '  [ok]      python3 -c "import %s"\n' "$module"
            ok=$((ok + 1))
        else
            printf '  [missing] python3 module %s\n' "$module"
            missing+=("python:$module")
        fi
    done
else
    printf '  [missing] python3\n'
    missing+=("binary:python3")
fi

echo "=================================================================="
echo "  Present: ${ok}    Missing: ${#missing[@]}"

if [[ "${#missing[@]}" -gt 0 ]]; then
    echo
    echo "Missing items:"
    for item in "${missing[@]}"; do
        echo "  - ${item#*:}"
    done
    echo
    echo "Fixes:"
    echo "  * On a Kali host:        sudo bash scripts/install-kali-deps.sh"
    echo "  * Inside this container: sudo bash /opt/kali-mobile/install-kali-deps.sh"
    echo "  * Missing nikto/wpscan:  enable the non-free component in Kali apt sources"
    echo "                           (included in official Kali images), then rerun."
    echo "  * Missing wordlists:     the installer decompresses rockyou.txt and creates"
    echo "                           the /usr/share/wordlists/dirb and seclists links."
    echo "  * After installing:      pull to refresh on the Home tab of Kali Linux Mobile."
    exit 1
fi

echo "  All catalog binaries, wordlists and Python libraries are present."
exit 0
