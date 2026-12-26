local keymap = vim.keymap
local opts = { noremap = true, silent = true }

-- do not deleted a character to the buffer
keymap.set("n", "x", '"_x')

-- increment/decrement
keymap.set("n", "+", "<C-a>")
keymap.set("n", "-", "<C-x>")

-- select all
keymap.set("n", "<C-a>", "gg<S-v>G")

-- indent and unindent
keymap.set("v", "<", "<gv", opts)
keymap.set("v", ">", ">gv", opts)

-- save file and quit
keymap.set("n", "<Leader>w", ":update<Return>", opts)
keymap.set("n", "<Leader>qq", ":quit<Return>", {
  noremap = true,
  silent = true,
  desc = "Quit Window",
})
keymap.set("n", "<Leader>Q", ":qa!<Return>", {
  noremap = true,
  silent = true,
  desc = "Quit Without Saving",
})

-- restore sessions, which are saved per directory and Git branch on exit
keymap.set("n", "<leader>qs", function()
  require("persistence").load()
end, { desc = "Restore Session" })
keymap.set("n", "<leader>ql", function()
  require("persistence").load({ last = true })
end, { desc = "Restore Last Session" })
keymap.set("n", "<leader>qd", function()
  require("persistence").stop()
  vim.notify("This session will not be saved")
end, { desc = "Don't Save This Session" })

-- show or hide a persistent terminal without listing it as an editing buffer
local terminal = require("core.terminal")
keymap.set({ "n", "t" }, "<C-\\>", terminal.toggle, {
  noremap = true,
  silent = true,
  desc = "Toggle Terminal",
})

local window_directions = {
  h = 8,
  j = 10,
  k = 11,
  l = 12,
}

local function move_from_editor(direction)
  vim.cmd("wincmd " .. direction)
  if vim.bo.buftype == "terminal" then
    vim.cmd("startinsert")
  end
end

local function move_from_terminal(direction, control_code)
  local previous_window = vim.api.nvim_get_current_win()
  local terminal_job = vim.b.terminal_job_id
  vim.cmd("stopinsert")
  vim.cmd("wincmd " .. direction)

  if vim.api.nvim_get_current_win() == previous_window then
    vim.cmd("startinsert")
    if terminal_job then
      vim.api.nvim_chan_send(terminal_job, string.char(control_code))
    end
  end
end

for direction, control_code in pairs(window_directions) do
  local lhs = "<C-" .. direction .. ">"
  keymap.set("n", lhs, function()
    move_from_editor(direction)
  end, { silent = true, desc = "Move to " .. direction .. " Window" })
  keymap.set("t", lhs, function()
    move_from_terminal(direction, control_code)
  end, { silent = true, desc = "Move to " .. direction .. " Window" })
end

-- move buffer
keymap.set("n", "<S-h>", ":bprevious<CR>", opts)
keymap.set("n", "<S-l>", ":bnext<CR>", opts)

-- close buffer(s)
local buffers = require("core.buffers")
-- close current buffer without closing its windows
keymap.set("n", "<leader>bc", buffers.close, { desc = "Close Buffer" })
-- close other buffers, keeping pinned ones
keymap.set("n", "<leader>bo", buffers.close_others, { desc = "Close Other Buffers" })
-- pin or unpin the current buffer
keymap.set("n", "<leader>bP", buffers.toggle_pin, { desc = "Toggle Buffer Pin" })

-- center cursor after search
keymap.set("n", "n", "nzz", opts)
keymap.set("n", "N", "Nzz", opts)

-- search the word under the cursor without jumping (start `cgn` from the current match)
keymap.set("n", "<leader>*", function()
  vim.fn.setreg("/", "\\<" .. vim.fn.expand("<cword>") .. "\\>")
  vim.o.hlsearch = true
end, { desc = "Search word without jumping" })

-- cancel search highlighting with ESC
keymap.set("n", "<ESC>", ":nohlsearch<Bar>:echo<CR>", opts)

-- switch between an implementation and its test, creating the pair when needed
vim.keymap.set("n", "<leader>tp", require("core.testing_pair").switch, {
  desc = "Switch Testing Pair",
})

