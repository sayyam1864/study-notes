#!/usr/bin/env bash
# Builds the Flutter web app on Vercel.
#
# Vercel's build image has no Flutter SDK, so we fetch it (shallow clone of the
# chosen channel, or a pinned tag via FLUTTER_VERSION) and build the release web
# bundle into frontend/build/web, which vercel.json serves as static output.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLUTTER_DIR="${FLUTTER_HOME:-$HOME/flutter}"
FLUTTER_REF="${FLUTTER_VERSION:-stable}"

# Flutter needs unzip to unpack the Dart SDK.
if ! command -v unzip >/dev/null 2>&1; then
  echo "Installing unzip..."
  (dnf install -y unzip || yum install -y unzip) >/dev/null
fi

if [ ! -x "$FLUTTER_DIR/bin/flutter" ]; then
  echo "Fetching Flutter ($FLUTTER_REF)..."
  git clone --depth 1 --branch "$FLUTTER_REF" https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi
export PATH="$FLUTTER_DIR/bin:$PATH"

flutter config --no-analytics >/dev/null
flutter --version

cd "$ROOT/frontend"
flutter pub get
# No API_BASE_URL: release builds call /api on the same origin.
flutter build web --release ${FLUTTER_BUILD_ARGS:-}
