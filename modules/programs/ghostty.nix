# Ghostty, which replaced Warp as the day-to-day terminal. The app itself comes
# from the `ghostty` cask in the host's Homebrew list, the way Warp did, so
# `package = null`: this file only owns ~/.config/ghostty/config, which Ghostty
# reads on macOS as well. With no package there is nothing to run
# `+validate-config` with at activation, so a typo here shows up as a warning
# banner in the app rather than a failed switch.
#
# Font, padding and colours are the same as alacritty.nix (Oceanic Next), so
# the two look identical side by side.
{ ... }:

{
  programs.ghostty = {
    enable = true;
    package = null;

    settings = {
      font-family = "MesloLGS NF";
      font-size = 14;

      cursor-style = "block";
      window-padding-x = 24;
      window-padding-y = 24;

      # A little see-through. Opacity alone just washes the text out over a
      # busy window; the blur (a radius, macOS only) keeps it readable.
      # Opacity changes only take effect after a full restart of Ghostty, not
      # a config reload.
      background-opacity = 0.9;
      background-blur = 20;

      background = "1f2528";
      foreground = "c0c5ce";
      palette = [
        "0=#1f2528"
        "1=#ec5f67"
        "2=#99c794"
        "3=#fac863"
        "4=#6699cc"
        "5=#c594c5"
        "6=#5fb3b3"
        "7=#c0c5ce"
        "8=#65737e"
        "9=#ec5f67"
        "10=#99c794"
        "11=#fac863"
        "12=#6699cc"
        "13=#c594c5"
        "14=#5fb3b3"
        "15=#d8dee9"
      ];
    };
  };
}
