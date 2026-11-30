# Vencord and the Discord MCP bridge: the client mod, the source checkout it has
# to be built from, and the MCP server Claude Code talks to (perso/discord-mcp).
#
# NOTE ON SCOPE: this is a *nix-darwin* module, not a home-manager one, for the
# same reason modules/programs/datagrip is. It declares a Homebrew cask
# (system), writes files in the home directory, and contributes to
# `mine.programs.claude-code.extraMcpServers` — and all three are the same "I
# want to drive Discord from Claude Code" switch. Imported by
# modules/home-manager.nix and deliberately not by modules/programs/default.nix,
# which is the home-manager import list.
#
#
# WHY VESKTOP AND NOT THE `discord` CASK
#
# Userplugins exist only in a Vencord *source checkout*. There is no registry
# and no installer for them, so "I wrote a plugin" means `pnpm build` in a
# clone, always. Getting that build into the official Discord.app then means
# `pnpm inject`, which patches `Discord.app/Contents/Resources` — and Discord
# replaces that bundle on every self-update, so the patch has to be reapplied on
# Discord's schedule rather than on ours. That is the manual step this repo
# exists to delete, and it cannot be deleted on that path.
#
# Vesktop is Vencord's own Electron shell, and it *reads* the build from a
# directory you nominate rather than being patched:
#
#   src/main/vencordFilesDir.ts:
#     export const VENCORD_FILES_DIR =
#       State.store.vencordDir || join(SESSION_DATA_DIR, "vencordFiles");
#
# `vencordDir` is a plain key in Vesktop's own state.json (`State` is
# `loadSettings(join(DATA_DIR, "state.json"))` in src/main/settings.ts, and
# DATA_DIR is `app.getPath("userData")` — so
# ~/Library/Application Support/vesktop/state.json on macOS). Which means the
# step the Vencord docs tell you to click — Settings > Developer Settings >
# Vencord Location > pick your `dist` folder — is one line of JSON, and that is
# the whole reason this module can exist. Vesktop upgrades do not disturb it.
#
# `hosts/<hostname>` keeps the plain `discord` cask alongside this; nothing here
# touches that install, and the two run side by side.
#
#
# WHY THE PLUGIN IS COPIED INTO THE CHECKOUT AND NOT SYMLINKED
#
# The obvious shape — symlink perso/discord-mcp/userplugins/sendToAgent into
# <checkout>/src/userplugins and let the build pick up edits live — does not
# build at all. esbuild resolves a file's imports from its *real* path, so
# every one of Vencord's own aliases is looked up relative to a directory
# outside the checkout, where its tsconfig `paths` do not apply:
#
#   ERROR: Could not resolve "@webpack/common"
#     perso/discord-mcp/userplugins/sendToAgent/mcp.tsx:3:192
#   ERROR: Could not resolve "@utils/types", "@api/Settings", …   (7 in total)
#
# So `vencord-sync` rsyncs the plugin in and builds from a real path inside the
# tree. The cost is that editing the plugin is not live: a change in this repo
# reaches Discord only after `vencord-sync` runs again, and after a full restart
# of Vesktop if the change touched native.ts (Vencord's own caveat — a native
# module is main-process code, loaded once at startup).
#
#
# WHY THE BUILD IS A COMMAND AND NOT AN ACTIVATION SCRIPT
#
# A clone, `pnpm install` and an esbuild run over all of Vencord is network plus
# minutes, and `nix run .#build-switch` is not the place for either. So the
# split is: activation does the parts that are cheap, declarative and safe to
# repeat — the `vencordDir` key, the plugin toggle, and saying so when a build
# is owed — and `vencord-sync` does the part that needs the network.
#
#
# WHAT THIS IS, FOR THE RECORD
#
# Vencord is a client mod. Vencord's own FAQ concedes mods are against Discord's
# ToS while noting no known bans, and both mod projects refuse automation
# plugins upstream, so this plugin is a userplugin and stays one. The guardrails
# in perso/discord-mcp — the in-Discord approval popups, the 1.5s floor between
# requests, the per-hour caps — are not decoration: they are what keeps the
# traffic shaped like someone using Discord by hand. Don't strip them to make a
# batch job faster.
{ config, lib, pkgs, ... }:

