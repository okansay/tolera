#!/usr/bin/env bash
# Build a debug or release APK for the Flutter app.
# Usage:
#   bash scripts/build-apk.sh                      # debug, default API
#   bash scripts/build-apk.sh release              # release, default API
#   API_BASE_URL=http://10.0.2.2:8000 bash scripts/build-apk.sh   # emülatörde yerel backend
set -euo pipefail

MODE="${1:-debug}"
API="${API_BASE_URL:-https://astim.net}"   # canlı API ana alan adında (api.astim.net yanıt vermez)

if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: 'flutter' not in PATH. Install Flutter SDK first:"
  echo "  https://docs.flutter.dev/get-started/install"
  exit 1
fi

cd "$(dirname "$0")/../flutter_app"

echo "=== flutter pub get ==="
flutter pub get

echo "=== flutter gen-l10n ==="
flutter gen-l10n || true

echo "=== Plus Jakarta Sans check ==="
if [ ! -f assets/fonts/PlusJakartaSans-Regular.ttf ]; then
  echo "  fonts missing — running fetch-fonts.sh"
  bash ../scripts/fetch-fonts.sh
fi

echo "=== flutter analyze ==="
flutter analyze || echo "  (analyzer warnings — continuing)"

echo "=== build apk ($MODE) ==="
if [ "$MODE" = "release" ]; then
  flutter build apk --release --split-per-abi \
    --dart-define=API_BASE_URL="$API"
  ls -la build/app/outputs/flutter-apk/*release*.apk
else
  flutter build apk --debug --dart-define=API_BASE_URL="$API"
  ls -la build/app/outputs/flutter-apk/*debug*.apk
fi

echo
echo "Install on a connected device:"
echo "  adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-${MODE}.apk"
