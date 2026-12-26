local coverage = require("coverage")

coverage.setup({
  auto_reload = false,
  highlights = {
    covered = { fg = "#A6E22E" },
    uncovered = { fg = "#F92672" },
    partial = { fg = "#E6DB74" },
  },
  signs = {
    covered = { hl = "CoverageCovered", text = "" },
    uncovered = { hl = "CoverageUncovered", text = "" },
    partial = { hl = "CoveragePartial", text = "" },
  },
})

local function apply_line_highlights()
  vim.api.nvim_set_hl(0, "CoverageCoveredLine", { bg = "#112A1A" })
  vim.api.nvim_set_hl(0, "CoverageUncoveredLine", { bg = "#361720" })
  vim.api.nvim_set_hl(0, "CoveragePartialLine", { bg = "#342D16" })

  local signs = require("coverage.signs")
  vim.fn.sign_define(signs.name("covered"), { text = "", linehl = "CoverageCoveredLine" })
  vim.fn.sign_define(signs.name("uncovered"), { text = "", linehl = "CoverageUncoveredLine" })
  vim.fn.sign_define(signs.name("partial"), { text = "", linehl = "CoveragePartialLine" })
end

apply_line_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("coverage_line_highlights", { clear = true }),
  callback = apply_line_highlights,
})

local M = {}
local enabled = false
local running = false
local current = false
local current_report
local current_filetypes
local current_loader

local function notify(message, level)
  vim.notify(message, level or vim.log.levels.INFO, { title = "Coverage" })
end

local function refresh_statusline()
  require("lualine").refresh()
end

local function disable()
  enabled = false
  coverage.clear()
  current = false
  current_report = nil
  current_filetypes = nil
  current_loader = nil
  refresh_statusline()
end

local function project_root(markers)
  return vim.fs.root(0, markers)
end

local function remove_blank_line_entries(report, root)
  local output = {}
  local source_lines

  for _, line in ipairs(vim.fn.readfile(report)) do
    local source = line:match("^SF:(.+)$")
    if source then
      local source_path = vim.fs.normalize(source)
      if not vim.startswith(source_path, "/") then
        source_path = vim.fs.joinpath(root, source_path)
      end
      source_lines = vim.fn.filereadable(source_path) == 1 and vim.fn.readfile(source_path) or nil
      line = "SF:" .. source_path
    end

    local line_number = line:match("^DA:(%d+),") or line:match("^BRDA:(%d+),")
    local source_line = line_number and source_lines and source_lines[tonumber(line_number)]
    if not source_line or source_line:find("%S") then
      -- coverage.py writes descriptive LCOV branch IDs, while nvim-coverage
      -- expects the third BRDA field to be numeric.
      local branch_prefix, taken = line:match("^(BRDA:%d+,%d+),[^,]+,([^,]+)$")
      if branch_prefix then
        line = branch_prefix .. ",0," .. taken
      end
      table.insert(output, line)
    end
  end

  vim.fn.writefile(output, report)
end

