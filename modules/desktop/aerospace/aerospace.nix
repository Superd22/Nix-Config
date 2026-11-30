{ config, lib, pkgs, ... }:

let
  scripts = import ./scripts.nix { inherit pkgs; };

  raw = lib.importTOML ./.aerospace.toml;

  # The .aerospace.toml is kept editable by hand — it is upstream's example file
  # with edits, and staying diffable against it is worth more than expressing
  # ten keybindings in nix. So it names the script bare and the store path is
  # substituted in here, which is what lets the /usr/local/bin shim go away
  # (#21): `exec-and-forget` inherits AeroSpace's PATH, not a login shell's, so
  # the binding has to carry an absolute path one way or another. Now it is an
  # absolute path into the store, which a rollback takes with it.
  resolve = lib.replaceStrings
    [
      "exec-and-forget workspace-to-next-monitor"
      "exec-and-forget herdr-key"
      "exec-and-forget ghostty-window"
    ]
    [
      "exec-and-forget ${lib.getExe scripts.workspace-to-next-monitor}"
      "exec-and-forget ${lib.getExe scripts.herdr-key}"
      "exec-and-forget ${lib.getExe scripts.ghostty-window}"
    ];

  # A binding is a command or a list of them.
  resolveBinding = v: if builtins.isList v then map resolve v else resolve v;

  # The herdr mode and the ctrl-shift-g that enters it come only with
  # `mine.programs.herdr.enable`; without herdr every key in it would fail.
  herdr = config.mine.programs.herdr.enable;
  modes = if herdr then raw.mode else removeAttrs raw.mode [ "herdr" ] // {
    main = raw.mode.main // {
      binding = removeAttrs raw.mode.main.binding [ "ctrl-shift-g" ];
    };
  };

  settings = raw // {
    mode = modes // {
      main = modes.main // {
        binding = lib.mapAttrs (_: resolveBinding) modes.main.binding;
      };
    } // lib.optionalAttrs herdr {
      herdr = modes.herdr // {
        binding = lib.mapAttrs (_: resolveBinding) modes.herdr.binding;
      };
    };
  };

  # nix-darwin's module starts AeroSpace with `--config-path` pointing at the
  # generated file in the store, so every config change changed the launchd
  # agent, launchd restarted AeroSpace on switch, and a restarted AeroSpace
  # puts every window back on workspace 1. Here the agent points at a fixed
  # path in /etc instead, which the switch repoints, and the running AeroSpace
  # is told to reload it. The agent now changes only with the AeroSpace
  # package itself.
  #
  # The file is generated as the module does: its options default the unset
  # fields of `on-window-detected` rules to null, which TOML can't hold.
  configPath = "/etc/aerospace/aerospace.toml";
  dropNulls = v:
    if builtins.isAttrs v then lib.mapAttrs (_: dropNulls) (lib.filterAttrs (_: x: x != null) v)
    else if builtins.isList v then map dropNulls (lib.filter (x: x != null) v)
    else v;
  configFile = (pkgs.formats.toml { }).generate "aerospace.toml"
    (dropNulls config.services.aerospace.settings);
  aerospace = config.services.aerospace.package;
  user = config.mine.user.name;
in
{
  config = lib.mkIf config.mine.desktop.aerospace.enable {
    # Also on PATH, so the same thing can be run from a terminal.
    environment.systemPackages = [ scripts.workspace-to-next-monitor scripts.ghostty-window ]
      ++ lib.optional herdr scripts.herdr-key;

    services.aerospace = {
      inherit settings;
      enable = true;
    };

    environment.etc."aerospace/aerospace.toml".source = configFile;

    launchd.user.agents.aerospace.command = lib.mkForce
      "${aerospace}/Applications/AeroSpace.app/Contents/MacOS/AeroSpace --config-path ${configPath}";

    # Activation runs as root; AeroSpace's socket is the login user's. Not
    # running yet (first switch, or the package changed and launchd is
    # restarting it) is fine: it reads the file when it starts.
    system.activationScripts.postActivation.text = ''
      launchctl asuser "$(id -u -- ${user})" \
        sudo --user=${user} -- ${aerospace}/bin/aerospace reload-config >/dev/null 2>&1 || true
    '';
  };
}
