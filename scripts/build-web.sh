#!/usr/bin/env bash
# Build the Flutter web bundle. Output: flutter_app/build/web/
# Serve it from any static host (nginx, Vercel, Cloudflare Pages, etc.)
set -euo pipefail

API="${API_BASE_URL:-https://astim.net}"

cd "$(dirname "$0")/../flutter_app"

if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: install Flutter first: https://docs.flutter.dev/get-started/install"
  exit 1
fi

# Add web platform if not yet present
if [ ! -d "web" ]; then
  flutter create --platforms=web .
fi

flutter pub get
flutter gen-l10n || true

echo "Building web bundle, API base: $API"
flutter build web --release \
  --dart-define=API_BASE_URL="$API" \
  --web-renderer canvaskit

ls -la build/web/
echo
echo "Serve locally to test:"
echo "  cd build/web && python -m http.server 8080"
