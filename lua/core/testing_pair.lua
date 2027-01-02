local M = {}

local languages = {}

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "Testing pair" })
end

local function normalize(path)
  return vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
end

local function java_contents(target)
  local lines = {}
  if target.package then
    table.insert(lines, "package " .. target.package .. ";")
    table.insert(lines, "")
  end

  local declaration = target.kind == "source" and "public class " or "class "
  table.insert(lines, declaration .. target.class_name .. " {")
  table.insert(lines, "}")
  return lines
end

local function kotlin_contents(target)
  local lines = {}
  if target.package then
    table.insert(lines, "package " .. target.package)
    table.insert(lines, "")
  end

  table.insert(lines, "class " .. target.class_name)
  return lines
end

local function jvm_resolve(path, language, extension)
  local source_marker = "/src/main/" .. language .. "/"
  local test_marker = "/src/test/" .. language .. "/"
  local marker, replacement, kind

  if path:find(source_marker, 1, true) then
    marker = source_marker
    replacement = test_marker
    kind = "test"
  elseif path:find(test_marker, 1, true) then
    marker = test_marker
    replacement = source_marker
    kind = "source"
  else
    return nil, ("File is not under src/main/%s or src/test/%s"):format(language, language)
  end

  local before, relative = path:match("^(.-)" .. vim.pesc(marker) .. "(.+)$")
  local relative_dir = vim.fs.dirname(relative)
  if relative_dir == "." then
    relative_dir = ""
  end

  local filename = vim.fs.basename(relative)
  local class_name = filename:match("^(.+)%." .. extension .. "$")
  if not class_name then
    return nil, "Current file is not a ." .. extension .. " source file"
  end

  if kind == "test" then
    class_name = class_name .. "Test"
  else
    class_name = class_name:match("^(.+)Test$")
    if not class_name then
      return nil, "Test class name must end with Test"
    end
  end

  local target_name = class_name .. "." .. extension
  local target_relative = relative_dir == "" and target_name or (relative_dir .. "/" .. target_name)

  return {
    path = before .. replacement .. target_relative,
    kind = kind,
    class_name = class_name,
    package = relative_dir ~= "" and relative_dir:gsub("/", ".") or nil,
  }
end

local function java_resolve(path)
  return jvm_resolve(path, "java", "java")
end

local function kotlin_package(path)
  for _, line in ipairs(vim.fn.readfile(path)) do
    local package_name = line:match("^%s*package%s+([%w_.`]+)")
    if package_name then
      return package_name
    end
  end
end

local function kotlin_resolve(path)
  local target, err = jvm_resolve(path, "kotlin", "kt")
  if not target then
    return nil, err
  end

  -- Kotlin files may omit the common root package from their directory.
  target.package = vim.fn.filereadable(path) == 1 and kotlin_package(path) or nil
  return target
end

local function python_root(path)
  return vim.fs.root(vim.fs.dirname(path), {
    "pyproject.toml",
    "uv.lock",
    "setup.py",
    "setup.cfg",
    ".git",
  })
end

