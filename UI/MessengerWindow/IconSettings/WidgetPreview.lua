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

-- Room around the largest icon for its rim (1.15x) and the badge overhang.
local SAMPLE_ROOM = 20
local BOX_GAP = 24

WidgetPreview.SAMPLE_BOX = Options.ICON_SIZE_MAX + SAMPLE_ROOM
WidgetPreview.CAPTION_GAP = 6
WidgetPreview.LABEL_GAP = 4

local SAMPLE_BOX = WidgetPreview.SAMPLE_BOX
local CAPTION_GAP = WidgetPreview.CAPTION_GAP
local LABEL_GAP = WidgetPreview.LABEL_GAP

local LOOK_KEYS = {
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
for _, key in ipairs(LOOK_KEYS) do
  IS_LOOK_KEY[key] = true
end

local function textHeight(fs)
  local height = fs.GetStringHeight and fs:GetStringHeight() or 0

  return math.ceil(height)
end

local function newText(row, wrap)
  local fs = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  if fs.SetWordWrap then
    fs:SetWordWrap(wrap)
  end

  return fs
end

local function newSampleColumn(factory, row, unread, getLook)
  local box = factory.CreateFrame("Frame", nil, row)
  box:SetSize(SAMPLE_BOX, SAMPLE_BOX)
  local label = newText(row, false)
  label:SetPoint("TOP", box, "BOTTOM", 0, -LABEL_GAP)
  local sample = WidgetSample.Create(factory, box, { unread = unread, getLook = getLook })

  return box, label, sample
end

function WidgetPreview.Create(factory, parent, config)
  local width = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH
  local saved = {}
  for _, key in ipairs(LOOK_KEYS) do
    saved[key] = config[key]
  end
  local override
  local current = Options.ResolveLook(saved, nil)

  local function getLook()
    return current
  end

  local row = factory.CreateFrame("Frame", nil, parent)
  row._wmSearchIgnore = true

  local caption = newText(row, true)
  caption:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  caption:SetWidth(width)
  caption:SetJustifyH("LEFT")

  local idleBox, idleLabel, idle = newSampleColumn(factory, row, false, getLook)
  idleBox:SetPoint("TOPLEFT", caption, "BOTTOMLEFT", 0, -CAPTION_GAP)
  local unreadBox, unreadLabel, unread = newSampleColumn(factory, row, true, getLook)
  unreadBox:SetPoint("TOPLEFT", idleBox, "TOPRIGHT", BOX_GAP, 0)

  local texts = { caption, idleLabel, unreadLabel }
  local sampleList = { idle, unread }

  local preview = {
    row = row,
    caption = caption,
    idleLabel = idleLabel,
    unreadLabel = unreadLabel,
    samples = { idle = idle, unread = unread },
  }

  local function render()
    current = Options.ResolveLook(saved, override)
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
    local savedLook = Options.ResolveLook(saved, nil)
    preview.hoverOption(key, not savedLook[key])
  end

  local function paintText()
    for _, fs in ipairs(texts) do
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

  -- A hidden frame can lose its playing pulse; restart each sample on show.
  row:SetScript("OnShow", function()
    for _, sample in ipairs(sampleList) do
      sample.restart()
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
