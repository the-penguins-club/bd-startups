#!/usr/bin/env bash
set -euo pipefail

output="${1:-dead-links.tsv}"
: > "$output"

command -v curl >/dev/null || {
  echo "curl is required" >&2
  exit 1
}

raw_urls="$(mktemp)"
sorted_urls="${raw_urls}.sorted"
trap 'rm -f "$raw_urls" "$sorted_urls"' EXIT

set +e
grep -Eoh 'https?://[^[:space:]")<>]+' README.md README.en.md > "$raw_urls"
grep_status=$?
set -e

if (( grep_status > 1 )); then
  echo "Could not read README files" >&2
  exit "$grep_status"
fi

sed -E 's/[.,;]+$//' "$raw_urls" | sort -u > "$sorted_urls"

while IFS= read -r url; do
  [[ -n "$url" ]] || continue

  status="$(curl --location --silent --show-error \
    --output /dev/null \
    --write-out '%{http_code}' \
    --connect-timeout 10 \
    --max-time 25 \
    -- "$url" || true)"

  [[ "$status" =~ ^[0-9]{3}$ ]] || status="000"

  if [[ "$status" == "000" ]] || (( 10#$status >= 400 )); then
    printf '%s\t%s\n' "$url" "$status" >> "$output"
  fi

  sleep 1
done < "$sorted_urls"
