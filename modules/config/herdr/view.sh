# Built by modules/programs/herdr.nix into `herdr-view`, bound to prefix+f
# (popup) and prefix+shift+f (pane) in config.toml.
#
# Usage: herdr-view [path[:line]]
#
# Read-only LazyVim (modules/config/nvim) at the repo root of the focused
# pane, for looking at code without an IDE. With no path it opens in the file
# finder, over LazyVim's dashboard (esc). -R only makes buffers readonly;
# :w! still writes, but editing is the agents' job.

# Tells the nvim config it's the viewer: q quits (lua/config/keymaps.lua).
export HERDR_VIEW=1

dir="${HERDR_ACTIVE_PANE_CWD:-$PWD}"
cd "$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || echo "$dir")"

# With no path, straight into the file finder. VeryLazy is LazyVim's "startup
# done" event; picking any earlier, the dashboard opens over the picker.
if [ $# -eq 0 ]; then
  exec nvim -R -c 'autocmd User VeryLazy ++once lua Snacks.picker.files()'
fi

target="$1"
if [[ "$target" =~ ^(.*):([0-9]+)$ ]]; then
  exec nvim -R "+${BASH_REMATCH[2]}" "${BASH_REMATCH[1]}"
fi
exec nvim -R "$target"
