local FakeUI = require("tests.helpers.fake_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local Localization = require("WhisperMessenger.Locale.Localization")
local ChromeBuilder = require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder")
local LayoutBuilder = require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder")

local function buildLayout(useNativeChrome)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local chrome = ChromeBuilder.Build(factory, parent, { width = 920, height = 580 }, { useNativeChrome = useNativeChrome })
  return LayoutBuilder.Build(factory, chrome.frame, { width = 920, height = 580 }, {})
end

local function pointY(frame, anchor)
  for _, point in ipairs(frame.points or {}) do
    if point[1] == anchor then
      return point[5]
    end
  end
  return nil
end

local function sameColor(a, b)
  return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

return function()
  local layout = buildLayout(false)
  local search = layout.settingsSearch

  -- test_box_sits_at_the_top_of_the_sidebar
  do
    assert(search ~= nil, "settings search box should exist")
    assert(search.frame.parent == layout.optionsMenu, "settings search box should sit on the settings sidebar")
    assert(
      search.placeholder:GetText() == "Search settings",
      "placeholder should read Search settings, got " .. tostring(search.placeholder:GetText())
    )
    assert(pointY(search.frame, "TOPLEFT") == -Theme.LAYOUT.CONTACT_SEARCH_MARGIN, "box should sit one margin below the sidebar top")
  end

  local block = layout.settingsSearchBlockHeight

  -- test_tab_list_starts_below_the_box
  do
    assert(
      block == Theme.LAYOUT.CONTACT_SEARCH_HEIGHT + 2 * Theme.LAYOUT.CONTACT_SEARCH_MARGIN,
      "search block should be the box plus its margins, got " .. tostring(block)
    )
    local scrollView = layout.optionsMenuScrollView
    assert(
      pointY(scrollView.scrollFrame, "TOPLEFT") == -block,
      "tab list should start below the box, got " .. tostring(pointY(scrollView.scrollFrame, "TOPLEFT"))
    )
    assert(pointY(scrollView.scrollBar, "TOPRIGHT") == -block, "tab scrollbar should start below the box")
  end

  -- test_viewport_is_the_menu_minus_the_box
  do
    local scrollView = layout.optionsMenuScrollView
    layout.optionsMenu:SetHeight(540 + block)
    layout.refreshOptionsMenuScrollGeometry()
    assert(
      scrollView.scrollFrame:GetHeight() == 540,
      "viewport should be the menu minus the box, got " .. tostring(scrollView.scrollFrame:GetHeight())
    )
    assert(scrollView.viewportHeight == 540, "viewportHeight should be the menu minus the box")
    assert(scrollView.scrollBar:GetHeight() == 540, "scrollbar should be the menu minus the box")
  end

  -- test_native_hud_box_uses_search_box_template
  do
    local native = buildLayout(true)
    assert(native.settingsSearch.input.template == "SearchBoxTemplate", "HUD: settings search should use SearchBoxTemplate")
    assert(native.settingsSearch.placeholder:GetText() == "Search settings", "HUD: template placeholder should read Search settings")
  end

  -- test_language_change_relabels_the_box
  do
    Localization.Configure({ language = "deDE" })
    layout.setLanguage()
    local relabeled = search.placeholder:GetText()
    Localization.Configure({ language = "enUS" })
    layout.setLanguage()
    assert(relabeled == "Einstellungen durchsuchen", "language change should relabel the box, got " .. tostring(relabeled))
  end

  -- test_theme_refresh_repaints_the_box
  do
    local previousPreset = Theme.GetPreset()
    local otherPreset = previousPreset == "elvui_dark" and "wow_default" or "elvui_dark"
    Theme.SetPreset(otherPreset)
    search.roundedBg.fills[1].color = nil
    search.placeholder.textColor = nil
    layout.applyTheme(Theme)
    local fill = search.roundedBg.fills[1].color
    -- Copied: SetPreset rewrites the colour tables in place.
    local presetFill = Theme.COLORS.bg_search_input or Theme.COLORS.bg_input
    local expected = { presetFill[1], presetFill[2], presetFill[3] }
    local painted = search.placeholder.textColor
    Theme.SetPreset(previousPreset)
    assert(sameColor(fill, expected), "theme refresh should repaint the box fill in the new preset's colour")
    assert(painted ~= nil, "theme refresh should repaint the placeholder")
  end

  -- test_contacts_box_keeps_its_placeholder
  do
    assert(layout.contactsSearchPlaceholder:GetText() == "Search chats", "contacts box keeps Search chats")
  end
end