-- run tests and inspect their persistent results
local neotest = require("neotest")
local test_runner = require("core.test_runner")
vim.keymap.set("n", "<leader>ra", function()
  test_runner.run(vim.fn.expand("%"))
end, { desc = "Run Tests in Current File" })
vim.keymap.set("n", "<leader>rd", test_runner.debug, { desc = "Run and Debug Nearest Test" })
vim.keymap.set("n", "<leader>rl", test_runner.run_last, { desc = "Run Last Test" })
vim.keymap.set("n", "<leader>ro", function()
  neotest.output.open({ enter = true })
end, { desc = "Open Test Output" })
vim.keymap.set("n", "<leader>rs", function()
  neotest.run.stop()
end, { desc = "Stop Nearest Test Run" })
vim.keymap.set("n", "<leader>rS", neotest.summary.toggle, { desc = "Toggle Test Summary" })
vim.keymap.set("n", "<leader>rt", function()
  test_runner.run()
end, { desc = "Run Nearest Test" })
vim.keymap.set("n", "<leader>rw", test_runner.toggle_watch, { desc = "Watch Tests in Current File" })

-- run and inspect coverage
local coverage = require("plugins.coverage")
vim.keymap.set("n", "<leader>tc", coverage.run, { desc = "Test Coverage" })
vim.keymap.set("n", "<leader>rc", coverage.toggle, { desc = "Toggle Coverage" })
vim.keymap.set("n", "<leader>rC", coverage.summary, { desc = "Coverage Summary" })

vim.keymap.set("n", "<leader>mp", function()
  if vim.bo.filetype ~= "markdown" then
    vim.notify("Markdown preview is available only in Markdown buffers", vim.log.levels.WARN)
    return
  end
  vim.cmd("MarkdownPreviewToggle")
end, { desc = "Markdown Preview" })

-- smoka7/hop.nvim
local status, _ = pcall(require, "hop")
if status then
  vim.keymap.set("n", "<leader><leader>", "<cmd>HopWord<CR>", opts)
end

-- nvim-telescope/telescope.nvim
local builtin = require("telescope.builtin")

-- find files, respecting .gitignore but always including .env* files
vim.keymap.set("n", "<leader>ff", function()
  builtin.find_files({
    find_command = {
      "sh",
      "-c",
      "(fd --type f --color never --strip-cwd-prefix --exclude __init__.py; "
        .. "fd --type f --hidden --no-ignore --glob --color never --strip-cwd-prefix "
        .. "--exclude node_modules '.env*') | awk '!seen[$0]++'",
    },
  })
end, { desc = "Find Files" })
-- live grep
vim.keymap.set("n", "<leader>fg", builtin.live_grep, { desc = "Live Grep" })
-- grep the word under the cursor
vim.keymap.set("n", "<leader>fw", builtin.grep_string, { desc = "Grep Word Under Cursor" })
-- reopen the last picker with its query and selection
vim.keymap.set("n", "<leader>fr", builtin.resume, { desc = "Resume Last Search" })
-- search buffer
vim.keymap.set("n", "<leader>fb", buffers.pick, { desc = "Find Buffers" })
-- diagnostics in the current buffer
vim.keymap.set("n", "<leader>fd", function()
  builtin.diagnostics({ bufnr = 0 })
end, { desc = "Buffer Diagnostics" })
-- search keymaps by key or description
vim.keymap.set("n", "<leader>fk", builtin.keymaps, { desc = "Find Keymaps" })
-- diagnostics on the current line; linters report them without an LSP server too
vim.keymap.set("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line Diagnostics" })
-- git pickers
vim.keymap.set("n", "<leader>gb", builtin.git_branches, { desc = "Git Branches" })
-- open the selected commit in the diff view instead of checking it out
vim.keymap.set("n", "<leader>gc", function()
  builtin.git_commits({
    attach_mappings = function(prompt_bufnr)
      local actions = require("telescope.actions")
      actions.select_default:replace(function()
        local entry = require("telescope.actions.state").get_selected_entry()
        actions.close(prompt_bufnr)
        if entry then
          vim.cmd.DiffviewOpen(entry.value .. "^!")
        end
      end)
      return true
    end,
  })
end, { desc = "Git Commits" })
-- start in Normal mode so that u stages or unstages right away, as in tig
vim.keymap.set("n", "<leader>gs", function()
  builtin.git_status({
    initial_mode = "normal",
    attach_mappings = function(_, map)
      local actions = require("telescope.actions")
      map("n", "u", actions.git_staging_toggle)
      map({ "i", "n" }, "<Tab>", actions.nop)
      return true
    end,
  })
end, { desc = "Git Status" })

vim.keymap.set("t", "<Esc>", [[<C-\><C-n>]], opts)
