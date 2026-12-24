# C++ example

This project exercises GoogleTest through Neotest and LLVM source coverage.

Install the tools with `scripts/install-macos.sh`, then put Homebrew's LLVM on
`PATH` so that `clang++`, `llvm-profdata`, and `llvm-cov` come from the same
LLVM release:

```sh
export PATH="$(brew --prefix llvm@22)/bin:$PATH"
nvim src/greeting.cpp
```

Use `<leader>tc` to configure with CMake, build with Ninja, run CTest, and show
coverage. The intentionally untested `audience` function remains uncovered.

When CTest reports one GoogleTest executable, it is assigned to Neotest
automatically. `<leader>rt`, `<leader>ra`, and the other common test mappings can
then build changed sources with CMake before running it. If the project has not
been configured yet, a Ninja debug build is created under `build` automatically.
Projects with multiple test executables remain ambiguous; for those, open
`<leader>rS`, mark a group with `m`, and press `C` to select its executable
manually.
