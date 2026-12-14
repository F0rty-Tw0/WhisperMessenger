-- Types into the real settings window's search box and checks pages, rows and tabs.
local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Localization = require("WhisperMessenger.Locale.Localization")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")
local PageDim = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")
local DisabledState = require("WhisperMessenger.UI.Helpers.DisabledState")

local LAST_SEARCHED_PAGE = 8
local FIRST_ROW_TOP = 1000
local ROW_STEP = 30

local function buildWindow()
  Hud.Configure("off")
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1920, 1080)
  local ok, window = pcall(MessengerWindow.Create, factory, { title = "WhisperMessenger", contacts = {} })
  _G.UIParent = savedUIParent
  assert(ok, window)

  return window
end

local function inLanguage(language, fn)
  Localization.Configure({ language = language })
  local ok, err = pcall(fn)
  Localization.Configure({ language = "enUS" })
  assert(ok, err)
end

-- The fake UI starts every frame and region hidden; the game starts them shown.
local function showTree(node)
  for _, child in ipairs(node.children or {}) do
    if type(child.Show) == "function" then
      child:Show()
    end
    showTree(child)
  end
end

-- The fake UI has no layout: give the page's rows tops in build order, top of the page first.
local function stubTops(rowParent)
  for index, child in ipairs(rowParent.children) do
    local top = FIRST_ROW_TOP - (index - 1) * ROW_STEP
    rawset(child, "GetTop", function()
      return top
    end)
  end
end

local function containsOpacity(node)
  return type(node.text) == "string" and string.find(string.lower(node.text), "opacity", 1, true) ~= nil
end

local function typeInto(input, text)
  input:SetText(text)
  input.scripts.OnTextChanged(input)
end

return function()
  local window = buildWindow()
  local panels = window.settingsPanels
  for index = 1, LAST_SEARCHED_PAGE do
    showTree(panels.getPanel(index))
  end
  local appearanceRows = FindUI.ofType(panels[2], "Frame")[1]
  assert(FindUI.text(appearanceRows, "Window Scale"), "precondition: the Appearance page frame holds its rows")
  stubTops(appearanceRows)
  assert(not FindUI.find(panels[1], containsOpacity), "precondition: General has no row containing 'opacity'")

  local function alphaOf(label)
    return FindUI.byLabel(panels[2], label):GetAlpha()
  end

  -- test_typing_opacity_selects_appearance_and_dims_the_rest
  local input = window.settingsSearch.input
  typeInto(input, "opacity")
  assert(window.appearanceTab._wmIsActiveTab == true, "Appearance is the selected page")
  assert(alphaOf("Window Opacity (Inactive)") == 1, "the matching row stays bright")
  assert(alphaOf("Window Scale") == PageDim.DIM_ALPHA, "a row without a match dims, got " .. tostring(alphaOf("Window Scale")))
  assert(window.generalTab:GetAlpha() == DisabledState.ALPHA, "General has no match: its tab greys")
  assert(window.whatsNewTab:GetAlpha() == DisabledState.ALPHA, "What's New is never searched: its tab greys")
  assert(window.appearanceTab:GetAlpha() == 1, "Appearance has a match: its tab stays bright")

  -- test_language_change_keeps_searching
  inLanguage("deDE", function()
    window.refreshLanguage()
    local placeholder = window.settingsSearch.placeholder
    assert(placeholder.text == "Einstellungen durchsuchen", "placeholder relabelled, got " .. tostring(placeholder.text))
    assert(input:GetText() == "opacity", "the box keeps its text")
    assert(window.appearanceTab:GetAlpha() == DisabledState.ALPHA, "the search re-ran over the German labels: Appearance no longer matches")
  end)
  window.refreshLanguage()
  assert(window.appearanceTab:GetAlpha() == 1, "back in English the search still runs and Appearance matches again")
  assert(window.generalTab:GetAlpha() == DisabledState.ALPHA, "General still greyed")

  -- test_opening_a_page_while_searching_dims_its_other_rows
  -- (the German pass may have moved the search to Behavior, whose "Dim when moving" tooltip mentions opacity)
  FindUI.click(window.appearanceTab)
  assert(alphaOf("Window Opacity (Inactive)") == 1, "the matching row stays bright")
  assert(alphaOf("Window Scale") == PageDim.DIM_ALPHA, "a row without a match dims on the opened page")

  -- test_hiding_settings_ends_the_search
  window.settingsWindow.hide()
  assert(input:GetText() == "", "hiding the window empties the box")
  assert(window.generalTab:GetAlpha() == 1, "General tab restored")
  assert(window.whatsNewTab:GetAlpha() == 1, "What's New tab restored")
  assert(alphaOf("Window Scale") == 1, "dimmed row restored")
end
