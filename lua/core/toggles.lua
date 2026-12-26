-- <leader>uh (inlay hints) is set in core.autocmds when a supporting LSP server attaches

vim.keymap.set("n", "<leader>uk", function()
  require("showkeys").toggle()
end, { desc = "Toggle Showkeys" })

vim.keymap.set("n", "<leader>ul", function()
  vim.diagnostic.config({ virtual_lines = not vim.diagnostic.config().virtual_lines })
end, { desc = "Toggle Diagnostic Virtual Lines" })

vim.keymap.set("n", "<leader>us", "<cmd>setlocal spell!<cr>", { desc = "Toggle Spell" })
vim.keymap.set("n", "<leader>uw", "<cmd>setlocal wrap!<cr>", { desc = "Toggle Wrap" })

vim.keymap.set("n", "<leader>uu", "<cmd>UndotreeToggle<cr>", { desc = "Toggle Undotree" })

-- the undo tree cannot be restored from a session, so close it in every tab before saving it
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserUndotreeSession", { clear = true }),
  pattern = "PersistenceSavePre",
  callback = function()
    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      vim.api.nvim_win_call(vim.api.nvim_tabpage_get_win(tab), function()
        vim.cmd.UndotreeHide()
      end)
    end
  end,
})
