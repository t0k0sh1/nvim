local neotest = require("neotest")

local function python_command(root)
  if vim.fn.filereadable(vim.fs.joinpath(root, "uv.lock")) == 1 then
    return { "uv", "run", "--project", root, "python" }
  end

  local executable_dir = vim.uv.os_uname().sysname == "Windows_NT" and "Scripts" or "bin"
  local environments = { vim.fs.joinpath(root, ".venv") }
  if vim.env.VIRTUAL_ENV then
    table.insert(environments, 1, vim.env.VIRTUAL_ENV)
  end
  for _, environment in ipairs(environments) do
    if environment then
      local python = vim.fs.joinpath(environment, executable_dir, "python")
      if vim.fn.executable(python) == 1 then
        return { python }
      end
    end
  end

  local python = vim.fn.exepath("python3")
  return { python ~= "" and python or "python" }
end

local javascript_tests = require("core.javascript_test_runner")

local bun_adapter = require("neotest-bun")
local bun_root = bun_adapter.root
bun_adapter.root = function(path)
  local root = bun_root(path)
  return root and javascript_tests.detect(root) == "bun" and root or nil
end
bun_adapter.is_test_file = function(path)
  return javascript_tests.is_test_file(path, "bun")
end

local vitest_adapter = require("neotest-vitest")({
  is_test_file = function(path)
    return javascript_tests.is_test_file(path, "vitest")
  end,
})
local vitest_root = vitest_adapter.root
vitest_adapter.root = function(path)
  local root = vitest_root(path)
  return root and javascript_tests.detect(root) == "vitest" and root or nil
end

local gtest_adapter
if pcall(vim.treesitter.language.inspect, "cpp") then
  gtest_adapter = require("neotest-gtest").setup({
    root = require("neotest.lib").files.match_root_pattern("CMakeLists.txt", "compile_commands.json", ".git"),
    mappings = { configure = "C" },
    debug_adapter = "lldb",
  })
  local gtest_executables = require("neotest-gtest.executables")
  local find_gtest_executables = gtest_executables.find_executables
  gtest_executables.find_executables = function(tree)
    local binary = require("core.gtest").binary_for_tree(tree)
    if binary then
      return { [binary] = { tree:data().id } }, {}
    end
    return find_gtest_executables(tree)
  end
end

-- neotest-rust only recognizes test binaries under target/debug/deps, but newer
-- Cargo versions place them under target/debug/build.
require("neotest-rust.dap").get_test_binary = function(root, path)
  local process = require("neotest.lib").process
  local _, build = process.run({
    "cargo",
    "test",
    "--manifest-path=" .. vim.fs.joinpath(root, "Cargo.toml"),
    "--message-format=JSON",
    "--no-run",
    "--quiet",
  }, { stdout = true })

  local candidates = {}
  for line in vim.gsplit(build.stdout or "", "\n", { trimempty = true }) do
    local ok, message = pcall(vim.json.decode, line, { luanil = { object = true } })
    if ok and message.executable and message.target then
      if message.target.src_path == path then
        return message.executable
      end
      table.insert(candidates, message)
    end
  end

  -- The path is a module, so find the binary that contains its tests.
  for _, candidate in ipairs(candidates) do
    local relative = vim.fs.relpath(vim.fs.dirname(candidate.target.src_path), path)
    if relative then
      local module = relative:gsub("%.rs$", ""):gsub("/mod$", ""):gsub("/", "::")
      local _, tests = process.run({ candidate.executable, "--list", "--format", "terse" }, { stdout = true })
      if
        vim.startswith(tests.stdout or "", module .. "::") or (tests.stdout or ""):find("\n" .. module .. "::", 1, true)
      then
        return candidate.executable
      end
    end
  end
end

local go_adapter = require("neotest-go")({
  args = { "-count=1" },
  recursive_run = true,
})

