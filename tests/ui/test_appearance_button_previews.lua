local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local Presets = require("WhisperMessenger.UI.Theme.Presets")
local BubbleColors = require("WhisperMessenger.UI.Theme.BubbleColors")
local Localization = require("WhisperMessenger.Locale.Localization")
local LookPreview = require("WhisperMessenger.UI.Theme.LookPreview")
local PreviewCard = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.PreviewCard")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")

local SAVED =
  { themePreset = "wow_default", bubbleColorPreset = "default", fontFamily = "default", fontSize = 12, fontOutline = "NONE", fontColor = "default" }

local function copy(t)
  local out = {}
  for k, v in pairs(t or {}) do
    out[k] = v
  end
  return out
end

local function same(a, b)
  return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

-- Builds the page with a card spy; onChange applies themes / font sizes like SettingsHandler.
local function build()
  local spy = { calls = {} }
  local realCreate = PreviewCard.Create
  PreviewCard.Create = function(factory, parent, opts)
    local resolve = opts.resolve or LookPreview.Resolve
    opts.resolve = function(saved, overrides, deps)
      spy.saved, spy.overrides = copy(saved), copy(overrides)
      spy.look = resolve(saved, overrides, deps)
      return spy.look
    end
    local card = realCreate(factory, parent, opts)
    local setHover, clearHover = card.setHover, card.clearHover
    card.setHover = function(settingKey, optionKey)
      spy.calls[#spy.calls + 1] = "set:" .. settingKey .. "=" .. optionKey
      return setHover(settingKey, optionKey)
    end
    card.clearHover = function()
      spy.calls[#spy.calls + 1] = "clear"
      return clearHover()
    end
    return card
  end
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local config, changes = copy(SAVED), {}
  local ok, result = pcall(AppearanceSettings.Create, factory, parent, config, {
    onChange = function(key, value)
      changes[#changes + 1] = key
      if key == "themePreset" then
        Theme.SetPreset(value)
      elseif key == "fontSize" then
        Fonts.SetFontSize(value)
      end
    end,
  })
  PreviewCard.Create = realCreate
  if not ok then
    error(result, 0)
  end
  return result, spy, config, changes
end

local function button(result, label, key)
  for _, btn in ipairs(FindUI.selectorButtons(result.frame, label)) do
    if btn._key == key then
      return btn
    end
  end
  error("no " .. key .. " button under " .. label)
end

local function count(changes, key)
  local n = 0
  for _, changed in ipairs(changes) do
    if changed == key then
      n = n + 1
    end
  end
  return n
end

local function enter(btn)
  btn:GetScript("OnEnter")(btn)
end

local function leave(btn)
  btn:GetScript("OnLeave")(btn)
end

return function()
  Localization.Configure({ language = "enUS" })
  Fonts.Initialize("default")
  Theme.SetPreset("wow_default")
  BubbleColors.SetPreset("ember")

  -- test_hovering_a_theme_previews_without_saving
  do
    local result, spy, config, changes = build()
    enter(button(result, "Theme Preset", "elvui_dark"))
    assert(spy.calls[1] == "set:themePreset=elvui_dark", "hover reaches the card, got " .. tostring(spy.calls[1]))
    assert(spy.overrides.themePreset == "elvui_dark" and spy.saved.themePreset == "wow_default", "card shows the hovered theme over saved")
    leave(button(result, "Theme Preset", "elvui_dark"))
    assert(spy.calls[2] == "clear" and spy.overrides.themePreset == nil, "leave puts the saved look back")
    assert(count(changes, "themePreset") == 0 and config.themePreset == "wow_default", "hover saves nothing")
  end

  -- test_each_choice_row_reports_its_setting_key
  for _, case in ipairs({
    { "Theme Preset", "themePreset", "plumber_warm" },
    { "Bubble Colors", "bubbleColorPreset", "frost" },
    { "Font Outline", "fontOutline", "THICKOUTLINE" },
    { "Chat Font Color", "fontColor", "gold" },
  }) do
    local result, spy = build()
    local btn = button(result, case[1], case[3])
    enter(btn)
    leave(btn)
    local got = table.concat(spy.calls, ",")
    assert(got == "set:" .. case[2] .. "=" .. case[3] .. ",clear", case[1] .. ": got " .. got)
  end

  -- test_hover_then_click_keeps_the_clicked_theme (Review Focus 1)
  do
    local result, spy, _, changes = build()
    local btn = button(result, "Theme Preset", "elvui_dark")
    enter(btn)
    FindUI.click(btn)
    leave(btn)
    assert(count(changes, "themePreset") == 1, "only the click saves")
    assert(spy.saved.themePreset == "elvui_dark" and spy.overrides.themePreset == nil, "after leave the card shows the saved (clicked) theme")
    assert(same(spy.look.surface, Presets.Get("elvui_dark").bg_primary), "card surface is the clicked theme")
    Theme.SetPreset("wow_default")
  end

  -- test_theme_click_moves_default_swatches_and_card (Review Focus 4)
  do
    local result, spy = build()
    FindUI.click(button(result, "Theme Preset", "elvui_dark"))
    local palette = Presets.Get("elvui_dark")
    local bubble = button(result, "Bubble Colors", "default")
    assert(
      same(bubble.swatchDots[1].vertexColor, palette.bg_bubble_in) and same(bubble.swatchDots[2].vertexColor, palette.bg_bubble_out),
      "default bubble dots follow the new theme"
    )
    assert(
      same(button(result, "Chat Font Color", "default").swatchDots[1].vertexColor, palette.text_received),
      "default text dot follows the new theme"
    )
    assert(same(spy.look.bubbleIn, palette.bg_bubble_in), "card bubbles follow the new theme")
    Theme.SetPreset("wow_default")
  end

  -- test_font_size_change_reapplies_outline_faces (Am. 6)
  do
    local result = build()
    local slider = FindUI.slider(result.frame, "Font Size")
    slider:GetScript("OnValueChanged")(slider, 15)
    local _, size, flags = button(result, "Font Outline", "OUTLINE").label:GetFont()
    assert(size == 13 and flags == "OUTLINE", "outline button follows the new font size, got " .. tostring(size))
    Fonts.SetFontSize(12)
  end

  -- test_language_change_keeps_swatches (Review Focus 5, page side)
  do
    local result = build()
    local midnight = button(result, "Theme Preset", "wow_default")
    Localization.Configure({ language = "ruRU" })
    result.setLanguage()
    Localization.Configure({ language = "enUS" })
    assert(
      midnight.swatchDots[1].shown == true and same(midnight.swatchDots[1].vertexColor, Presets.Get("wow_default").bg_primary),
      "theme dots survive a language change"
    )
  end

  BubbleColors.SetPreset("default")
end
