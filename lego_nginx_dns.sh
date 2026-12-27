#!/bin/sh
set -eu

if [ -z "${DOMAIN:-}" ] || [ -z "${EMAIL:-}" ]; then
  echo "Must define DOMAIN, EMAIL!" >&2
  exit 1
fi

export LEGO_DNS_RESOLVERS="${LEGO_DNS_RESOLVERS:-1.1.1.1:53,8.8.8.8:53}"
LEGO_PATH="${LEGO_PATH:-/opt/.lego}"

run_lego() {
  /opt/lego run \
    --path "${LEGO_PATH}" \
    --dns cloudflare \
    --key-type ec384 \
    --domains="${DOMAIN}" \
    --domains="*.${DOMAIN}" \
    --email="${EMAIL}" \
    --renew-days 45 \
    --accept-tos \
    --deploy-hook /opt/install_certs.sh
}

# Initial issuance or renewal (keep --domains="${DOMAIN}" first so cert-name stays "${DOMAIN}")
if ! run_lego; then
  echo "initial lego run failed" >&2
fi

# If a valid cert already existed in LEGO_PATH, lego skipped the deploy hook — sync it now
if [ -f "${LEGO_PATH}/certificates/${DOMAIN}.crt" ] && {
  ! cmp -s "${LEGO_PATH}/certificates/${DOMAIN}.crt" "/etc/nginx/ssl/${DOMAIN}/${DOMAIN}.crt" ||
  ! cmp -s "${LEGO_PATH}/certificates/${DOMAIN}.key" "/etc/nginx/ssl/${DOMAIN}/${DOMAIN}.key"
}; then
  LEGO_HOOK_CERT_NAME="${DOMAIN}" \
  LEGO_HOOK_CERT_PATH="${LEGO_PATH}/certificates/${DOMAIN}.crt" \
  LEGO_HOOK_CERT_KEY_PATH="${LEGO_PATH}/certificates/${DOMAIN}.key" \
  /opt/install_certs.sh
fi

(
  while :; do
    sleep "${RENEW_INTERVAL:-12h}"
    if ! run_lego; then
      echo "background lego run failed (continuing)" >&2
    fi
  done
) &

exec nginx -g "daemon off;"
