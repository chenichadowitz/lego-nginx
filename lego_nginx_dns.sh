#!/bin/sh
set -eu

if [ -z "${DOMAIN:-}" ] || [ -z "${EMAIL:-}" ]; then
  echo "Must define DOMAIN, EMAIL!" >&2
  exit 1
fi

run_lego_renew() {
  /opt/lego renew \
    --dns cloudflare \
    --domains="${DOMAIN}" \
    --domains="*.${DOMAIN}" \
    --email="${EMAIL}" \
    --renew-days 45 \
    --deploy-hook /opt/install_certs.sh
}

set +e
run_lego_renew
exit_code=$?
set -e
echo "initial renew exit code ${exit_code}"

if [ ! -f "/etc/nginx/ssl/${DOMAIN}/${DOMAIN}.crt" ]; then
  mkdir -p "/etc/nginx/ssl/${DOMAIN}"
  /opt/lego run \
    --dns cloudflare \
    --key-type ec384 \
    --domains="${DOMAIN}" \
    --domains="*.${DOMAIN}" \
    --email="${EMAIL}" \
    --accept-tos \
    --deploy-hook /opt/first_time_install_certs.sh
fi

(
  while :; do
    sleep "${RENEW_INTERVAL:-12h}"
    if ! run_lego_renew; then
      echo "background lego renew failed (continuing)" >&2
    fi
  done
) &

exec nginx -g "daemon off;"
