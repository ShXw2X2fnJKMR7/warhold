#!/bin/bash
# Fresh Ubuntu 24.04 server only; run from /opt/warhold
set -euo pipefail
cd /opt/warhold
[[ $EUID == 0 && -f server.py && -f /etc/warhold.env ]] || exit 1
domain=$(awk -F= '/^SITE_URL=https:\/\//{print substr($2,9)}' /etc/warhold.env)
[[ $domain =~ ^[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]] || { echo 'Set SITE_URL=https://your.domain without trailing slash'; exit 1; }
apt-get update
apt-get install -y python3-venv ffmpeg caddy curl
id warhold >/dev/null 2>&1 || useradd --system --home-dir /var/lib/warhold --shell /usr/sbin/nologin warhold
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
install -m 644 warhold.service /etc/systemd/system/warhold.service
systemctl daemon-reload
systemctl enable warhold
systemctl restart warhold
curl -fsS --retry 8 --retry-connrefused --retry-delay 1 http://127.0.0.1:8080/ >/dev/null
cp -n /etc/caddy/Caddyfile /etc/caddy/Caddyfile.before-warhold
printf '%s {\n  encode gzip\n  reverse_proxy 127.0.0.1:8080\n}\n' "$domain" >/etc/caddy/Caddyfile
caddy validate --config /etc/caddy/Caddyfile
systemctl enable --now caddy
systemctl reload caddy