-- neotest-go always runs the whole package, so select the requested test.
local function go_test_pattern(tree)
  local position = tree:data()
  if position.type ~= "test" and position.type ~= "namespace" then
    return nil
  end
  local names = vim.split(position.id:sub(#position.path + 3), "::", { plain = true })
  return table.concat(
    vim.tbl_map(function(name)
      name = name:gsub('^"(.*)"$', "%1"):gsub("%s", "_")
      return "^" .. name:gsub("[%^%$%(%)%[%]%.%*%+%?%{%}|\\]", "\\%0") .. "$"
    end, names),
    "/"
  )
end

local go_build_spec = go_adapter.build_spec
go_adapter.build_spec = function(args)
  local pattern = go_test_pattern(args.tree)
  if pattern then
    args = vim.tbl_extend("force", args, {
      extra_args = vim.list_extend({ "-run", vim.fn.shellescape(pattern) }, args.extra_args or {}),
    })
  end

  local spec = go_build_spec(args)
  if spec and spec.strategy then
    local path = args.tree:data().path
    local directory = vim.fn.isdirectory(path) == 1 and path or vim.fs.dirname(path)
    spec.strategy.program = directory
    spec.strategy.cwd = directory
    -- Without this, Delve prints the test output instead of sending it here.
    spec.strategy.outputMode = "remote"
    spec.strategy.args = { "-test.v=test2json" }
    if pattern then
      vim.list_extend(spec.strategy.args, { "-test.run", pattern })
    end
    spec.context.debug_directory = directory
  end
  return spec
end

local go_results = go_adapter.results
go_adapter.results = function(spec, result, tree)
  local directory = spec.context.debug_directory
  if directory then
    -- neotest-go reads `go test -json` output, but a debugged binary prints text.
    local process = require("neotest.lib").process
    local _, package = process.run({ "go", "list", directory }, { stdout = true })
    local _, converted = process.run({
      "sh",
      "-c",
      'go tool test2json -p "$1" < "$2"',
      "sh",
      vim.trim(package.stdout or ""),
      result.output,
    }, { stdout = true })
    local json_path = require("nio").fn.tempname()
    require("neotest.lib").files.write(json_path, converted.stdout or "")
    result = vim.tbl_extend("force", result, { output = json_path })
  end
  return go_results(spec, result, tree)
end

-- neotest-java also claims Kotlin tests, which belong to neotest-kotlin.
local java_adapter = require("neotest-java")({})
local is_java_test_file = java_adapter.is_test_file
java_adapter.is_test_file = function(path)
  return vim.endswith(path, ".java") and is_java_test_file(path)
end

-- neotest-kotlin looks up results by qualified class name, but Gradle may print
-- only the simple name.
local kotlin_adapter = require("neotest-kotlin")
local kotlin_results = kotlin_adapter.results
kotlin_adapter.results = function(spec, result, tree)
  local context = spec.context
  if vim.endswith(context.path, ".kt") then
    local files = require("neotest.lib").files
    local treesitter = require("neotest-kotlin.treesitter")
    local output = files.read(context.results_path)
    -- The class lookup creates a buffer, which is not allowed in a fast event.
    require("nio").scheduler()
    local package = treesitter.java_package(context.path)
    for _, class in ipairs(treesitter.list_all_classes(context.path)) do
      output = ("\n" .. output):gsub("\n" .. vim.pesc(class) .. " > ", "\n" .. package .. "." .. class .. " > "):sub(2)
    end
    files.write(context.results_path, output)
  end
  return kotlin_results(spec, result, tree)
end

local adapters = {
  java_adapter,
  kotlin_adapter,
  require("neotest-python")({
    runner = "pytest",
    python = python_command,
  }),
  require("neotest-rust")({ dap_adapter = "lldb" }),
  go_adapter,
  bun_adapter,
  vitest_adapter,
  require("neotest-busted")({
    busted_command = "busted",
    no_nvim = true,
  }),
}
if gtest_adapter then
  table.insert(adapters, gtest_adapter)
end

neotest.setup({ adapters = adapters })

vim.api.nvim_create_autocmd("BufEnter", {
  group = vim.api.nvim_create_augroup("detect_gtest_executable", { clear = true }),
  pattern = { "*.cc", "*.cpp", "*.cxx", "*.c++" },
  callback = function(event)
    require("core.gtest").detect(event.file)
  end,
})

return neotest
