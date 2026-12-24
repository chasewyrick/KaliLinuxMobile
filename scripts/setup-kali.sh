#!/usr/bin/env bash
# Install the Kali Mobile Bridge directly on a Kali Linux (or Debian-based) host.
#
# Usage:
#   bash scripts/setup-kali.sh [options]
#
# Options:
#   --port PORT        Bridge port (default: 8787)
#   --profile PROFILE  Dependency profile passed to install-kali-deps.sh:
#                      arsenal (default), core, or everything
#   --no-tools         Skip tools/libraries/wordlists; install only the bridge runtime
#   --extras "PKGS"    Extra apt packages to install (for example "golang-go cargo")
#   --no-service       Do not create or start the systemd user service
#   -h, --help         Show this help
#
# The bridge is installed under ~/.local/share/kali-mobile, the token is stored
# at ~/.config/kali-mobile/token (mode 600), and the systemd user unit is named
# kali-mobile-bridge.service. Tool dependencies are installed by
# scripts/install-kali-deps.sh.
set -euo pipefail

PORT=8787
PROFILE="arsenal"
INSTALL_TOOLS=1
EXTRAS=""
NO_SERVICE=0

usage() {
    cat <<'EOF'
Install the Kali Mobile Bridge and its server-side dependencies on Kali Linux.

Usage:
  bash scripts/setup-kali.sh [options]

Options:
  --port PORT        Bridge port (default: 8787)
  --profile PROFILE  Dependency profile: arsenal (default), core, everything
                       arsenal    = headless Kali + curated tool categories,
                                    catalog tools, libraries, Python libs, wordlists
                       core       = runtime libraries + bridge dependency only
                       everything = kali-linux-everything (all tools, GUI included)
  --no-tools         Install only the bridge runtime, not tools/libraries/wordlists
  --extras "PKGS"    Extra apt packages to install (for example "golang-go cargo")
  --no-service       Do not create or start the systemd user service
  -h, --help         Show this help

After installation:
  Server URL : http://<this-host-ip>:<port>
  Token file : ~/.config/kali-mobile/token
  Service    : systemctl --user status kali-mobile-bridge
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --port)
            PORT="${2:?--port needs a value}"
            shift 2
            ;;
        --port=*)
            PORT="${1#*=}"
            shift
            ;;
        --profile)
            PROFILE="${2:?--profile needs a value}"
            shift 2
            ;;
        --profile=*)
            PROFILE="${1#*=}"
            shift
            ;;
        --no-tools)
            INSTALL_TOOLS=0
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
        --no-service)
            NO_SERVICE=1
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

if ! [[ "$PORT" =~ ^[0-9]+$ ]] || (( PORT < 1 || PORT > 65535 )); then
    echo "error: --port must be a number between 1 and 65535." >&2
    exit 1
fi

case "$PROFILE" in
    core|arsenal|everything) ;;
    *)
        echo "error: --profile must be core, arsenal or everything (got: $PROFILE)." >&2
        exit 1
        ;;
esac

