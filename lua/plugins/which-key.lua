local which_key = require("which-key")

which_key.setup({
  preset = "modern",
  delay = 300,
})

which_key.add({
  mode = { "n", "x" },
  { "<leader>b", group = "Buffers" },
  { "<leader>c", group = "Code" },
  { "<leader>d", group = "Debug" },
  { "<leader>f", group = "Find" },
  { "<leader>g", group = "Git" },
  { "<leader>h", group = "Git hunks" },
  { "<leader>m", group = "Markdown", icon = { icon = "\u{f48a} ", color = "blue" } },
  { "<leader>q", group = "Session / quit" },
  { "<leader>r", group = "Run tests / coverage", icon = { icon = "\u{ea79} ", color = "green" } },
  { "<leader>u", group = "Toggles", icon = { icon = "\u{f205} ", color = "yellow" } },
  { "<leader>x", group = "LaTeX", icon = { icon = "\u{f02d} ", color = "green" } },
})

-- number of windows in the current tab that show the given filetype
local function count_windows(filetype)
  return #vim.tbl_filter(function(win)
    return vim.bo[vim.api.nvim_win_get_buf(win)].filetype == filetype
  end, vim.api.nvim_tabpage_list_wins(0))
end

local function has_breakpoint()
  local buf = vim.api.nvim_get_current_buf()
  local line = vim.api.nvim_win_get_cursor(0)[1]
  return vim.iter(require("dap.breakpoints").get(buf)[buf] or {}):any(function(breakpoint)
    return breakpoint.line == line
  end)
end

-- toggles show a switch that reflects their state when the menu opens
local toggles = {
  ["<leader>bP"] = function()
    return require("core.buffers").is_pinned()
  end,
  ["<leader>db"] = has_breakpoint,
  ["<leader>dr"] = function()
    -- the debug UI shows the REPL in a window of its own
    return count_windows("dap-repl") > math.min(count_windows("dapui_scopes"), 1)
  end,
  ["<leader>du"] = function()
    return count_windows("dapui_scopes") > 0
  end,
  ["<leader>hB"] = function()
    return require("gitsigns.config").config.current_line_blame
  end,
  ["<leader>mr"] = function()
    return require("render-markdown").get()
  end,
  ["<leader>rc"] = function()
    return require("plugins.coverage").status() ~= ""
  end,
  ["<leader>rS"] = function()
    return count_windows("neotest-summary") > 0
  end,
  ["<leader>uh"] = function()
    return vim.lsp.inlay_hint.is_enabled({ bufnr = 0 })
  end,
  ["<leader>uk"] = function()
    return require("showkeys.state").visible
  end,
  ["<leader>ul"] = function()
    return vim.diagnostic.config().virtual_lines
  end,
  ["<leader>us"] = function()
    return vim.wo.spell
  end,
  ["<leader>uu"] = function()
    return vim.fn["undotree#UndotreeIsVisible"]() == 1
  end,
  ["<leader>uw"] = function()
    return vim.wo.wrap
  end,
}

-- icons for keymaps that which-key's own rules miss or mismatch
local icons = {
  ["<leader><leader>"] = { "\u{f05b} ", "purple" },
  ["<leader>w"] = { "\u{f0c7} ", "azure" },

  ["<leader>ca"] = { "\u{f0eb} ", "yellow" },
  ["<leader>cb"] = { "\u{f15ab} ", "green" },
  ["<leader>cD"] = { "\u{f15ab} ", "green" },
  ["<leader>ci"] = { "\u{f0ca} ", "cyan" },
  ["<leader>cl"] = { "\u{f0e8} ", "purple" },
  ["<leader>cq"] = { "\u{f0ad} ", "yellow" },
  ["<leader>cr"] = { "\u{f031} ", "orange" },
  ["<leader>cs"] = { "\u{f0ca} ", "purple" },

  ["<leader>dB"] = { "\u{eaa7} ", "red" },
  ["<leader>dc"] = { "\u{ead3} ", "green" },
  ["<leader>di"] = { "\u{ead4} ", "blue" },
  ["<leader>do"] = { "\u{ead6} ", "blue" },
  ["<leader>dO"] = { "\u{ead5} ", "blue" },
  ["<leader>dt"] = { "\u{ead7} ", "red" },

  ["<leader>fd"] = { "\u{f15ab} ", "green" },
  ["<leader>fg"] = { "\u{f002} ", "green" },
  ["<leader>fw"] = { "\u{f002} ", "green" },

  ["<leader>gd"] = { "\u{eae1} ", "orange" },
  ["<leader>gD"] = { "\u{eae1} ", "orange" },
  ["<leader>gg"] = { "\u{f1d3} ", "orange" },
  ["<leader>gh"] = { "\u{f1da} ", "orange" },
  ["<leader>gq"] = { "\u{f00d} ", "red" },

  ["<leader>hb"] = { "\u{f007} ", "azure" },
  ["<leader>hd"] = { "\u{eae1} ", "orange" },
  ["<leader>hD"] = { "\u{eae1} ", "orange" },
  ["<leader>hi"] = { "\u{f06e} ", "cyan" },
  ["<leader>hp"] = { "\u{f06e} ", "cyan" },
  ["<leader>hr"] = { "\u{f0e2} ", "red" },
  ["<leader>hR"] = { "\u{f0e2} ", "red" },
  ["<leader>hu"] = { "\u{f067} ", "green" },
  ["<leader>hU"] = { "\u{f067} ", "green" },

  ["<leader>mp"] = { "\u{f06e} ", "cyan" },

  ["<leader>qq"] = { "\u{f0206} ", "red" },

  ["<leader>ra"] = { "\u{f04b} ", "green" },
  ["<leader>rC"] = { "\u{f200} ", "blue" },
  ["<leader>rl"] = { "\u{f01e} ", "green" },
  ["<leader>ro"] = { "\u{f15c} ", "cyan" },
  ["<leader>rp"] = { "\u{f0ec} ", "purple" },
  ["<leader>rs"] = { "\u{f04d} ", "red" },
  ["<leader>rt"] = { "\u{f04b} ", "green" },
  ["<leader>rw"] = { "\u{f06e} ", "cyan" },
}

-- "real" hides an entry while its keymap does not exist, such as LSP keymaps without a server
local specs = {}
for lhs, is_on in pairs(toggles) do
  table.insert(specs, {
    lhs,
    real = true,
    icon = function()
      if is_on() then
        return { icon = "\u{f205} ", color = "green" }
      end
      return { icon = "\u{f204} ", color = "grey" }
    end,
  })
end
for lhs, icon in pairs(icons) do
  table.insert(specs, { lhs, mode = { "n", "x" }, real = true, icon = { icon = icon[1], color = icon[2] } })
end
which_key.add(specs)
