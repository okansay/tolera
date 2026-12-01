#!/usr/bin/env bash
# Play Store yükleme paketi: CI'ın derlediği AAB'yi sunucudaki kalıcı YÜKLEME
# anahtarıyla imzalar. Anahtar ve parolası yalnızca /etc/tolera altında durur
# (root, 600); CI'a veya repoya hiç çıkmaz. İlk çalıştırmada anahtar üretilir.
#   girdi : $1 = indirilen AAB, $2 = build numarası
#   çıktı : /var/www/tolera/downloads/aitakip-play.aab (+ aitakip-play.json)
set -euo pipefail
IN=$1; BUILD=${2:-0}
DL=/var/www/tolera/downloads
KS=/etc/tolera/play-upload.jks
PASSF=/etc/tolera/play-upload.pass

if ! command -v jarsigner >/dev/null 2>&1 || ! command -v zip >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1 || true
  apt-get install -y -qq openjdk-17-jdk-headless zip >/dev/null 2>&1 || true
fi
command -v jarsigner >/dev/null 2>&1 || { echo "jarsigner yok" >&2; exit 1; }

umask 077
if [ ! -f "$KS" ]; then
  openssl rand -hex 24 > "$PASSF"
  keytool -genkeypair -keystore "$KS" -alias upload -keyalg RSA -keysize 4096 \
    -validity 12000 -storepass "$(cat "$PASSF")" -keypass "$(cat "$PASSF")" \
    -dname "CN=AiTakip Upload, O=turkpediatri, L=Istanbul, C=TR" >/dev/null 2>&1
  chmod 600 "$KS" "$PASSF"
fi
P=$(cat "$PASSF")

work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cp "$IN" "$work/app.aab"
# CI imzasını çıkar, yükleme anahtarıyla yeniden imzala
zip -q -d "$work/app.aab" 'META-INF/*.SF' 'META-INF/*.RSA' 'META-INF/*.DSA' 'META-INF/*.EC' 'META-INF/MANIFEST.MF' >/dev/null 2>&1 || true
jarsigner -keystore "$KS" -storepass "$P" -keypass "$P" -sigalg SHA256withRSA -digestalg SHA-256 \
  "$work/app.aab" upload >/dev/null
jarsigner -verify "$work/app.aab" >/dev/null

umask 022
mv "$work/app.aab" "$DL/aitakip-play.aab"
chmod 644 "$DL/aitakip-play.aab"
sha1=$(keytool -list -v -keystore "$KS" -storepass "$P" -alias upload 2>/dev/null | awk -F': ' '/SHA1:/{print $2; exit}')
sha256=$(keytool -list -v -keystore "$KS" -storepass "$P" -alias upload 2>/dev/null | awk -F': ' '/SHA256:/{print $2; exit}')
printf '{"build":%s,"size":%s,"sha256":"%s","upload_cert_sha1":"%s","upload_cert_sha256":"%s","signed_at":"%s"}\n' \
  "$BUILD" "$(stat -c%s "$DL/aitakip-play.aab")" "$(sha256sum "$DL/aitakip-play.aab" | cut -d' ' -f1)" \
  "$sha1" "$sha256" "$(date -u +%FT%TZ)" > "$DL/aitakip-play.json"
chmod 644 "$DL/aitakip-play.json"
