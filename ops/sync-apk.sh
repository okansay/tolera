#!/usr/bin/env bash
# GitHub Release "android-latest" içindeki test APK'sını indirip
# https://ait.turkpediatri.com/indir/ altında yayınlar. agent.sh her çalıştığında çağırır.
set -uo pipefail
REPO=okansay/tolera
DL=/var/www/tolera/downloads
STATE=/var/lib/tolera
mkdir -p "$DL" "$STATE"
# İndirme sayfası her seferinde repodan güncellenir
[ -f /opt/tolera/web/indir.html ] && cp /opt/tolera/web/indir.html "$DL/index.html"

meta=$(curl -fsS --max-time 20 "https://api.github.com/repos/$REPO/releases/tags/android-latest" 2>/dev/null) || exit 0
stamp=$(printf '%s' "$meta" | python3 -c 'import sys,json
d=json.load(sys.stdin); a=[x for x in d.get("assets",[]) if x["name"]=="aitakip.apk"]
print(a[0]["updated_at"] if a else "")' 2>/dev/null)
[ -z "$stamp" ] && exit 0
base="https://github.com/$REPO/releases/download/android-latest"
tmp=$(mktemp -d)
if [ "$stamp" != "$(cat "$STATE/apk_stamp" 2>/dev/null)" ] && curl -fsSL --max-time 300 -o "$tmp/aitakip.apk" "$base/aitakip.apk" &&
   curl -fsSL --max-time 30 -o "$tmp/aitakip.json" "$base/aitakip.json" &&
   [ "$(head -c 2 "$tmp/aitakip.apk")" = "PK" ] && [ "$(stat -c%s "$tmp/aitakip.apk")" -gt 1000000 ]; then
  mv "$tmp/aitakip.apk" "$DL/aitakip.apk.new" && mv "$DL/aitakip.apk.new" "$DL/aitakip.apk"
  mv "$tmp/aitakip.json" "$DL/aitakip.json"
  chmod 644 "$DL"/*
  echo "$stamp" > "$STATE/apk_stamp"
fi
rm -rf "$tmp"

# Play yükleme paketi (AAB): kendi zaman damgasıyla, sunucudaki yükleme anahtarıyla imzalanır
astamp=$(printf '%s' "$meta" | python3 -c 'import sys,json
d=json.load(sys.stdin); a=[x for x in d.get("assets",[]) if x["name"]=="aitakip.aab"]
print(a[0]["updated_at"] if a else "")' 2>/dev/null)
if [ -n "$astamp" ] && [ "$astamp" != "$(cat "$STATE/aab_stamp" 2>/dev/null)" ]; then
  tmp=$(mktemp -d)
  build=$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("build",0))' "$DL/aitakip.json" 2>/dev/null || echo 0)
  if curl -fsSL --max-time 300 -o "$tmp/aitakip.aab" "$base/aitakip.aab" && [ "$(head -c 2 "$tmp/aitakip.aab")" = "PK" ] &&
     /opt/tolera/ops/sign-aab.sh "$tmp/aitakip.aab" "$build" >"$STATE/aab_sign.log" 2>&1; then
    echo "$astamp" > "$STATE/aab_stamp"
  fi
  rm -rf "$tmp"
fi
