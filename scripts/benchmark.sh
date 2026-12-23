#!/usr/bin/env bash
# Run after the local Docker Compose lab is up and the video is available.
set -euo pipefail

samples="${1:-5}"
[[ "$samples" =~ ^[1-9][0-9]*$ ]] && (( samples <= 100 )) || {
  echo "Usage: bash scripts/benchmark.sh [1-100 samples]" >&2
  exit 2
}
origin="${ORIGIN_URL:-http://localhost:8081/HMNARNH02.mp4}"
cache="${CACHE_URL:-http://localhost:8080/HMNARNH02.mp4}"
headers="$(mktemp)"
trap 'rm -f "$headers"' EXIT

request() {
  local phase="$1" url="$2" expected="$3" sample="$4" suffix="$5"
  local result status times observed separator='?'
  [[ "$url" == *\?* ]] && separator='&'
  result="$(curl --silent --show-error --fail --max-time 120 \
    --dump-header "$headers" --output /dev/null \
    --write-out '%{http_code},%{time_starttransfer},%{time_total}' \
    "$url${separator}benchmark=$suffix")"
  status="${result%%,*}"
  times="${result#*,}"
  observed="$(awk 'tolower($1) == "x-cache:" {gsub(/\r/, "", $2); print $2}' "$headers" | tail -n 1)"
  [[ "$status" == 200 && "$observed" == "$expected" ]] || {
    echo "Unexpected response: phase=$phase status=$status cache=${observed:-none}, expected=${expected:-none}" >&2
    exit 1
  }
  printf '%s,%s,%s,%s,%s\n' "$sample" "$phase" "${observed:-NA}" "$status" "$times"
}

printf 'sample,phase,cache_status,http_status,ttfb_seconds,total_seconds\n'
run_id="$(date +%s)-$$-$RANDOM"
for ((i=1; i<=samples; i++)); do
  suffix="$run_id-$i"
  request origin "$origin" '' "$i" "$suffix"
  request miss "$cache" MISS "$i" "$suffix"
  request hit "$cache" HIT "$i" "$suffix"
done
