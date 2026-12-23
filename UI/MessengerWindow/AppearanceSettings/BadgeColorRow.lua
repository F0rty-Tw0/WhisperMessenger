local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local BadgeColors = ns.ThemeBadgeColors or require("WhisperMessenger.UI.Theme.BadgeColors")
local ColorPicker = ns.AppearanceSettingsColorPicker or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")

-- The "Unread Badge Colors" row: Circle and Number open the game's color
-- picker, Theme colors drops both picks. Only Theme colors is ever lit; the
-- other two open something, they are not a choice.
local BadgeColorRow = {}

local CIRCLE_KEY = "badgeColor"
local NUMBER_KEY = "badgeTextColor"
local THEME_BUTTON = "theme"
local DEFAULT = BadgeColors.DEFAULT
local TOOLTIP = "Press Okay in the color picker to keep your color. Muted chats and the number on the Requests tab stay gray."

local function usable(value)
  return BadgeColors.Parse(value) and value or DEFAULT
end

-- ctx fields used: text(key) translates; config holds the saved settings;
-- onChange(key, value) saves one; sel(...) builds a button selector; panel is
-- the page's control registry (theme, layout, Reset to Defaults). Returns the
-- selector control plus refresh() (dots and light) and setLanguage().
function BadgeColorRow.Build(ctx)
  local text = ctx.text
  local settings = { [CIRCLE_KEY] = usable(ctx.config[CIRCLE_KEY]), [NUMBER_KEY] = usable(ctx.config[NUMBER_KEY]) }
  -- The setting our picker was last opened for.
  local pickedKey = nil
  local control

  local function currentColors()
    local circle, number = BadgeColors.Resolve(settings[CIRCLE_KEY], settings[NUMBER_KEY], Theme.COLORS)
    return { [CIRCLE_KEY] = circle, [NUMBER_KEY] = number }
  end

  local function options()
    local colors = currentColors()
    return {
      { key = CIRCLE_KEY, label = text("Circle"), tooltip = text(TOOLTIP), swatches = { colors[CIRCLE_KEY] } },
      { key = NUMBER_KEY, label = text("Number"), tooltip = text(TOOLTIP), swatches = { colors[NUMBER_KEY] } },
      { key = THEME_BUTTON, label = text("Theme colors"), swatches = { Theme.COLORS.unread_badge, Theme.COLORS.unread_badge_text } },
    }
  end

  local function litKey()
    local onTheme = settings[CIRCLE_KEY] == DEFAULT and settings[NUMBER_KEY] == DEFAULT
    return onTheme and THEME_BUTTON or nil
  end

  local function refresh()
    control.setOptionsList(options())
    control.setSelected(litKey())
  end

  local function save(key, value, onChange)
    settings[key] = value
    onChange(key, value)
    refresh()
  end

  local function openPicker(key)
    -- Classic only: elsewhere the press that clicks the button cancels first.
    if pickedKey == key and ColorPicker.IsOpen() then
      return
    end
    pickedKey = key
    local before = settings[key]
    local color = currentColors()[key]
    ColorPicker.Open(BadgeColors.Hex(color[1], color[2], color[3]), function(hex)
      save(key, hex, ctx.onChange)
    end, function()
      save(key, before, ctx.onChange)
    end)
  end

  local function useTheme(onChange)
    ColorPicker.Close()
    save(CIRCLE_KEY, DEFAULT, onChange)
    save(NUMBER_KEY, DEFAULT, onChange)
  end

  control = ctx.panel:bind(
    ctx.sel(text("Unread Badge Colors"), options(), nil, litKey(), function(key)
      if key == THEME_BUTTON then
        useTheme(ctx.onChange)
      else
        openPicker(key)
      end
      -- The selector lights whatever was clicked.
      refresh()
    end),
    {
      type = "selector",
      newFeature = "badgeColor",
      reset = function(_control, onChange)
        useTheme(onChange)
      end,
    }
  )
  control.refresh = refresh

  function control.setLanguage()
    control.label:SetText(text("Unread Badge Colors"))
    refresh()
  end

  return control
end

ns.AppearanceSettingsBadgeColorRow = BadgeColorRow
return BadgeColorRow
