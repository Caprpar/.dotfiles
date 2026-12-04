#!/usr/bin/env bash
# Usage: database-switch.sh p|f|s  (Production/FAT/Staging)
case "$1" in
  p) want="EU-Production-vnet" ;;
  f) want="EU-FAT-vnet" ;;
  s) want="EU-Staging-vnet" ;;
  *) exit 1 ;;
esac
id=$(warp-cli vnet 2>/dev/null | awk -v want="$want" '
/^  ID:/ { id=$2 }
/^  Name:/ { if ($2 == want) { print id; exit } }')
[ -n "$id" ] && warp-cli vnet "$id" && notify-send "Database" "Switched to $want"
