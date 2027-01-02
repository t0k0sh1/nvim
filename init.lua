-- set <space> as the leader key
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- disable providers we don't use to speed up startup time
vim.g.loaded_node_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0

-- Make tools installed by the platform setup scripts available to Neovim.
require("core.path")

-- Keep Tab available for our Copilot/snippet fallback mapping.
vim.g.copilot_no_tab_map = true
vim.g.copilot_filetypes = {
  markdown = false,
  quarkdown = false,
  text = false,
  env = false,
}

vim.g.mkdp_filetypes = { "markdown" }
vim.g.mkdp_auto_start = 0
vim.g.mkdp_auto_close = 1
vim.g.mkdp_open_to_the_world = 0
vim.g.mkdp_markdown_css = vim.fs.joinpath(vim.fn.stdpath("config"), "config", "markdown-preview.css")
-- Widen Mermaid diagrams by spacing elements out, without scaling the text.
vim.g.mkdp_preview_options = {
  maid = {
    flowchart = { nodeSpacing = 150 },
    sequence = { actorMargin = 200 },
  },
}

-- vimtex reads these when it loads, so set them before installing plugins.
-- Group vimtex's mappings under <leader>x instead of the default <localleader>l.
vim.g.vimtex_mappings_prefix = "<localleader>x"
if vim.fn.isdirectory("/Applications/Skim.app") == 1 then
  vim.g.vimtex_view_method = "skim"
elseif vim.fn.executable("zathura") == 1 then
  -- The main variant finds Zathura's window with xdotool, which needs X11.
  local use_xdotool = vim.fn.executable("xdotool") == 1 and not vim.env.WAYLAND_DISPLAY
  vim.g.vimtex_view_method = use_xdotool and "zathura" or "zathura_simple"
end

-- install and load plugins
require("core.packages")

-- load colorscheme
vim.cmd([[colorscheme karasuma]])
vim.api.nvim_set_hl(0, "tsxIntrinsicTagName", { link = "Tag" })

-- load core settings, keymaps and autocommands
require("core.options")
require("plugins.dap")
require("plugins.testing")
require("core.keymaps")
require("core.toggles")
require("core.autocmds")

-- load core plugins
require("plugins.telescope")
require("plugins.lualine")
require("plugins.tiny-cmdline")
require("plugins.hop")
require("plugins.treesitter")
require("plugins.gitsigns")
require("plugins.which-key")
require("plugins.diffview")
require("plugins.neogit")
require("plugins.persistence")
require("plugins.trouble")
require("plugins.render-markdown")
require("plugins.snacks")

-- load coding plugins
require("plugins.copilot")
require("plugins.lsp")
require("core.file_move")
require("plugins.conform")
require("plugins.lint")
require("plugins.html-css")

-- add filetypes for .gotmpl, Quarkdown, and Ansible files
vim.filetype.add({
  extension = {
    gotmpl = "gotmpl",
    qd = "quarkdown",
  },
  pattern = {
    [".*%.ya?ml"] = require("core.ansible").filetype,
  },
})
