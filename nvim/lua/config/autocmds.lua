-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
-- Add any additional autocmds here

-- LazyVim sets conceallevel=2 globally; treesitter's json queries conceal
-- every `"`, and rust injects json!{} macro bodies as json. Disable for these.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("no_conceal_quotes", { clear = true }),
  pattern = { "rust", "json", "jsonc" },
  callback = function()
    vim.opt_local.conceallevel = 0
  end,
})
