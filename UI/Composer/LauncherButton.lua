local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local PickerStyles = ns.PickerStyles or require("WhisperMessenger.UI.Shared.PickerStyles")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local NativeArt = ns.UIHelpersNativeArt or require("WhisperMessenger.UI.Helpers.NativeArt")

-- Square, backgroundless composer button (emoji, quick replies, say or yell):
-- rounded highlight on hover (the game's mouse-over glow under the Native WoW
-- HUD) and a tooltip naming the action.
-- spec = { tooltip = <localization key>, hint = <optional localization key
-- for a grey second line>, glyph = <optional text>, isEnabled = fn,
-- onClick = fn }. tooltip and hint may be functions returning the key.
-- button.icon is a texture, or a font string showing `glyph`.
local LauncherButton = {}

-- The normal color of an icon that is not drawn in its own colors.
function LauncherButton.IconColor()
  return Theme.COLORS.action_icon or Theme.COLORS.text_secondary
end

local function localized(key)
  if type(key) == "function" then
    key = key()
  end
  return key and Localization.Text(key)
end

-- A glyph keeps its font's size, so it follows the text size setting.
local function createIcon(button, glyph)
  if glyph == nil then
    return button:CreateTexture(nil, "ARTWORK")
  end
  local label = button:CreateFontString(nil, "ARTWORK", Theme.FONTS.close_glyph)
  label:SetText(glyph)
  return label
end

function LauncherButton.Create(factory, parent, spec)
  local button = factory.CreateFrame("Button", nil, parent)
  if Hud.IsOn() then
    local glow = NativeArt.CreateIconGlow(button)
    function button.paint(hovered)
      glow:SetShown(hovered == true)
    end
  else
    local bg = UIHelpers.createRoundedBackground(button, 8)
    button.bg = bg
    function button.paint(hovered)
      bg.setColor(hovered and PickerStyles.HighlightColor() or UIHelpers.TRANSPARENT)
    end
  end
  local icon = createIcon(button, spec.glyph)
  icon:SetPoint("CENTER", button, "CENTER", 0, 0)
  button.icon = icon

  button:SetScript("OnEnter", function(self)
    if spec.isEnabled() then
      button.paint(true)
      PickerStyles.ShowTooltipText(self, localized(spec.tooltip), localized(spec.hint))
    end
  end)
  button:SetScript("OnLeave", function()
    button.paint(false)
    PickerStyles.HideTooltip()
  end)
  button:SetScript("OnClick", function()
    PickerStyles.HideTooltip()
    if spec.isEnabled() then
      spec.onClick()
    end
  end)

  button.paint(false)
  return button
end

ns.ComposerLauncherButton = LauncherButton
return LauncherButton
