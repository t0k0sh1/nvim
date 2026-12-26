local which_key = require("which-key")

which_key.setup({
  preset = "modern",
  delay = 300,
})

which_key.add({
  { "<leader>b", group = "buffer" },
  { "<leader>c", group = "code" },
  { "<leader>d", group = "debug" },
  { "<leader>f", group = "find" },
  { "<leader>g", group = "git" },
  { "<leader>h", group = "git hunk" },
  { "<leader>m", group = "markdown" },
  { "<leader>q", group = "quit/session" },
  { "<leader>r", group = "run tests / coverage" },
  { "<leader>u", group = "toggles" },
  { "<leader>x", group = "latex" },
})
