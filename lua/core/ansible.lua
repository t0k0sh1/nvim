local M = {}

local role_directories = { tasks = true, handlers = true, defaults = true, vars = true, meta = true }

local function in_ansible_directory(path)
  if path:match("/playbooks/") or path:match("/group_vars/") or path:match("/host_vars/") then
    return true
  end
  for directory in path:gmatch("/roles/[^/]+/([^/]+)/") do
    if role_directories[directory] then
      return true
    end
  end
  return false
end

local function is_playbook(bufnr)
  for _, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, 100, false)) do
    if line:match("^%s*%-?%s*hosts:") or line:match("^%s*%-?%s*[%w_.]*import_playbook:") then
      return true
    end
  end
  return false
end

function M.filetype(path, bufnr)
  if in_ansible_directory(path) then
    return "yaml.ansible"
  end
  if vim.fs.root(path, { "ansible.cfg", ".ansible-lint" }) and bufnr and is_playbook(bufnr) then
    return "yaml.ansible"
  end
end

return M
