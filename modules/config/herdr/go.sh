# Built by modules/programs/herdr.nix into `herdr-go`, the plugin's `go`
# popup (plugin/herdr-plugin.toml), opened by prefix+space and by ctrl-p in
# AeroSpace's herdr mode.
#
# Usage: herdr-go [new]
#
# One list of everything: a new agent, agents across spaces, then spaces, then
# repos with no space yet. An agent goes straight to it; a space lists its
# agents, a new agent and its terminal; a repo gets a space with claude
# running in it. The agents, spaces and terminals themselves are
# herdr-agent's (agent.sh).
#
# A new agent asks where, the current space first, so enter starts it here;
# `herdr-go new` (the plugin's `new` popup, ctrl-t and prefix+a) starts there.

H="${HERDR_BIN_PATH:-herdr}"

dim=$'\e[2m' red=$'\e[31m' yellow=$'\e[33m' off=$'\e[0m'

spaces=$("$H" workspace list)

# kind <tab> target <tab> what fzf shows
agents() { # [<space_id>]
  "$H" agent list | jq -r --arg w "${1:-}" --argjson spaces "$spaces" \
    --arg dim "$dim" --arg red "$red" --arg yellow "$yellow" --arg off "$off" '
    ($spaces.result.workspaces | map({(.workspace_id): .label}) | add) as $label |
    # Who needs you first: blocked, then done-and-waiting, then working.
    .result.agents | map(select($w == "" or .workspace_id == $w)) |
    sort_by({blocked: 0, idle: 1, working: 2}[.agent_status] // 3) | .[] |
    (if .agent_status == "blocked" then "\($red)◉\($off)"
     elif .agent_status == "working" then "\($yellow)●\($off)"
     else "○" end) as $icon |
    "agent\t\(.pane_id)\t\($icon) \(.terminal_title_stripped // .agent)  \($dim)\($label[.workspace_id])\($off)"'
}

space_rows=$(printf '%s' "$spaces" | jq -r '.result.workspaces[] | "space\t\(.workspace_id)\t▸ \(.label)"')

# Repos without a space yet. A space doesn't record a directory of its own, so
# "has a space" means a space carries the repo's name.
labels=$(printf '%s' "$spaces" | jq -r '.result.workspaces[].label')
repo_rows=$(
  for d in "$HOME"/wmtn/*/ "$HOME"/perso/*/ "$HOME/.config/nixos-config/"; do
    [ -d "$d/.git" ] || continue
    d="${d%/}"
    name=$(basename "$d")
    printf '%s\n' "$labels" | grep -qxF "$name" ||
      printf 'repo\t%s\t%s+ %s  (new space)%s\n' "$d" "$dim" "$name" "$off"
  done
)

pick() { # <prompt>
  grep -v '^$' | fzf --ansi --delimiter='\t' --with-nth=3 --prompt="$1" --reverse --no-sort
}

if [ "${1:-}" = new ]; then
  kind=where
else
  choice=$(printf 'where\t\t+ new agent\n%s\n%s\n%s\n' "$(agents)" "$space_rows" "$repo_rows" | pick 'go> ') || exit 0
  kind=$(printf '%s' "$choice" | cut -f1)
  target=$(printf '%s' "$choice" | cut -f2)
fi

if [ "$kind" = where ]; then
  # A space, the focused one first, or a repo to make one for.
  here_first=$(printf '%s' "$spaces" | jq -r \
    '.result.workspaces | sort_by(.focused | not)[] | "new\t\(.workspace_id)\t▸ \(.label)"')
  choice=$(printf '%s\n%s\n' "$here_first" "$repo_rows" | pick 'new agent in> ') || exit 0
  kind=$(printf '%s' "$choice" | cut -f1)
  target=$(printf '%s' "$choice" | cut -f2)
fi

if [ "$kind" = space ]; then
  name=$("$H" workspace list | jq -r --arg w "$target" \
    '.result.workspaces[] | select(.workspace_id == $w) | .label')
  choice=$(printf '%s\nnew\t%s\t+ new agent\nterm\t%s\t>_ terminal\n' "$(agents "$target")" "$target" "$target" |
    pick "$name> ") || exit 0
  kind=$(printf '%s' "$choice" | cut -f1)
  target=$(printf '%s' "$choice" | cut -f2)
fi

case "$kind" in
  agent) "$H" agent focus "$target" >/dev/null ;;
  new) herdr-agent new "$target" ;;
  term) herdr-agent term "$target" ;;
  repo) herdr-agent new-space "$target" ;;
esac