let
  cfg = config.mine.programs.vencord;
  user = config.mine.user.name;
  home = config.users.users.${user}.home;

  # Vesktop's own data directory: `app.getPath("userData")` for an app whose
  # package.json `name` is "vesktop".
  vesktopData = "${home}/Library/Application Support/vesktop";
  stateFile = "${vesktopData}/state.json";
  # Vencord's settings as Vesktop keeps them — VENCORD_SETTINGS_FILE in
  # src/main/constants.ts is `join(DATA_DIR, "settings", "settings.json")`,
  # which is a different file from Vesktop's own settings.json next to it.
  vencordSettingsFile = "${vesktopData}/settings/settings.json";

  distDir = "${cfg.checkout}/dist";

  # The four names Vesktop checks for before it will accept a directory
  # (`isValidVencordInstall` in src/main/utils/vencordLoader.ts). `pnpm build`
  # emits all four, plus the sourcemaps and LEGAL.txt files that nothing checks.
  vesktopFiles = [
    "vencordDesktopMain.js"
    "vencordDesktopPreload.js"
    "vencordDesktopRenderer.js"
    "vencordDesktopRenderer.css"
  ];

  # One rsync per declared plugin. `--delete` so a file removed from the repo
  # also leaves the checkout; the excludes keep the unit tests and any stray
  # node_modules out of a tree that esbuild globs over.
  #
  # `--delete-excluded` as well, because rsync's default is the opposite of what
  # it reads like: an `--exclude`d path is *protected* from `--delete`, so
  # without it a test file copied in by an earlier run (or by hand) stays in the
  # checkout forever and the exclusions only apply to new ones.
  copyPlugins = lib.concatStringsSep "\n" (lib.mapAttrsToList
    (name: source: ''
      if [ ! -d "${source}" ]; then
        echo "vencord-sync: ${source} does not exist — is the checkout of this" \
             "repo somewhere else? Set mine.programs.vencord.userplugins." >&2
        exit 1
      fi
      echo "vencord-sync: copying ${name}"
      rsync -a --delete --delete-excluded \
        --exclude '*.test.ts' --exclude '*.test.mjs' --exclude 'node_modules' \
        "${source}/" "$checkout/src/userplugins/${name}/"
    '')
    cfg.userplugins);

  verifyDist = lib.concatStringsSep "\n" (map
    (f: ''
      if [ ! -f "$checkout/dist/${f}" ]; then
        echo "vencord-sync: build finished but dist/${f} is missing, so Vesktop" \
             "will reject this directory. Check the build output above." >&2
        exit 1
      fi'')
    vesktopFiles);

  vencord-sync = pkgs.writeShellApplication {
    name = "vencord-sync";
    # jq for the "is Vesktop pointing here yet" check at the end. Easy to miss:
    # that check is guarded by the state file existing, so a missing jq stays
    # invisible until the cask is actually installed.
    runtimeInputs = [ pkgs.git pkgs.jq pkgs.nodejs pkgs.pnpm pkgs.rsync ];
    text = ''
      checkout="${cfg.checkout}"
      update=1

      while [ $# -gt 0 ]; do
        case "$1" in
          --no-update)
            update=0
            ;;
          -h|--help)
            cat <<'USAGE'
      vencord-sync — build Vencord with this repo's userplugins, for Vesktop.

        vencord-sync              update the checkout, copy the plugins, build
        vencord-sync --no-update  skip `git fetch`; build what is checked out

      Declared by modules/programs/vencord. The checkout is managed: tracked
      files in it are reset to the upstream ref on every run.
      USAGE
            exit 0
            ;;
          *)
            echo "vencord-sync: unknown argument $1 (try --help)" >&2
            exit 2
            ;;
        esac
        shift
      done

      if pgrep -qx Vesktop; then
        echo "vencord-sync: Vesktop is running. The build will land fine, but" \
             "it only loads this directory at startup — quit and reopen it" \
             "afterwards." >&2
      fi

      if [ ! -d "$checkout/.git" ]; then
        echo "vencord-sync: cloning Vencord into $checkout"
        mkdir -p "$(dirname "$checkout")"
        git clone --depth 1 --branch "${cfg.ref}" \
          https://github.com/Vendicated/Vencord.git "$checkout"
      elif [ "$update" -eq 1 ]; then
        echo "vencord-sync: updating $checkout to origin/${cfg.ref}"
        git -C "$checkout" fetch --depth 1 origin "${cfg.ref}"
        # Hard reset, not a merge: this checkout is a build input, not somewhere
        # to keep work. Untracked paths — which is what src/userplugins is, per
        # Vencord's own .gitignore — are left alone.
        git -C "$checkout" reset --hard FETCH_HEAD
      fi

      mkdir -p "$checkout/src/userplugins"
      ${copyPlugins}

      cd "$checkout"
      # --frozen-lockfile so a pnpm newer than the `packageManager` field cannot
      # quietly rewrite the lockfile of a tree we hard-reset anyway.
      pnpm install --frozen-lockfile
      pnpm build

      ${verifyDist}

      echo
      echo "vencord-sync: built $checkout/dist"
      if [ -f "${stateFile}" ] &&
         [ "$(jq -r '.vencordDir // empty' "${stateFile}")" = "$checkout/dist" ]; then
        echo "vencord-sync: Vesktop already points here. Restart it to load this build."
      else
        echo "vencord-sync: Vesktop is not pointing here yet — run" \
             "\`nix run .#build-switch\`, or set it by hand under Vesktop" \
             "Settings > Developer Settings > Vencord Location."
      fi
    '';
  };

  # jq filters for the two files activation touches. Written as filters rather
  # than whole documents because both files belong to the app: Vesktop rewrites
  # state.json on every window move, and Vencord rewrites its settings whenever
  # anything is toggled in the UI. Merging one key leaves the rest alone.
  stateFilter = ''.vencordDir = $dir'';

  pluginFilter = lib.concatStringsSep " | " (map
    (name: ''.plugins["${name}"].enabled = true'')
    cfg.enablePlugins);
