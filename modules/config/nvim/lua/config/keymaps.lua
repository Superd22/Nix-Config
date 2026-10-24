-- Loaded by LazyVim on VeryLazy, after its own keymaps.

-- As the viewer (herdr-view sets HERDR_VIEW), q quits everything, the way it
-- leaves less or a man page; there's no recording macros in a viewer. Plugin
-- windows such as the picker and lazygit keep their own q.
if vim.env.HERDR_VIEW then
  vim.keymap.set("n", "q", "<cmd>qa<cr>", { desc = "Quit viewer" })
end
