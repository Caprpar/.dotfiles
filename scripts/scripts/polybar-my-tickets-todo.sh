#!/usr/bin/env bash
# Show count of my open tickets (not done, not waiting for customer).
set -uo pipefail
umask 077

# Polybar may start without the interactive shell's PATH.
twg_bin=$(command -v twg || printf '%s' "$HOME/.local/bin/twg")

jql='assignee = currentUser() AND statusCategory != Done AND status NOT IN ("Waiting for customer", "Waiting for Customer", Closed, Resolved)'

count=$(
  timeout --kill-after=2s 20s "$twg_bin" jira workitem query \
    --site surikat.atlassian.net \
    --jql "$jql" \
    --fields key \
    --limit 100 \
    --output json \
    --output-summary none 2>/dev/null |
    jq -r '
      if .ok == false or .error != null or ((.errors // []) | length > 0) or (.data.issues | type) != "array" then
        "?"
      else
        .data.issues | length
      end
    ' 2>/dev/null
) || count='?'
[[ -n $count ]] || count='?'

printf '%%{F#9b8ec4}󰄬 %s%%{F-}\n' "$count"
