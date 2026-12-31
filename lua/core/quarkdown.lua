local M = {}

local previews = {}

local function free_port()
  local socket = assert(vim.uv.new_tcp())
  assert(socket:bind("127.0.0.1", 0))
  local port = assert(socket:getsockname()).port
  socket:close()
  return port
end

local function stop(bufnr)
  local process = previews[bufnr]
  previews[bufnr] = nil
  if process then
    process:kill("sigterm")
  end
end

local function start(bufnr)
  if vim.fn.executable("quarkdown") ~= 1 then
    vim.notify("Quarkdown preview needs the quarkdown command", vim.log.levels.ERROR)
    return
  end
  if vim.api.nvim_buf_get_name(bufnr) == "" then
    vim.notify("Save the file before starting the Quarkdown preview", vim.log.levels.WARN)
    return
  end
  vim.cmd("silent update")

  local process
  process = vim.system({
    "quarkdown",
    "compile",
    vim.api.nvim_buf_get_name(bufnr),
    "--preview",
    "--watch",
    "--server-port",
    tostring(free_port()),
    "--out",
    vim.fn.tempname(),
  }, { text = true }, function(result)
    vim.schedule(function()
      if previews[bufnr] ~= process then
        return
      end
      previews[bufnr] = nil
      local output = (result.stdout .. result.stderr):gsub("\27%[[%d;]*m", "")
      vim.notify(
        ("Quarkdown preview stopped unexpectedly (exit code %d, signal %d):\n%s"):format(
          result.code,
          result.signal,
          output
        ),
        vim.log.levels.ERROR
      )
    end)
  end)
  previews[bufnr] = process
  vim.notify("Starting Quarkdown preview")
end

function M.toggle_preview()
  local bufnr = vim.api.nvim_get_current_buf()
  if previews[bufnr] then
    stop(bufnr)
    vim.notify("Stopped Quarkdown preview")
  else
    start(bufnr)
  end
end

local group = vim.api.nvim_create_augroup("QuarkdownPreview", { clear = true })

vim.api.nvim_create_autocmd({ "BufDelete", "BufWipeout" }, {
  group = group,
  callback = function(args)
    stop(args.buf)
  end,
})

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = function()
    for bufnr in pairs(previews) do
      stop(bufnr)
    end
  end,
})

return M
