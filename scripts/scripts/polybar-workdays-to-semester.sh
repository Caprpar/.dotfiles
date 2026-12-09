#!/usr/bin/env bash
# Show workdays (mon-fri) left, today included, until vacation starts 23 december.
set -uo pipefail

year=$(date +%Y)
today=$(date +%F)
start="$year-12-23"
[[ $today > $start || $today == "$start" ]] && start="$((year + 1))-12-23"

count=0
d=$(date -d "$today" +%s)
end=$(date -d "$start" +%s)
while ((d < end)); do
  (($(date -d "@$d" +%u) <= 5)) && ((count++))
  d=$((d + 86400))
done

printf '%%{F#c8bfe8}󰢏 %s%%{F-}\n' "$count"
