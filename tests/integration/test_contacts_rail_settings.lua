local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")
local ContactsList = require("WhisperMessenger.UI.ContactsList")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local FakeUI = require("tests.helpers.fake_ui")
local RetailHud = require("tests.helpers.retail_hud")

local RAIL = Theme.LAYOUT.CONTACTS_RAIL_WIDTH

-- Settings open in their own window and leave the contacts rail alone in every look

local function build(hudStyle)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1920, 1080)
  local saved = {}
  local window = MessengerWindow.Create(factory, {
    contacts = ContactsList.BuildItems({
      ["me::WOW::jaina"] = { displayName = "Jaina", channel = "WOW", lastActivityAt = 1 },
    }),
    state = { width = 900, height = 560, contactsWidth = 280, contactsCollapsed = true },
    settingsConfig = { showGroupChats = true },
    onPositionChanged = function(nextState)
      saved.state = nextState
    end,
  })
  rawset(window.frame, "GetEffectiveScale", function()
    return 1
  end)
  rawset(window.frame, "GetLeft", function()
    return 0
  end)
  _G.UIParent = savedUIParent
  return window, saved
end

local function openSettings(window)
  window.optionsButton.scripts.OnClick(window.optionsButton)
end

local function closeSettings(window)
  window.setOptionsVisible(false)
end

local function checkSkin(label, window, saved)
  -- test_settings_leave_the_rail_alone
  openSettings(window)
  assert(window.optionsPanel:IsShown(), label .. ": settings open")
  assert(window.contactsPane.width == RAIL, label .. ": still the rail, got " .. tostring(window.contactsPane.width))
  assert(window.contacts.rows[1]._wmCompact == true, label .. ": rows icon-only")

  -- test_divider_drag_with_settings_open_un_snaps
  local cursorX = RAIL
  rawset(_G, "GetCursorPosition", function()
    return cursorX, 0
  end)
  local handle = window.contactsResizeHandle
  handle.scripts.OnMouseDown(handle, "LeftButton")
  for _, x in ipairs({ 80, 140, 220 }) do
    cursorX = x
    window.frame.scripts.OnUpdate(window.frame, 0)
  end
  handle.scripts.OnMouseUp(handle, "LeftButton")
  assert(window.contactsPane.width == 220, label .. ": the drag un-snaps, got " .. tostring(window.contactsPane.width))
  assert(saved.state and saved.state.contactsCollapsed == false, label .. ": expanded state saved on release")
  closeSettings(window)
end

return function()
  local savedCursor = _G.GetCursorPosition

  do
    local window, saved = build("off")
    checkSkin("modern", window, saved)
  end

  do
    local window, saved = build("classic")
    checkSkin("classic HUD", window, saved)
  end

  -- test_modern_hud_panel_border_follows_the_pane
  RetailHud.With(function()
    local window, saved = build("retail")
    local inset = window.frame.contactsInset
    assert(inset ~= nil and inset.points[2][2] == window.contactsPane, "Modern HUD: contacts panel border pinned to the pane")
    checkSkin("Modern HUD", window, saved)
  end)

  Hud.Configure("off")
  rawset(_G, "GetCursorPosition", savedCursor)
end
