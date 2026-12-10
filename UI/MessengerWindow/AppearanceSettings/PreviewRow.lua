local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local PreviewCard = ns.AppearanceSettingsPreviewCard or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.PreviewCard")
local LookPreview = ns.LookPreview or require("WhisperMessenger.UI.Theme.LookPreview")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")

-- The Appearance page's "Preview" row: the sample chat card and the saved look it draws.
local PreviewRow = {}

-- Settings the preview card draws; the page keeps their saved values itself.
PreviewRow.LOOK_KEYS = { themePreset = true, bubbleColorPreset = true, fontFamily = true, fontSize = true, fontOutline = true, fontColor = true }
-- Matches ButtonSelector's label block above its buttons.
local PREVIEW_LABEL_HEIGHT = 20

-- The look as saved when the page opens; config is not read again for the card.
function PreviewRow.InitialLook(config, defaults)
  local saved = {}
  for key in pairs(PreviewRow.LOOK_KEYS) do
    local default = key == "themePreset" and Hud.DefaultPreset() or defaults[key]
    saved[key] = config[key] or default
  end
  return saved
end

-- "Preview" label with the sample chat card under it.
function PreviewRow.Build(factory, frame, anchor, gap, saved)
  local spacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING
  local row = factory.CreateFrame("Frame", nil, frame)
  row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, gap)
  local label = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.icon_label)
  label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  label:SetText(Localization.Text("Preview"))
  local card = PreviewCard.Create(factory, row, {
    width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
    getSaved = function()
      return saved
    end,
    resolve = LookPreview.Resolve,
  })
  card.frame:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -spacing)
  row:SetSize(Theme.LAYOUT.SETTINGS_CONTROL_WIDTH, PREVIEW_LABEL_HEIGHT + spacing + card.height)
  return { row = row, label = label, card = card }
end

ns.AppearanceSettingsPreviewRow = PreviewRow
return PreviewRow
