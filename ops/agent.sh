#!/usr/bin/env bash
# Tolera dağıtım ajanı — systemd zamanlayıcısı 2 dakikada bir çalıştırır.
# GitHub'daki main (kod) ve web-dist (derlenmiş Flutter web) dallarını kontrol eder;
# değişiklik varsa ops/deploy.sh'yi çalıştırır. Bu dosya bilerek kısa tutulur:
# güncel deploy.sh her seferinde repo'dan taze okunur.
set -uo pipefail
APP_DIR=/opt/tolera
WEB_DIR=/opt/tolera-web
STATE=/var/lib/tolera
mkdir -p "$STATE"
exec 9>"$STATE/agent.lock"
flock -n 9 || exit 0

# Test APK'sı (GitHub Release) değiştiyse /indir/ altına al — kod değişikliğinden bağımsız
[ -x "$APP_DIR/ops/sync-apk.sh" ] && timeout 400 "$APP_DIR/ops/sync-apk.sh" || true

git -C "$APP_DIR" fetch -q origin main || exit 0
remote_main=$(git -C "$APP_DIR" rev-parse origin/main)

remote_web=""
if git ls-remote --exit-code -q https://github.com/okansay/tolera.git refs/heads/web-dist >/dev/null 2>&1; then
  if [ -d "$WEB_DIR/.git" ]; then
    git -C "$WEB_DIR" fetch -q --depth 1 origin web-dist
  else
    git clone -q --depth 1 --branch web-dist https://github.com/okansay/tolera.git "$WEB_DIR"
  fi
  remote_web=$(git -C "$WEB_DIR" rev-parse FETCH_HEAD 2>/dev/null || git -C "$WEB_DIR" rev-parse HEAD)
fi

last_main=$(cat "$STATE/deployed_main" 2>/dev/null || true)
last_web=$(cat "$STATE/deployed_web" 2>/dev/null || true)
[ "$remote_main" = "$last_main" ] && [ "$remote_web" = "$last_web" ] && exit 0

git -C "$APP_DIR" reset -q --hard "$remote_main"
[ -n "$remote_web" ] && git -C "$WEB_DIR" reset -q --hard "$remote_web"

CHANGED_MAIN=$([ "$remote_main" != "$last_main" ] && echo 1 || echo 0) \
CHANGED_WEB=$([ "$remote_web" != "$last_web" ] && echo 1 || echo 0) \
REMOTE_MAIN=$remote_main REMOTE_WEB=$remote_web \
  bash "$APP_DIR/ops/deploy.sh"
