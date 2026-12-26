local which_key = require("which-key")

which_key.setup({
  preset = "modern",
  delay = 300,
})

which_key.add({
  { "<leader>b", group = "buffer" },
  { "<leader>c", group = "code" },
  { "<leader>d", group = "diagnostics" },
  { "<leader>f", group = "find" },
  { "<leader>g", group = "git" },
  { "<leader>h", group = "git hunk" },
  { "<leader>l", group = "lsp" },
  { "<leader>m", group = "markdown" },
  { "<leader>q", group = "quit/session" },
  { "<leader>r", group = "run test" },
  { "<leader>t", group = "test" },
  { "<leader>u", group = "toggles" },
  { "<leader>x", group = "latex" },
})
