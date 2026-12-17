#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

trim_whitespace() {
  local value="$1"
  value="${value#"${value%%[![:space:]]*}"}"
  printf '%s' "${value%"${value##*[![:space:]]}"}"
}

SUPABASE_URL="$(trim_whitespace "${SUPABASE_URL:-}")"
API_BASE_URL="$(trim_whitespace "${API_BASE_URL:-}")"
SUPABASE_PUBLISHABLE_KEY="$(trim_whitespace "${SUPABASE_PUBLISHABLE_KEY:-}")"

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

if [[ "${1:-}" == --check ]]; then
  exit 0
fi

recovery_redirect=()
if [[ -n "${AUTH_RECOVERY_REDIRECT:-}" ]]; then
  recovery_redirect=(--dart-define="AUTH_RECOVERY_REDIRECT=$AUTH_RECOVERY_REDIRECT")
fi

abi=()
if [[ "${SPLIT_ABI:-}" == true ]]; then abi=(--split-per-abi); fi
"${FLUTTER_BIN:-flutter}" build apk --debug --no-pub "${abi[@]}" \
  --dart-define="SUPABASE_URL=${SUPABASE_URL%/}" \
  --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY" \
  --dart-define="API_BASE_URL=${API_BASE_URL%/}" \
  "${recovery_redirect[@]}"
