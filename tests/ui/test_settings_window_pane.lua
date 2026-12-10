local FakeUI = require("tests.helpers.fake_ui")
local RetailHud = require("tests.helpers.retail_hud")
local Theme = require("WhisperMessenger.UI.Theme")
local LayoutBuilder = require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder")
local WindowShell = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowShell")
local L = Theme.LAYOUT

local function build()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(1920, 1080)
  return WindowShell.Build(factory, { parent = parent })
end

local function assertPinned(inset, pane, label)
  assert(inset ~= nil, label .. ": inset exists")
  local tl, br = inset.points[1], inset.points[2]
  assert(tl[1] == "TOPLEFT" and tl[2] == pane and tl[3] == "TOPLEFT", label .. ": TOPLEFT pinned to the pane")
  assert(br[1] == "BOTTOMRIGHT" and br[2] == pane and br[3] == "BOTTOMRIGHT", label .. ": BOTTOMRIGHT pinned to the pane")
end

return function()
  -- test_shell_builds_the_options_pane_inside_the_settings_window
  do
    local shell = build()
    local win = shell.layout.settingsWindow
    assert(win ~= nil, "layout carries the settings window")
    assert(shell.layout.optionsPanel.parent == win.contentArea, "options pane parents to the settings content area")
    assert(win.frame ~= shell.frame, "settings is its own frame")
  end

  -- test_options_pane_takes_the_settings_window_fixed_size (modern look)
  do
    local layout = build().layout
    local expectedContent = (L.SETTINGS_WINDOW_WIDTH - 20) - L.SETTINGS_NAV_WIDTH - Theme.DIVIDER_THICKNESS
    assert(layout.optionsMenu.width == L.SETTINGS_NAV_WIDTH, "nav at the fixed width, got " .. tostring(layout.optionsMenu.width))
    assert(layout.optionsContentPane.width == expectedContent, "page at the fixed width, got " .. tostring(layout.optionsContentPane.width))
  end

  -- test_messenger_relayout_leaves_the_options_pane_alone
  do
    local layout = build().layout
    local menuW, menuH = layout.optionsMenu.width, layout.optionsMenu.height
    local pageW, pageH = layout.optionsContentPane.width, layout.optionsContentPane.height
    LayoutBuilder.Relayout(layout, 700, 400)
    assert(layout.optionsMenu.width == menuW and layout.optionsMenu.height == menuH, "nav size unchanged by a messenger resize")
    assert(layout.optionsContentPane.width == pageW and layout.optionsContentPane.height == pageH, "page size unchanged by a messenger resize")
  end

  -- test_retail_chrome_insets_pane_under_title (spec Am. 19; assertPinned as tests/ui/test_layout_builder_retail_chrome.lua:15-19)
  RetailHud.With(function()
    local shell = build()
    local settingsFrame = shell.layout.settingsWindow.frame
    assertPinned(settingsFrame.contactsInset, shell.layout.optionsMenu, "settings nav inset")
    assertPinned(settingsFrame.conversationInset, shell.layout.optionsContentPane, "settings page inset")
  end)
end
