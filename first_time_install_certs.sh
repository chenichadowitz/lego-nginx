#!/bin/sh -eux

: "${LEGO_CERT_PATH:?}"
: "${LEGO_CERT_KEY_PATH:?}"
: "${LEGO_CERT_DOMAIN:?}"

dest_dir="/etc/nginx/ssl/${LEGO_CERT_DOMAIN}"
mkdir -p "$dest_dir"

cp "${LEGO_CERT_PATH}" "${dest_dir}/${LEGO_CERT_DOMAIN}.crt"
cp "${LEGO_CERT_KEY_PATH}" "${dest_dir}/${LEGO_CERT_DOMAIN}.key"
nginx -t

if pidof nginx >/dev/null 2>&1; then
  nginx -s reload
fi
