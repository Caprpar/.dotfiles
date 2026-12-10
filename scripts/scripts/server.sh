#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf 'server: %s\n' "$*" >&2
  exit 1
}

root="$HOME/surikaterna"
[[ -d "$root" ]] || fail "Mappen $root finns inte."
root="$(cd "$root" && pwd -P)"
[[ "$(pwd -P)" == "$root" ]] || fail "Du måste befinna dig i $root/ innan du kör server."
[[ -n "${TMUX:-}" && -n "${TMUX_PANE:-}" ]] || fail "Du måste köra server inifrån en tmux-session."
command -v tmux >/dev/null || fail "tmux är inte installerat."
command -v tmux-servers >/dev/null || fail "tmux-servers är inte installerat."

servers=(
  'lx-api-server|npm run dev'
  'lx-booking|npm run dev:https'
  'lx-react-client|npm run dev:vite'
  "lx-tenant-api|export TENANTS='[\"pof\"]' && npm run dev"
  'inventory-engine|npm start'
  'lx-pesos|npm run dev'
  'lx-import-service|npm start'
  'grandprix|npm run dev'
)

for server in "${servers[@]}"; do
  project="${server%%|*}"
  [[ -f "$root/$project/package.json" ]] || fail "Saknar $root/$project/package.json."
done

is_shell() {
  case "$1" in bash | zsh | sh | fish | dash) return 0 ;; *) return 1 ;; esac
}

update_projects() {
  local server project dir branch
  for server in "${servers[@]}"; do
    project="${server%%|*}"
    dir="$root/$project"
    branch="$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
    if [[ "$branch" != develop ]]; then
      printf 'server: %s står på "%s", hoppar över uppdatering.\n' "$project" "${branch:-okänd branch}"
      continue
    fi
    printf 'server: uppdaterar %s...\n' "$project"
    git -C "$dir" pull --ff-only || {
      printf 'server: git pull misslyckades i %s, hoppar över.\n' "$project" >&2
      continue
    }
    (cd "$dir" && npm i) || printf 'server: npm i misslyckades i %s.\n' "$project" >&2
  done
}

stop_servers() {
  local rows="$1" id name state server project found waited=0
  while ((waited < 20)); do
    found=false
    while IFS=$'\t' read -r id name state; do
      for server in "${servers[@]}"; do
        project="${server%%|*}"
        [[ "$name" == "$project" ]] || continue
        if ! is_shell "${state##* }"; then
          found=true
          tmux send-keys -t "$id" C-c
        fi
      done
    done <<<"$rows"
    "$found" || return 0
    sleep 1
    waited=$((waited + 1))
    rows="$(tmux-servers list)"
  done
  printf 'server: några servrar stoppades inte inom 20 s.\n' >&2
}

# Panel finns redan: stoppa servrarna, uppdatera och starta dem igen.
if tmux-servers list >/dev/null 2>&1 ||
  tmux has-session -t '=_servers' 2>/dev/null ||
  tmux list-windows -a -F '#{window_name}' | grep -Fxq server-dev; then
  if ! rows="$(tmux-servers list 2>/dev/null)"; then
    # Panelfönstret är borta (t.ex. stängt) men servrarna lever parkerade: bygg om panelen.
    parked="$(tmux list-panes -a -F '#{session_name}	#{pane_id}	#{@server-name}' | awk -F'\t' '$1=="_servers" && $3!="" {print $2; exit}')"
    [[ -n "$parked" ]] || fail "Hittar ingen serverpanel eller parkerade servrar. Ta bort _servers och kör igen."
    session="$(tmux display-message -p -t "$TMUX_PANE" '#{session_id}')"
    tmux break-pane -d -s "$parked" -t "$session:" -n server-dev
    tmux-servers setup "$parked" >/dev/null
    rows="$(tmux-servers list)" || fail "Kunde inte bygga om serverpanelen."
  fi
  stop_servers "$rows"
  update_projects
  rows="$(tmux-servers list)"
  started=0
  for server in "${servers[@]}"; do
    project="${server%%|*}"
    command="${server#*|}"
    idle=
    running=false
    while IFS=$'\t' read -r id name state; do
      [[ "$name" == "$project" ]] || continue
      if is_shell "${state##* }"; then
        [[ -n "$idle" ]] || idle=$id
      else
        running=true
      fi
    done <<<"$rows"
    "$running" && continue
    if [[ -z "$idle" ]]; then
      tmux has-session -t '=_servers' 2>/dev/null ||
        fail "Ingen parkeringssession _servers. Kör tmux-servers setup."
      idle="$(tmux new-window -d -P -F '#{pane_id}' -t '=_servers:' -n "$project" -c "$root/$project")"
      tmux set-option -p -t "$idle" @server-name "$project"
      tmux select-pane -t "$idle" -T "$project"
    fi
    tmux send-keys -t "$idle" -l "$command"
    tmux send-keys -t "$idle" Enter
    printf 'server: startade %s igen.\n' "$project"
    started=$((started + 1))
  done
  ((started > 0)) || printf 'server: Alla servrar körs redan. Använd Ctrl+s, v för att välja server.\n'
  exit 0
fi

update_projects

session="$(tmux display-message -p -t "$TMUX_PANE" '#{session_id}')"
window_name=server-dev
if tmux list-windows -t "$session" -F '#{window_name}' | grep -Fxq "$window_name"; then
  fail "Fönstret $window_name finns redan i sessionen. Stäng det innan du startar igen."
fi

# Create all panes before starting the servers. The calling window is preserved.
first_project="${servers[0]%%|*}"
first_pane="$(tmux new-window -d -P -F '#{pane_id}' -t "$session:" -n "$window_name" -c "$root/$first_project")"
window="$(tmux display-message -p -t "$first_pane" '#{window_id}')"
panes=("$first_pane")

for ((index = 1; index < ${#servers[@]}; index++)); do
  project="${servers[$index]%%|*}"
  pane="$(tmux split-window -d -P -F '#{pane_id}' -t "$first_pane" -c "$root/$project")"
  panes+=("$pane")
  tmux select-layout -t "$window" tiled >/dev/null
done

for index in "${!servers[@]}"; do
  project="${servers[$index]%%|*}"
  command="${servers[$index]#*|}"
  tmux select-pane -t "${panes[$index]}" -T "${project##*/}"
  tmux send-keys -t "${panes[$index]}" -l "$command"
  tmux send-keys -t "${panes[$index]}" Enter
done

tmux-servers setup "$first_pane"
tmux select-window -t "$window"
tmux select-pane -t "$first_pane"
printf 'Startade %s utvecklingsservrar i panelen %s. Ctrl+s, v väljer server.\n' "${#servers[@]}" "$window_name"
