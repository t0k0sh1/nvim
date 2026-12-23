require("neogit").setup({
  telescope_sorter = function()
    return require("telescope").extensions.fzf.native_fzf_sorter()
  end,
  sections = {
    -- Rebases start from a commit in this list, so keep it visible.
    recent = { folded = false },
  },
})

vim.keymap.set("n", "<leader>gg", "<cmd>Neogit<cr>", { desc = "Neogit Status" })
