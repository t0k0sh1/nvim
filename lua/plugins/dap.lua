local dap = require("dap")

local adapters_dir = vim.fn.expand("~/.local/share/debug-adapters")

-- Go
dap.adapters.go = {
  type = "server",
  port = "${port}",
  executable = {
    command = "dlv",
    args = { "dap", "-l", "127.0.0.1:${port}" },
  },
  -- Delve answers only after it has compiled the tests.
  options = { initialize_timeout_sec = 60 },
}

-- Python
dap.adapters.python = {
  type = "executable",
  command = "debugpy-adapter",
  enrich_config = function(config, on_config)
    local python = config.python
    if type(python) == "table" and python[1] == "uv" then
      -- debugpy waits forever for its child process when `uv run` sits between them.
      local command = vim.list_extend(vim.deepcopy(python), { "-c", "import sys; print(sys.executable)" })
      local result = vim.system(command, { text = true }):wait()
      if result.code == 0 then
        config = vim.tbl_extend("force", config, { python = { vim.trim(result.stdout) } })
      end
    end
    on_config(config)
  end,
}

-- C, C++, and Rust
local function lldb_dap()
  local executable = vim.fn.exepath("lldb-dap")
  if executable == "" and vim.fn.executable("xcrun") == 1 then
    -- Apple ships lldb-dap inside the developer tools instead of on PATH.
    executable = vim.trim(vim.fn.system({ "xcrun", "--find", "lldb-dap" }))
    if vim.v.shell_error ~= 0 then
      executable = ""
    end
  end
  if executable == "" then
    -- Debian and Ubuntu keep it in a versioned directory.
    executable = vim.fn.glob("/usr/lib/llvm-*/bin/lldb-dap", true, true)[1] or ""
  end
  return executable ~= "" and executable or "lldb-dap"
end
dap.adapters.lldb = function(callback)
  callback({ type = "executable", command = lldb_dap(), name = "lldb" })
end

-- JavaScript and TypeScript
dap.adapters["pwa-node"] = {
  type = "server",
  host = "127.0.0.1",
  port = "${port}",
  executable = {
    command = "node",
    args = {
      vim.fs.joinpath(adapters_dir, "js-debug", "src", "dapDebugServer.js"),
      "${port}",
      "127.0.0.1",
    },
  },
}

-- Lua
local lua_debugger = vim.fs.joinpath(adapters_dir, "local-lua-debugger")
dap.adapters["local-lua"] = {
  type = "executable",
  command = "node",
  args = { vim.fs.joinpath(lua_debugger, "extension", "debugAdapter.js") },
  enrich_config = function(config, on_config)
    on_config(vim.tbl_extend("keep", config, { extensionPath = lua_debugger }))
  end,
}

local dapui = require("dapui")
dapui.setup()

vim.keymap.set("n", "<leader>db", dap.toggle_breakpoint, { desc = "Toggle Breakpoint" })
vim.keymap.set("n", "<leader>dB", function()
  vim.ui.input({ prompt = "Breakpoint condition: " }, function(condition)
    if condition and condition ~= "" then
      dap.set_breakpoint(condition)
    end
  end)
end, { desc = "Set Conditional Breakpoint" })
vim.keymap.set("n", "<leader>dc", dap.continue, { desc = "Start / Continue" })
vim.keymap.set("n", "<leader>di", dap.step_into, { desc = "Step Into" })
vim.keymap.set("n", "<leader>do", dap.step_over, { desc = "Step Over" })
vim.keymap.set("n", "<leader>dO", dap.step_out, { desc = "Step Out" })
vim.keymap.set("n", "<leader>dr", dap.repl.toggle, { desc = "Toggle REPL" })
vim.keymap.set("n", "<leader>dt", dap.terminate, { desc = "Terminate" })
vim.keymap.set("n", "<leader>du", dapui.toggle, { desc = "Toggle Debug UI" })

-- debugger windows cannot be restored from a session, so close them before saving it
vim.api.nvim_create_autocmd("User", {
  group = vim.api.nvim_create_augroup("UserDapSession", { clear = true }),
  pattern = "PersistenceSavePre",
  callback = function()
    dapui.close()
    dap.repl.close()
  end,
})
