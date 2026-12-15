#!/usr/bin/env bash
set -euo pipefail

TARGET_URL="${1:-https://artandyo.cloud/up}"
LOG_FILE="/var/log/makanyuk-uptime.log"
TIMESTAMP="$(date '+%Y-%m-%d %H:%M:%S %Z')"

HTTP_CODE="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 10 "$TARGET_URL" || printf '000')"

if [[ "$HTTP_CODE" == "200" ]]; then
  printf '[%s] OK %s (HTTP %s)\n' "$TIMESTAMP" "$TARGET_URL" "$HTTP_CODE" >> "$LOG_FILE"
  exit 0
fi

MSG="[$TIMESTAMP] ALERT $TARGET_URL returned HTTP $HTTP_CODE"
printf '%s\n' "$MSG" >> "$LOG_FILE"
logger -t makanyuk-uptime "$MSG" || true
exit 1
