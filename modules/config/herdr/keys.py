# Built by modules/programs/herdr.nix into `herdr-keys`, the plugin's `keys`
# popup (plugin/herdr-plugin.toml), opened by prefix+?.
#
# Every binding in one filterable list, like LazyVim's which-key: AeroSpace's
# herdr mode, herdr's custom commands, and herdr's own actions. Read from the
# live files each time, so it can't drift: AeroSpace's generated config in
# /etc, herdr's config.toml, and herdr's defaults from `--default-config`.

import os
import re
import subprocess
import tomllib

HERDR = os.environ.get("HERDR_BIN_PATH", "herdr")
AEROSPACE = "/etc/aerospace/aerospace.toml"
HERDR_CONFIG = os.path.expanduser("~/.config/herdr/config.toml")

# What herdr-key's commands do (modules/desktop/aerospace/herdr-key.sh).
HERDR_KEY = {
    "agent next": "next agent",
    "agent prev": "previous agent",
    "space next": "next space",
    "space prev": "previous space",
    "tab next": "next tab of the space (agents, sh)",
    "tab prev": "previous tab of the space",
    "new agent": "new agent (pick a space; enter = this one)",
    "new space": "new space at this directory",
    "term": "this space's terminal, and back",
    "go": "picker: agents, spaces, repos",
    "split": "split the pane right",
    "zoom": "zoom the pane, or unzoom",
    "resize left": "narrow the pane",
    "resize right": "widen the pane",
    "mode off": "leave herdr mode",
}

# herdr actions that only matter elsewhere.
SKIP = {"prefix", "remote_image_paste"}


def herdr_key_label(cmd):
    m = re.search(r"herdr-key (.*)$", cmd)
    if not m:
        return cmd
    args = m.group(1)
    return HERDR_KEY.get(args, args)


def aerospace_rows():
    with open(AEROSPACE, "rb") as f:
        conf = tomllib.load(f)
    rows = [("ctrl-shift-g", "enter herdr mode (the keys below)")]
    numbered = {"agent": [], "space": []}
    for key, cmd in conf["mode"]["herdr"]["binding"].items():
        cmd = " ".join(cmd) if isinstance(cmd, list) else cmd
        m = re.search(r"herdr-key (agent|space) (\d+)$", cmd)
        if m:
            numbered[m.group(1)].append(int(m.group(2)))
            continue
        rows.append((key, herdr_key_label(cmd)))
    if numbered["agent"]:
        n = max(numbered["agent"])
        keys = "ctrl-1..9, ctrl-0" if n >= 10 else f"ctrl-1..{n}"
        rows.insert(1, (keys, f"agent 1-{n}, by sidebar number"))
    if numbered["space"]:
        n = max(numbered["space"])
        rows.insert(2, (f"ctrl-shift-1..{n}", f"space 1-{n}"))
    return rows


def herdr_rows():
    defaults = subprocess.run(
        [HERDR, "--default-config"], capture_output=True, text=True
    ).stdout
    section = defaults.split("[keys]", 1)[-1].split("# Navigate-mode", 1)[0]
    actions = dict(re.findall(r'^# (\w+) = "([^"]*)"', section, re.M))

    with open(HERDR_CONFIG, "rb") as f:
        keys = tomllib.load(f).get("keys", {})
    prefix = keys.get("prefix", "ctrl+b")
    for name, value in keys.items():
        if isinstance(value, str):
            actions[name] = value

    def show(key):
        return key.replace("prefix+", f"{prefix} ")

    custom = [
        (show(c["key"]), c.get("description", c.get("command", "")))
        for c in keys.get("command", [])
    ]
    builtin = [
        (show(key), name.replace("_", " "))
        for name, key in actions.items()
        if key and name not in SKIP
    ]
    return custom, sorted(builtin, key=lambda r: r[1])


def main():
    lines = []
    sections = [("herdr mode", aerospace_rows())]
    custom, builtin = herdr_rows()
    sections += [("mine", custom), ("herdr", builtin)]
    for section, rows in sections:
        for key, desc in rows:
            lines.append(f"{section:<11}{key:<26}{desc}")
    subprocess.run(
        ["fzf", "--reverse", "--no-sort", "--prompt=keys> ",
         "--header=filter by key or action; esc to close"],
        input="\n".join(lines), text=True,
    )


main()
