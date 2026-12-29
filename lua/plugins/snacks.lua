-- Rex supports the Kitty graphics protocol and Unicode placeholders, but snacks
-- does not recognize it. Treat it as Ghostty, which it shares an engine with.
if vim.env.TERM_PROGRAM == "rex" then
  vim.env.SNACKS_GHOSTTY = "1"
end

local function browser_args()
  -- Homebrew's mermaid-cli does not include a browser, so use Google Chrome.
  if vim.fn.isdirectory("/Applications/Google Chrome.app") == 1 then
    return { "-p", vim.fs.joinpath(vim.fn.stdpath("config"), "config", "mermaid-puppeteer.json") }
  end
  return {}
end

local function mermaid_args()
  local theme = vim.o.background == "light" and "neutral" or "dark"
  local args = { "-i", "{src}", "-o", "{file}", "-b", "transparent", "-t", theme, "-s", "{scale}" }
  return vim.list_extend(args, browser_args())
end

require("snacks").setup({
  image = {
    enabled = true,
    convert = { mermaid = mermaid_args },
    math = { enabled = false },
  },
})

-- Use the whole window for Mermaid sequence diagrams and flowcharts, and keep doc.max_width for
-- everything else. The width travels in the file name, because snacks passes
-- only that on to the placement.
local MAX_HEIGHT = Snacks.image.config.doc.max_height

local function text_area(buf)
  local columns, lines = math.huge, MAX_HEIGHT
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    local info = vim.fn.getwininfo(win)[1]
    columns = math.min(columns, info.width - info.textoff)
    lines = math.min(lines, info.height)
  end
  return columns, lines
end

Snacks.image.doc.transforms.mermaid = function(img, ctx)
  local columns, lines = text_area(ctx.buf)
  if not img.content or columns == math.huge then
    return
  end
  local terminal = Snacks.image.terminal.size()
  local height = lines * 8 * terminal.cell_height / terminal.cell_width
  local mermaid = require("core.mermaid")
  local content = mermaid.widen_sequence(img.content, columns, height)
    or mermaid.widen_flowchart(img.content, columns, height, {
      buf = ctx.buf,
      args = browser_args(),
      on_done = function()
        -- Ask snacks to place the diagrams again, now with the measured spacing.
        if vim.api.nvim_buf_is_valid(ctx.buf) then
          pcall(vim.api.nvim_exec_autocmds, "BufWinEnter", {
            group = "snacks.image.inline." .. ctx.buf,
            buffer = ctx.buf,
          })
        end
      end,
    })
  if content then
    img.content = content
    img.content_id = ("%s-fit%d"):format(vim.fn.sha256(content):sub(1, 8), columns)
  end
end

local new_placement = Snacks.image.placement.new
Snacks.image.placement.new = function(buf, src, opts)
  local columns = src:match("%-fit(%d+)%-content%.chart%.mmd$")
  if columns then
    opts.max_width = tonumber(columns)
  end
  return new_placement(buf, src, opts)
end
