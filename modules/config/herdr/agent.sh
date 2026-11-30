# Built into `herdr-agent`, twice: by modules/programs/herdr.nix onto the PATH
# (for herdr's own keybindings, the picker and agent panes), and by
# modules/desktop/aerospace/scripts.nix as a runtime input of herdr-key, since
# AeroSpace runs commands with its own PATH.
#
# Usage: herdr-agent new [<space_id>] | resume | new-space <dir> | exit [<status>] |
#        term [<space_id>] | next | prev | <1-10> | number |
#        fold | spawn [--parent <pane>] [--name <name>] [--model <model>] [--report-to <session>] <brief file>
#
# The model: you work with agents and spaces, not tabs. Each space keeps its
# agents as panes of one tab labelled `agents`, zoomed so one fills the
# screen, and its terminal in a tab labelled `sh`.
#
# Agents run as `claude; herdr-agent exit $?`: herdr drops the zoom when the
# zoomed pane closes, so `exit` closes the pane itself and re-zooms a sibling
# from a detached process, which outlives the pane.
#
# Each agent's position in the sidebar, the N of ctrl-N, is shown on its
# sidebar row as the `$idx` pane token (config.toml). herdr has no such token
# of its own, so `number` reports it, after every change to the agents and
# every move between them; herdr forgets it on a restart, and the first move
# puts it back.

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

# Runs a command in a session of its own, after <delay> seconds: it outlives
# this script, and the pane this script may be closing, whose process group
# goes with it.
detach() { # <delay> <command...>
  perl -MPOSIX -e 'fork and exit; POSIX::setsid();
    open STDIN, "</dev/null"; open STDOUT, ">/dev/null"; open STDERR, ">&STDOUT";
    select undef, undef, undef, shift @ARGV; exec @ARGV' "$@"
}

# The agent sidebar as a tree: each sub-conversation (spawn) sorted under its
# parent, and left out while the parent is folded (fold, prefix+m). herdr has
# no tree of its own; this is its agent view API, sorting and filtering on the
# tokens `tree` reports for every agent. The view is lost on a server restart,
# so `number`, which runs after every change, sets it again.
api() { # <method> <params json>
  python3 -c 'import json, os, socket, sys
s = socket.socket(socket.AF_UNIX)
s.connect(os.environ.get("HERDR_SOCKET_PATH") or os.path.expanduser("~/.config/herdr/herdr.sock"))
s.sendall((json.dumps({"id": "herdr-agent", "method": sys.argv[1], "params": json.loads(sys.argv[2])}) + "\n").encode())
s.recv(65536)' "$1" "$2"
}

view() {
  api agent.view.set '{"source": "user:tree", "label": "tree",
    "filter": {"op": "not", "filter": {"op": "eq", "field": {"token": "hidden"}, "value": "1"}},
    "sort": [{"field": "workspace_order"}, {"field": {"token": "tree"}}, {"field": "pane_order"}]}'
}

