-- Nix installs the language servers and the tree-sitter CLI (neovim.nix), so
-- Mason, which would download its own copies, is off. LazyVim then starts
-- each configured server from PATH.
return {
  { "mason-org/mason.nvim", enabled = false },
  { "mason-org/mason-lspconfig.nvim", enabled = false },
  { "jay-babu/mason-nvim-dap.nvim", enabled = false },

  -- nil otherwise asks, on opening a flake whose inputs aren't fetched yet,
  -- whether to fetch them. A viewer should never fetch anything.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        nil_ls = { settings = { ["nil"] = { nix = { flake = { autoArchive = false } } } } },
      },
    },
  },
}
