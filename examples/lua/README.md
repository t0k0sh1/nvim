# Lua example

This project exercises Busted tests and LuaCov line coverage.

Install the tools with `scripts/install-macos.sh`, then let Lua find the
LuaCov rock installed under `~/.luarocks`:

```sh
eval "$(luarocks path)"
nvim src/greeting.lua
```

Inside Neovim, use `<leader>rt` or `<leader>ra` to run tests and `<leader>tc`
to run the complete suite with coverage. The intentionally untested
`audience` function makes uncovered lines visible.
