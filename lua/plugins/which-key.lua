local which_key = require("which-key")

which_key.setup({
  preset = "modern",
  delay = 300,
})

which_key.add({
  { "<leader>b", group = "Buffers" },
  { "<leader>c", group = "Code" },
  { "<leader>d", group = "Debug" },
  { "<leader>f", group = "Find" },
  { "<leader>g", group = "Git" },
  { "<leader>h", group = "Git hunks" },
  { "<leader>m", group = "Markdown" },
  { "<leader>q", group = "Session / quit" },
  { "<leader>r", group = "Run tests / coverage" },
  { "<leader>u", group = "Toggles" },
  { "<leader>x", group = "LaTeX" },
})
