# Built into `herdr-agent`, twice: by modules/programs/herdr.nix onto the PATH
# (for herdr's own keybindings, the picker and agent panes), and by
# modules/desktop/aerospace/scripts.nix as a runtime input of herdr-key, since
# AeroSpace runs commands with its own PATH.
#
# Usage: herdr-agent new [<space_id>] | resume | new-space <dir> | exit [<status>] |
#        term [<space_id>] | next | prev | <N>
#
# The model: you work with agents and spaces, not tabs. Each space keeps its
# agents as panes of one tab labelled `agents`, zoomed so one fills the
# screen, and its terminal in a tab labelled `sh`. With
# hide_tab_bar_when_single_tab, a space without a terminal has no tab bar.
#
# Agents run as `claude; herdr-agent exit $?`: herdr drops the zoom when the
# zoomed pane closes, so `exit` closes the pane itself and re-zooms a sibling
# from a detached process, which outlives the pane.

H="${HERDR_BIN_PATH:-herdr}"

focused_space() {
  "$H" workspace list | jq -r '.result.workspaces[] | select(.focused) | .workspace_id'
}

# Where a space's agents work: the repo root of the focused pane when it is in
# that space, else of the space's first pane.
space_root() { # <space_id>
  local cwd
  cwd=$("$H" pane list | jq -r --arg w "$1" '
    [.result.panes[] | select(.workspace_id == $w)] |
    ((map(select(.focused)) + .)[0].cwd) // empty')
  git -C "${cwd:-$HOME}" rev-parse --show-toplevel 2>/dev/null || echo "${cwd:-$HOME}"
}

tab_labelled() { # <space_id> <label>
  "$H" tab list --workspace "$1" | jq -r --arg l "$2" \
    '[.result.tabs[] | select(.label == $l) | .tab_id][0] // empty'
}

start_claude() { # <pane_id> [<claude args>]
  # shellcheck disable=SC2016 # $? is the pane shell's, after claude exits
  "$H" pane run "$1" "claude${2:+ $2}"'; herdr-agent exit $?' >/dev/null
}

# Agents in the order the sidebar lists them, which with agent_panel_sort =
# "spaces" is the order `agent list` returns.
agent_panes() {
  "$H" agent list | jq -r '.result.agents[].pane_id'
}

focus_agent_at() { # <offset from the focused agent> | at <N>
  local panes current n i
  mapfile -t panes < <(agent_panes)
  n=${#panes[@]}
  [ "$n" -gt 0 ] || return 0
  if [ "$1" = at ]; then
    i=$(($2 - 1))
    [ "$i" -lt "$n" ] || return 0
  else
    current=$("$H" agent list | jq -r '[.result.agents[] | .focused] | index(true) // -1')
    # With no agent focused, down starts at the first agent and up at the last.
    if [ "$current" -lt 0 ] && [ "$1" -gt 0 ]; then current=-1; fi
    if [ "$current" -lt 0 ] && [ "$1" -lt 0 ]; then current=0; fi
    i=$(((current + $1 + n) % n))
  fi
  "$H" agent focus "${panes[$i]}" >/dev/null
}

case "${1:-}" in
  new|resume)
    # resume: the same, with Claude's session picker for the space's repo.
    args=""
    if [ "$1" = resume ]; then args=--resume; set -- new; fi
    ws="${2:-${HERDR_ACTIVE_WORKSPACE_ID:-$(focused_space)}}"
    root=$(space_root "$ws")
    tab=$(tab_labelled "$ws" agents)
    if [ -z "$tab" ]; then
      pane=$("$H" tab create --workspace "$ws" --cwd "$root" --label agents --focus |
        jq -r .result.root_pane.pane_id)
    else
      "$H" tab focus "$tab" >/dev/null
      # Split off the focused pane of the tab; which one hardly matters, the
      # tab is zoomed.
      anchor=$("$H" pane list | jq -r --arg t "$tab" \
        '[.result.panes[] | select(.tab_id == $t)] | ((map(select(.focused)) + .)[0].pane_id)')
      pane=$("$H" pane split "$anchor" --direction down --cwd "$root" --focus |
        jq -r .result.pane.pane_id)
      "$H" pane zoom "$pane" --on >/dev/null
    fi
    start_claude "$pane" "$args"
    ;;

  new-space)
    # A repo with no space yet: the space's first tab becomes its agents tab.
    out=$("$H" workspace create --cwd "$2" --label "$(basename "$2")" --focus)
    pane=$(printf '%s' "$out" | jq -r .result.root_pane.pane_id)
    "$H" tab rename "$(printf '%s' "$out" | jq -r .result.root_pane.tab_id)" agents >/dev/null
    start_claude "$pane"
    ;;

  exit)
    # A non-zero status keeps the pane, to read what went wrong.
    [ "${2:-0}" = 0 ] || exit 0
    me="${HERDR_PANE_ID:?not in a herdr pane}"
    next=$("$H" pane layout --pane "$me" | jq -r --arg me "$me" \
      '[.result.layout.panes[].pane_id | select(. != $me)][0] // empty')
    # The last agent of the tab stays as a shell rather than closing the tab,
    # and maybe the space with it.
    [ -n "$next" ] || exit 0
    # Closing the pane kills its process group, so the zoom is forked into a
    # session of its own first, and waits for the close to land.
    perl -MPOSIX -e 'fork and exit; POSIX::setsid();
      open STDIN, "</dev/null"; open STDOUT, ">/dev/null"; open STDERR, ">&STDOUT";
      select undef, undef, undef, 0.4; exec @ARGV' \
      "$H" pane zoom "$next" --on
    "$H" pane close "$me" >/dev/null
    ;;

  term)
    # To the space's terminal, made on first use; from it, back where you were.
    ws="${2:-${HERDR_ACTIVE_WORKSPACE_ID:-$(focused_space)}}"
    back="${XDG_CACHE_HOME:-$HOME/.cache}/herdr/term-back"
    mkdir -p "$back"
    active=$("$H" workspace list | jq -r --arg w "$ws" \
      '.result.workspaces[] | select(.workspace_id == $w) | .active_tab_id')
    sh=$(tab_labelled "$ws" sh)
    if [ -n "$sh" ] && [ "$sh" = "$active" ] && [ -z "${2:-}" ]; then
      prev=$(cat "$back/$ws" 2>/dev/null || true)
      [ -n "$prev" ] || prev=$("$H" tab list --workspace "$ws" | jq -r '.result.tabs[0].tab_id')
      "$H" tab focus "$prev" >/dev/null
    else
      [ "$active" = "$sh" ] || echo "$active" >"$back/$ws"
      if [ -n "$sh" ]; then
        "$H" tab focus "$sh" >/dev/null
      else
        "$H" tab create --workspace "$ws" --cwd "$(space_root "$ws")" --label sh --focus >/dev/null
      fi
    fi
    ;;

  next) focus_agent_at 1 ;;
  prev) focus_agent_at -1 ;;
  [1-9]) focus_agent_at at "$1" ;;

  *)
    echo "usage: herdr-agent new [<space_id>] | resume | new-space <dir> | exit [<status>] | term [<space_id>] | next | prev | <N>" >&2
    exit 2
    ;;
esac
