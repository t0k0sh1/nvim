-- Rex supports the Kitty graphics protocol and Unicode placeholders, but snacks
-- does not recognize it. Treat it as Ghostty, which it shares an engine with.
if vim.env.TERM_PROGRAM == "rex" then
  vim.env.SNACKS_GHOSTTY = "1"
end

local function mermaid_args()
  local theme = vim.o.background == "light" and "neutral" or "dark"
  local args = { "-i", "{src}", "-o", "{file}", "-b", "transparent", "-t", theme, "-s", "{scale}" }
  -- Homebrew's mermaid-cli does not include a browser, so use Google Chrome.
  if vim.fn.isdirectory("/Applications/Google Chrome.app") == 1 then
    vim.list_extend(args, { "-p", vim.fs.joinpath(vim.fn.stdpath("config"), "config", "mermaid-puppeteer.json") })
  end
  return args
end

require("snacks").setup({
  image = {
    enabled = true,
    convert = { mermaid = mermaid_args },
    math = { enabled = false },
  },
})
