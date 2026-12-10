-- The settings window opens at its saved spot, else beside the messenger
-- (left edge = messenger right + 12, tops aligned), and Reset window position
-- re-places it beside the messenger.

local FakeUI = require("tests.helpers.fake_ui")
local GrowRig = require("tests.helpers.grow_rig")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")

local moved

local function build(overrides)
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1280, 720)
  moved = {}
  local options = {
    state = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 400, height = 500 },
    onSettingsWindowMoved = function(nextState)
      moved[#moved + 1] = nextState
    end,
  }
  for key, value in pairs(overrides) do
    options[key] = value
  end
  local window = MessengerWindow.Create(factory, options)
  _G.UIParent = savedUIParent
  return window
end

local function click(b)
  b:GetScript("OnClick")(b)
end

return function()
  local function test_first_open_places_settings_right_of_the_messenger()
    local window = build({ settingsWindowState = nil })
    GrowRig.rect(window.frame, 100, 120, 500, 620)
    window.frame:Show()
    click(window.optionsButton)
    local p, _, rp, x, y = window.settingsWindow.frame:GetPoint(1)
    assert(p == "TOPLEFT" and rp == "BOTTOMLEFT", "TOPLEFT to UIParent BOTTOMLEFT, got " .. tostring(p) .. "/" .. tostring(rp))
    assert(x == 512 and y == 620, "beside, gap 12, tops aligned, got " .. tostring(x) .. "," .. tostring(y))
    assert(#moved == 0, "opening never saves a spot")
  end

  local function test_saved_spot_wins_over_placement()
    local window = build({ settingsWindowState = { anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 } })
    window.frame:Show()
    click(window.optionsButton)
    local p, _, rp, x, y = window.settingsWindow.frame:GetPoint()
    assert(p == "TOPLEFT" and rp == "BOTTOMLEFT" and x == 40 and y == 700, "opens at the saved spot")
  end

  local function test_reset_with_settings_open_re_places_them_beside()
    local window = build({
      settingsWindowState = { anchorPoint = "TOPLEFT", relativePoint = "BOTTOMLEFT", x = 40, y = 700 },
      onResetWindowPosition = function()
        return nil
      end,
    })
    GrowRig.rect(window.frame, 100, 120, 500, 620) -- fixed edges: the stub ignores the reset's move
    window.frame:Show()
    click(window.optionsButton)
    click(window.resetWindowButton)
    local p, _, rp, x, y = window.settingsWindow.frame:GetPoint(1)
    assert(p == "TOPLEFT" and rp == "BOTTOMLEFT" and x == 512 and y == 620, "re-placed beside after reset, got " .. tostring(x) .. "," .. tostring(y))
  end

  local function test_dragging_settings_saves_their_spot()
    local window = build({ settingsWindowState = nil })
    window.frame:Show()
    click(window.optionsButton)
    local frame = window.settingsWindow.frame
    frame:GetScript("OnDragStart")(frame)
    frame:GetScript("OnDragStop")(frame)
    assert(#moved == 1 and moved[1].anchorPoint ~= nil, "a drag saves the settings spot, saved " .. #moved)
  end

  test_first_open_places_settings_right_of_the_messenger()
  test_saved_spot_wins_over_placement()
  test_reset_with_settings_open_re_places_them_beside()
  test_dragging_settings_saves_their_spot()
end
