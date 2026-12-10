local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local SettingsWindowHelper = require("tests.helpers.settings_window")
local SettingsWindowGamepad = require("WhisperMessenger.UI.MessengerWindow.SettingsWindow.SettingsWindowGamepad")
local GamepadSettings = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.GamepadSettings")
local DropdownSelector = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")
local PopupEscape = require("WhisperMessenger.UI.Shared.PopupEscape")
local Localization = require("WhisperMessenger.Locale.Localization")

-- Each call lands in nav.seen and, as "<tag>:<name>", in the shared log.
local function fakeNav(active, log, tag)
  ---@type table<string, any>
  local nav = { seen = {} }
  function nav.isActive()
    return active
  end
  for _, name in ipairs({
    "onShow",
    "onHide",
    "refresh",
    "setCloseHandler",
    "setScrollFrame",
    "ignore",
    "markFocusable",
    "setJumpTarget",
    "setOrder",
    "popupShown",
    "popupHidden",
    "setPopupCloseHandler",
  }) do
    nav[name] = function(...)
      table.insert(nav.seen, { name = name, args = { ... } })
      table.insert(log, tag .. ":" .. name)
    end
  end
  function nav.count(name)
    local n = 0
    for _, s in ipairs(nav.seen) do
      n = n + (s.name == name and 1 or 0)
    end
    return n
  end
  function nav.last(name)
    local found
    for _, s in ipairs(nav.seen) do
      if s.name == name then
        found = s.args
      end
    end
    return found
  end
  return nav
end

local function setup(opts)
  opts = opts or {}
  local factory = FakeUI.NewFactory()
  local messengerFrame = factory.CreateFrame("Frame", "WhisperMessengerWindow", nil)
  messengerFrame:Show()
  local win = SettingsWindowHelper.New(factory, messengerFrame)
  local area = win.contentArea
  local tabs = { factory.CreateFrame("Button", nil, area), factory.CreateFrame("Button", nil, area) }
  for _, tab in ipairs(tabs) do
    tab:Show()
  end
  local layout = {
    optionsPanel = factory.CreateFrame("Frame", nil, area),
    optionsScrollView = { scrollFrame = factory.CreateFrame("ScrollFrame", nil, area) },
    optionsMenuScrollView = { scrollFrame = factory.CreateFrame("ScrollFrame", nil, area) },
    settingsTabs = tabs,
  }
  local settingsPanels = { false }
  local log = {}
  local nav = fakeNav(opts.active ~= false, log, "settings")
  local messengerNav = fakeNav(true, log, "messenger")
  SettingsWindowGamepad.Attach(win, {
    layout = layout,
    settingsPanels = settingsPanels,
    messengerFrame = messengerFrame,
    messengerNav = messengerNav,
    nav = nav,
  })
  local handler = nav.last("setCloseHandler")
  -- Attach's own calls are not part of what a test watches.
  for i = #log, 1, -1 do
    log[i] = nil
  end
  return {
    factory = factory,
    messengerFrame = messengerFrame,
    win = win,
    layout = layout,
    settingsPanels = settingsPanels,
    nav = nav,
    messengerNav = messengerNav,
    log = log,
    close = handler and handler[1],
  }
end

