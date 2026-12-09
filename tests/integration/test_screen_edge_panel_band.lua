local CompactWindow = require("tests.helpers.compact_window")
local EdgeSlideRig = require("tests.helpers.edge_slide_rig")

-- At a screen edge the tab strip sits inside the window in its own band; an
-- addon panel (Craft Alert) must end above it, like the chat panes do.

local function shownAt(edgeSide)
  local config = { showGroupChats = true, screenEdge = edgeSide }
  local case = CompactWindow.Build({ settingsConfig = config })
  case.config = config
  CompactWindow.Lay(case)
  case.frame = case.window.frame
  case.frame:Show()
  EdgeSlideRig.finish(case)
  return case
end

-- The last BOTTOMRIGHT y set on the panel's host frame (caught by onShow).
local function panelBottom(case)
  local y = nil
  for _, point in ipairs(case.host.points) do
    if point[1] == "BOTTOMRIGHT" then
      y = point[5]
    end
  end
  return y
end

local function register(case, key)
  assert(case.window.registerPanel(key, {
    title = "Craft Alert",
    compact = true,
    onShow = function(host)
      case.host = host
    end,
  }))
  case.window.showPanel(key)
  assert(case.host, "precondition: the panel opened")
end

return function()
  -- test_panel_ends_above_the_tab_band_at_the_edge
  do
    local docked = shownAt("left")
    local free = shownAt(nil)
    assert(docked.window.tabToggle.frame:IsShown(), "precondition: the strip shows")
    register(docked, "ca")
    register(free, "ca")
    local dockedY, freeY = panelBottom(docked), panelBottom(free)
    assert(dockedY > freeY, "panel bottom lifted above the band: docked " .. tostring(dockedY) .. ", free " .. tostring(freeY))
  end

  -- test_open_panel_follows_the_edge_on_and_off
  do
    local case = shownAt(nil)
    register(case, "ca")
    local freeY = panelBottom(case)
    case.config.screenEdge = "left"
    case.window.applyScreenEdge(nil)
    assert(panelBottom(case) > freeY, "lifted once at the edge, got " .. tostring(panelBottom(case)))
    case.config.screenEdge = "off"
    case.window.applyScreenEdge(nil)
    assert(panelBottom(case) == freeY, "back down off the edge, got " .. tostring(panelBottom(case)))
  end
end