local function convert_go_coverprofile_to_lcov(report, root)
  local module
  for _, line in ipairs(vim.fn.readfile(vim.fs.joinpath(root, "go.mod"))) do
    module = line:match("^module%s+(.+)$")
    if module then
      break
    end
  end

  local files = {}
  local source_cache = {}
  for _, line in ipairs(vim.fn.readfile(report)) do
    local source, first, last, statements, count = line:match("^(.+):(%d+)%.%d+,(%d+)%.%d+ (%d+) (%d+)$")
    if source then
      local relative = module and source:match("^" .. vim.pesc(module) .. "/(.+)$") or source
      local source_path = vim.fs.joinpath(root, relative)
      local source_lines = source_cache[source_path]
      if not source_lines then
        source_lines = vim.fn.readfile(source_path)
        source_cache[source_path] = source_lines
      end
      files[source_path] = files[source_path] or {}

      for line_number = tonumber(first), tonumber(last) do
        local source_line = source_lines[line_number]
        if source_line and source_line:find("%S") then
          files[source_path][line_number] = math.max(files[source_path][line_number] or 0, tonumber(count))
        end
      end
    end
  end

  local output = { "TN:" }
  local paths = vim.tbl_keys(files)
  table.sort(paths)
  for _, source_path in ipairs(paths) do
    table.insert(output, "SF:" .. source_path)
    local line_numbers = vim.tbl_keys(files[source_path])
    table.sort(line_numbers)
    local covered = 0
    for _, line_number in ipairs(line_numbers) do
      local count = files[source_path][line_number]
      covered = covered + (count > 0 and 1 or 0)
      table.insert(output, string.format("DA:%d,%d", line_number, count))
    end
    table.insert(output, "LF:" .. #line_numbers)
    table.insert(output, "LH:" .. covered)
    table.insert(output, "end_of_record")
  end

  vim.fn.writefile(output, report)
end

local function convert_luacov_to_lcov(source_report, report, root)
  local output = { "TN:" }
  local lines = vim.fn.readfile(source_report)
  local index = 1

  while index <= #lines do
    if lines[index]:match("^=+$") and lines[index + 1] and lines[index + 2] and lines[index + 2]:match("^=+$") then
      local filename = lines[index + 1]
      if filename == "Summary" then
        break
      end

      local source_path = vim.fs.normalize(filename)
      if not vim.startswith(source_path, "/") then
        source_path = vim.fs.joinpath(root, source_path)
      end

      local entries = {}
      local covered = 0
      index = index + 3
      while index <= #lines and not lines[index]:match("^=+$") do
        local missed = lines[index]:match("^%s*%*+0 ")
        local count = missed and 0 or tonumber(lines[index]:match("^%s*(%d+) "))
        if count then
          table.insert(entries, { line = #entries + 1, count = count })
          covered = covered + (count > 0 and 1 or 0)
        else
          table.insert(entries, false)
        end
        index = index + 1
      end

      table.insert(output, "SF:" .. source_path)
      local found = 0
      for line_number, entry in ipairs(entries) do
        if entry then
          found = found + 1
          table.insert(output, string.format("DA:%d,%d", line_number, entry.count))
        end
      end
      table.insert(output, "LF:" .. found)
      table.insert(output, "LH:" .. covered)
      table.insert(output, "end_of_record")
    else
      index = index + 1
    end
  end

  vim.fn.writefile(output, report)
end

local function xml_list(value)
  if not value then
    return {}
  end
  return value._attr and { value } or value
end

local function convert_jacoco_to_lcov(source_report, report, root)
  local xml = require("neotest.lib.xml")
  local jacoco = assert(xml.parse(table.concat(vim.fn.readfile(source_report), "")), "Could not parse JaCoCo XML")
  local output = { "TN:" }

  for _, package in ipairs(xml_list(jacoco.report.package)) do
    for _, source_file in ipairs(xml_list(package.sourcefile)) do
      local source_path = vim.fs.joinpath(root, "src", "main", "java", package._attr.name, source_file._attr.name)
      local lines = xml_list(source_file.line)
      local covered_lines = 0
      local found_branches = 0
      local covered_branches = 0

      table.insert(output, "SF:" .. source_path)
      for _, entry in ipairs(lines) do
        local attributes = entry._attr
        local line_number = tonumber(attributes.nr)
        local missed_instructions = tonumber(attributes.mi)
        local covered_instructions = tonumber(attributes.ci)
        local missed = tonumber(attributes.mb)
        local covered = tonumber(attributes.cb)

        table.insert(output, string.format("DA:%d,%d", line_number, covered_instructions > 0 and 1 or 0))
        covered_lines = covered_lines + (covered_instructions > 0 and 1 or 0)

        if missed_instructions > 0 and covered_instructions > 0 and missed == 0 then
          missed = 1
          covered = math.max(covered, 1)
        end
        for branch = 1, covered do
          table.insert(output, string.format("BRDA:%d,0,%d,1", line_number, branch))
        end
        for branch = 1, missed do
          table.insert(output, string.format("BRDA:%d,0,%d,0", line_number, covered + branch))
        end
        found_branches = found_branches + covered + missed
        covered_branches = covered_branches + covered
      end

      table.insert(output, "LF:" .. #lines)
      table.insert(output, "LH:" .. covered_lines)
      table.insert(output, "BRF:" .. found_branches)
      table.insert(output, "BRH:" .. covered_branches)
      table.insert(output, "end_of_record")
    end
  end

  vim.fn.writefile(output, report)
end

local function runner_for(filetype, cache_dir)
  if filetype == "cpp" or filetype == "c" then
    local root = project_root({ "CMakeLists.txt", "CMakePresets.json", ".git" })
    if not root or vim.fn.filereadable(vim.fs.joinpath(root, "CMakeLists.txt")) ~= 1 then
      return nil, "Could not find the CMake project root"
    end

    for _, executable in ipairs({ "cmake", "ninja", "clang++", "llvm-profdata", "llvm-cov" }) do
      if vim.fn.executable(executable) ~= 1 then
        return nil, executable .. " was not found"
      end
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local build_dir = vim.fs.joinpath(root, "build", "coverage")
    local profile_pattern = vim.fs.joinpath(build_dir, "coverage-%p.profraw")
    local profile_data = vim.fs.joinpath(build_dir, "coverage.profdata")
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")

    local function execute(done)
      local output = {}

      local function run(command, options, callback)
        vim.system(command, vim.tbl_extend("force", { cwd = root, text = true }, options or {}), function(result)
          table.insert(output, result.stdout or "")
          table.insert(output, result.stderr or "")
          if result.code ~= 0 then
            result.stdout = table.concat(output, "\n")
            result.stderr = ""
            done(result)
            return
          end
          callback(result)
        end)
      end

      run(
        {
          "cmake",
          "-S",
          root,
          "-B",
          build_dir,
          "-G",
          "Ninja",
          "-DCMAKE_BUILD_TYPE=Debug",
          "-DCMAKE_C_COMPILER=clang",
          "-DCMAKE_CXX_COMPILER=clang++",
          "-DCMAKE_C_FLAGS=-fprofile-instr-generate -fcoverage-mapping",
          "-DCMAKE_CXX_FLAGS=-fprofile-instr-generate -fcoverage-mapping",
          "-DCMAKE_EXE_LINKER_FLAGS=-fprofile-instr-generate",
        },
        nil,
        function()
          run({ "cmake", "--build", build_dir }, nil, function()
            run({ "ctest", "--test-dir", build_dir, "--show-only=json-v1" }, nil, function(list_result)
              local decoded = vim.json.decode(list_result.stdout)
              local binaries = {}
              local seen = {}
              for _, test in ipairs(decoded.tests or {}) do
                local binary = test.command and test.command[1]
                if binary and not seen[binary] then
                  seen[binary] = true
                  table.insert(binaries, binary)
                end
              end
              if #binaries == 0 then
                done({ code = 1, stdout = "CTest did not report any GoogleTest executables", stderr = "" })
                return
              end
              require("core.gtest").assign(root, binaries)

              run({ "ctest", "--test-dir", build_dir, "--output-on-failure" }, {
                env = { LLVM_PROFILE_FILE = profile_pattern },
              }, function()
                local profiles = {}
                local scanner = vim.uv.fs_scandir(build_dir)
                while scanner do
                  local name = vim.uv.fs_scandir_next(scanner)
                  if not name then
                    break
                  end
                  if name:match("^coverage%-.+%.profraw$") then
                    table.insert(profiles, vim.fs.joinpath(build_dir, name))
                  end
                end
                if #profiles == 0 then
                  done({ code = 1, stdout = "LLVM did not produce any raw coverage profiles", stderr = "" })
                  return
                end

                local merge = { "llvm-profdata", "merge", "-sparse", "-o", profile_data }
                vim.list_extend(merge, profiles)
                run(merge, nil, function()
                  local export = {
                    "llvm-cov",
                    "export",
                    "-format=lcov",
                    "-instr-profile=" .. profile_data,
                    binaries[1],
                  }
                  for index = 2, #binaries do
                    vim.list_extend(export, { "-object", binaries[index] })
                  end
                  run(export, nil, function(export_result)
                    local descriptor = assert(vim.uv.fs_open(report, "w", 420))
                    assert(vim.uv.fs_write(descriptor, export_result.stdout))
                    assert(vim.uv.fs_close(descriptor))
                    done({ code = 0, stdout = table.concat(output, "\n"), stderr = "" })
                  end)
                end)
              end)
            end)
          end)
        end
      )
    end

    return {
      filetypes = { "c", "cpp" },
      root = root,
      report = report,
      execute = execute,
      clean = function()
        for _, path in ipairs(vim.fn.glob(vim.fs.joinpath(build_dir, "coverage-*.profraw"), false, true)) do
          vim.uv.fs_unlink(path)
        end
        vim.uv.fs_unlink(profile_data)
      end,
      message = "Running CMake GoogleTest tests with LLVM coverage...",
      prepare = remove_blank_line_entries,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  if filetype == "lua" then
    local root = project_root({ ".busted", "*.rockspec", ".luacov", ".git" })
    if not root then
      return nil, "Could not find the Lua project root"
    end
    if vim.fn.executable("busted") ~= 1 then
      return nil, "busted was not found"
    end
    if vim.fn.executable("luacov") ~= 1 then
      return nil, "luacov was not found"
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local generated_report = vim.fs.joinpath(root, "luacov.report.out")
    local stats = vim.fs.joinpath(root, "luacov.stats.out")
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")
    return {
      filetypes = { "lua" },
      root = root,
      report = report,
      commands = {
        { "busted", "--coverage" },
        { "luacov" },
      },
      clean = function()
        vim.uv.fs_unlink(stats)
        vim.uv.fs_unlink(generated_report)
      end,
      message = "Running Busted tests with LuaCov coverage...",
      prepare = function()
        convert_luacov_to_lcov(generated_report, report, root)
      end,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  if filetype == "python" then
    local root = project_root({ "uv.lock", "pyproject.toml", ".git" })
    if not root then
      return nil, "Could not find the Python project root"
    end
    if vim.fn.executable("uv") ~= 1 then
      return nil, "uv was not found"
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")
    return {
      filetypes = { "python" },
      root = root,
      report = report,
      command = { "uv", "run", "pytest", "--cov", "--cov-report=lcov:" .. report },
      env = { COVERAGE_FILE = vim.fs.joinpath(cache_dir, project_id .. ".data") },
      message = "Running pytest with coverage...",
      prepare = remove_blank_line_entries,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  if filetype == "go" then
    local root = project_root({ "go.work", "go.mod", ".git" })
    if not root or vim.fn.filereadable(vim.fs.joinpath(root, "go.mod")) ~= 1 then
      return nil, "Could not find the Go project root"
    end
    if vim.fn.executable("go") ~= 1 then
      return nil, "go was not found"
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")
    return {
      filetypes = { "go" },
      root = root,
      report = report,
      command = { "go", "test", "./...", "-coverprofile=" .. report },
      message = "Running Go tests with coverage...",
      prepare = convert_go_coverprofile_to_lcov,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  if filetype == "rust" then
    local root = project_root({ "Cargo.toml", ".git" })
    if not root or vim.fn.filereadable(vim.fs.joinpath(root, "Cargo.toml")) ~= 1 then
      return nil, "Could not find the Rust project root"
    end
    if vim.fn.executable("cargo") ~= 1 then
      return nil, "cargo was not found"
    end
    if vim.fn.executable("cargo-llvm-cov") ~= 1 then
      return nil, "cargo-llvm-cov was not found"
    end
    if vim.fn.executable("cargo-nextest") ~= 1 then
      return nil, "cargo-nextest was not found"
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")
    return {
      filetypes = { "rust" },
      root = root,
      report = report,
      command = {
        "cargo",
        "llvm-cov",
        "nextest",
        "--lcov",
        "--output-path",
        report,
      },
      message = "Running Rust tests with coverage...",
      prepare = remove_blank_line_entries,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  if filetype == "java" then
    local root =
      project_root({ "gradlew", "settings.gradle", "settings.gradle.kts", "build.gradle", "build.gradle.kts" })
    if not root or vim.fn.filereadable(vim.fs.joinpath(root, "gradlew")) ~= 1 then
      return nil, "Could not find a Gradle Wrapper project root"
    end

    local gradlew = vim.fs.joinpath(root, "gradlew")
    if vim.fn.executable(gradlew) ~= 1 then
      return nil, "gradlew is not executable"
    end

    local generated_report = vim.fs.joinpath(root, "build", "reports", "jacoco", "test", "jacocoTestReport.xml")
    local project_id = vim.fn.sha256(root):sub(1, 12)
    local report = vim.fs.joinpath(cache_dir, project_id .. ".lcov")
    return {
      filetypes = { "java" },
      root = root,
      report = report,
      command = { gradlew, "test", "jacocoTestReport", "--console=plain" },
      message = "Running Gradle tests with JaCoCo coverage...",
      prepare = function()
        convert_jacoco_to_lcov(generated_report, report, root)
      end,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  local javascript_filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" }
  if vim.tbl_contains(javascript_filetypes, filetype) then
    local javascript_tests = require("core.javascript_test_runner")
    local root = javascript_tests.root(vim.api.nvim_buf_get_name(0))
    if not root then
      return nil, "Could not find the JavaScript project root"
    end

    local test_runner = javascript_tests.detect(root)
    if not test_runner then
      return nil, "Could not detect Bun or Vitest"
    end

    local project_id = vim.fn.sha256(root):sub(1, 12)
    local report_dir = vim.fs.joinpath(cache_dir, project_id .. "-" .. test_runner)
    vim.fn.mkdir(report_dir, "p")
    local report = vim.fs.joinpath(report_dir, "lcov.info")
    local command
    local runner_name = test_runner == "bun" and "Bun" or "Vitest"

    if test_runner == "bun" then
      if vim.fn.executable("bun") ~= 1 then
        return nil, "bun was not found"
      end
      command = {
        "bun",
        "test",
        "--coverage",
        "--coverage-reporter=lcov",
        "--coverage-dir=" .. report_dir,
      }
    else
      local vitest = vim.fs.joinpath(root, "node_modules", ".bin", "vitest")
      if vim.fn.executable(vitest) ~= 1 then
        return nil, "vitest was not found; install the project dependencies"
      end
      command = {
        vitest,
        "run",
        "--coverage",
        "--coverage.reporter=lcov",
        "--coverage.reportsDirectory=" .. report_dir,
      }
    end

    return {
      filetypes = javascript_filetypes,
      root = root,
      report = report,
      command = command,
      message = "Running " .. runner_name .. " tests with coverage...",
      prepare = remove_blank_line_entries,
      load = function(place)
        coverage.load_lcov(report, place)
      end,
    }
  end

  return nil, "Coverage is not configured for " .. filetype
end

local function run()
  local cache_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "coverage")
  vim.fn.mkdir(cache_dir, "p")
  local runner, error_message = runner_for(vim.bo.filetype, cache_dir)
  if not runner then
    disable()
    notify(error_message, vim.log.levels.ERROR)
    return
  end

  running = true
  notify(runner.message)

  if runner.clean then
    runner.clean()
  end

  local commands = runner.commands or { runner.command }
  local outputs = {}
  local function finish(result)
    vim.schedule(function()
      running = false
      if not enabled then
        return
      end
      if result.code ~= 0 then
        local output = result.stderr ~= "" and result.stderr or result.stdout
        output = vim.trim(output or "")
        disable()
        notify("Coverage run failed:\n" .. output:sub(-4000), vim.log.levels.ERROR)
        return
      end

      local prepared, prepare_error = pcall(runner.prepare, runner.report, runner.root)
      if not prepared then
        disable()
        notify("Could not prepare coverage report:\n" .. tostring(prepare_error), vim.log.levels.ERROR)
        return
      end
      runner.load(true)
      current = true
      current_report = runner.report
      current_filetypes = runner.filetypes
      current_loader = runner.load
      refresh_statusline()
      vim.cmd.redraw()
      notify("Coverage results displayed")
    end)
  end

  if runner.execute then
    runner.execute(finish)
    return
  end

  local function run_command(index)
    vim.system(commands[index], {
      cwd = runner.root,
      text = true,
      env = runner.env,
    }, function(result)
      table.insert(outputs, result.stdout or "")
      table.insert(outputs, result.stderr or "")
      if result.code ~= 0 or index == #commands then
        result.stdout = table.concat(outputs, "\n")
        result.stderr = ""
        finish(result)
      else
        run_command(index + 1)
      end
    end)
  end

  run_command(1)
end

function M.toggle()
  if not enabled then
    enabled = true
    -- a run that was turned off midway is still going, so wait for its result
    if not running then
      run()
    end
    refresh_statusline()
    return
  end

  disable()
  if running then
    notify("Coverage results will be discarded")
  end
end

-- text for the statusline; empty while coverage mode is off
function M.status()
  if not enabled then
    return ""
  end
  return running and "\u{f132} COVERAGE (running)" or "\u{f132} COVERAGE"
end

function M.summary()
  if not current then
    notify("Turn on coverage with <leader>rc first")
    return
  end
  coverage.summary()
end

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
  group = vim.api.nvim_create_augroup("clear_stale_coverage", { clear = true }),
  pattern = {
    "*.c",
    "*.cc",
    "*.cpp",
    "*.cxx",
    "*.h",
    "*.hh",
    "*.hpp",
    "*.hxx",
    "*.lua",
    "*.py",
    "*.go",
    "*.rs",
    "*.java",
    "*.js",
    "*.jsx",
    "*.ts",
    "*.tsx",
  },
  callback = function()
    if not current then
      return
    end

    disable()
    notify("Turned off coverage because the code changed")
  end,
})

vim.api.nvim_create_autocmd("BufEnter", {
  group = vim.api.nvim_create_augroup("reload_coverage_for_opened_buffers", { clear = true }),
  callback = function()
    if current and current_report and current_loader and vim.tbl_contains(current_filetypes or {}, vim.bo.filetype) then
      current_loader(true)
    end
  end,
})

return M
