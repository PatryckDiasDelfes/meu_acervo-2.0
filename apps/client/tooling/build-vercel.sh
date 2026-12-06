#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

bash tooling/build-client.sh web --check

flutter_version="$(cat ../../.flutter-version)"
sdk_dir="$(mktemp -d)"
trap 'rm -rf -- "$sdk_dir"' EXIT

git clone --depth 1 --branch "$flutter_version" https://github.com/flutter/flutter.git "$sdk_dir/flutter"
flutter="$sdk_dir/flutter/bin/flutter"

"$flutter" pub get --enforce-lockfile
FLUTTER_BIN="$flutter" bash tooling/build-client.sh web
