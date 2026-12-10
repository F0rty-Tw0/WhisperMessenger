local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local Options = ns.IconSettingsOptions or require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local WidgetSample = ns.IconSettingsWidgetSample or require("WhisperMessenger.UI.MessengerWindow.IconSettings.WidgetSample")

-- The Widget page's preview row: Idle and Unread samples drawn from the
-- saved look, with at most one hovered option on top.
local WidgetPreview = {}

-- Fits the 64 px icon with its rim and the badge overhang.
local SAMPLE_BOX = 84
local CAPTION_GAP = 6
local BOX_GAP = 24
local LABEL_GAP = 4

WidgetPreview.LOOK_KEYS = {
  "iconSize",
  "iconDesaturated",
  "widgetShape",
  "iconBackground",
  "iconBorder",
  "iconBorderThemed",
  "widgetTransparency",
  "showUnreadBadge",
  "badgePulse",
}

local IS_LOOK_KEY = {}
for _, key in ipairs(WidgetPreview.LOOK_KEYS) do
  IS_LOOK_KEY[key] = true
end

-- Same rules as the real widget's getters: toggles are on unless false.
local function resolve(saved, override)
  local function pick(key)
    if override and override[key] ~= nil then
      return override[key]
    end
    return saved[key]
  end
  return {
    iconSize = pick("iconSize") or Options.DEFAULTS.iconSize,
    widgetShape = pick("widgetShape") == "square" and "square" or "circle",
    widgetTransparency = pick("widgetTransparency") or 0,
    showUnreadBadge = pick("showUnreadBadge") ~= false,
    badgePulse = pick("badgePulse") ~= false,
    iconDesaturated = pick("iconDesaturated") ~= false,
    iconBackground = pick("iconBackground") ~= false,
    iconBorder = pick("iconBorder") ~= false,
    iconBorderThemed = pick("iconBorderThemed") ~= false,
  }
end

local function textHeight(fs)
  return math.ceil(fs.GetStringHeight and fs:GetStringHeight() or 0)
end

local function newText(row)
  local fs = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  if fs.SetWordWrap then
    fs:SetWordWrap(false)
  end
  return fs
end

local function newSampleColumn(factory, row, unread, getLook)
  local box = factory.CreateFrame("Frame", nil, row)
  box:SetSize(SAMPLE_BOX, SAMPLE_BOX)
  local label = newText(row)
  label:SetPoint("TOP", box, "BOTTOM", 0, -LABEL_GAP)
  local sample = WidgetSample.Create(factory, box, { unread = unread, getLook = getLook })
  return box, label, sample
end

function WidgetPreview.Create(factory, parent, config)
  local width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH
  local saved = {}
  for _, key in ipairs(WidgetPreview.LOOK_KEYS) do
    saved[key] = config[key]
  end
  local override
  local current = resolve(saved, nil)

  local function getLook()
    return current
  end

  local row = factory.CreateFrame("Frame", nil, parent)

  local caption = newText(row)
  caption:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  caption:SetWidth(width)
  caption:SetJustifyH("LEFT")
  if caption.SetWordWrap then
    caption:SetWordWrap(true)
  end

  local idleBox, idleLabel, idle = newSampleColumn(factory, row, false, getLook)
  idleBox:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -CAPTION_GAP)
  local unreadBox, unreadLabel, unread = newSampleColumn(factory, row, true, getLook)
  unreadBox:SetPoint("TOPLEFT", idleBox, "TOPRIGHT", BOX_GAP, 0)

  local preview = {
    row = row,
    caption = caption,
    idleLabel = idleLabel,
    unreadLabel = unreadLabel,
    samples = { idle = idle, unread = unread },
  }

  local function render()
    current = resolve(saved, override)
    idle.render()
    unread.render()
  end

  function preview.resolvedLook()
    return current
  end

  function preview.onChange(key, value)
    if not IS_LOOK_KEY[key] then
      return
    end
    saved[key] = value
    override = nil
    render()
  end

  function preview.clearHover()
    override = nil
    render()
  end

  function preview.hoverOption(key, value)
    if value == nil then
      preview.clearHover()
      return
    end
    override = { [key] = value }
    render()
  end

  function preview.hoverFlip(key)
    preview.hoverOption(key, not resolve(saved, nil)[key])
  end

  local function paintText()
    for _, fs in ipairs({ caption, idleLabel, unreadLabel }) do
      UIHelpers.setTextColor(fs, Theme.COLORS.text_secondary)
    end
  end

  function preview.refreshTheme()
    paintText()
    idle.refreshTheme()
    unread.refreshTheme()
  end

  -- Relabels, then regrows the row to the caption's new height.
  function preview.setLanguage()
    caption:SetText(Localization.Text("Hover an option to preview it."))
    idleLabel:SetText(Localization.Text("Idle"))
    unreadLabel:SetText(Localization.Text("Unread"))
    preview.height = textHeight(caption) + CAPTION_GAP + SAMPLE_BOX + LABEL_GAP + textHeight(idleLabel)
    row:SetSize(width, preview.height)
  end

  -- No OnLeave arrives when the page hides under the mouse.
  row:SetScript("OnHide", function()
    preview.clearHover()
  end)

  -- A hidden frame can lose its playing pulse while start() still thinks it
  -- runs; stop first so render starts it again.
  row:SetScript("OnShow", function()
    for _, sample in ipairs({ idle, unread }) do
      sample.face.pulseGlow.stop()
      sample.render()
    end
  end)

  paintText()
  preview.setLanguage()
  return preview
end

-- Hovering the toggle's row or switch previews the flipped value; the
-- tooltip scripts stay (HookScript, not SetScript).
function WidgetPreview.HoverToggle(toggle, key, preview)
  local function enter()
    preview.hoverFlip(key)
  end
  local function leave()
    preview.clearHover()
  end
  for _, target in ipairs({ toggle.row, toggle.dot }) do
    if target and target.HookScript then
      target:HookScript("OnEnter", enter)
      target:HookScript("OnLeave", leave)
    end
  end
end

ns.IconSettingsWidgetPreview = WidgetPreview
return WidgetPreview
