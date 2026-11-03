# Built by scripts.nix into a writeShellApplication named `herdr-key`; `jq`
# comes from its runtimeInputs. herdr itself is a Homebrew install, so its path
# is added here: `exec-and-forget` runs with AeroSpace's PATH, not a shell's.
#
# Usage: herdr-key agent <1-10>|next|prev | space <N>|next|prev | tab next|prev |
#        new agent|space | term | go | resize <dir> | split | zoom | mode on|off
#
# You move between agents and spaces, not tabs: the agents, the per-space
# terminal and the picker are herdr-agent's and herdr-go's
# (modules/config/herdr), which this hands off to.
#
# The bindings of AeroSpace's `herdr` mode (.aerospace.toml). The keys can't
# simply be passed through to the terminal: macOS's own Mission Control
# shortcuts take ctrl+arrows and ctrl+digits before Ghostty sees them, and
# AeroSpace is the one thing that gets them first. So AeroSpace keeps the keys
# and drives herdr over its socket. Run from outside a herdr pane, these
# commands act on whatever pane herdr has focused.

PATH="/opt/homebrew/bin:$PATH"

# Cycle through the focused space's tabs (its agents and its terminal),
# wrapping at either end.
tab() {
  herdr workspace list | jq -r '.result.workspaces[] | select(.focused) |
    "\(.workspace_id) \(.active_tab_id)"' | {
    read -r ws active
    target=$(herdr tab list --workspace "$ws" | jq -r --arg active "$active" --arg dir "$1" '
      [.result.tabs[].tab_id] as $t | ($t | index($active)) as $i |
      $t[(if $dir == "next" then $i + 1 else $i - 1 + ($t | length) end) % ($t | length)]')
    if [ "$target" != "$active" ]; then herdr tab focus "$target" >/dev/null; fi
  }
}

case "${1:-}" in
  agent) herdr-agent "$2" ;;
  space)
    # Spaces are addressed by their position in the sidebar, like AeroSpace's
    # numbered workspaces; the API wants the stable id. next and prev wrap.
    id=$(herdr workspace list | jq -r --arg n "$2" '
      (.result.workspaces | sort_by(.number)) as $w | ($w | map(.focused) | index(true)) as $i |
      if $n == "next" then $w[($i + 1) % ($w | length)]
      elif $n == "prev" then $w[($i - 1 + ($w | length)) % ($w | length)]
      else $w[] | select(.number == ($n | tonumber)) end | .workspace_id')
    if [ -n "$id" ]; then herdr workspace focus "$id" >/dev/null; fi
    ;;
  tab) tab "$2" ;;
  new)
    case "$2" in
      # Asks where, this space preselected; see go.sh.
      agent) herdr plugin pane open --plugin mine.spaces --entrypoint new >/dev/null ;;
      # In the focused pane's directory, as herdr's own prefix+shift+n does,
      # and labelled after it; rename it with prefix+shift+w.
      space)
        cwd=$(herdr pane current | jq -r .result.pane.cwd)
        herdr workspace create --cwd "$cwd" --label "$(basename "$cwd")" --focus >/dev/null
        ;;
    esac
    ;;
  term) herdr-agent term ;;
  go) herdr plugin pane open --plugin mine.spaces --entrypoint go >/dev/null ;;
  mode)
    # Read by the `tab_bar_right` entry in herdr's config.toml, which polls it
    # once a second: the indicator that AeroSpace's herdr mode is on.
    state="${XDG_CACHE_HOME:-$HOME/.cache}/herdr-mode"
    mkdir -p "$(dirname "$state")"
    if [ "$2" = on ]; then echo "⌨ HERDR MODE" >"$state"; else : >"$state"; fi
    ;;
  resize) herdr pane resize --direction "$2" >/dev/null ;;
  split) herdr pane split --direction right --focus >/dev/null ;;
  zoom) herdr pane zoom --toggle >/dev/null ;;
  *)
    echo "usage: herdr-key agent <1-10>|next|prev | space <N>|next|prev | tab next|prev | new agent|space | term | go | resize <dir> | split | zoom | mode on|off" >&2
    exit 2
    ;;
esac
