#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
: "${BASE_URL:?Set BASE_URL to the new public Render origin plus /api/v1 in Vercel}"
BASE_URL="${BASE_URL%/}"
if [[ ! "$BASE_URL" =~ ^https://[A-Za-z0-9.-]+/api/v1$ ]]; then
    echo 'BASE_URL must be an HTTPS origin followed by /api/v1, with no credentials or query string.' >&2
    exit 1
fi
case "${BASE_URL,,}" in
    https://localhost/*|https://127.0.0.1/*|https://0.0.0.0/*)
        echo 'Choose the new public Render URL.' >&2
        exit 1 ;;
esac
# The supplied client was built with 3.47.8. The lockfile needs at least 3.47.0.
sdk="$(mktemp -d)"
trap 'rm -rf -- "$sdk"' EXIT
git clone --depth 1 --single-branch --branch "${FLUTTER_VERSION:-3.47.8}" \
    https://github.com/flutter/flutter.git "$sdk/flutter"
export PATH="$sdk/flutter/bin:$PATH"
export CI=true
flutter config --no-analytics --enable-web
flutter --version
flutter pub get --enforce-lockfile
flutter build web --release --no-pub --dart-define="BASE_URL=$BASE_URL"
test -s build/web/index.html
test -s build/web/main.dart.js
grep -Fq -- "$BASE_URL" build/web/main.dart.js || {
    echo "API URL was not found in the compiled web client." >&2
    exit 1
}