# Running "sudo bash setup-kali.sh" should still install for the real user so
# the systemd --user service works. Re-exec once as that user.
if [[ "${EUID}" -eq 0 && -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
    TARGET_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6 || true)"
    if [[ -n "$TARGET_HOME" ]]; then
        echo "Re-running as ${SUDO_USER} so the bridge and service belong to your user..."
        exec sudo -u "$SUDO_USER" env HOME="$TARGET_HOME" bash "$0" "$@"
    fi
fi

if [[ "${EUID}" -eq 0 ]]; then
    SUDO=""
    RUN_USER="root"
    RUN_HOME="${HOME:-/root}"
else
    SUDO="sudo"
    RUN_USER="$(id -un)"
    RUN_HOME="$HOME"
fi

if ! command -v apt-get >/dev/null 2>&1; then
    echo "error: apt-get was not found. This installer supports Kali Linux and Debian-based hosts." >&2
    echo "For other distributions, install python3 and aiohttp, then run: python3 bridge/kali_bridge.py" >&2
    exit 1
fi

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BRIDGE_SRC="$REPO_DIR/bridge/kali_bridge.py"
if [[ ! -f "$BRIDGE_SRC" ]]; then
    echo "error: bridge/kali_bridge.py was not found next to this script. Run it from a clone of KaliLinuxMobile." >&2
    exit 1
fi

DEPS_SCRIPT="$REPO_DIR/scripts/install-kali-deps.sh"
if [[ "$INSTALL_TOOLS" -eq 1 ]]; then
    if [[ ! -f "$DEPS_SCRIPT" ]]; then
        echo "error: scripts/install-kali-deps.sh was not found. Run this from a full clone of KaliLinuxMobile." >&2
        exit 1
    fi
    DEPS_ARGS=(--profile "$PROFILE")
    if [[ -n "$EXTRAS" ]]; then
        DEPS_ARGS+=(--extras "$EXTRAS")
    fi
    echo "==> Installing Kali tools, libraries and wordlists (profile: $PROFILE)"
    bash "$DEPS_SCRIPT" "${DEPS_ARGS[@]}"
else
    echo "==> Installing bridge runtime only (python3 + aiohttp)"
    RUNTIME_PACKAGES=(python3 python3-aiohttp ca-certificates)
    if [[ -n "$EXTRAS" ]]; then
        # Word splitting is intentional for the package list.
        # shellcheck disable=SC2206
        EXTRA_PACKAGES=($EXTRAS)
        RUNTIME_PACKAGES+=("${EXTRA_PACKAGES[@]}")
    fi
    $SUDO apt-get update
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "${RUNTIME_PACKAGES[@]}"
fi

echo "==> Installing Kali Mobile Bridge files"
INSTALL_DIR="$RUN_HOME/.local/share/kali-mobile"
BIN_DIR="$RUN_HOME/.local/bin"
CONFIG_DIR="${XDG_CONFIG_HOME:-$RUN_HOME/.config}/kali-mobile"
TOKEN_FILE="$CONFIG_DIR/token"
SERVICE_DIR="$RUN_HOME/.config/systemd/user"

mkdir -p "$INSTALL_DIR" "$BIN_DIR" "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"
install -m 0755 "$BRIDGE_SRC" "$INSTALL_DIR/kali_bridge.py"

if [[ ! -s "$TOKEN_FILE" ]]; then
    OLD_UMASK="$(umask)"
    umask 077
    python3 -c 'import secrets; print(secrets.token_urlsafe(32))' > "$TOKEN_FILE"
    umask "$OLD_UMASK"
    echo "    Generated a new access token at $TOKEN_FILE"
else
    echo "    Keeping the existing access token at $TOKEN_FILE"
fi
chmod 600 "$TOKEN_FILE"

cat > "$BIN_DIR/kali-mobile-bridge" <<EOF
#!/usr/bin/env bash
set -euo pipefail
export KALI_MOBILE_HOST="\${KALI_MOBILE_HOST:-0.0.0.0}"
export KALI_MOBILE_PORT="\${KALI_MOBILE_PORT:-$PORT}"
export KALI_MOBILE_TOKEN_FILE="\${KALI_MOBILE_TOKEN_FILE:-$TOKEN_FILE}"
exec python3 "$INSTALL_DIR/kali_bridge.py" "\$@"
EOF
chmod 0755 "$BIN_DIR/kali-mobile-bridge"

SERVICE_STARTED=0
if [[ "$NO_SERVICE" -eq 0 ]] && command -v systemctl >/dev/null 2>&1; then
    echo "==> Installing systemd user service"
    mkdir -p "$SERVICE_DIR"
    cat > "$SERVICE_DIR/kali-mobile-bridge.service" <<EOF
[Unit]
Description=Kali Mobile Bridge for the Kali Linux Mobile iOS app
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
Environment=KALI_MOBILE_HOST=0.0.0.0
Environment=KALI_MOBILE_PORT=$PORT
Environment=KALI_MOBILE_TOKEN_FILE=$TOKEN_FILE
ExecStart=/usr/bin/env python3 $INSTALL_DIR/kali_bridge.py
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
EOF
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    if systemctl --user enable --now kali-mobile-bridge.service >/dev/null 2>&1; then
        SERVICE_STARTED=1
        echo "    Service started: systemctl --user status kali-mobile-bridge"
        if command -v loginctl >/dev/null 2>&1; then
            if [[ "$EUID" -eq 0 ]]; then
                loginctl enable-linger "$RUN_USER" >/dev/null 2>&1 || true
            else
                sudo loginctl enable-linger "$RUN_USER" >/dev/null 2>&1 || \
                    echo "    Tip: run 'sudo loginctl enable-linger $RUN_USER' if you want the bridge to start at boot without logging in."
            fi
        fi
    else
        echo "warning: could not start the systemd user service (no user D-Bus session?)."
        echo "         Start the bridge manually with: $BIN_DIR/kali-mobile-bridge"
    fi
else
    echo "==> Skipping systemd user service"
fi

LAN_IP="$(hostname -I 2>/dev/null | awk '{print $1}' || true)"
if [[ -z "$LAN_IP" ]]; then
    LAN_IP="<this-host-ip>"
fi
TS_IP=""
if command -v tailscale >/dev/null 2>&1; then
    TS_IP="$(tailscale ip -4 2>/dev/null | head -n 1 || true)"
fi

echo
echo "=================================================================="
echo " Kali Mobile Bridge is installed"
echo "=================================================================="
echo " Server URL : http://${LAN_IP}:${PORT}"
if [[ -n "$TS_IP" ]]; then
    echo " Tailscale  : http://${TS_IP}:${PORT}"
fi
echo " Token file : ${TOKEN_FILE}"
echo " Token      : $(cat "$TOKEN_FILE")"
echo " Service    : systemctl --user status kali-mobile-bridge"
echo
if [[ "$SERVICE_STARTED" -eq 0 ]]; then
    echo " The service is not running yet. Start it with:"
    echo "   ${BIN_DIR}/kali-mobile-bridge"
    echo
fi
echo " Open Kali Linux Mobile -> Servers -> +, enter the URL and token,"
echo " then tap Save & Connect. Use this only on networks you trust, or"
echo " put both devices on the same Tailscale tailnet."
echo "=================================================================="
