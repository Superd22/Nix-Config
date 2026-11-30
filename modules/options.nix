# The `mine.*` namespace: everything about this repo that is a property of the
# person or the machine rather than of the software being configured.
#
# It is declared with the module system rather than passed around as
# `specialArgs` on purpose: options get types, error messages that name the
# option that is missing, and a schema that the setup wizard (#5) can read back
# and render as prompts.
#
# Identity has no defaults. A fork that forgets to set `mine.user.name` gets a
# loud "option ... is used but not defined" naming the option, instead of a
# machine quietly configured as david.
{ lib, ... }:

{
  options.mine.user = {
    name = lib.mkOption {
      type = lib.types.str;
      example = "ada";
      description = ''
        Unix account name. Used for the macOS user, the home directory, the
        home-manager user, `system.primaryUser` and the Homebrew owner, so it
        must match the account you actually log in as.
      '';
    };

    fullName = lib.mkOption {
      type = lib.types.str;
      example = "Ada Lovelace";
      description = ''
        Human-readable name, as it should appear in commit authorship.
      '';
    };

    email = lib.mkOption {
      type = lib.types.str;
      example = "ada@example.com";
      description = ''
        Email address used for commit authorship.
      '';
    };

    # The two below do have defaults, unlike the three above: getting them
    # wrong breaks git in a way you notice at once, not a machine silently
    # configured as someone else. The defaults are the ones that work for a
    # person with no keys yet (#5).
    githubKey = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "id_ed25519";
      description = ''
        File name under `~/.ssh` of the key GitHub knows you by. When set,
        github.com is pinned to it with `IdentitiesOnly`, which is what makes
        a private `git+ssh://` flake input fetch with the right key when the
        agent holds several. `null` leaves github.com to ssh's defaults, which
        suits someone who uses git over https through `gh`.
      '';
    };

    signCommits = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Whether git signs every commit with GPG (`commit.gpgsign`). gpg picks
        the secret key whose uid matches `email`, so turning this on without
        such a key makes every commit fail. `keys doctor` checks for it.
      '';
    };
  };

  # Opt-in units (#3). Everything under here is a `mkEnableOption`, so it
  # defaults to `false` and a host has to ask for it by name. That is the point:
  # a fork that copies hosts/example gets a machine with nothing exotic turned
  # on, and turning something off is one line in the host file rather than an
  # edit to a module that upstream also maintains.
  #
  # The modules themselves are always imported by modules/desktop/default.nix
  # and modules/services/default.nix; only their `config` is gated. Import lists
  # stay static so the wizard (#5) never has to rewrite one.
  options.mine.desktop = {
    aerospace.enable = lib.mkEnableOption ''
      the AeroSpace tiling window manager, configured from
      modules/desktop/aerospace/.aerospace.toml. Also installs
      `workspace-to-next-monitor`, which the ctrl-shift-alt-<N> bindings call
    '';

    sketchybar.enable = lib.mkEnableOption ''
      the SketchyBar status bar
    '';

    betterdisplay.enable = lib.mkEnableOption ''
      BetterDisplay: installs the cask and `betterdisplaycli`, a wrapper round
      the CLI that the cask hides inside its .app bundle. With `raycast.enable`
      below, also brings Raycast's ultra-wide script commands, which are
      `betterdisplaycli` calls
    '';

    dock.enable = lib.mkEnableOption ''
      declarative management of the macOS Dock. When on, the Dock is either
      populated from `local.dock.entries` or stripped entirely, depending on
      `local.dock.enable`. When off, this config does not touch the Dock at all,
      which is what you want on a machine whose Dock someone else arranged
    '';

    raycast.enable = lib.mkEnableOption ''
      Raycast: installs the cask, sets its hotkey to Control-D and starts it
      at login. With `betterdisplay.enable` above, also renders the script
      commands from modules/config/raycast into ~/.config/raycast/scripts;
      they drive `betterdisplaycli` and mean nothing without it. Raycast still
      has to be pointed at that directory by hand, once — see that directory's
      readme
    '';
  };

  # Programs, as opposed to the desktop units above: things you run rather than
  # things that arrange your screen. The datasource schema that goes with this
  # flag is declared in modules/programs/datagrip, which is where it is used.
  options.mine.programs = {
    claude-code.enable = lib.mkEnableOption ''
      Claude Code's configuration: `~/.claude/settings.json`, `~/.claude/skills`
      and `~/.claude/CLAUDE.md` become symlinks to modules/config/claude, so the
      files Claude Code reads are the files this repo tracks and a skill added
      by hand is versioned without a rebuild. Also merges the MCP server list
      into `~/.claude.json`, which cannot be symlinked because it is mostly
      machine state. Does not install Claude Code itself — that is a cask, named
      in `hosts/<hostname>`. See docs/two-paths.md for why this module is shaped
      unlike every other one here
    '';

    datagrip.enable = lib.mkEnableOption ''
      DataGrip: installs the cask and applies
      `mine.programs.datagrip.datasources` as global datasources, so the same
      connections are in every project on every machine. Off means this config
      does not install DataGrip and never touches its files
    '';

    herdr.enable = lib.mkEnableOption ''
      herdr's configuration: `~/.config/herdr/config.toml` as a symlink into
      modules/config/herdr, the `herdr-agent`, `herdr-go`, `herdr-keys`,
      `herdr-space-tag` and `herdr-view` scripts its keys and plugin call, and,
      with `mine.desktop.aerospace.enable`, AeroSpace's herdr mode
      (ctrl-shift-g). Does not install herdr itself — that is a cask, named in
      `hosts/<hostname>`
    '';

    neovim.enable = lib.mkEnableOption ''
      Neovim with LazyVim, set up as a read-only code viewer:
      `~/.config/nvim` as a symlink into modules/config/nvim, plus the language
      servers its extras use. herdr's prefix+f opens it over an agent's repo.
      `vim` stays the $EDITOR either way
    '';

    vencord.enable = lib.mkEnableOption ''
      Vencord and the Discord MCP bridge: installs the Vesktop cask, points it
      at a Vencord build made from `perso/discord-mcp`'s userplugin, switches
      that plugin on, and registers the MCP server with Claude Code. Adds
      `vencord-sync`, which is what actually clones and builds — a build is too
      slow and too network-dependent for an activation script. Vesktop and not
      the `discord` cask because userplugins need a source checkout and the
      official client would have to be re-patched after every Discord update;
      see the module header
    '';
  };

  # What to install from Homebrew. This is the "wanted by a person" half of the
  # split in #9: modules/homebrew.nix keeps the activation policy and names no
  # packages at all, and every package name that is pure preference is set in
  # hosts/<hostname>.
  #
  # The other half — a cask a module cannot work without, like BetterDisplay for
  # `mine.desktop.betterdisplay` — is declared by that module against
  # `homebrew.casks` directly, the way `services.foo.enable` pulls `pkgs.foo`
  # upstream. Those merge with what is set here; nobody has to list them.
  options.mine.homebrew = {
    brews = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "httpie" ];
      description = ''
        Homebrew formulae to install: command-line tools that nixpkgs either
        does not have or does not have working on darwin. Anything nixpkgs
        packages properly belongs in modules/home-packages.nix instead.
      '';
    };

    casks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "vlc" ];
      description = ''
        Homebrew casks to install: GUI applications, which on macOS is very
        nearly all of them. A cask a module needs to function is declared by
        that module rather than listed here.
      '';
    };

    taps = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "example/tap" ];
      description = ''
        Extra taps to make available to `brew bundle`.

        Note that flake.nix sets `nix-homebrew.mutableTaps = false`, so taps are
        pinned and cloned from the store; a tap named here also has to be added
        to `nix-homebrew.taps` there, or the activation will try to fetch it and
        fail. The option exists so a fork that wants mutable taps has the seam
        already in place.

        This is not the route for adding a tap day to day: `brew tap` (#35)
        records the pin in modules/homebrew/taps.nix, which flake.nix fetches
        and merges into `extraTaps` for you.

        The third-party taps this repo ships are not listed through here: they
        are pinned and marked `trusted` next to `nix-homebrew.taps` in flake.nix,
        which Homebrew 6 requires before it will load anything out of them.
      '';
    };
  };

  options.mine.services = {
    # Hyphenated to match the launchd label and the directory it lives in.
    "screen-lock-monitor".enable = lib.mkEnableOption ''
      the screen-lock-monitor launchd agent, a small Swift binary built from
      modules/services/screen-lock-monitor that watches macOS lock/unlock events
      and flips BetterDisplay's main monitor. Requires
      `mine.desktop.betterdisplay.enable`; the store path of `betterdisplaycli`
      is compiled into the binary
    '';
  };

  # Work (#8). The one "profile" this repo has, built concretely: a team
  # standardising its dev environment is the case where everyone should get
  # the improvements. The schema (profiles, databases, the VPN) lives in
  # modules/work/wemaintain, where it is used; only the flag is here.
  options.mine.work = {
    wemaintain.enable = lib.mkEnableOption ''
      WeMaintain's cloud environments: `~/.aws/config` with the SSO profiles,
      the RDS CA bundle, the `withPg`/`withPgProd` IAM-auth helpers, the
      matching DataGrip datasources, the Pritunl VPN, and `wm-login` for the
      browser logins nix cannot do
    '';
  };

  # Off by default: the secrets module interpolates the `secrets` flake input,
  # which is a private repo. Anything that forces it needs SSH access nobody
  # but its owner has, so a host has to opt in explicitly (#17).
  options.mine.secrets.enable =
    lib.mkEnableOption "agenix-managed secrets from the private `secrets` flake input";
}
