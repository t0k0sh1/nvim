local M = {
  pin_icon = "\u{f08d}",
}

function M.is_pinned(buffer)
  return vim.b[buffer or 0].pinned == true
end

function M.toggle_pin()
  local buffer = vim.api.nvim_get_current_buf()
  if not vim.bo[buffer].buflisted then
    vim.notify("Only listed buffers can be pinned", vim.log.levels.WARN)
    return
  end
  vim.b[buffer].pinned = not M.is_pinned(buffer)
  require("lualine").refresh()
end

local function next_listed(buffer)
  local first
  for _, candidate in ipairs(vim.api.nvim_list_bufs()) do
    if candidate ~= buffer and vim.bo[candidate].buflisted then
      if candidate > buffer then
        return candidate
      end
      first = first or candidate
    end
  end
  return first
end

local function delete(buffer)
  local ok, error_message = pcall(vim.cmd.bdelete, { count = buffer, mods = { silent = true } })
  if not ok then
    vim.notify(tostring(error_message), vim.log.levels.WARN)
  end
end

-- close the current buffer while keeping every window that shows it
function M.close()
  local buffer = vim.api.nvim_get_current_buf()
  -- help, terminal, and other special buffers are closed together with their window
  if not vim.bo[buffer].buflisted or vim.bo[buffer].buftype ~= "" then
    delete(buffer)
    return
  end

  local unnamed = vim.api.nvim_buf_get_name(buffer) == ""
  if vim.bo[buffer].modified then
    local saved = not unnamed and pcall(vim.cmd, "silent update")
    if not saved or vim.bo[buffer].modified then
      vim.notify("Buffer has unsaved changes", vim.log.levels.WARN)
      return
    end
  end

  local replacement = next_listed(buffer)
  if not replacement then
    if unnamed then
      return
    end
    replacement = vim.api.nvim_create_buf(true, false)
  end
  for _, window in ipairs(vim.fn.win_findbuf(buffer)) do
    vim.api.nvim_win_set_buf(window, replacement)
  end
  delete(buffer)
end

-- keep the current, pinned, unsaved, and terminal buffers
function M.close_others()
  local current = vim.api.nvim_get_current_buf()
  local unsaved = 0
  for _, buffer in ipairs(vim.api.nvim_list_bufs()) do
    if
      vim.api.nvim_buf_is_valid(buffer)
      and buffer ~= current
      and vim.bo[buffer].buflisted
      and vim.bo[buffer].buftype ~= "terminal"
      and not M.is_pinned(buffer)
    then
      if vim.bo[buffer].modified then
        unsaved = unsaved + 1
      else
        vim.cmd.bdelete({ count = buffer, mods = { silent = true } })
      end
    end
  end
  if unsaved > 0 then
    vim.notify(("Kept %d unsaved buffer(s)"):format(unsaved), vim.log.levels.WARN)
  end
end

-- list open buffers in Telescope with a leading pin column
function M.pick()
  local opts = { bufnr_width = #tostring(vim.fn.bufnr("$")) }
  local make_entry = require("telescope.make_entry").gen_from_buffer(opts)
  local pin = M.pin_icon .. " "
  local blank = (" "):rep(vim.fn.strdisplaywidth(pin))

  opts.entry_maker = function(item)
    local entry = make_entry(item)
    local display = entry.display
    local prefix = M.is_pinned(item.bufnr) and pin or blank
    entry.display = function(...)
      local text, highlights = display(...)
      local shifted = {}
      for _, highlight in ipairs(highlights or {}) do
        local range, group = highlight[1], highlight[2]
        table.insert(shifted, { { range[1] + #prefix, range[2] + #prefix }, group })
      end
      return prefix .. text, shifted
    end
    return entry
  end

  require("telescope.builtin").buffers(opts)
end

return M