in
{
  # `mine.programs.vencord.enable` is declared in modules/options.nix with the
  # other feature flags. The schema below lives here, where it is used.
  options.mine.programs.vencord = {
    checkout = lib.mkOption {
      type = lib.types.str;
      default = "${home}/.local/share/vencord";
      description = ''
        Where to keep the Vencord source checkout that the userplugins are
        built in.

        Managed, not yours: `vencord-sync` hard-resets its tracked files to
        `ref` on every run. Keep nothing here you care about — the plugin
        sources live in this repo and are copied in.

        Outside the nix store on purpose. A build needs `pnpm install` and a
        writable tree, and neither is a thing a store path can be.
      '';
    };

    ref = lib.mkOption {
      type = lib.types.str;
      default = "main";
      example = "v1.13.0";
      description = ''
        Git ref of Vencord to build.

        A branch and not a pinned revision by default, which is the unusual
        choice here and a deliberate one: Vencord's webpack module finders
        track Discord's client, and Discord ships whenever it likes. A pin that
        is three weeks old is a plugin that has stopped loading, with no symptom
        other than silence. Following `main` means `vencord-sync` is the fix.
        Pin it when you want a known-good build back.
      '';
    };

    userplugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {
        sendToAgent = "${cfg.repoPath}/perso/discord-mcp/userplugins/sendToAgent";
      };
      defaultText = lib.literalMD "the `sendToAgent` plugin from `perso/discord-mcp`";
      description = ''
        Userplugins to build into Vencord, as an attribute set of
        `<name in src/userplugins> = <absolute source directory>`.

        Sources are absolute paths into a working tree, not store paths: see
        this module's header for why the plugin is copied rather than
        symlinked, and the header of modules/programs/claude-code for the same
        trade in general.
      '';
    };

    enablePlugins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "SendToAgent" ];
      description = ''
        Vencord plugin names to switch on in Vencord's settings, so a freshly
        built machine does not need a visit to the plugins tab.

        These are the `name` fields from `definePlugin`, which are not the
        directory names in `userplugins` above — `sendToAgent` the directory
        declares `SendToAgent` the plugin.

        Only ever set to true here. Turning one off in Discord is then a
        decision this config will undo on the next build-switch, which is the
        same bargain every other generated-but-app-writable file in this repo
        makes.
      '';
    };

    repoPath = lib.mkOption {
      type = lib.types.str;
      default = "${home}/.config/nixos-config";
      description = ''
        Absolute path to this repo's working tree on this machine, used to
        locate the default userplugin source. Same unavoidable path-not-store
        reference as `mine.programs.claude-code.repoPath`, for the same reason.
      '';
    };

    mcpServer = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Register perso/discord-mcp with Claude Code, by contributing to
          `mine.programs.claude-code.extraMcpServers`.

          Harmless with `mine.programs.claude-code.enable` off — nothing reads
          the option then — so this is on by default: the plugin is only half
          of the bridge, and the other half is the MCP server.
        '';
      };

      name = lib.mkOption {
        type = lib.types.str;
        default = "discord";
        description = "Name the server appears under in `~/.claude.json`.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.userplugins != { };
        message = ''
          mine.programs.vencord is enabled with no userplugins, which builds a
          stock Vencord the Vesktop cask already ships. Either declare a plugin
          or turn the module off.
        '';
      }
    ];

    # Vesktop rather than a patched Discord — see the header.
    homebrew.casks = [ "vesktop" ];

    # The MCP half of the bridge. `node` comes from the store so it does not
    # depend on whatever a shell's PATH resolves — Claude Code spawns this with
    # no login shell, and the Homebrew node that `which node` finds today is
    # not something this config controls.
    mine.programs.claude-code.extraMcpServers = lib.mkIf cfg.mcpServer.enable {
      ${cfg.mcpServer.name} = {
        type = "stdio";
        command = "${pkgs.nodejs}/bin/node";
        args = [ "${cfg.repoPath}/perso/discord-mcp/mcp/server.mjs" ];
      };
    };

    home-manager.users.${user} = { lib, ... }: {
      home.packages = [ vencord-sync ];

      home.activation.vencord = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        state="${stateFile}"
        settings="${vencordSettingsFile}"
        dist="${distDir}"

        # Both files are the app's. It rewrites state.json on every window move
        # and the Vencord settings on every toggle, so what is running wins any
        # race with what we write.
        if pgrep -qx Vesktop >/dev/null 2>&1; then
          echo "vencord: Vesktop is running and rewrites both files this module" \
               "merges into. Quit it and re-run build-switch." >&2
        fi

        $DRY_RUN_CMD mkdir -p "$(dirname "$state")" "$(dirname "$settings")"

        # Keep one copy of whatever was there before this module first ran.
        if [ -e "$state" ] && [ ! -e "$state.before-nix" ]; then
          $DRY_RUN_CMD cp "$state" "$state.before-nix"
        fi

        # `jq` on the existing document, not a generated file installed over it:
        # state.json also holds window bounds and the updater's snooze, and
        # replacing the file would throw those away every build.
        if [ -e "$state" ]; then
          if ${pkgs.jq}/bin/jq -e . "$state" >/dev/null 2>&1; then
            $DRY_RUN_CMD ${pkgs.jq}/bin/jq --arg dir "$dist" '${stateFilter}' \
              "$state" > "$state.nix-tmp"
            $DRY_RUN_CMD mv "$state.nix-tmp" "$state"
          else
            # Vesktop's own loader ignores an unparseable state.json and starts
            # from defaults, so overwriting it loses nothing that was readable.
            echo "vencord: $state is not valid JSON — replacing it." >&2
            $DRY_RUN_CMD ${pkgs.jq}/bin/jq -n --arg dir "$dist" '{} | ${stateFilter}' \
              > "$state"
          fi
        else
          $DRY_RUN_CMD ${pkgs.jq}/bin/jq -n --arg dir "$dist" '{} | ${stateFilter}' > "$state"
        fi

        ${lib.optionalString (cfg.enablePlugins != [ ]) ''
          if [ -e "$settings" ] && ${pkgs.jq}/bin/jq -e . "$settings" >/dev/null 2>&1; then
            $DRY_RUN_CMD ${pkgs.jq}/bin/jq '${pluginFilter}' "$settings" > "$settings.nix-tmp"
            $DRY_RUN_CMD mv "$settings.nix-tmp" "$settings"
          else
            $DRY_RUN_CMD ${pkgs.jq}/bin/jq -n '{} | ${pluginFilter}' > "$settings"
          fi
        ''}

        # Nothing above builds anything, so say when the directory Vesktop has
        # just been pointed at is not a Vencord build yet.
        missing=
        for f in ${lib.concatStringsSep " " vesktopFiles}; do
          [ -f "$dist/$f" ] || missing="$missing $f"
        done
        if [ -n "$missing" ]; then
          echo "vencord: $dist is not a usable Vencord build yet (missing:$missing)." \
               "Run \`vencord-sync\` — it clones and builds, which is too slow and" \
               "too network-dependent to do here." >&2
        fi
      '';
    };
  };
}
