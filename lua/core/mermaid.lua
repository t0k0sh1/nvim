local M = {}

-- Mermaid's defaults, in CSS pixels.
local ACTOR_WIDTH = 150
local ACTOR_MARGIN = 50
local DIAGRAM_MARGIN = 50
local TEXT_PADDING = 10
-- Text is 16px, so a column of 8px shows it at about the editor's font size.
local COLUMN_WIDTH = 8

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
  local init = vim.json.encode({ sequence = { actorMargin = margin, useMaxWidth = false } })
  return ("%%%%{init: %s}%%%%\n%s"):format(init, content)
end

return M
