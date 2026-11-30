#!/bin/bash
# check-undervoltage — Pi only. Fails when undervoltage events are frequent, not on a single dip.
# Counts kernel "Undervoltage detected" lines in the journal within the last WINDOW_MIN minutes.
# The journal, not dmesg: firewall log lines can push older events out of the dmesg ring buffer.
#   WINDOW_MIN     default 60
#   MAX_EVENTS     default 10; fail when the window holds at least this many events
#   KUMA_PUSH_URL  optional
# If running on a non-Pi (no vcgencmd), exits 0 with a "skipped" log line.

set -euo pipefail
NAME=check-undervoltage
LIB="$(dirname "$0")/../lib/pi-health.sh"
[[ -r /usr/local/lib/pi-health/pi-health.sh ]] && LIB=/usr/local/lib/pi-health/pi-health.sh
# shellcheck source=../lib/pi-health.sh
. "$LIB"

load_env "$NAME"
WINDOW_MIN="${WINDOW_MIN:-60}"
MAX_EVENTS="${MAX_EVENTS:-10}"

if ! command -v vcgencmd >/dev/null 2>&1; then
  log "$NAME" "skipped (vcgencmd not present — not a Pi)"
  exit 0
fi

raw=$(vcgencmd get_throttled 2>/dev/null | awk -F= '{print $2}')

count=$(journalctl -k --since "-${WINDOW_MIN}min" --no-pager -o cat 2>/dev/null \
  | grep -c 'Undervoltage detected' || true)
count=$(( ${count:-0} ))

msg="${count} undervoltage events in ${WINDOW_MIN} min (throttled=${raw:-unknown})"
if (( count >= MAX_EVENTS )); then
  report_and_exit "$NAME" 1 "$msg"
fi
report_and_exit "$NAME" 0 "$msg"
