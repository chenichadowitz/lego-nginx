#!/bin/sh
set -eu

if [ -z "${DOMAIN:-}" ] || [ -z "${EMAIL:-}" ]; then
  echo "Must define DOMAIN, EMAIL!" >&2
  exit 1
fi

lego_renew="run --dns cloudflare --domains=${DOMAIN} --domains=*.${DOMAIN} --email=${EMAIL} --renew-days 45 --deploy-hook /opt/install_certs.sh"

set +e
/opt/lego ${lego_renew}
exit_code=$?
set -e
echo "exit code ${exit_code}"

if [ ! -f "/etc/nginx/ssl/${DOMAIN}/${DOMAIN}.crt" ] || [ "$exit_code" -ne 0 ]; then
  mkdir -p "/etc/nginx/ssl/${DOMAIN}"
  /opt/lego run --dns cloudflare --key-type ec384 --domains="${DOMAIN}" --domains="*.${DOMAIN}" --email="${EMAIL}" --accept-tos --deploy-hook /opt/first_time_install_certs.sh
fi

(
  while :; do
    sleep "${RENEW_INTERVAL:-12h}"
    /opt/lego ${lego_renew} || true
  done
) &

exec nginx -g "daemon off;"
