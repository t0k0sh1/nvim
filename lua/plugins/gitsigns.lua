require("gitsigns").setup({
  current_line_blame = false,
  on_attach = function(bufnr)
    local gitsigns = require("gitsigns")
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, {
        buf = bufnr,
        desc = desc,
      })
    end

    map("n", "]h", function()
      if vim.wo.diff then
        vim.cmd.normal({ "]c", bang = true })
      else
        gitsigns.nav_hunk("next")
      end
    end, "Next Git Hunk")
    map("n", "[h", function()
      if vim.wo.diff then
        vim.cmd.normal({ "[c", bang = true })
      else
        gitsigns.nav_hunk("prev")
      end
    end, "Previous Git Hunk")
    map("n", "<leader>hb", function()
      gitsigns.blame_line({ full = true })
    end, "Blame Line")
    map("n", "<leader>hB", gitsigns.toggle_current_line_blame, "Toggle Line Blame")
    map("n", "<leader>hd", function()
      gitsigns.diffthis()
    end, "Diff This")
    map("n", "<leader>hD", function()
      gitsigns.diffthis("HEAD")
    end, "Diff This (HEAD)")
    map("n", "<leader>hi", gitsigns.preview_hunk_inline, "Preview Hunk Inline")
    map("n", "<leader>hp", gitsigns.preview_hunk, "Preview Hunk")
    map("n", "<leader>hr", gitsigns.reset_hunk, "Reset Hunk")
    map("x", "<leader>hr", function()
      gitsigns.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
    end, "Reset Hunk")
    map("n", "<leader>hR", gitsigns.reset_buffer, "Reset Buffer")
    -- On an already staged hunk, stage_hunk unstages it.
    map("n", "<leader>hu", gitsigns.stage_hunk, "Stage/Unstage Hunk")
    map("x", "<leader>hu", function()
      gitsigns.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
    end, "Stage/Unstage Hunk")
    -- get_hunks only returns unstaged hunks, so unstage once none are left.
    map("n", "<leader>hU", function()
      if vim.tbl_isempty(gitsigns.get_hunks(bufnr) or {}) then
        gitsigns.reset_buffer_index()
      else
        gitsigns.stage_buffer()
      end
    end, "Stage/Unstage Buffer")
  end,
})
