-- <leader>uh (inlay hints) is set in core.autocmds when a supporting LSP server attaches

vim.keymap.set("n", "<leader>uk", function()
  require("showkeys").toggle()
end, { desc = "Toggle Showkeys" })

vim.keymap.set("n", "<leader>ul", function()
  vim.diagnostic.config({ virtual_lines = not vim.diagnostic.config().virtual_lines })
end, { desc = "Toggle Diagnostic Virtual Lines" })

vim.keymap.set("n", "<leader>us", "<cmd>setlocal spell!<cr>", { desc = "Toggle Spell" })
vim.keymap.set("n", "<leader>uw", "<cmd>setlocal wrap!<cr>", { desc = "Toggle Wrap" })

-- undotree is bundled with Neovim but not loaded by default
vim.cmd.packadd("nvim.undotree")
vim.keymap.set("n", "<leader>uu", "<cmd>Undotree<cr>", { desc = "Toggle Undotree" })

-- the undo tree cannot be restored from a session, so close it before saving it
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserUndotreeSession", { clear = true }),
  pattern = "PersistenceSavePre",
  callback = function()
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      if vim.api.nvim_win_is_valid(win) and vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "nvim-undotree" then
        vim.api.nvim_win_close(win, true)
      end
    end
  end,
})
