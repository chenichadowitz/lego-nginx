#!/bin/sh
set -eu

if [ -z "${DOMAIN:-}" ] || [ -z "${EMAIL:-}" ]; then
  echo "Must define DOMAIN, EMAIL!" >&2
  exit 1
fi

export LEGO_DNS_RESOLVERS="${LEGO_DNS_RESOLVERS:-1.1.1.1:53,8.8.8.8:53}"
LEGO_PATH="${LEGO_PATH:-/opt/.lego}"

send_discord_alert() {
  [ -n "${DISCORD_WEBHOOK_URL:-}" ] || return 0

  escaped=$(printf '%s' "$1" | awk '
    {
      out = ""
      for (i = 1; i <= length($0); i++) {
        c = substr($0, i, 1)
        if (c == "\\")      out = out "\\\\"
        else if (c == "\"") out = out "\\\""
        else if (c == "\t") out = out "\\t"
        else if (c == "\r") out = out "\\r"
        else                out = out c
      }
      printf "%s%s", (NR > 1 ? "\\n" : ""), out
    }')

  if ! curl -fsS -m 10 \
    -H "Content-Type: application/json" \
    -d "{\"content\":\"${escaped}\"}" \
    "${DISCORD_WEBHOOK_URL}" >/dev/null; then
    echo "failed to send Discord webhook alert" >&2
  fi
}

run_lego() {
  context="$1"
  log_file=$(mktemp)
  rc=0

  /opt/lego run \
    --path "${LEGO_PATH}" \
    --dns cloudflare \
    --key-type ec384 \
    --domains="${DOMAIN}" \
    --domains="*.${DOMAIN}" \
    --email="${EMAIL}" \
    --renew-days 45 \
    --accept-tos \
    --deploy-hook /opt/install_certs.sh >"$log_file" 2>&1 || rc=$?

  # Always emit full output to stdout so docker logs stays complete
  cat "$log_file"

  if [ "$rc" -ne 0 ]; then
    err_tail=$(tail -n 15 "$log_file" | tail -c 1500)
    send_discord_alert "**nginx/lego alert (\`${DOMAIN}\`)**: ${context} run failed (exit ${rc}) on \`$(hostname)\`
\`\`\`
${err_tail}
\`\`\`"
  fi

  rm -f "$log_file"
  return "$rc"
}

if ! run_lego "initial"; then
  echo "initial lego run failed" >&2
fi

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
    if ! run_lego "background"; then
      echo "background lego run failed (continuing)" >&2
    fi
  done
) &

exec nginx -g "daemon off;"
