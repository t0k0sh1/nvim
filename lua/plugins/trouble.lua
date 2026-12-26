require("trouble").setup()

vim.keymap.set("n", "<leader>cD", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Diagnostics (All Files)" })
vim.keymap.set("n", "<leader>cb", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", { desc = "Diagnostics (Buffer)" })
vim.keymap.set(
  "n",
  "<leader>cl",
  "<cmd>Trouble lsp toggle focus=false win.position=right<cr>",
  { desc = "LSP Definitions / References / ..." }
)
vim.keymap.set("n", "<leader>cs", "<cmd>Trouble symbols toggle focus=false<cr>", { desc = "Symbols" })

-- Trouble windows are restored from a session as empty splits, so close them before saving it
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserTroubleSession", { clear = true }),
  pattern = "PersistenceSavePre",
  callback = function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(win) and vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "trouble" then
        vim.api.nvim_win_close(win, true)
      end
    end
  end,
})
