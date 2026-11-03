# To do

Ideas worth doing, not yet started.

## Open file paths from a pane in the viewer

Claude's output names files (`modules/config/herdr/view.sh`,
`src/foo.ts:42`) and herdr underlines them, but nothing opens them. Wanted:
click one, or pick one by keyboard, and land in `herdr-view` at that line.

- Click: the underline is probably an OSC 8 `file://` link from Claude Code
  (`FORCE_HYPERLINK=1` in zsh.nix). herdr hands those to plugin
  `[[link_handlers]]` since 0.9.0 (herdrdev/herdr#2941). Add one to
  `modules/config/herdr/plugin/herdr-plugin.toml` matching `^file://`, whose
  action opens the `code` popup with the path: `herdr plugin pane open
  --plugin mine.spaces --entrypoint code --env HERDR_VIEW_TARGET=...`, and
  have `view.sh` take its target from that variable as well as `$1`. Check
  whether Claude's links carry the line number, and in what form.
- Plain-text paths that aren't OSC 8 links aren't clickable at all: herdr
  only detects OSC 8 and http(s) (closed as not planned,
  https://github.com/herdrdev/herdr/issues/5009).
- Keyboard, which covers both: a key (say `prefix+o`) opening a popup that
  reads the focused pane's recent output (`herdr pane read`), extracts
  `path[:line]` candidates that exist relative to the pane's cwd, and offers
  them in fzf, newest first; Enter opens `herdr-view path:line`.

## Peek GitHub links inside herdr

Ctrl-click a GitHub issue, PR or discussion URL in a herdr pane and get a
popup with the item, rather than a browser tab. herdr gives plugins no hover
events, so "peek" means on click.

- A `[[link_handlers]]` entry in `modules/config/herdr/plugin/herdr-plugin.toml`
  matching `^https://github\.com/[^/]+/[^/]+/(issues|pull|discussions)/[0-9]+`,
  whose action runs
  `herdr plugin pane open --plugin mine.spaces --entrypoint peek --env PEEK_URL=$HERDR_PLUGIN_CLICKED_URL`.
- A `[[panes]]` entrypoint `peek` with `placement = "popup"` (the CLI can't
  ask for a popup, the manifest can) running a script that shows
  `gh issue view` / `gh pr view --comments`, with `o` to open in the browser
  and `q` to close. `gh` has no discussion command: GraphQL, or fall back to
  the browser.
- Trade-off: matched URLs always go to the popup, since herdr can't tell
  click kinds apart, so the browser is one key (`o`) further away.
- Later: Linear issue URLs the same way, through the Linear API.
- Only works on full URLs, which `modules/config/claude/CLAUDE.md` asks Claude
  to write.

References: link handlers and plugin panes in herdr's
[plugin docs](https://github.com/herdrdev/herdr/blob/v0.9.5/docs/next/website/src/content/docs/plugins.mdx);
`docs/research/herdr-capabilities.md`, section F.

## Centre herdr's tab bar text in the notch strip

On the MacBook's built-in screen, Ghostty runs fullscreen over the notch
strip (32pt tall; a row is about 17.5pt at font size 14), with 15pt of top
padding painted in the tab bar's colour (`window-padding-color =
"extend-always"`, `modules/programs/ghostty.nix`). The bar reads as one
notch-tall strip, but its text sits in the bottom half.

Centring it needs space *below* the tab bar row too, and neither tool gives
that:

- Ghostty pads only the window's outer edges, not between rows. Halving the
  top padding to ~7pt centres the text but slides the next row (the agent's
  first line) about 7pt under the notch, cutting it in the middle 185pt.
- `adjust-cell-height` makes every row taller, costing rows everywhere.

Watch for: a herdr option for the tab bar's height or a blank row under it
(neither exists in 0.9.5; check `ui.*` in the
[config reference](https://herdr.dev/llms.txt) after updates), or Ghostty
filling the notch area itself (its `padded-notch` docs say "in the future we
may fill it with the window background color").