local function python_resolve(path)
  if not path:match("%.py$") then
    return nil, "Current file is not a Python source file"
  end

  local root = python_root(path)
  if not root then
    return nil, "Could not find the Python project root"
  end

  root = normalize(root)
  local relative = path:sub(#root + 2)
  local test_relative = relative:match("^tests/(.+)$")

  if test_relative then
    local directory = vim.fs.dirname(test_relative)
    local filename = vim.fs.basename(test_relative)
    local source_name = filename:match("^test_(.+%.py)$")
    if not source_name then
      local source_stem = filename:match("^(.+)_test%.py$")
      source_name = source_stem and (source_stem .. ".py") or nil
    end
    if not source_name then
      return nil, "Python test filename must start with test_ or end with _test.py"
    end

    local source_relative = directory == "." and source_name or vim.fs.joinpath(directory, source_name)
    local candidates = {
      vim.fs.joinpath(root, "src", source_relative),
      vim.fs.joinpath(root, source_relative),
    }

    for _, candidate in ipairs(candidates) do
      if vim.fn.filereadable(candidate) == 1 then
        return { path = candidate, kind = "source" }
      end
    end

    local source_root = vim.fn.isdirectory(vim.fs.joinpath(root, "src")) == 1 and vim.fs.joinpath(root, "src") or root
    return {
      path = vim.fs.joinpath(source_root, source_relative),
      kind = "source",
    }
  end

  local source_relative = relative:match("^src/(.+)$") or relative
  local directory = vim.fs.dirname(source_relative)
  local filename = vim.fs.basename(source_relative)
  local test_name = "test_" .. filename
  local target_relative = directory == "." and test_name or vim.fs.joinpath(directory, test_name)

  return {
    path = vim.fs.joinpath(root, "tests", target_relative),
    kind = "test",
  }
end

local function go_package(path)
  for _, line in ipairs(vim.fn.readfile(path)) do
    local package_name = line:match("^%s*package%s+([%w_]+)")
    if package_name then
      return package_name
    end
  end
end

local function go_resolve(path)
  local filename = vim.fs.basename(path)
  local source_stem = filename:match("^(.+)_test%.go$")
  local kind = source_stem and "source" or "test"
  local stem = source_stem or filename:match("^(.+)%.go$")
  if not stem then
    return nil, "Current file is not a Go source file"
  end

  local package_name = go_package(path)
  if not package_name then
    return nil, "Could not find the Go package declaration"
  end

  local target_name = kind == "test" and (stem .. "_test.go") or (stem .. ".go")
  return {
    path = vim.fs.joinpath(vim.fs.dirname(path), target_name),
    kind = kind,
    package_name = package_name,
  }
end

local function go_contents(target)
  return { "package " .. target.package_name, "" }
end

local function javascript_resolve(path)
  local filename = vim.fs.basename(path)
  local stem, extension = filename:match("^(.+)%.test%.(jsx?)$")
  local kind = "source"

  if not stem then
    stem, extension = filename:match("^(.+)%.(jsx?)$")
    kind = "test"
  end
  if not stem then
    stem, extension = filename:match("^(.+)%.test%.(tsx?)$")
    kind = "source"
  end
  if not stem then
    stem, extension = filename:match("^(.+)%.(tsx?)$")
    kind = "test"
  end
  if not stem then
    return nil, "Current file is not a JavaScript or TypeScript source file"
  end

  local target_name = kind == "test" and (stem .. ".test." .. extension) or (stem .. "." .. extension)
  local sibling = vim.fs.joinpath(vim.fs.dirname(path), target_name)
  local root = require("core.javascript_test_runner").root(path)
  if not root or vim.fn.filereadable(sibling) == 1 then
    return { path = sibling, kind = kind }
  end

  root = normalize(root)
  local relative = path:sub(#root + 2)
  local test_relative = relative:match("^tests/(.+)$")

  if kind == "test" then
    local tests_dir = vim.fs.joinpath(root, "tests")
    if test_relative or vim.fn.isdirectory(tests_dir) == 0 then
      return { path = sibling, kind = kind }
    end

    local source_relative = relative:match("^src/(.+)$") or relative
    return {
      path = normalize(vim.fs.joinpath(tests_dir, vim.fs.dirname(source_relative), target_name)),
      kind = kind,
    }
  end

  if not test_relative then
    return { path = sibling, kind = kind }
  end

  local source_relative = vim.fs.joinpath(vim.fs.dirname(test_relative), target_name)
  local source_path = normalize(vim.fs.joinpath(root, "src", source_relative))
  local root_path = normalize(vim.fs.joinpath(root, source_relative))
  local has_src = vim.fn.isdirectory(vim.fs.joinpath(root, "src")) == 1
  if vim.fn.filereadable(source_path) == 0 and (vim.fn.filereadable(root_path) == 1 or not has_src) then
    return { path = root_path, kind = kind }
  end
  return { path = source_path, kind = kind }
end

local function lua_resolve(path)
  if not path:match("%.lua$") then
    return nil, "Current file is not a Lua source file"
  end

  local root = vim.fs.root(vim.fs.dirname(path), { ".busted", "*.rockspec", ".luacov", ".git" })
  if not root then
    return nil, "Could not find the Lua project root"
  end

  root = normalize(root)
  local relative = path:sub(#root + 2)
  local test_relative = relative:match("^spec/(.+)_spec%.lua$")
  if test_relative then
    local source_relative = test_relative .. ".lua"
    local candidates = {
      vim.fs.joinpath(root, "lua", source_relative),
      vim.fs.joinpath(root, "src", source_relative),
      vim.fs.joinpath(root, source_relative),
    }
    for _, candidate in ipairs(candidates) do
      if vim.fn.filereadable(candidate) == 1 then
        return { path = candidate, kind = "source" }
      end
    end

    local source_dir = vim.fn.isdirectory(vim.fs.joinpath(root, "lua")) == 1 and "lua" or "src"
    return { path = vim.fs.joinpath(root, source_dir, source_relative), kind = "source" }
  end

  local source_relative = relative:match("^lua/(.+)$") or relative:match("^src/(.+)$") or relative
  local stem = source_relative:match("^(.+)%.lua$")
  return {
    path = vim.fs.joinpath(root, "spec", stem .. "_spec.lua"),
    kind = "test",
  }
end

local function cpp_resolve(path)
  local root = vim.fs.root(vim.fs.dirname(path), { "CMakeLists.txt", "CMakePresets.json", ".git" })
  if not root then
    return nil, "Could not find the CMake project root"
  end

  root = normalize(root)
  local relative = path:sub(#root + 2)
  local test_stem = relative:match("^tests/(.+)_test%.[^/]+$")
  if test_stem then
    local candidates = {
      vim.fs.joinpath(root, "src", test_stem .. ".cpp"),
      vim.fs.joinpath(root, "src", test_stem .. ".cc"),
      vim.fs.joinpath(root, "src", test_stem .. ".cxx"),
      vim.fs.joinpath(root, "include", test_stem .. ".hpp"),
      vim.fs.joinpath(root, "include", test_stem .. ".h"),
      vim.fs.joinpath(root, "include", test_stem .. ".hh"),
      vim.fs.joinpath(root, "include", test_stem .. ".hxx"),
    }
    for _, candidate in ipairs(candidates) do
      if vim.fn.filereadable(candidate) == 1 then
        return { path = candidate, kind = "source" }
      end
    end

    return { path = vim.fs.joinpath(root, "src", test_stem .. ".cpp"), kind = "source" }
  end

  local source_relative = relative:match("^src/(.+)$") or relative:match("^include/(.+)$")
  if not source_relative then
    return nil, "C++ source must be under src or include"
  end
  local stem = source_relative:match("^(.+)%.[^./]+$")
  if not stem then
    return nil, "Current file is not a C++ source or header file"
  end

  return {
    path = vim.fs.joinpath(root, "tests", stem .. "_test.cpp"),
    kind = "test",
  }
end

function M.register(filetype, definition)
  vim.validate("filetype", filetype, "string")
  vim.validate("definition", definition, "table")
  vim.validate("resolve", definition.resolve, "function")
  vim.validate("contents", definition.contents, "function", true)
  languages[filetype] = definition
end

function M.ignore(filetype)
  vim.validate("filetype", filetype, "string")
  languages[filetype] = { ignored = true }
end

function M.switch()
  local definition = languages[vim.bo.filetype]
  if not definition then
    notify("No testing-pair rule for filetype: " .. vim.bo.filetype, vim.log.levels.WARN)
    return
  end
  if definition.ignored then
    return
  end

  local current = vim.api.nvim_buf_get_name(0)
  if current == "" then
    notify("The current buffer has no file", vim.log.levels.WARN)
    return
  end

  local target, err = definition.resolve(normalize(current))
  if not target then
    notify(err, vim.log.levels.WARN)
    return
  end

  if vim.fn.filereadable(target.path) == 0 then
    vim.fn.mkdir(vim.fs.dirname(target.path), "p")
    local contents = definition.contents and definition.contents(target) or {}
    local ok, result = pcall(vim.fn.writefile, contents, target.path)
    if not ok or result ~= 0 then
      notify("Could not create pair: " .. tostring(result), vim.log.levels.ERROR)
      return
    end
    notify("Created " .. vim.fn.fnamemodify(target.path, ":~:."))
  end

  vim.cmd.edit(vim.fn.fnameescape(target.path))
end

M.register("java", {
  resolve = java_resolve,
  contents = java_contents,
})

M.register("kotlin", {
  resolve = kotlin_resolve,
  contents = kotlin_contents,
})

M.register("python", {
  resolve = python_resolve,
})

M.register("go", {
  resolve = go_resolve,
  contents = go_contents,
})

for _, filetype in ipairs({ "javascript", "javascriptreact", "typescript", "typescriptreact" }) do
  M.register(filetype, {
    resolve = javascript_resolve,
  })
end

M.register("lua", {
  resolve = lua_resolve,
})

for _, filetype in ipairs({ "c", "cpp" }) do
  M.register(filetype, {
    resolve = cpp_resolve,
  })
end

M.ignore("rust")

return M
