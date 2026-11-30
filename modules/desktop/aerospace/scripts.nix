# Scripts that the keybindings in .aerospace.toml call out to.
#
# A package set rather than a module: aerospace.nix needs the store path to
# substitute into the bindings, and `exec-and-forget` runs with AeroSpace's own
# PATH rather than a login shell's, so a bare name on PATH would not resolve.
{ pkgs }:

rec {
  workspace-to-next-monitor = pkgs.writeShellApplication {
    name = "workspace-to-next-monitor";
    runtimeInputs = with pkgs; [ aerospace jq ];
    text = builtins.readFile ./next-monitor-of-workspace.sh;
  };

  herdr-key = pkgs.writeShellApplication {
    name = "herdr-key";
    runtimeInputs = [ pkgs.jq herdr-agent ];
    text = builtins.readFile ./herdr-key.sh;
  };

  # The same script modules/programs/herdr.nix puts on the PATH, here for
  # herdr-key, whose PATH is AeroSpace's. Built from the same inputs, it is
  # the same store path.
  herdr-agent = pkgs.writeShellApplication {
    name = "herdr-agent";
    runtimeInputs = with pkgs; [ jq git python3 ];
    text = builtins.readFile ../../config/herdr/agent.sh;
  };

  ghostty-window = pkgs.writeShellApplication {
    name = "ghostty-window";
    text = builtins.readFile ./ghostty-window.sh;
  };
}
