# David's M4 Max MacBook. Copied from the (since retired) David-M3-Pro host by
# init on 2026-09-04.
#
# The directory name is the flake attribute name and matches `hostname -s`,
# so `nix run .#build-switch` picks this host with no argument.
#
# hosts/common/darwin.nix is composed in by flake.nix; this file holds only
# what is specific to this machine: the identity that used to be duplicated as
# `let user = "david"` across five module files (#2), the enable flags that used
# to be hardcoded inside the modules themselves (#3), and the Homebrew lists
# that used to sit in modules/homebrew.nix (#9).
{ ... }:

{
  mine.user = {
    name = "david";
    fullName = "David";
    email = "superd001@gmail.com";
    # The key the `secrets` input is fetched with, and the GPG key
    # AC749D75D32270E7; both travel in the `keys export` bundle.
    githubKey = "id_rsa";
    signCommits = true;
  };

  # Every flag below is spelled out even where it looks obvious. `mkEnableOption`
  # defaults to `false`, so nothing arrives here by default and nothing can drift
  # back in by someone changing a default in modules/. What this machine runs is
  # readable in one screen, which is the whole point.
  mine.desktop = {
    # Tiling window manager. The reason this laptop exists in this shape.
    aerospace.enable = true;

    # Off. It was previously off via `services.sketchybar.enable = false` inside
    # modules/desktop/sketchybar/sketchybar.nix; same end state, expressed here.
    sketchybar.enable = false;

    # `betterdisplaycli`, which the raycast scripts below are built out of.
    betterdisplay.enable = true;

    # On: this config manages the Dock. Which today means stripping it, since
    # `local.dock.enable` is false and the entries list is empty.
    dock.enable = true;

    # The ultra-wide script commands. These assert betterdisplay.enable above.
    raycast.enable = true;
  };

  # Work (#8). One flag: ~/.aws/config with every SSO profile, the RDS CA
  # bundle, `withPg`/`withPgProd`, the DataGrip datasources for the same
  # databases, the Pritunl cask and its VPN profile (#32), and `wm-login` to
  # do the browser halves. The profiles, accounts and databases come from the
  # shared devenv repo through the module (#43); anything personal on top of
  # them would go here as another `mine.work.wemaintain.*` entry.
  #
  # Note the staging datasource in DataGrip is now backend_dev over prod:back,
  # as the shell helper always was, rather than the wmadmin over prod:sudo it
  # had by hand. `mine.work.wemaintain.databases.staging.user = "wmadmin"`
  # would put it back for both tools at once.
  mine.work.wemaintain.enable = true;

  # Claude Code's skills, settings and MCP servers (#36). The WeMaintain MCP
  # servers come from the work block above; this flag is what wires ~/.claude
  # to modules/config/claude.
  mine.programs.claude-code.enable = true;

  # DataGrip (#7). The WeMaintain datasources come from the block above; only
  # what is personal to this machine is listed here.
  mine.programs.datagrip = {
    enable = true;

    datasources."postgres@localhost" = {
      driver = "postgresql";
      url = "jdbc:postgresql://localhost:5432/postgres";
    };
  };

  # Vencord + the Discord MCP bridge. Pulls the Vesktop cask and points it at a
  # Vencord build made from perso/discord-mcp; `discord` stays in the cask list
  # below and is left alone. `vencord-sync` does the building.
  mine.programs.vencord.enable = true;

  # herdr's config and scripts, AeroSpace's herdr mode, and the LazyVim viewer
  # herdr opens with prefix+f.
  mine.programs.herdr.enable = true;
  mine.programs.neovim.enable = true;

  # herdr panes can't reach the LAN: macOS denies Local Network access to the
  # herdr server, an unbundled binary it never prompts for. Open the master
  # once from Ghostty (`ssh -fNM -o ControlPersist=yes 192.168.192.130`) and
  # ssh from herdr rides its socket instead.
  home-manager.users.david.programs.ssh.settings."192.168.192.130" = {
    ControlMaster = "auto";
    ControlPath = "~/.ssh/cm-%r@%h:%p";
    ControlPersist = "yes";
  };

  # Homebrew (#9). These used to be a flat list inside modules/homebrew.nix,
  # which meant a fork of this repo got Steam, NordVPN and Autodesk Fusion
  # whether it wanted them or not. Nothing here is a dependency of anything in
  # modules/ — the casks that are (betterdisplay, raycast, datagrip) are
  # declared by the modules that need them and follow the flags above.
  mine.homebrew = {
    brews = [
      "git-secret"
      "deno"
      "fga"
      "scrcpy"
      "rust"
      "httpie"
      # Node version manager. The `node` on this machine today is whatever
      # version the `sf` formula happened to pull in as a dependency, which is
      # not a choice anybody made.
      "nvm"
      # Salesforce CLI. Was also listed as a cask, where the same tool ships
      # under the token `salesforce-cli` and is disabled upstream since
      # 2026-09-01 for failing Gatekeeper; the formula is the one that works.
      "sf"
      # Local LLM inference server for Apple Silicon (https://omlx.ai), from
      # the jundot/omlx tap pinned in flake.nix. `omlx start` runs it as a
      # background service.
      "omlx"
      # Runtime for coding agents (https://herdr.dev): runs Claude Code and
      # friends in their own terminals, survives disconnects, reachable from
      # other machines. In homebrew-core, so no tap.
      "herdr"
    ];

    casks = [
      # Development
      "docker-desktop"
      "visual-studio-code"
      "zed"
      "openlens"
      # Terminal. Replaced Warp; config in modules/programs/ghostty.nix.
      "ghostty"
      "claude-code@latest"
      "claude"
      # Communication
      "discord"
      "signal"
      "ferdium"

      # Entertainment
      "vlc"
      "spotify"
      "jellyfin-media-player"
      "steam"
      "obs"

      # Browsers
      "google-chrome"

      # Networking. Pritunl is not here: it comes with
      # `mine.work.wemaintain.enable`, which owns the VPN profile too (#32).
      "zerotier-one"
      "nordvpn"

      # 3D printing and CAD
      "autodesk-fusion"
      "orcaslicer"

      # Screens and peripherals
      "deskflow"
      "parsec"
      "camo-studio"
    ];
  };

  mine.services."screen-lock-monitor".enable = true;

  # This machine has SSH access to the private secrets repo (#17).
  mine.secrets.enable = true;
}
