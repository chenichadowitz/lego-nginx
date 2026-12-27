#!/bin/sh
set -eux

: "${LEGO_HOOK_CERT_PATH:?}"
: "${LEGO_HOOK_CERT_KEY_PATH:?}"
: "${LEGO_HOOK_CERT_NAME:?}"

dest_dir="/etc/nginx/ssl/${LEGO_HOOK_CERT_NAME}"
mkdir -p "$dest_dir"

install -m 644 "$LEGO_HOOK_CERT_PATH" "${dest_dir}/${LEGO_HOOK_CERT_NAME}.crt"
install -m 600 "$LEGO_HOOK_CERT_KEY_PATH" "${dest_dir}/${LEGO_HOOK_CERT_NAME}.key"

nginx -t

if pidof nginx >/dev/null 2>&1; then
  nginx -s reload
fi
