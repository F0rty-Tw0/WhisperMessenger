local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Lists the searchable rows of one settings page, top of the screen first when the layout is known.
local PageRows = {}

local function kindOf(node)
  if node._wmSearchKeep then
    return "keep"
  end
  if node._wmSearchSection then
    return "section"
  end

  return "row"
end

local function addShown(entries, nodes)
  for _, node in ipairs(nodes) do
    local hidden = type(node.IsShown) == "function" and node:IsShown() == false
    if not hidden and not node._wmSearchIgnore then
      entries[#entries + 1] = { frame = node, kind = kindOf(node) }
    end
  end
end

-- The frame's top edge, nil while it has no layout (or no frame).
function PageRows.TopOf(frame)
  if frame == nil or type(frame.GetTop) ~= "function" then
    return nil
  end
  local top = frame:GetTop()
  if type(top) ~= "number" then
    return nil
  end

  return top
end

-- Returns entries ({ frame, kind }) and whether they are sorted top-down.
function PageRows.List(rowParent)
  local entries = {}
  addShown(entries, { rowParent:GetChildren() })
  addShown(entries, { rowParent:GetRegions() })
  local tops, order = {}, {}
  for index, entry in ipairs(entries) do
    local top = PageRows.TopOf(entry.frame)
    if top == nil then
      return entries, false
    end
    tops[entry] = top
    order[entry] = index
  end

  local function byTop(a, b)
    if tops[a] ~= tops[b] then
      return tops[a] > tops[b]
    end

    return order[a] < order[b]
  end
  table.sort(entries, byTop)

  return entries, true
end

ns.SettingsSearchPageRows = PageRows
return PageRows
