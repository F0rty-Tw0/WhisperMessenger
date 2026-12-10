local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local LookRows = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.LookRows")
local Presets = require("WhisperMessenger.UI.Theme.Presets")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local Theme = require("WhisperMessenger.UI.Theme")
local Localization = require("WhisperMessenger.Locale.Localization")

local INCOMING = "Ready for the raid tonight?"
local EMBER_IN = { 0.24, 0.18, 0.14, 0.90 } -- UI/Theme/BubbleColors.lua "ember" fixture

local function sameColor(got, want)
  if type(got) ~= "table" then
    return false
  end
  for i = 1, 4 do
    if math.abs((got[i] or 1) - (want[i] or 1)) > 1e-6 then
      return false
    end
  end
  return true
end

-- Builds the page and captures the ctx it hands LookRows.Build.
local function create(config, hudStyle)
  Hud.Configure(hudStyle or "off")
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local case = { config = config or {}, changes = {} }
  local realBuild = LookRows.Build
  LookRows.Build = function(p, anchor, ctx)
    case.ctx = ctx
    return realBuild(p, anchor, ctx)
  end
  local ok, err = pcall(function()
    case.result = AppearanceSettings.Create(factory, parent, case.config, {
      onChange = function(key, value)
        case.changes[#case.changes + 1] = { key = key, value = value }
      end,
    })
  end)
  LookRows.Build = realBuild
  Hud.Configure("off")
  assert(ok, err)
  case.bubble = function()
    return FindUI.text(case.result.frame, INCOMING).parent
  end
  case.fill = function()
    return case.bubble()._bgFills[1].color
  end
  return case
end

local function bubbleButton(case, key)
  for _, btn in ipairs(FindUI.selectorButtons(case.result.frame, "Bubble Colors")) do
    if btn._key == key then
      return btn
    end
  end
  error("no Bubble Colors button " .. key)
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_the_preview_row_holds_the_sample_chat
  do
    local case = create()
    assert(FindUI.text(FindUI.byLabel(case.result.frame, "Preview"), INCOMING) ~= nil, "card inside the Preview row")
  end

  -- test_card_paints_the_saved_bubble_set
  assert(sameColor(create({ themePreset = "wow_default", bubbleColorPreset = "ember" }).fill(), EMBER_IN), "saved ember")

  -- test_default_bubbles_follow_the_saved_theme
  do
    local fill = create({ themePreset = "jade_dark", bubbleColorPreset = "default" }).fill()
    assert(sameColor(fill, Presets.Get("jade_dark").bg_bubble_in), "jade bubbles")
  end

  -- test_click_saves_and_the_card_shows_it
  do
    local case = create({ themePreset = "wow_default", bubbleColorPreset = "default" })
    FindUI.click(bubbleButton(case, "ember"))
    local last = case.changes[#case.changes]
    assert(last.key == "bubbleColorPreset" and last.value == "ember", "saved")
    assert(sameColor(case.fill(), EMBER_IN), "card shows the click")
  end

  -- test_hover_previews_without_saving
  do
    local case = create({ themePreset = "wow_default", bubbleColorPreset = "default" })
    case.ctx.previewHover("themePreset")("jade_dark")
    assert(sameColor(case.fill(), Presets.Get("jade_dark").bg_bubble_in), "hovered theme shown")
    assert(#case.changes == 0 and case.config.themePreset == "wow_default", "hover saves nothing")
    case.ctx.previewHover("themePreset")(nil)
    assert(sameColor(case.fill(), Presets.Get("wow_default").bg_bubble_in), "leave restores saved")
  end

  -- test_reset_updates_the_card
  do
    local case = create({ themePreset = "wow_default", bubbleColorPreset = "ember" })
    FindUI.click(FindUI.byLabel(case.result.frame, "Reset to Defaults"))
    assert(sameColor(case.fill(), Presets.Get(Hud.DefaultPreset()).bg_bubble_in), "default bubbles of the default theme")
  end

  -- test_font_size_and_theme_refresh_rerender_the_card
  do
    local case = create({ themePreset = "wow_default", bubbleColorPreset = "ember" })
    case.bubble()._bgFills[1]:SetColorTexture(0, 0, 0, 0)
    FindUI.slider(case.result.frame, "Font Size"):SetValue(16)
    assert(sameColor(case.fill(), EMBER_IN), "font size change re-renders")
    assert(select(2, case.bubble()._textFS:GetFont()) == 16, "card text at the new size")
    case.bubble()._bgFills[1]:SetColorTexture(0, 0, 0, 0)
    case.result.refreshTheme(Theme)
    assert(sameColor(case.fill(), EMBER_IN), "theme refresh re-renders")
  end

  -- test_language_change_relocalizes_the_card
  do
    local case = create()
    Localization.Configure({ language = "ruRU" })
    case.result.setLanguage()
    local frame = case.result.frame
    assert(FindUI.text(frame, "Готов к рейду сегодня вечером?") ~= nil, "incoming bubble translated")
    assert(
      FindUI.text(frame, "Наведите курсор на вариант, чтобы посмотреть его.") ~= nil,
      "caption translated"
    )
    assert(FindUI.text(frame, "Предпросмотр") ~= nil, "row label translated")
    Localization.Configure({ language = "enUS" })
  end

  -- test_both_looks_show_the_card
  assert(create({}, "classic").bubble()._nativeBackdrop ~= nil, "HUD bubble backdrop")
  assert(#create({}, "off").bubble()._bgFills > 0, "rounded bubble")
end
