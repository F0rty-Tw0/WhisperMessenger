local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Reads the searchable text of one settings row and matches it against query terms.
local RowText = {}

local function isSecret(value)
  local issecretvalue = _G.issecretvalue

  return type(issecretvalue) == "function" and issecretvalue(value) and true or false
end

local function addText(parts, text)
  if type(text) ~= "string" or isSecret(text) or text == "" then
    return
  end
  parts[#parts + 1] = text
end

local function isHidden(node)
  return type(node.IsShown) == "function" and node:IsShown() == false
end

local collectNode

local function collectShown(parts, seen, nodes)
  for _, node in ipairs(nodes) do
    if type(node) == "table" and not isHidden(node) then
      collectNode(parts, seen, node)
    end
  end
end

collectNode = function(parts, seen, node)
  if seen[node] then
    return
  end
  seen[node] = true
  if type(node.GetObjectType) == "function" and node:GetObjectType() == "FontString" and type(node.GetText) == "function" then
    addText(parts, node:GetText())
  end
  addText(parts, node._wmSearchText)
  addText(parts, node._tooltipTitle)
  addText(parts, node._tooltipText)
  if type(node._wmSearchLabel) == "table" then
    collectNode(parts, seen, node._wmSearchLabel)
  end
  if type(node.GetRegions) == "function" then
    collectShown(parts, seen, { node:GetRegions() })
  end
  if type(node.GetChildren) == "function" then
    collectShown(parts, seen, { node:GetChildren() })
  end
end

-- Lowercased search words of a query, or nil when it has none.
function RowText.Terms(query)
  if type(query) ~= "string" then
    return nil
  end
  local terms = {}
  for term in string.gmatch(string.lower(query), "%S+") do
    terms[#terms + 1] = term
  end
  if #terms == 0 then
    return nil
  end

  return terms
end

-- Lowercased text of a row: its labels, search text and tooltips, shown descendants only.
function RowText.Collect(row)
  local parts = {}
  if type(row) == "table" then
    collectNode(parts, {}, row)
  end

  return string.lower(table.concat(parts, " "))
end

function RowText.Matches(text, terms)
  for _, term in ipairs(terms) do
    if not string.find(text, term, 1, true) then
      return false
    end
  end

  return true
end

ns.SettingsSearchRowText = RowText
return RowText
