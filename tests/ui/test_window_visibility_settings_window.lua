local FakeUI = require("tests.helpers.fake_ui")
local SettingsWindowHelper = require("tests.helpers.settings_window")
local WindowVisibility = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.WindowVisibility")
local Buttons = require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Buttons")

local function click(button)
  button:GetScript("OnClick")(button)
end

-- record(entry) gets "options:<bool>" and "uncovered". Runs the startup
-- setOptionsVisible(false) once before returning.
local function build(record)
  local factory = FakeUI.NewFactory()
  local frame = factory.CreateFrame("Frame", "Window", nil)
  local env = {
    frame = frame,
    gear = factory.CreateFrame("Button", nil, frame),
    optionsPanel = factory.CreateFrame("Frame", nil, frame),
    contactsPane = factory.CreateFrame("Frame", nil, frame),
    contentPane = factory.CreateFrame("Frame", nil, frame),
    win = SettingsWindowHelper.New(factory, frame),
  }
  env.contactsPane:Show()
  env.contentPane:Show()
  env.v = WindowVisibility.Create({
    settingsWindow = env.win,
    optionsPanel = env.optionsPanel,
    contactsPane = env.contactsPane,
    contentPane = env.contentPane,
    frame = frame,
    panelHost = {
      show = function()
        return true
      end,
      hide = function() end,
    },
    onOptionsVisibilityChanged = function(visible)
      record("options:" .. tostring(visible))
    end,
    onConversationUncovered = function()
      record("uncovered")
    end,
  })
  Buttons.WireButtons({ optionsButton = env.gear, optionsPanel = env.optionsPanel }, {
    setOptionsVisible = env.v.setOptionsVisible,
    isShown = function(f)
      return f:IsShown()
    end,
  })
  env.v.setOptionsVisible(false)
  return env
end

return function()
  -- test_gear_click_shows_then_hides_settings (Review Focus 1)
  do
    local log = {}
    local env = build(function(entry)
      log[#log + 1] = entry
    end)
    log = {}
    local win, gear, optionsPanel = env.win, env.gear, env.optionsPanel
    click(gear)
    assert(win.isShown() and optionsPanel:IsShown(), "gear shows settings; pane mirrors")
    click(gear)
    assert(not win.isShown() and not optionsPanel:IsShown(), "second gear click hides settings")
    assert(
      table.concat(log, ",") == "options:true,options:false,uncovered",
      "one report per change; a non-quiet hide while covered uncovers, got " .. table.concat(log, ",")
    )
  end

  -- test_esc_hiding_the_frame_directly_reports_and_mirrors
  do
    local log = {}
    local env = build(function(entry)
      log[#log + 1] = entry
    end)
    log = {}
    local v, win, optionsPanel = env.v, env.win, env.optionsPanel
    v.setOptionsVisible(true)
    log = {}
    win.frame:Hide()
    assert(not optionsPanel:IsShown(), "pane follows the frame")
    assert(table.concat(log, ",") == "options:false,uncovered", "frame OnHide is the reporter, got " .. table.concat(log, ","))
  end

  -- test_setOptionsVisible_true_reports_once
  do
    local log = {}
    local env = build(function(entry)
      log[#log + 1] = entry
    end)
    log = {}
    local v = env.v
    log = {}
    v.setOptionsVisible(true)
    assert(#log == 1 and log[1] == "options:true", "no double report")
  end

  -- test_quiet_hide_reports_no_uncover
  do
    local log = {}
    local env = build(function(entry)
      log[#log + 1] = entry
    end)
    log = {}
    local v = env.v
    v.setOptionsVisible(true)
    log = {}
    v.setOptionsVisible(false, true)
    assert(table.concat(log, ",") == "options:false", "quiet: no uncover")
  end

  -- test_panel_open_hides_settings_without_an_uncover (Phase 2 behavior; Task 3.2 flips it)
  do
    local log = {}
    local env = build(function(entry)
      log[#log + 1] = entry
    end)
    log = {}
    local v, win, optionsPanel, contactsPane = env.v, env.win, env.optionsPanel, env.contactsPane
    v.setOptionsVisible(true)
    log = {}
    v.setPanelVisible("ca")
    assert(not win.isShown() and not optionsPanel:IsShown(), "panel replaces settings")
    assert(not contactsPane:IsShown(), "panes stay covered by the panel")
    for _, entry in ipairs(log) do
      assert(entry ~= "uncovered", "no uncover on a switch")
    end
  end
end
