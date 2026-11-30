#!/usr/bin/env bash
# Download Plus Jakarta Sans (OFL) into flutter_app/assets/fonts/
# Usage: bash scripts/fetch-fonts.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FONT_DIR="$SCRIPT_DIR/../flutter_app/assets/fonts"
mkdir -p "$FONT_DIR"

BASE="https://github.com/itfoundry/Plus-Jakarta-Sans/raw/main/fonts/ttf"
WEIGHTS=(
  "PlusJakartaSans-Regular.ttf"
  "PlusJakartaSans-Medium.ttf"
  "PlusJakartaSans-SemiBold.ttf"
  "PlusJakartaSans-Bold.ttf"
  "PlusJakartaSans-ExtraBold.ttf"
)

echo "Downloading Plus Jakarta Sans into $FONT_DIR"
for f in "${WEIGHTS[@]}"; do
  url="$BASE/$f"
  out="$FONT_DIR/$f"
  if [ -f "$out" ]; then
    echo "  ✓ $f (already present)"
    continue
  fi
  echo "  → $f"
  curl -sSfL "$url" -o "$out" || {
    echo "    failed; trying Google Fonts fallback…"
    # Google Fonts fallback URLs for Plus Jakarta Sans (manual mapping)
    case "$f" in
      *Regular*)    weight=400 ;;
      *Medium*)     weight=500 ;;
      *SemiBold*)   weight=600 ;;
      *Bold.ttf)    weight=700 ;;
      *ExtraBold*)  weight=800 ;;
    esac
    curl -sSfL "https://fonts.googleapis.com/css2?family=Plus+Jakarta+Sans:wght@${weight}&display=swap" \
      | grep -oE 'https://[^)]+\.ttf' | head -1 \
      | xargs -I {} curl -sSfL {} -o "$out"
  }
done

echo
echo "Done. Files:"
ls -la "$FONT_DIR"
