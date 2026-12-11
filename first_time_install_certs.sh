#!/bin/sh -eux

cp "${LEGO_CERT_PATH}" "/etc/nginx/ssl/${LEGO_CERT_DOMAIN}/${LEGO_CERT_DOMAIN}.crt"
cp "${LEGO_CERT_KEY_PATH}" "/etc/nginx/ssl/${LEGO_CERT_DOMAIN}/${LEGO_CERT_DOMAIN}.key"
nginx -t

if pidof nginx >/dev/null 2>&1; then
  nginx -s reload
fi