# Per agent: `tree`, its sort key (a parent's key, then /NNN per child),
# `hidden` under a folded parent, and `kids`, the ▾ or ▸ and count a parent
# shows. A sub-conversation whose parent has closed becomes a root.
tree() {
  local p key hide kids
  "$H" agent list | jq -r '
    .result.agents as $a
    | (reduce $a[] as $x ({}; .[$x.pane_id] = $x)) as $by
    | def parent($p): ($by[$p].tokens.ppane // "") as $q | if $by[$q] then $q else null end;
      def pad: tostring | ("00" + .)[-3:];
      def key($p): parent($p) as $q
        | if $q == null then [$a[].pane_id | select(parent(.) == null)] | index($p) | pad
          else key($q) + "/" + ([$a[].pane_id | select(parent(.) == $q)] | index($p) | pad) end;
      def hidden($p): parent($p) as $q
        | if $q == null then false else $by[$q].tokens.fold == "1" or hidden($q) end;
    $a[].pane_id as $p
    | ([$a[].pane_id | select(parent(.) == $p)] | length) as $n
    | [$p, key($p), (if hidden($p) then "1" else "0" end),
       (if $n == 0 then "" elif $by[$p].tokens.fold == "1" then "▸ \($n)" else "▾ \($n)" end)]
    | @tsv' |
    while IFS=$'\t' read -r p key hide kids; do
      if [ -n "$kids" ]; then kids=(--token "kids=$kids"); else kids=(--clear-token kids); fi
      "$H" pane report-metadata "$p" --source user:tree \
        --token "tree=$key" --token "hidden=$hide" "${kids[@]}" >/dev/null
    done
}

number() {
  local i=0 p
  tree
  view
  for p in $(agent_panes); do
    i=$((i + 1))
    "$H" pane report-metadata "$p" --source user:index --token "idx=#$i" >/dev/null
  done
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
  detach 0 "$0" number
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
    detach 0 "$0" number-when "$pane"
    ;;

  new-space)
    # A repo with no space yet: the space's first tab becomes its agents tab.
    out=$("$H" workspace create --cwd "$2" --label "$(basename "$2")" --focus)
    pane=$(printf '%s' "$out" | jq -r .result.root_pane.pane_id)
    "$H" tab rename "$(printf '%s' "$out" | jq -r .result.root_pane.tab_id)" agents >/dev/null
    start_claude "$pane"
    detach 0 "$0" number-when "$pane"
    ;;

  exit)
    # A non-zero status keeps the pane, to read what went wrong.
    [ "${2:-0}" = 0 ] || exit 0
    me="${HERDR_PANE_ID:?not in a herdr pane}"
    # In a family space (spawn) each conversation is a tab of its own, which
    # closes with it; the space closes with its last tab.
    pane=$("$H" pane get "$me" | jq '.result.pane')
    ws=$(printf '%s' "$pane" | jq -r .workspace_id)
    if [ -n "$(tab_labelled "$ws" hq)" ]; then
      if [ "$("$H" workspace get "$ws" | jq .result.workspace.tab_count)" -le 1 ]; then
        detach 0 "$0" close-family workspace "$ws"
      else
        detach 0 "$0" close-family tab "$(printf '%s' "$pane" | jq -r .tab_id)"
      fi
      exit 0
    fi
    # The pane you are on keeps the zoom; a sub-conversation closing in the
    # background must not move you to another agent.
    next=$("$H" pane layout --pane "$me" | jq -r --arg me "$me" '.result.layout |
      ([.focused_pane_id | select(. != $me)] + [.panes[].pane_id | select(. != $me)])[0] // empty')
    # The last agent of the tab stays as a shell rather than closing the tab,
    # and maybe the space with it.
    [ -n "$next" ] || exit 0
    # Closing the pane kills this script, so what follows the close runs
    # detached, once the close has landed.
    detach 0.4 "$0" after-exit "$next"
    "$H" pane close "$me" >/dev/null
    ;;

  close-family) # workspace|tab <id>
    "$H" "$2" close "$3" >/dev/null
    number
    ;;

  after-exit)
    "$H" pane zoom "$2" --on >/dev/null
    number
    ;;

  spawn)
    # A sub-conversation of the calling agent, instead of a subagent: a full
    # Claude session, so it keeps the one-hour cache, shows in the sidebar and
    # can be talked to. It opens in its parent's family space without taking the focus,
    # and reports back to the parent's session with SendMessage.
    shift
    parent="${HERDR_PANE_ID:-}" name="" model="" report_to=""
    while [ $# -gt 1 ]; do
      case "$1" in
        --parent) parent="$2" ;;
        --name) name="$2" ;;
        --model) model="$2" ;;
        --report-to) report_to="$2" ;;
        *) break ;;
      esac
      shift 2
    done
    brief="${1:?usage: herdr-agent spawn [--parent <pane>] [--name <name>] [--model <model>] [--report-to <session>] <brief file>}"
    brief=$(cd "$(dirname "$brief")" && pwd)/$(basename "$brief")
    [ -n "$parent" ] || { echo "no parent pane: run it from an agent, or pass --parent" >&2; exit 2; }
    info=$("$H" agent get "$parent" | jq '.result.agent')
    cwd=$(printf '%s' "$info" | jq -r .cwd)
    label=$(printf '%s' "$info" | jq -r '.name // .terminal_title_stripped // "parent"' | cut -c1-24)
    fam=$(printf '%s' "$info" | jq -r .workspace_id)
    if [ -z "$(tab_labelled "$fam" hq)" ]; then
      # The first sub-conversation makes the parent an HQ: it moves into a
      # space of its own, its family, as the `hq` tab, and each sub-conversation
      # is a tab there. The tab bar then shows a family only from inside it, and
      # a tab of one pane never needs zooming, so nothing flickers as they come
      # and go. Only the move itself drops the zoom of the tab it leaves.
      repo=$("$H" workspace get "$fam" | jq -r .result.workspace.label)
      from=$(printf '%s' "$info" | jq -r .tab_id)
      focus=$(printf '%s' "$info" | jq -r 'if .focused then "--focus" else "--no-focus" end')
      # herdr will not move a pane out of a zoomed tab; it answers "changed":
      # false rather than an error.
      "$H" pane zoom "$parent" --off >/dev/null
      moved=$("$H" pane move "$parent" --new-workspace --label "$label" --tab-label hq "$focus")
      parent=$(printf '%s' "$moved" | jq -r .result.move_result.pane.pane_id)
      fam=$(printf '%s' "$moved" | jq -r .result.move_result.pane.workspace_id)
      "$H" workspace report-metadata "$fam" --source user:family --token "family=↳ $repo" >/dev/null
      keep=$("$H" pane list | jq -r --arg t "$from" \
        '[.result.panes[] | select(.tab_id == $t)] | ((map(select(.focused)) + .)[0].pane_id) // empty')
      [ -z "$keep" ] || "$H" pane zoom "$keep" --on >/dev/null
    fi
    pane=$("$H" tab create --workspace "$fam" --cwd "$cwd" --label "${name:-sub}" --no-focus |
      jq -r .result.root_pane.pane_id)
    prompt="Read the brief in $brief and do the task it describes."
    [ -z "$report_to" ] || prompt="$prompt When you finish, or need a decision, send one short message to the session $report_to with SendMessage, then stop."
    start_claude "$pane" "${model:+--model $model }$(printf '%q' "$prompt")"
    detach 0 "$0" spawned "$pane" "$parent" "$label" "$name"
    printf '%s\n' "$pane"
    ;;

  spawned)
    # Once herdr sees claude in the new pane: its name, its parent's pane for
    # the tree, and its parent's title on its sidebar row as the `$parent`
    # token (config.toml).
    for _ in $(seq 30); do
      agent_panes | grep -qxF "$2" && break
      sleep 0.5
    done
    [ -z "${5:-}" ] || "$H" agent rename "$2" "$5" >/dev/null
    "$H" pane report-metadata "$2" --source user:parent \
      --token "ppane=$3" --token "parent=↳ $4" >/dev/null
    number
    ;;

  focused)
    # The plugin's pane.focused hook: going to a folded parent, by a click on
    # its sidebar row or by a key, unfolds its sub-conversations.
    p=$(printf '%s' "${HERDR_PLUGIN_EVENT_JSON:-}" | jq -r 'first(.. | .pane_id? // empty)' 2>/dev/null)
    p="${p:-${HERDR_PANE_ID:-}}"
    [ -n "$p" ] || exit 0
    [ "$("$H" agent get "$p" 2>/dev/null | jq -r '.result.agent.tokens.fold // "0"')" = 1 ] || exit 0
    "$H" pane report-metadata "$p" --source user:fold --token fold=0 >/dev/null
    number
    ;;

  fold)
    # Folds or unfolds the focused agent's sub-conversations, or, on one of
    # them, its parent's.
    target=$("$H" agent list | jq -r '.result.agents as $a
      | ($a[] | select(.focused)) as $me
      | if any($a[]; .tokens.ppane == $me.pane_id) then $me.pane_id
        else $me.tokens.ppane // empty end')
    [ -n "$target" ] || exit 0
    folded=$("$H" agent get "$target" | jq -r '.result.agent.tokens.fold // "0"')
    "$H" pane report-metadata "$target" --source user:fold \
      --token "fold=$([ "$folded" = 1 ] && echo 0 || echo 1)" >/dev/null
    number
    ;;

  number) number ;;

  number-when)
    # A new pane counts as an agent once herdr has seen claude start in it.
    for _ in $(seq 30); do
      agent_panes | grep -qxF "$2" && break
      sleep 0.5
    done
    number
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
  [1-9]|10) focus_agent_at at "$1" ;;

  *)
    echo "usage: herdr-agent new [<space_id>] | resume | new-space <dir> | exit [<status>] | term [<space_id>] | next | prev | <1-10> | number | fold | spawn [--parent <pane>] [--name <name>] [--model <model>] [--report-to <session>] <brief file>" >&2
    exit 2
    ;;
esac
