# Neovim with LazyVim, as a code viewer: herdr opens it read-only over an
# agent's repo (prefix+f, modules/config/herdr/view.sh). Editing stays with the
# agents, so this is kept to reading: finding files, grep, go-to-definition,
# git blame. `vim` (vim.nix) stays the $EDITOR.
#
# Nix provides nvim and everything LazyVim would otherwise download through
# Mason, which modules/config/nvim turns off: the language servers, and the
# tree-sitter CLI that nvim-treesitter now builds parsers with. The plugins
# themselves are lazy.nvim's, pinned by lazy-lock.json in the repo.
#
# ~/.config/nvim is an out-of-store symlink into the working tree, like
# herdr's config.toml (herdr.nix): lazy.nvim rewrites lazy-lock.json on every
# install or update, and `:LazyExtras` writes lazyvim.json, which should land
# in git rather than fail against a read-only store path.
#
# Off unless the host sets `mine.programs.neovim.enable`.
{ config, lib, pkgs, osConfig, ... }:

lib.mkIf osConfig.mine.programs.neovim.enable {
  xdg.configFile."nvim".source = config.lib.file.mkOutOfStoreSymlink
    "${config.home.homeDirectory}/.config/nixos-config/modules/config/nvim";

  home.packages = with pkgs; [
    neovim
    tree-sitter
    lazygit

    # One per LazyVim language extra in modules/config/nvim/lua/config/lazy.lua.
    vtsls
    vscode-langservers-extracted
    yaml-language-server
    nil
    statix # the lang.nix extra lints with it
    lua-language-server
  ];
}
