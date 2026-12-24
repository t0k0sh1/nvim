require("diffview").setup()

vim.keymap.set("n", "<leader>gd", "<cmd>DiffviewOpen<cr>", { desc = "Diff View (Working Tree)" })
vim.keymap.set("n", "<leader>gh", "<cmd>DiffviewFileHistory %<cr>", { desc = "File History" })
vim.keymap.set("n", "<leader>gq", "<cmd>DiffviewClose<cr>", { desc = "Close Diff View" })

-- diff views cannot be restored from a session, so close them before saving it
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserDiffviewSession", { clear = true }),
  pattern = "PersistenceSavePre",
  callback = function()
    local lib = require("diffview.lib")
    for _, view in ipairs(vim.list_slice(lib.views)) do
      view:close()
      lib.dispose_view(view)
    end
  end,
})
