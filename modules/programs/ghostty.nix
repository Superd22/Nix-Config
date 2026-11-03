# Ghostty, which replaced Warp as the day-to-day terminal. The app itself comes
# from the `ghostty` cask in the host's Homebrew list, the way Warp did, so
# `package = null`: this file only owns ~/.config/ghostty/config, which Ghostty
# reads on macOS as well. With no package there is nothing to run
# `+validate-config` with at activation, so a typo here shows up as a warning
# banner in the app rather than a failed switch.
#
# Font and colours are the same as alacritty.nix (Oceanic Next), so the two
# look alike side by side.
{ ... }:

{
  programs.ghostty = {
    enable = true;
    package = null;

    settings = {
      font-family = "MesloLGS NF";
      font-size = 14;

      # No title bar: herdr shows what's running, and windows are fullscreen.
      # Applies to every window; Ghostty can't vary it by what runs inside.
      macos-titlebar-style = "hidden";

      # Fullscreen without a Space of its own (native fullscreen makes one, and
      # AeroSpace loses track of the window's workspace): the window covers the
      # whole screen, menu bar and notch strip included, and the menu bar is
      # hidden only while Ghostty is in front. New windows start that way;
      # cmd+enter toggles it. AeroSpace floats Ghostty so as not to tile it
      # back (.aerospace.toml).
      # `fullscreen = true` would start new windows in native fullscreen.
      macos-non-native-fullscreen = true;
      fullscreen = "non-native";

      cursor-style = "block";
      # Thin: herdr fills the window with its own sidebar and borders, so
      # padding around it is space for nothing. Alacritty keeps its 24.
      #
      # Except on top, where the MacBook's notch is: 32pt tall, a row about
      # 17.5pt at this font size. 15pt puts the first row, herdr's tab bar
      # (always shown, for this), in the strip beside the notch, whose middle
      # the tab bar leaves empty anyway, and the rest just below it. On a
      # screen without a notch it is 15pt of nothing.
      window-padding-x = 4;
      window-padding-y = "15,4";
      # The padding takes the colour of the row next to it, so above the tab
      # bar it reads as one notch-tall bar. -always: plain `extend` skips rows
      # with any default-coloured cell, which the tab bar has.
      window-padding-color = "extend-always";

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
