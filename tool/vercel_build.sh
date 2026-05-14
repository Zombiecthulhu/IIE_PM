#!/usr/bin/env bash
# Vercel (Linux) — shallow Flutter SDK + Flutter web release build.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

FLUTTER_DIR="${HOME}/.flutter_sdk_stable"
if [[ ! -f "${FLUTTER_DIR}/bin/flutter" ]]; then
  rm -rf "$FLUTTER_DIR"
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 "$FLUTTER_DIR"
fi
export PATH="${FLUTTER_DIR}/bin:${PATH}"
flutter config --no-analytics
flutter precache --web
flutter pub get

DEFINES=()
# Optional overrides (set in Vercel → Project → Settings → Environment Variables).
if [[ -n "${BASEROW_DATABASE_TOKEN:-}" ]]; then
  DEFINES+=(--dart-define="BASEROW_DATABASE_TOKEN=${BASEROW_DATABASE_TOKEN}")
fi
if [[ -n "${BASEROW_BASE_URL:-}" ]]; then
  DEFINES+=(--dart-define="BASEROW_BASE_URL=${BASEROW_BASE_URL}")
fi

flutter build web --release "${DEFINES[@]}"
