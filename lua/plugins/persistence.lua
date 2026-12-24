-- the terminal is managed by core.terminal, so do not restore a detached copy of it
vim.opt.sessionoptions:remove("terminal")

require("persistence").setup()
