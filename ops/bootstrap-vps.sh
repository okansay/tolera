#!/usr/bin/env bash
# Tolera — VPS'e TEK SEFERLİK kurulum (root olarak).
#
#   curl -fsSL https://raw.githubusercontent.com/okansay/tolera/main/ops/bootstrap-vps.sh | bash
#
# Yaptıkları (mevcut sitelere/konteynerlere dokunmaz):
#   1. /opt/tolera  ← repo klonu (salt okunur, herkese açık repo)
#   2. /etc/tolera/tolera.env  ← rastgele parolalar/anahtarlar (sunucudan hiç çıkmaz)
#   3. Boş bir API portu seçer (8090–8199)
#   4. ait.turkpediatri.com için Let's Encrypt sertifikası (webroot)
#   5. systemd zamanlayıcısı: 2 dakikada bir GitHub'ı kontrol eder, yeni commit varsa dağıtır
#   6. İlk dağıtımı başlatır
# Tekrar çalıştırmak güvenlidir (idempotent).
set -euo pipefail

REPO_URL="https://github.com/okansay/tolera.git"
APP_DIR=/opt/tolera
ENV_DIR=/etc/tolera
ENV_FILE=$ENV_DIR/tolera.env
DOMAIN=ait.turkpediatri.com
STATE=/var/lib/tolera
WWW=/var/www/tolera

log() { printf '\n\033[1;36m[tolera]\033[0m %s\n' "$*"; }

[ "$(id -u)" = 0 ] || { echo "root olarak çalıştırın"; exit 1; }
command -v docker >/dev/null || { echo "docker bulunamadı"; exit 1; }
command -v nginx  >/dev/null || { echo "nginx bulunamadı"; exit 1; }
command -v git    >/dev/null || apt-get install -y git
command -v certbot >/dev/null || apt-get install -y certbot

mkdir -p "$ENV_DIR" "$STATE" "$WWW"/{app,admin,legal,ops} /var/www/certbot
chmod 700 "$ENV_DIR"

log "Repo: $APP_DIR"
if [ -d "$APP_DIR/.git" ]; then
  git -C "$APP_DIR" fetch -q origin main && git -C "$APP_DIR" reset -q --hard origin/main
else
  git clone -q "$REPO_URL" "$APP_DIR"
fi

if [ ! -f "$ENV_FILE" ]; then
  log "Ortam dosyası oluşturuluyor (rastgele anahtarlar)"
  port=""
  for p in $(seq 8090 8199); do
    if ! ss -ltnH "( sport = :$p )" | grep -q .; then port=$p; break; fi
  done
  [ -n "$port" ] || { echo "Boş port bulunamadı"; exit 1; }
  pg_pw=$(openssl rand -hex 24)
  umask 077
  cat > "$ENV_FILE" <<EOF
# Tolera üretim ortamı — bu dosya repo'da değildir, sunucudan çıkmaz.
APP_ENV=production
APP_NAME=Tolera
TOLERA_API_PORT=$port
POSTGRES_DB=tolera
POSTGRES_USER=tolera
POSTGRES_PASSWORD=$pg_pw
DATABASE_URL=postgresql+asyncpg://tolera:$pg_pw@postgres:5432/tolera
REDIS_URL=redis://redis:6379/0
JWT_SECRET_KEY=$(openssl rand -hex 32)
JWT_ALGORITHM=HS256
ACCESS_TOKEN_EXPIRE_MINUTES=15
REFRESH_TOKEN_EXPIRE_DAYS=30
ALLOWED_ORIGINS=https://$DOMAIN
RESEND_API_KEY=
RESEND_FROM_EMAIL=noreply@turkpediatri.com
FCM_SERVER_KEY=
IQAIR_API_KEY=
OPENMETEO_BASE_URL=https://api.open-meteo.com
EOF
  umask 022
fi
# shellcheck disable=SC1090
set -a; . "$ENV_FILE"; set +a

log "nginx: geçici HTTP bloğu + sertifika"
cp "$APP_DIR/infra/nginx/tolera_proxy_params" /etc/nginx/tolera_proxy_params
if [ ! -f "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" ]; then
  cat > /etc/nginx/sites-available/$DOMAIN <<EOF
server {
    listen 80; listen [::]:80;
    server_name $DOMAIN;
    location /.well-known/acme-challenge/ { root /var/www/certbot; }
    location / { return 200 'tolera kuruluyor'; add_header Content-Type text/plain; }
}
EOF
  ln -sf /etc/nginx/sites-available/$DOMAIN /etc/nginx/sites-enabled/$DOMAIN
  nginx -t && systemctl reload nginx
  certbot certonly --webroot -w /var/www/certbot -d "$DOMAIN" \
    --non-interactive --agree-tos --keep-until-expiring \
    || certbot certonly --webroot -w /var/www/certbot -d "$DOMAIN" \
         --non-interactive --agree-tos --register-unsafely-without-email --keep-until-expiring
fi
[ -f /etc/letsencrypt/options-ssl-nginx.conf ] || \
  curl -fsSL https://raw.githubusercontent.com/certbot/certbot/main/certbot-nginx/certbot_nginx/_internal/tls_configs/options-ssl-nginx.conf \
    -o /etc/letsencrypt/options-ssl-nginx.conf
[ -f /etc/letsencrypt/ssl-dhparams.pem ] || openssl dhparam -out /etc/letsencrypt/ssl-dhparams.pem 2048
# Yenilemede nginx'i yeniden yükle
mkdir -p /etc/letsencrypt/renewal-hooks/deploy
printf '#!/bin/sh\nsystemctl reload nginx\n' > /etc/letsencrypt/renewal-hooks/deploy/tolera-reload-nginx.sh
chmod +x /etc/letsencrypt/renewal-hooks/deploy/tolera-reload-nginx.sh

log "systemd zamanlayıcısı"
cat > /etc/systemd/system/tolera-agent.service <<EOF
[Unit]
Description=Tolera otomatik dağıtım ajanı
After=network-online.target docker.service

[Service]
Type=oneshot
ExecStart=/bin/bash $APP_DIR/ops/agent.sh
TimeoutStartSec=1800
Nice=10
EOF
cat > /etc/systemd/system/tolera-agent.timer <<EOF
[Unit]
Description=Tolera: 2 dakikada bir GitHub'ı kontrol et

[Timer]
OnCalendar=*:0/2
RandomizedDelaySec=15
Persistent=true

[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
systemctl enable --now tolera-agent.timer

log "İlk dağıtım (birkaç dakika sürebilir)"
rm -f "$STATE/deployed_main" "$STATE/deployed_web"
bash "$APP_DIR/ops/agent.sh" || true
log "Bitti. Durum: https://$DOMAIN/_ops/status.json"
