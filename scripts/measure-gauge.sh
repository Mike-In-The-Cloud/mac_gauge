#!/bin/bash
# Read-only resource check for the running Gauge app.
# Usage: scripts/measure-gauge.sh [minutes] [seconds between samples]
set -euo pipefail

minutes="${1:-10}"
step="${2:-5}"

pid="$(pgrep -x Gauge || true)"
if [[ -z "$pid" ]]; then
	echo "error: Gauge is not running" >&2
	exit 1
fi

samples=$(( minutes * 60 / step ))
echo "Gauge pid $pid: $samples samples, every ${step}s, over ${minutes} min"

# `ps %cpu` is a decaying average; cumulative CPU time over wall time is exact.
cpu_seconds() {
	ps -o time= -p "$pid" | awk -F'[:.]' '{
		if (NF == 4) print $1 * 3600 + $2 * 60 + $3 + $4 / 100;
		else print $1 * 60 + $2 + $3 / 100
	}'
}

start_cpu="$(cpu_seconds)"
start_wall="$(date +%s)"
peak=0
for (( i = 0; i < samples; i++ )); do
	sleep "$step"
	now="$(ps -o %cpu= -p "$pid" | tr -d ' ')"
	peak="$(awk -v a="$peak" -v b="$now" 'BEGIN { print (b > a) ? b : a }')"
done
end_cpu="$(cpu_seconds)"
end_wall="$(date +%s)"

awk -v s="$start_cpu" -v e="$end_cpu" -v w="$(( end_wall - start_wall ))" -v p="$peak" 'BEGIN {
	printf "CPU average: %.2f%% of one core (%.2f s CPU in %d s)\n", (e - s) / w * 100, e - s, w
	printf "CPU peak (ps): %.1f%%\n", p
}'

echo "--- footprint"
footprint "$pid" 2>/dev/null | grep -E "Footprint|phys_footprint" | head -3 || echo "footprint unavailable"
echo "--- leaks"
leaks "$pid" 2>/dev/null | grep -E "leaks for" || echo "leaks unavailable"
