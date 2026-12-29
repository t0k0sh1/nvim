local M = {}

-- Mermaid's defaults, in CSS pixels.
local ACTOR_WIDTH = 150
local ACTOR_MARGIN = 50
local DIAGRAM_MARGIN = 50
local TEXT_PADDING = 10
-- Text is 16px, so a column of 8px shows it at about the editor's font size.
local COLUMN_WIDTH = 8

local function with_config(content, config)
  return ("%%%%{init: %s}%%%%\n%s"):format(vim.json.encode(config), content)
end

local function text_width(text)
  local width = 0
  for _, line in ipairs(vim.split(text, "<[bB][rR]%s*/?>")) do
    width = math.max(width, vim.fn.strdisplaywidth(vim.trim(line)) * COLUMN_WIDTH)
  end
  return width
end

-- Collect the actors in order of appearance, the widest message between each
-- pair of actors, and the number of rows that take up height.
local function parse(content)
  local actors, index, messages, rows = {}, {}, {}, 0

  local function add(name, label)
    if not index[name] then
      actors[#actors + 1] = { width = ACTOR_WIDTH }
      index[name] = #actors
    end
    if label then
      actors[index[name]].width = math.max(ACTOR_WIDTH, text_width(label) + 2 * TEXT_PADDING)
    end
    return index[name]
  end

  for _, line in ipairs(vim.split(content, "\n")) do
    line = vim.trim(line)
    local declared = line:gsub("^create%s+", "")
    local name = declared:match("^participant%s+(.+)$") or declared:match("^actor%s+(.+)$")
    if name then
      local id, label = name:match("^(.-)%s+as%s+(.+)$")
      add(id or name, label or name)
    elseif not line:find("^%%%%") then
      local from, to, text = line:match("^(.-)%s*<?<?%-%-?[>x)]>?%s*[+-]?%s*([^:]-)%s*:(.*)$")
      if from and from ~= "" and to ~= "" then
        local a, b = add(from, not index[from] and from or nil), add(to, not index[to] and to or nil)
        local key = math.min(a, b) .. ":" .. math.max(a, b)
        messages[key] = math.max(messages[key] or 0, text_width(text) + 2 * TEXT_PADDING)
        rows = rows + 1
      elseif line:lower():find("^note%s") or line:find("^%l+%s") and not line:find("^sequenceDiagram") then
        rows = rows + 1
      end
    end
  end
  return actors, messages, rows
end

---Space out the actors of a sequence diagram so that it fills the given area.
---Returns nil when the diagram is of another kind or cannot be widened.
---@param content string
---@param columns integer text columns available
---@param height number height available, in CSS pixels
---@return string?
function M.widen_sequence(content, columns, height)
  -- Front matter has to stay first, and explicit spacing is the author's choice.
  if content:find("^%s*%-%-%-") or content:find("actorMargin", 1, true) then
    return
  end
  if not ("\n" .. content):find("\n%s*sequenceDiagram") then
    return
  end
  local actors, messages, rows = parse(content)
  if #actors < 2 then
    return
  end

  -- A diagram taller than the area is scaled down, so it needs extra width.
  local estimated_height = 170 + 45 * rows
  local target = columns * COLUMN_WIDTH * math.max(1, estimated_height / height)

  local used = 2 * DIAGRAM_MARGIN
  for i, actor in ipairs(actors) do
    used = used + actor.width
    local following = actors[i + 1]
    if following then
      -- Mermaid adds room for messages wider than the distance between centers.
      local message = messages[i .. ":" .. (i + 1)] or 0
      used = used + math.max(0, message - (actor.width + following.width) / 2)
    end
  end
  local margin = math.max(ACTOR_MARGIN, math.floor((target - used) / (#actors - 1)))
  return with_config(content, { sequence = { actorMargin = margin, useMaxWidth = false } })
end

-- Mermaid 12 lays flowcharts out with ELK by default, which ignores the spacing
-- options, so use Dagre for the ones to widen.
local function flowchart_config(option, spacing)
  return { layout = "dagre", flowchart = { [option] = spacing, useMaxWidth = false } }
end

-- Flowchart layouts are hard to predict from the source, so render each one at
-- a few spacings and interpolate. The largest covers wide windows.
local SPACINGS = { 50, 150, 400, 1200 }
local measurements = {} ---@type table<string, {width: number, height: number}[]|false>
local queue = {} ---@type {key: string, content: string, option: string, buf: integer, args: string[], on_done: fun()}[]
local running = false

local function measurement_path(key)
  return vim.fs.joinpath(vim.fn.stdpath("cache"), "mermaid-flowcharts", key .. ".json")
end

local function load_measurement(key)
  if measurements[key] == nil then
    local ok, lines = pcall(vim.fn.readfile, measurement_path(key))
    local decoded, sizes = pcall(vim.json.decode, ok and table.concat(lines, "\n") or "")
    if decoded and type(sizes) == "table" and #sizes == #SPACINGS then
      measurements[key] = sizes
    end
  end
  return measurements[key]
end

local function read_sizes(dir)
  local sizes = {}
  for i = 1, #SPACINGS do
    local ok, lines = pcall(vim.fn.readfile, vim.fs.joinpath(dir, ("out-%d.svg"):format(i)))
    local width, height = (ok and table.concat(lines, "\n") or ""):match('viewBox="%S+ %S+ ([%d.]+) ([%d.]+)"')
    if not width then
      return
    end
    sizes[i] = { width = tonumber(width), height = tonumber(height) }
  end
  return sizes
end

local function run_queue()
  if running then
    return
  end
  local job = table.remove(queue, 1)
  if not job then
    return
  end
  -- Skip diagrams that were edited again while they waited.
  local current = vim.api.nvim_buf_is_valid(job.buf)
    and table.concat(vim.api.nvim_buf_get_lines(job.buf, 0, -1, false), "\n"):find(vim.trim(job.content), 1, true)
  if not current then
    measurements[job.key] = nil
    return run_queue()
  end

  running = true
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  local source = {}
  for _, spacing in ipairs(SPACINGS) do
    local variant = with_config(job.content, flowchart_config(job.option, spacing))
    source[#source + 1] = "```mermaid\n" .. variant .. "\n```\n"
  end
  -- Given Markdown, mmdc renders every diagram in one browser session.
  local input = vim.fs.joinpath(dir, "in.md")
  vim.fn.writefile(vim.split(table.concat(source, "\n"), "\n"), input)

  local command = { "mmdc", "-i", input, "-o", vim.fs.joinpath(dir, "out.svg") }
  local function finish(ok)
    running = false
    local sizes = ok and read_sizes(dir)
    vim.fn.delete(dir, "rf")
    measurements[job.key] = sizes or false
    if sizes then
      vim.fn.mkdir(vim.fs.dirname(measurement_path(job.key)), "p")
      vim.fn.writefile({ vim.json.encode(sizes) }, measurement_path(job.key))
      job.on_done()
    end
    run_queue()
  end
  local started = pcall(vim.system, vim.list_extend(command, job.args), { timeout = 30000 }, function(result)
    vim.schedule(function()
      finish(result.code == 0)
    end)
  end)
  if not started then
    finish(false)
  end
end

---Space out the nodes of a flowchart so that it fills the given area. The first
---call for a diagram returns nil and measures it in the background.
---@param content string
---@param columns integer text columns available
---@param height number height available, in CSS pixels
---@param opts {buf: integer, args: string[], on_done: fun()} on_done runs once the diagram is measured
---@return string?
function M.widen_flowchart(content, columns, height, opts)
  -- Front matter has to stay first, and explicit settings are the author's choice.
  if content:find("^%s*%-%-%-") or content:find("%f[%w]layout%f[%W]%s*[\"']?%s*:") then
    return
  end
  if content:find("nodeSpacing", 1, true) or content:find("rankSpacing", 1, true) then
    return
  end
  local direction
  for _, line in ipairs(vim.split(content, "\n")) do
    line = vim.trim(line)
    if line ~= "" and not line:find("^%%%%") then
      local kind, rest = line:match("^([%w-]+)%s*(%a*)")
      if kind ~= "graph" and kind ~= "flowchart" then
        return
      end
      direction = rest
      break
    end
  end
  if not direction then
    return
  end

  -- Ranks run sideways in LR and RL charts, and siblings do in the others.
  local option = (direction == "LR" or direction == "RL") and "rankSpacing" or "nodeSpacing"
  local key = vim.fn.sha256(content)
  local sizes = load_measurement(key)
  if sizes == nil then
    measurements[key] = false
    queue[#queue + 1] =
      { key = key, content = content, option = option, buf = opts.buf, args = opts.args, on_done = opts.on_done }
    run_queue()
    return
  elseif not sizes or sizes[#sizes].width - sizes[1].width < 1 then
    -- Not measured, or a single column that spacing cannot widen.
    return
  end

  -- A diagram taller than the area is scaled down, so it needs extra width.
  local target = columns * COLUMN_WIDTH * math.max(1, sizes[1].height / height)
  local spacing = SPACINGS[1]
  for i = 2, #sizes do
    local low, high = sizes[i - 1], sizes[i]
    if target > low.width and high.width > low.width then
      local ratio = math.min(1, (target - low.width) / (high.width - low.width))
      spacing = SPACINGS[i - 1] + ratio * (SPACINGS[i] - SPACINGS[i - 1])
    end
  end
  return with_config(content, flowchart_config(option, math.floor(spacing)))
end

return M
