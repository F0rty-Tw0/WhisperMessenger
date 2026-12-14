local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local DisabledState = ns.UIHelpersDisabledState or require("WhisperMessenger.UI.Helpers.DisabledState")

-- Greys the settings tabs whose page has no search match, and picks the page a search jumps to.
local TabGrey = {}

-- Index of the active tab, nil when none is.
function TabGrey.ActiveIndex(tabs)
  for index, tab in ipairs(tabs) do
    if tab._wmIsActiveTab == true then
      return index
    end
  end

  return nil
end

-- Index of the active tab, 1 when none is.
function TabGrey.CurrentIndex(tabs)
  return TabGrey.ActiveIndex(tabs) or 1
end

-- The current page when it has a match and isn't skipIndex, else the first page with one, else the current page.
function TabGrey.PickTarget(counts, current, skipIndex)
  local currentCount = counts[current] or 0
  if current ~= skipIndex and currentCount > 0 then
    return current
  end
  for index, count in ipairs(counts) do
    if count > 0 then
      return index
    end
  end

  return current
end

function TabGrey.New(tabs)
  local saved = {}
  local grey = {}

  -- Greys the tab when count is 0, brings its alpha back when count is above 0.
  function grey.mark(index, count)
    local tab = tabs[index]
    if tab == nil then
      return
    end
    if count > 0 then
      if saved[tab] ~= nil then
        tab:SetAlpha(saved[tab])
        saved[tab] = nil
      end
    elseif saved[tab] == nil then
      saved[tab] = tab:GetAlpha()
      tab:SetAlpha(DisabledState.ALPHA)
    end
  end

  function grey.apply(counts)
    for index in ipairs(tabs) do
      grey.mark(index, counts[index] or 0)
    end
  end

  function grey.restore()
    for tab, alpha in pairs(saved) do
      tab:SetAlpha(alpha)
      saved[tab] = nil
    end
  end

  return grey
end

ns.SettingsSearchTabGrey = TabGrey
return TabGrey
