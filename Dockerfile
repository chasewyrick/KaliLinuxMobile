# syntax=docker/dockerfile:1
#
# Kali Linux Mobile - Kali host container
#
# Builds Kali rolling with the Kali Mobile Bridge, a non-root "kali" user with
# passwordless sudo, the Kali tool categories used by the iOS app, explicit
# packages for every catalog tool, build/runtime libraries, Python libraries,
# seclists/wordlists, and unzipped rockyou.txt.
#
# The default build installs a curated arsenal and needs several GB of disk
# space. Build args can tune it:
#
#   Full Kali (all tools, GUI included):
#     KALI_PACKAGES="kali-linux-everything" docker compose up -d --build
#
#   Smaller headless-only install (still includes the explicit catalog tools):
#     KALI_PACKAGES="kali-linux-headless" docker compose up -d --build
#
#   Add optional toolchains / packages (Go, Rust, Java, Ghidra, Wireshark, ...):
#     KALI_EXTRA_PACKAGES="golang-go cargo default-jre-headless wireshark" \
#       docker compose up -d --build
#
#   Minimal bridge-only install (no Kali tools/wordlists, smallest image):
#     KALI_PACKAGES="" KALI_REQUIRED_PACKAGES="" \
#     KALI_LIBRARY_PACKAGES="python3 python3-aiohttp python3-pip ca-certificates" \
#       docker compose up -d --build

FROM kalilinux/kali-rolling

ARG DEBIAN_FRONTEND=noninteractive

# Curated Kali category metapackages covering every section of the app catalog.
ARG KALI_PACKAGES="kali-linux-headless kali-tools-information-gathering kali-tools-vulnerability kali-tools-web kali-tools-passwords kali-tools-wireless kali-tools-sniffing-spoofing kali-tools-post-exploitation kali-tools-exploitation kali-tools-forensics kali-tools-reverse-engineering kali-tools-reporting kali-tools-fuzzing kali-tools-crypto-stego"

# Extra apt packages supplied by the user (toolchains, GUI extras, etc.).
ARG KALI_EXTRA_PACKAGES=""

# Core CLI utilities used by the bridge, tool profiles, and wordlist handling.
ARG KALI_BASE_PACKAGES="ca-certificates curl wget git jq unzip zip tar xz-utils 7zip tree tmux screen file less vim-tiny nano procps psmisc lsof strace sudo tini iproute2 iputils-ping net-tools"

# Build/runtime libraries + Python libraries needed to run and extend the tools.
ARG KALI_LIBRARY_PACKAGES="python3 python3-aiohttp python3-pip python3-venv pipx python3-dev ruby ruby-dev perl build-essential gcc g++ make cmake pkg-config libpcap-dev libssl-dev libffi-dev zlib1g-dev libxml2-dev libxslt1-dev libyaml-dev libreadline-dev libsqlite3-dev libncurses-dev libpq-dev libcurl4-openssl-dev libjson-c-dev libnetfilter-queue-dev libnl-3-dev libnl-genl-3-dev python3-requests python3-scapy python3-paramiko python3-cryptography python3-ldap3 python3-dnspython python3-netaddr python3-yaml python3-bs4 python3-lxml python3-tqdm python3-rich python3-pwntools python3-impacket"

# Explicit binary packages for every tool profile in KaliMobile/Models/ToolCatalog.swift,
# plus wordlists used as defaults (rockyou, dirb common, seclists).
ARG KALI_REQUIRED_PACKAGES="bind9-dnsutils whois dnsrecon theharvester amass sublist3r fierce netdiscover netcat-openbsd socat openssh-client openssl iputils-ping traceroute whatweb nikto gobuster ffuf feroxbuster dirb sqlmap wpscan nuclei httpx-toolkit hydra medusa john hashcat crunch cewl fcrackzip metasploit-framework exploitdb enum4linux-ng smbclient netexec bloodhound.py ldap-utils evil-winrm python3-impacket tcpdump tshark bettercap responder ettercap-text-only macchanger aircrack-ng reaver binwalk foremost libimage-exiftool-perl steghide sleuthkit radare2 binutils seclists wordlists dirb"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    KALI_MOBILE_HOST=0.0.0.0 \
    KALI_MOBILE_PORT=8787 \
    KALI_MOBILE_TOKEN_FILE=/data/token

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ${KALI_BASE_PACKAGES} \
        ${KALI_LIBRARY_PACKAGES} \
        ${KALI_PACKAGES} \
        ${KALI_REQUIRED_PACKAGES} \
        ${KALI_EXTRA_PACKAGES} \
    && rm -rf /var/lib/apt/lists/*

# Prepare shared wordlists at the paths the app's tool profiles expect.
RUN if [ -f /usr/share/wordlists/rockyou.txt.gz ] && [ ! -f /usr/share/wordlists/rockyou.txt ]; then gunzip -f /usr/share/wordlists/rockyou.txt.gz; fi \
    && if [ -d /usr/share/seclists ] && [ ! -e /usr/share/wordlists/seclists ]; then mkdir -p /usr/share/wordlists && ln -s /usr/share/seclists /usr/share/wordlists/seclists; fi \
    && if [ -d /usr/share/dirb/wordlists ] && [ ! -e /usr/share/wordlists/dirb ]; then mkdir -p /usr/share/wordlists && ln -s /usr/share/dirb/wordlists /usr/share/wordlists/dirb; fi \
    && chmod -R a+rX /usr/share/wordlists /usr/share/seclists 2>/dev/null || true

# Non-root interactive user with passwordless sudo for tools that need it.
RUN useradd --create-home --shell /bin/bash --groups sudo kali \
    && echo 'kali ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/kali \
    && chmod 0440 /etc/sudoers.d/kali \
    && install -d -o kali -g kali -m 0700 /data /opt/kali-mobile

COPY bridge/kali_bridge.py /opt/kali-mobile/kali_bridge.py
COPY bridge/entrypoint.sh /usr/local/bin/kali-mobile-entrypoint
COPY scripts/install-kali-deps.sh /opt/kali-mobile/install-kali-deps.sh
COPY scripts/check-kali-tools.sh /opt/kali-mobile/check-kali-tools.sh
# Normalize CRLF in case the build context came from a Windows checkout, then
# make the entrypoint and helpers executable by root and readable by kali.
RUN sed -i 's/\r$//' /usr/local/bin/kali-mobile-entrypoint /opt/kali-mobile/install-kali-deps.sh /opt/kali-mobile/check-kali-tools.sh /opt/kali-mobile/kali_bridge.py \
    && chmod 0755 /usr/local/bin/kali-mobile-entrypoint /opt/kali-mobile/install-kali-deps.sh /opt/kali-mobile/check-kali-tools.sh \
    && chmod 0644 /opt/kali-mobile/kali_bridge.py \
    && chown -R kali:kali /opt/kali-mobile

USER kali
WORKDIR /home/kali

VOLUME ["/data"]
EXPOSE 8787

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD python3 -c "import os, urllib.request; urllib.request.urlopen('http://127.0.0.1:' + os.environ.get('KALI_MOBILE_PORT', '8787') + '/', timeout=3)" || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/kali-mobile-entrypoint"]
