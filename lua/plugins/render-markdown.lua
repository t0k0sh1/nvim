require("render-markdown").setup({
  -- The default border hides the closing fence, and with it the Mermaid diagram
  -- that snacks attaches to that line.
  code = { border = "thin" },
  -- Formulas need an extra converter; the browser preview renders them.
  latex = { enabled = false },
})
