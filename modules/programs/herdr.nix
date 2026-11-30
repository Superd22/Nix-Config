# herdr, the terminal workspace manager for coding agents. The binary comes from
# Homebrew; this file owns ~/.config/herdr/config.toml and the scripts its
# keybindings and plugin call.
#
# An out-of-store symlink into the working tree, like ~/.claude/settings.json in
# modules/programs/claude-code: herdr's settings screen writes config.toml
# itself, and those writes should land in git rather than fail against a
# read-only store path. `herdr server reload-config` picks up edits without a
# rebuild.
#
# The plugin in modules/config/herdr/plugin is registered by hand, once per
# machine: `herdr plugin link ~/.config/nixos-config/modules/config/herdr/plugin`.
# herdr keeps that registration in its own state, and a link points at the
# working tree, so edits to the manifest need no relink.
#
# Off unless the host sets `mine.programs.herdr.enable`.
{ config, lib, pkgs, osConfig, ... }:

let
  script = name: file: runtimeInputs: pkgs.writeShellApplication {
    inherit name runtimeInputs;
    text = builtins.readFile file;
  };
in
lib.mkIf osConfig.mine.programs.herdr.enable {
  xdg.configFile."herdr/config.toml".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.config/nixos-config/modules/config/herdr/config.toml";

  # herdr itself is a Homebrew install, found on the PATH herdr's server was
  # started with, as `herdr` or through HERDR_BIN_PATH.
  home.packages = [
    # Also built by modules/desktop/aerospace/scripts.nix, for herdr-key; keep
    # the two definitions alike.
    (script "herdr-agent" ../config/herdr/agent.sh [ pkgs.jq pkgs.git pkgs.python3 ])
    (script "herdr-go" ../config/herdr/go.sh [ pkgs.jq pkgs.fzf ])
    (pkgs.writeShellApplication {
      name = "herdr-keys";
      runtimeInputs = [ pkgs.python3 pkgs.fzf ];
      text = "exec python3 ${../config/herdr/keys.py}";
    })
    (script "herdr-space-tag" ../config/herdr/space-tag.sh [ pkgs.jq ])
    (script "herdr-view" ../config/herdr/view.sh [ pkgs.git ])
  ];
}
