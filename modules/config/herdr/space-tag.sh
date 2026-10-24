# Built by modules/programs/herdr.nix into `herdr-space-tag`.
#
# Usage: herdr-space-tag cycle | keep | scratch | clear | note | restore
#
# Marks a space as one to keep or as scratch, and gives it a one-line note,
# both shown in the Space sidebar (the `$tag` and `$note` tokens in
# config.toml). herdr has no such field of its own: these are display-only
# workspace metadata, which herdr forgets on a server restart. So they are
# also kept in a file, keyed by the space's label, and `restore` (run by the
# plugin's startup hook, plugin/herdr-plugin.toml) reports them again.
#
# The space is the one the command was invoked on: HERDR_ACTIVE_WORKSPACE_ID
# from a keybinding, HERDR_WORKSPACE_ID from a plugin action (or the pane a
# shell runs it in), or else the focused one. The keybinding's comes first
# because a pane's own HERDR_WORKSPACE_ID can leak into it.

H="${HERDR_BIN_PATH:-herdr}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/herdr/space-tags.json"
mkdir -p "$(dirname "$state")"
[ -s "$state" ] || echo '{}' >"$state"

report() { # <workspace_id> <tag> <note>
  local args=(--source user:space-tag)
  if [ -n "$2" ]; then args+=(--token "tag=$2"); else args+=(--clear-token tag); fi
  if [ -n "$3" ]; then args+=(--token "note=$3"); else args+=(--clear-token note); fi
  "$H" workspace report-metadata "$1" "${args[@]}" >/dev/null
}

save() { # <label> <field> <value>
  tmp=$(mktemp)
  jq --arg l "$1" --arg f "$2" --arg v "$3" \
    'if $v == "" then del(.[$l][$f]) else .[$l][$f] = $v end | with_entries(select(.value != {}))' \
    "$state" >"$tmp" && mv "$tmp" "$state"
}

if [ "${1:-}" = restore ]; then
  "$H" workspace list | jq -r '.result.workspaces[] | "\(.workspace_id)\t\(.label)"' |
    while IFS="$(printf '\t')" read -r ws label; do
      tag=$(jq -r --arg l "$label" '.[$l].tag // ""' "$state")
      note=$(jq -r --arg l "$label" '.[$l].note // ""' "$state")
      if [ -n "$tag$note" ]; then report "$ws" "$tag" "$note"; fi
    done
  exit 0
fi

ws="${HERDR_ACTIVE_WORKSPACE_ID:-${HERDR_WORKSPACE_ID:-}}"
if [ -z "$ws" ]; then
  ws=$("$H" workspace list | jq -r '.result.workspaces[] | select(.focused) | .workspace_id')
fi
label=$("$H" workspace list | jq -r --arg w "$ws" '.result.workspaces[] | select(.workspace_id == $w) | .label')
tag=$(jq -r --arg l "$label" '.[$l].tag // ""' "$state")
note=$(jq -r --arg l "$label" '.[$l].note // ""' "$state")

case "${1:-}" in
  cycle)
    case "$tag" in
      "") tag=keep ;;
      keep) tag=scratch ;;
      *) tag="" ;;
    esac
    ;;
  keep|scratch) tag="$1" ;;
  clear) tag="" ;;
  note)
    printf 'Note for %s (empty clears it)\n' "$label"
    [ -n "$note" ] && printf 'Currently: %s\n' "$note"
    printf '> '
    read -r note
    ;;
  *)
    echo "usage: herdr-space-tag cycle | keep | scratch | clear | note | restore" >&2
    exit 2
    ;;
esac

save "$label" tag "$tag"
save "$label" note "$note"
report "$ws" "$tag" "$note"
