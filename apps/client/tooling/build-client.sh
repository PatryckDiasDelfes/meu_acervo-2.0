#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

case "${1:-}" in
  web) build_options=(web --no-web-resources-cdn) ;;
  apk) build_options=(apk --debug) ;;
  *) echo 'Uso: bash tooling/build-client.sh web|apk' >&2; exit 2 ;;
esac

require_https_url() {
  local value="$1"
  local name="$2"
  if [[ ! "$value" =~ ^https://[[:alnum:]][[:alnum:].-]*(:[0-9]+)?/?$ ]]; then
    echo "Defina $name com uma URL HTTPS sem espaços ou caminhos." >&2
    exit 1
  fi
}

require_https_url "${SUPABASE_URL:-}" SUPABASE_URL
require_https_url "${API_BASE_URL:-}" API_BASE_URL
if [[ ! "${SUPABASE_PUBLISHABLE_KEY:-}" =~ ^sb_publishable_[[:alnum:]_-]+$ ]]; then
  echo 'Defina SUPABASE_PUBLISHABLE_KEY com a chave pública sb_publishable_ do Supabase.' >&2
  exit 1
fi

if [[ "${2:-}" == --check ]]; then
  exit 0
fi

recovery_redirect=()
if [[ -n "${AUTH_RECOVERY_REDIRECT:-}" ]]; then
  recovery_redirect=(--dart-define="AUTH_RECOVERY_REDIRECT=$AUTH_RECOVERY_REDIRECT")
fi

"${FLUTTER_BIN:-flutter}" build "${build_options[@]}" --no-pub \
  --dart-define="SUPABASE_URL=${SUPABASE_URL%/}" \
  --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define="API_BASE_URL=${API_BASE_URL%/}" \
  "${recovery_redirect[@]}"
