# Built by scripts.nix into a writeShellApplication named `ghostty-window`.
#
# A new Ghostty window in the running instance, or Ghostty itself if it isn't
# running. The binding used to be `open -n -a Ghostty`, which starts a whole new
# instance per press: each one gets its own Dock icon, and cmd+q only quits the
# focused one, so the others linger in the Dock with no window. Ghostty's
# AppleScript dictionary (Ghostty.sdef, 1.3+) has `new window` instead.
#
# Without the pgrep check, `tell application` would launch Ghostty, which opens
# its own first window, and `new window` would then add a second one.

if pgrep -xq ghostty; then
  osascript -e 'tell application "Ghostty"
    new window
    activate
  end tell' >/dev/null
else
  open -a Ghostty
fi
