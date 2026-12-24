#!/bin/sh
# Container entrypoint: make sure a strong access token exists, then start the
# Kali Mobile Bridge as the unprivileged "kali" user.
set -eu

TOKEN_FILE="${KALI_MOBILE_TOKEN_FILE:-/data/token}"

mkdir -p "$(dirname "$TOKEN_FILE")"

if [ ! -s "$TOKEN_FILE" ]; then
    umask 077
    python3 -c 'import secrets; print(secrets.token_urlsafe(32))' > "$TOKEN_FILE"
    chmod 600 "$TOKEN_FILE" 2>/dev/null || true
    echo "=================================================================="
    echo " Kali Mobile Bridge generated a new access token"
    echo " Token file : $TOKEN_FILE"
    echo " Read it    : docker compose exec kali cat $TOKEN_FILE"
    echo "=================================================================="
fi

exec python3 /opt/kali-mobile/kali_bridge.py "$@"
