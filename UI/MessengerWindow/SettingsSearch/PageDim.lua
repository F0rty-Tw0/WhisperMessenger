local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PageRows = ns.SettingsSearchPageRows or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageRows")
local RowText = ns.SettingsSearchRowText or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")

-- Dims the rows of a settings page that do not match a search, and puts their alpha back afterwards.
local PageDim = {}

local DIM_ALPHA = 0.35
-- The game stores alpha as a float, so 0.35 reads back as 0.3499...
local NEAR = 0.01

PageDim.DIM_ALPHA = DIM_ALPHA

local function near(frame)
  return math.abs(frame:GetAlpha() - DIM_ALPHA) < NEAR
end

-- Keyed by entry, so a later sort keeps each entry's match.
local function ownMatches(entries, terms)
  local own = {}
  for _, entry in ipairs(entries) do
    own[entry] = entry.kind ~= "keep" and RowText.Matches(RowText.Collect(entry.frame), terms)
  end

  return own
end

-- Ordered pages: a section lights its rows, a row lights its section.
local function judgeBySection(entries, own)
  local bright = {}
  local sectionOf = {}
  local rowLit = {}
  local section = nil
  for _, entry in ipairs(entries) do
    if entry.kind == "section" then
      section = entry
    elseif entry.kind == "row" then
      sectionOf[entry] = section
      if section and own[entry] then
        rowLit[section] = true
      end
    end
  end
  for _, entry in ipairs(entries) do
    if entry.kind == "section" then
      bright[entry] = own[entry] or rowLit[entry] == true
    elseif entry.kind == "row" then
      local owner = sectionOf[entry]
      bright[entry] = own[entry] or (owner ~= nil and own[owner])
    end
  end

  return bright
end

local function dimRegion(saved, frame)
  if not near(frame) then
    saved[frame] = frame:GetAlpha()
  end
  frame:SetAlpha(DIM_ALPHA)
end

local function brightenRegion(saved, frame)
  local alpha = saved[frame]
  if alpha == nil then
    return
  end
  if near(frame) then
    frame:SetAlpha(alpha)
  end
  saved[frame] = nil
end

local function eachRegion(saved, frame, fn)
  fn(saved, frame)
  if type(frame._wmSearchLabel) == "table" then
    fn(saved, frame._wmSearchLabel)
  end
end

function PageDim.New()
  local saved = {}
  local dim = {}

  -- scan: CountMatches' second result for this page and terms, so its rows
  -- aren't listed and read again; nil lists them now.
  function dim.apply(rowParent, terms, scan)
    local entries, own, ordered
    if scan then
      entries, own = scan.entries, scan.own
      ordered = PageRows.Sort(entries)
    else
      entries, ordered = PageRows.List(rowParent)
      own = ownMatches(entries, terms)
    end
    local bright = ordered and judgeBySection(entries, own) or own
    local result = { matches = 0, first = nil, ordered = ordered }
    for _, entry in ipairs(entries) do
      if entry.kind ~= "keep" then
        if bright[entry] then
          result.matches = result.matches + 1
          if ordered and result.first == nil then
            result.first = entry.frame
          end
          eachRegion(saved, entry.frame, brightenRegion)
        else
          eachRegion(saved, entry.frame, dimRegion)
        end
      end
    end

    return result
  end

  function dim.restore()
    for frame, alpha in pairs(saved) do
      if near(frame) then
        frame:SetAlpha(alpha)
      end
      saved[frame] = nil
    end
  end

  return dim
end

-- Number of non-keep entries whose own text matches, ignoring sections and
-- screen order, plus the scan dim.apply can reuse for the same terms.
function PageDim.CountMatches(rowParent, terms)
  local entries = PageRows.Entries(rowParent)
  local own = ownMatches(entries, terms)
  local count = 0
  for _, entry in ipairs(entries) do
    if own[entry] then
      count = count + 1
    end
  end

  return count, { entries = entries, own = own }
end

ns.SettingsSearchPageDim = PageDim
return PageDim
