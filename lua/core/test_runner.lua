local M = {}

local neotest = require("neotest")

local function run_after_build(callback)
  if vim.bo.filetype ~= "c" and vim.bo.filetype ~= "cpp" then
    callback()
    return
  end

  vim.cmd("silent update")
  require("core.gtest").build(vim.api.nvim_buf_get_name(0), callback)
end

function M.run(target)
  run_after_build(function()
    neotest.run.run(target)
  end)
end

function M.debug()
  -- neotest-kotlin and neotest-bun have no debug support.
  local filetype = vim.bo.filetype
  local is_javascript = filetype:match("^javascript") or filetype:match("^typescript")
  local path = vim.api.nvim_buf_get_name(0)
  if filetype == "kotlin" or (is_javascript and require("core.javascript_test_runner").detect(path) == "bun") then
    vim.notify("Debugging is not supported by this test runner", vim.log.levels.WARN)
    return
  end
  M.run({ strategy = "dap" })
end

function M.run_last()
  run_after_build(neotest.run.run_last)
end

local cpp_watchers = {}

-- neotest cannot watch C and C++: it does not resolve their dependencies, and
-- the tests have to be rebuilt before every run.
local function toggle_cpp_watch(path)
  local name = vim.fs.basename(path)
  if cpp_watchers[path] then
    vim.api.nvim_del_autocmd(cpp_watchers[path])
    cpp_watchers[path] = nil
    vim.notify("Stopped watching " .. name)
    return
  end

  local root = vim.fs.root(path, { "CMakeLists.txt", "CMakePresets.json", ".git" })
  if not root then
    vim.notify("Could not find the CMake project root", vim.log.levels.ERROR)
    return
  end

  local function build_and_run()
    require("core.gtest").build(path, function()
      neotest.run.run(path)
    end)
  end
  cpp_watchers[path] = vim.api.nvim_create_autocmd("BufWritePost", {
    pattern = { "*.c", "*.cc", "*.cpp", "*.cxx", "*.c++", "*.h", "*.hh", "*.hpp", "*.hxx" },
    callback = function(event)
      if vim.fs.relpath(root, vim.fs.abspath(event.match)) then
        build_and_run()
      end
    end,
  })
  vim.notify("Watching " .. name)
  build_and_run()
end

function M.toggle_watch()
  local path = vim.api.nvim_buf_get_name(0)
  if vim.bo.filetype == "c" or vim.bo.filetype == "cpp" then
    toggle_cpp_watch(path)
  else
    neotest.watch.toggle(path)
  end
end

return M
