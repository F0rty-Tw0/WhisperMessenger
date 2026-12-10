local FakeUI = require("tests.helpers.fake_ui")
local SettingsWindowHelper = require("tests.helpers.settings_window")
local Theme = require("WhisperMessenger.UI.Theme")
local PanelWiring = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.PanelWiring")

local function noop() end

return function()
  local factory = FakeUI.NewFactory()
  local frame = factory.CreateFrame("Frame", "Window", nil)
  frame:Show()
  local win = SettingsWindowHelper.New(factory, frame)
  local layout = {
    settingsWindow = win,
    optionsPanel = factory.CreateFrame("Frame", nil, frame),
    contactsPane = factory.CreateFrame("Frame", nil, frame),
    contentPane = factory.CreateFrame("Frame", nil, frame),
  }
  local activeLog = {}
  local uncovered = 0
  local chrome = {
    setBackVisible = noop,
    setOptionsActive = function(v)
      activeLog[#activeLog + 1] = v
    end,
  }
  local w = PanelWiring.Create({
    factory = factory,
    frame = frame,
    layout = layout,
    chrome = chrome,
    theme = Theme,
    getContactsRail = function()
      return nil
    end,
    onConversationUncovered = function()
      uncovered = uncovered + 1
    end,
  })
  local vis = w.windowVisibility
  w.hookWindowHide()
  vis.setOptionsVisible(false)
  activeLog = {}
  uncovered = 0

  -- test_a_real_messenger_hide_closes_settings (toggle key, close-all, combat hide: frame:Hide())
  vis.setOptionsVisible(true)
  frame:Hide()
  assert(not win.isShown(), "settings close with the messenger")
  assert(not layout.optionsPanel:IsShown(), "pane mirror follows")
  assert(uncovered == 0, "a closing window is not an uncover")

  -- test_a_parent_only_hide_leaves_settings_open (Alt+Z, Review Focus 2)
  frame:Show()
  vis.setOptionsVisible(true)
  for _, hook in ipairs(frame._hookScripts.OnHide) do
    hook(frame)
  end -- frame itself still shown
  assert(win.isShown(), "Alt+Z hides UIParent, not the frame: no extra hide")

  -- test_close_window_reports_the_settings_hide_once
  frame:Show()
  vis.setOptionsVisible(true)
  activeLog = {}
  vis.closeWindow() -- no onClose given: hides the frame itself, firing the hook
  assert(#activeLog == 1 and activeLog[1] == false, "one setOptionsActive(false), got " .. #activeLog)
end
