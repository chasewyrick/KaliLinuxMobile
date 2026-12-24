# syntax=docker/dockerfile:1
#
# Kali Linux Mobile - Kali host container
#
# Builds Kali rolling with the Kali Mobile Bridge, a non-root "kali" user with
# passwordless sudo, and Kali's default headless tool set. The bridge listens on
# port 8787 and stores its bearer token in the /data volume.
#
# Add more tool categories by overriding KALI_PACKAGES, for example:
#   KALI_PACKAGES="kali-linux-headless kali-tools-web kali-tools-wireless seclists wordlists" \
#     docker compose up -d --build

FROM kalilinux/kali-rolling

ARG DEBIAN_FRONTEND=noninteractive
ARG KALI_PACKAGES="kali-linux-headless"

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    KALI_MOBILE_HOST=0.0.0.0 \
    KALI_MOBILE_PORT=8787 \
    KALI_MOBILE_TOKEN_FILE=/data/token

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        python3 \
        python3-aiohttp \
        iproute2 \
        iputils-ping \
        net-tools \
        sudo \
        tini \
        ${KALI_PACKAGES} \
    && rm -rf /var/lib/apt/lists/*

# Non-root interactive user with passwordless sudo for tools that need it.
RUN useradd --create-home --shell /bin/bash --groups sudo kali \
    && echo 'kali ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/kali \
    && chmod 0440 /etc/sudoers.d/kali \
    && install -d -o kali -g kali -m 0700 /data /opt/kali-mobile

COPY bridge/kali_bridge.py /opt/kali-mobile/kali_bridge.py
COPY bridge/entrypoint.sh /usr/local/bin/kali-mobile-entrypoint
RUN chmod 0755 /usr/local/bin/kali-mobile-entrypoint \
    && chown -R kali:kali /opt/kali-mobile

USER kali
WORKDIR /home/kali

VOLUME ["/data"]
EXPOSE 8787

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
    CMD python3 -c "import os, urllib.request; urllib.request.urlopen('http://127.0.0.1:' + os.environ.get('KALI_MOBILE_PORT', '8787') + '/', timeout=3)" || exit 1

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/kali-mobile-entrypoint"]
