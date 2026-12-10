vim.keymap.set("n", "<leader>zd", function()
  require("zdiff").open()
end, { desc = "Zdiff (uncommitted)" })

vim.keymap.set("n", "<leader>zD", function()
  require("zdiff").open("main")
end, { desc = "Zdiff (vs main)" })

-- zdiff defines no buffer mappings; keep the ones the legacy version provided.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("UserZdiff", { clear = true }),
  pattern = "zdiff",
  callback = function(event)
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = event.buf, silent = true, desc = desc })
    end

    map("<CR>", "<cmd>ZdiffOpen<cr>", "Open source location")
    map("<Tab>", "<cmd>ZdiffToggle<cr>", "Toggle file")
    map("R", "<cmd>ZdiffRefresh<cr>", "Refresh")
    map("q", "<cmd>bdelete<cr>", "Close")
    map("m", function()
      if vim.b.zdiff.base == "" then
        vim.cmd("Zdiff main")
      else
        vim.cmd("Zdiff")
      end
    end, "Toggle uncommitted / vs main")
  end,
})