local function openDropdown(t)
  local selector = DropdownSelector.Create(t.factory, t.win.contentArea, {
    labelText = "Notification Sound",
    optionsList = { { key = "a", label = "A" } },
    getOptions = function()
      return { { key = "a", label = "A" }, { key = "b", label = "B" } }
    end,
    initial = "a",
  })
  return selector, FindUI.dropdownMenu(selector.row)
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_settings_show_pauses_the_messenger_nav_then_registers_its_own
  do
    local t = setup()
    t.win.show()
    assert(table.concat(t.log, ",") == "messenger:onHide,settings:onShow,settings:setOrder,settings:refresh", "got " .. table.concat(t.log, ","))
  end

  -- test_settings_hide_resumes_the_messenger_nav
  do
    local t = setup()
    t.win.show()
    for i = #t.log, 1, -1 do
      t.log[i] = nil
    end -- the navs hold this table: clear, don't replace
    t.win.hide()
    assert(table.concat(t.log, ",") == "settings:onHide,messenger:onShow", "messenger takes the pad back")
  end

  -- test_settings_hidden_by_a_closing_messenger_leave_its_nav_paused
  do
    local t = setup()
    t.win.show()
    t.messengerFrame:Hide()
    t.win.hide()
    assert(t.messengerNav.count("onShow") == 0, "a hidden messenger is not re-registered")
  end

  -- test_right_stick_always_scrolls_the_settings_page
  do
    local t = setup()
    assert(t.nav.last("setScrollFrame")[1] == t.layout.optionsScrollView.scrollFrame, "page at attach")
    t.win.show()
    t.win.hide()
    assert(t.nav.last("setScrollFrame")[1] == t.layout.optionsScrollView.scrollFrame, "page after a show and hide")
    assert(t.messengerNav.count("setScrollFrame") == 0, "the messenger keeps the chat")
  end

  -- test_settings_tabs_chain_up_down_on_the_settings_nav
  do
    local t = setup()
    local order = t.nav.last("setOrder")
    assert(order[1] == "settingsTabs" and order[2] == t.layout.settingsTabs and order[3] == "UP" and order[4] == "DOWN", "tabs chained")
    assert(t.messengerNav.count("setOrder") == 0, "not on the messenger")
  end

  -- test_tabs_report_to_the_settings_nav
  do
    local t = setup()
    local before, mBefore = t.nav.count("refresh"), t.messengerNav.count("refresh")
    t.settingsPanels.onNavTargetsChanged()
    assert(t.nav.count("refresh") == before + 1 and t.messengerNav.count("refresh") == mBefore, "settings nav re-scans")
  end

  -- test_opening_a_settings_dropdown_rescans_the_settings_nav
  do
    local t = setup()
    local selector = openDropdown(t)
    local before = t.nav.count("refresh")
    selector.button:GetScript("OnClick")(selector.button)
    assert(t.nav.count("refresh") == before + 1, "the options built on open become D-pad stops")
    selector.button:GetScript("OnClick")(selector.button)
    assert(t.nav.count("refresh") == before + 2, "closing drops them again")
  end

  -- test_settings_rows_get_a_timer_the_open_menu_check_and_the_active_tab
  do
    local saved, got = GamepadSettings.Attach, nil
    rawset(GamepadSettings, "Attach", function(_nav, settings)
      got = settings
    end)
    local ok, t = pcall(setup)
    rawset(GamepadSettings, "Attach", saved)
    assert(ok, t)
    assert(got, "attached")
    assert(type(got.after) == "function" and got.isMenuOpen == DropdownSelector.IsMenuShown, "row order can follow the page")
    assert(got.menuScrollView == t.layout.optionsMenuScrollView and got.chatScrollFrame == nil, "page list; no chat branch")
    assert(got.activeTab() == nil, "none marked open yet")
    t.layout.settingsTabs[2]._wmIsActiveTab = true
    assert(got.activeTab() == t.layout.settingsTabs[2], "the open page's tab, read at call time")
  end

  -- test_inactive_nav_skips_the_settings_walk
  do
    assert(setup({ active = false }).settingsPanels.onNavTargetsChanged == nil, "no gamepad UI: no settings walk")
  end

  -- test_b_on_settings_hides_our_popup_first
  do
    local t = setup()
    local name = "WhisperMessengerTestSettingsPadPopup"
    local popup = t.factory.CreateFrame("Frame", name, nil)
    PopupEscape.RegisterEscape(name, popup)
    t.win.show()
    popup:Show()
    assert(t.close() == true and not popup:IsShown() and t.win.isShown(), "popup closes, settings stay")
  end

  -- test_b_on_settings_closes_an_open_dropdown_before_settings
  do
    local t = setup()
    t.win.show()
    local selector, menu = openDropdown(t)
    selector.button:GetScript("OnClick")(selector.button)
    assert(t.close() == true and not menu:IsShown() and t.win.isShown(), "dropdown first")
    assert(t.close() == true and not t.win.isShown() and t.messengerFrame:IsShown(), "next B hides settings, the messenger stays")
  end

  -- test_b_with_settings_hidden_does_nothing
  do
    local t = setup()
    assert(t.close() == true and not t.win.isShown() and t.messengerFrame:IsShown(), "handled, nothing changed")
  end

  -- test_b_with_settings_hidden_leaves_our_popup_open
  do
    local t = setup()
    local name = "WhisperMessengerTestHiddenSettingsPadPopup"
    local popup = t.factory.CreateFrame("Frame", name, nil)
    PopupEscape.RegisterEscape(name, popup)
    popup:Show()
    assert(t.close() == true and popup:IsShown(), "the messenger's popup is not ours to close")
    popup:Hide()
  end
end
