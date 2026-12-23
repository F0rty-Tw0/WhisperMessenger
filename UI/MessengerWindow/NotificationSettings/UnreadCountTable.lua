local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local Hud = ns.Hud or require("WhisperMessenger.UI.Theme.Hud")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local RadioButton = ns.UIHelpersRadioButton or require("WhisperMessenger.UI.Helpers.RadioButton")

-- A table of radio buttons: one line per setting, one column per choice, one
-- chosen button per line. It draws and lays out; UnreadCountRows knows the
-- settings behind it.
local UnreadCountTable = {}

local MIN_ROW_HEIGHT = 28
-- Space above and below a text that makes its line taller.
local ROW_PADDING = 8
local LABEL_INSET = 8
local LABEL_GAP = 4
-- A choice column is this share of the table, or as wide as its longest word.
local COLUMN_SHARE = 0.2
local MAX_COLUMN_SHARE = 0.25
local WORD_PADDING = 6

local function wrappingText(frame, font, justify)
  local fontString = frame:CreateFontString(nil, "OVERLAY", font)
  fontString:SetJustifyH(justify)
  fontString:SetWordWrap(true)
  if fontString.SetNonSpaceWrap then
    fontString:SetNonSpaceWrap(true)
  end
  return fontString
end

local function labelOf(frame)
  local label = wrappingText(frame, Theme.FONTS.icon_label, "LEFT")
  label:SetPoint("LEFT", frame, "LEFT", LABEL_INSET, 0)
  return label
end

local function showTooltip(button)
  local tooltip = _G.GameTooltip
  if not (tooltip and tooltip.SetOwner) then
    return
  end
  tooltip:SetOwner(button, "ANCHOR_TOP")
  tooltip:SetText(button._tooltipTitle)
  if tooltip.AddLine then
    pcall(tooltip.AddLine, tooltip, button._tooltipText, 1, 1, 1, true)
  end
  tooltip:Show()
end

local function hideTooltip()
  if _G.GameTooltip and _G.GameTooltip.Hide then
    _G.GameTooltip:Hide()
  end
end

local function createHeader(factory, parent, columnCount)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
  local header = { frame = frame, label = labelOf(frame), columns = {} }
  for index = 1, columnCount do
    header.columns[index] = wrappingText(frame, Theme.FONTS.system_text, "CENTER")
  end
  header.line = frame:CreateTexture(nil, "ARTWORK")
  header.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
  header.line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
  UIHelpers.snapToPixelGrid(header.line)
  return header
end

local function createLine(factory, parent, above, isStriped)
  local frame = factory.CreateFrame("Frame", nil, parent)
  frame:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, 0)
  local line = { frame = frame, label = labelOf(frame), buttons = {} }
  if isStriped then
    line.stripe = frame:CreateTexture(nil, "BACKGROUND")
    line.stripe:SetAllPoints(frame)
  end
  return line
end

local function paintLine(line)
  for _, button in ipairs(line.buttons) do
    RadioButton.Paint(button, button._key == line.selected, button._hovered == true)
  end
end

local function addButton(factory, line, choiceKey, onClick)
  local button = RadioButton.Create(factory, line.frame)
  button._key = choiceKey
  button:SetScript("OnClick", function()
    line.selected = choiceKey
    paintLine(line)
    onClick(choiceKey)
  end)
  button:SetScript("OnEnter", function()
    button._hovered = true
    paintLine(line)
    showTooltip(button)
  end)
  button:SetScript("OnLeave", function()
    button._hovered = false
    paintLine(line)
    hideTooltip()
  end)
  line.buttons[#line.buttons + 1] = button
end

-- measure: a hidden FontString without a width, so nothing wraps in it.
local function columnWidthFor(measure, columnNames, tableWidth)
  local widest = 0
  for _, name in ipairs(columnNames) do
    for word in string.gmatch(name, "%S+") do
      measure:SetText(word)
      widest = math.max(widest, measure:GetStringWidth())
    end
  end
  measure:SetText("")
  local width = math.max(tableWidth * COLUMN_SHARE, widest + WORD_PADDING)
  return math.floor(math.min(width, tableWidth * MAX_COLUMN_SHARE))
end

local function heightFor(...)
  local height = MIN_ROW_HEIGHT
  for _, fontString in ipairs({ ... }) do
    height = math.max(height, math.ceil(fontString:GetStringHeight()) + ROW_PADDING)
  end
  return height
end

-- Middle of a choice column, measured in from the right edge.
local function placeInColumn(region, frame, index, count, columnWidth)
  region:ClearAllPoints()
  region:SetPoint("CENTER", frame, "RIGHT", -(count - index + 0.5) * columnWidth, 0)
end

-- options: rowKeys, choiceKeys, texts (see setTexts), selected (row key ->
-- choice key), width, onChange(rowKey, choiceKey).
function UnreadCountTable.Create(factory, parent, options)
  local row = factory.CreateFrame("Frame", nil, parent)
  local choiceCount = #options.choiceKeys
  local header = createHeader(factory, row, choiceCount)
  local measure = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  measure:Hide()
  local lines, lineByKey = {}, {}
  local texts = options.texts
  local width = options.width

  local above = header.frame
  for index, rowKey in ipairs(options.rowKeys) do
    local line = createLine(factory, row, above, index % 2 == 0)
    line.selected = options.selected[rowKey]
    for _, choiceKey in ipairs(options.choiceKeys) do
      addButton(factory, line, choiceKey, function(value)
        options.onChange(rowKey, value)
      end)
    end
    lines[index] = line
    lineByKey[rowKey] = line
    above = line.frame
  end

  local function layoutLine(line, columnWidth, labelWidth)
    line.label:SetWidth(labelWidth)
    local height = heightFor(line.label)
    line.frame:SetSize(width, height)
    local insetX = -(columnWidth - RadioButton.SIZE) / 2
    local insetY = -(height - RadioButton.SIZE) / 2
    for index, button in ipairs(line.buttons) do
      placeInColumn(button, line.frame, index, choiceCount, columnWidth)
      button:SetHitRectInsets(insetX, insetX, insetY, insetY)
    end
    return height
  end

  local function layout()
    local columnWidth = columnWidthFor(measure, texts.columns, width)
    local labelWidth = width - choiceCount * columnWidth - LABEL_INSET - LABEL_GAP
    header.label:SetWidth(labelWidth)
    for index, column in ipairs(header.columns) do
      column:SetWidth(columnWidth)
      placeInColumn(column, header.frame, index, choiceCount, columnWidth)
    end
    local total = heightFor(header.label, unpack(header.columns))
    header.frame:SetSize(width, total)
    header.line:SetHeight(UIHelpers.hairlineThickness(header.frame, 1))
    for _, line in ipairs(lines) do
      total = total + layoutLine(line, columnWidth, labelWidth)
    end
    row:SetSize(width, total)
  end

  -- nextTexts: title, columns (one name per choice) and rows (label, and one
  -- tooltip per choice), in key order.
  local function setTexts(nextTexts)
    texts = nextTexts
    header.label:SetText(texts.title)
    for index, column in ipairs(header.columns) do
      column:SetText(texts.columns[index])
    end
    for lineIndex, line in ipairs(lines) do
      line.label:SetText(texts.rows[lineIndex].label)
      for index, button in ipairs(line.buttons) do
        button._tooltipTitle = texts.columns[index]
        button._tooltipText = texts.rows[lineIndex].tooltips[index]
      end
    end
    layout()
  end

  local function applyTheme(activeTheme)
    local colors = activeTheme.COLORS
    UIHelpers.setTextColor(header.label, colors.text_primary)
    for _, column in ipairs(header.columns) do
      UIHelpers.setTextColor(column, Hud.IsOn() and colors.text_title or colors.text_secondary)
    end
    UIHelpers.applyColorTexture(header.line, colors.divider)
    for _, line in ipairs(lines) do
      UIHelpers.setTextColor(line.label, colors.text_primary)
      UIHelpers.applyColorTexture(line.stripe, colors.bg_contact_hover)
      paintLine(line)
    end
    -- A font size change also lands here and moves every width.
    layout()
  end

  setTexts(texts)
  applyTheme(Theme)

  return {
    row = row,
    label = header.label,
    labelRoom = function()
      return header.label:GetWidth()
    end,
    setTexts = setTexts,
    applyTheme = applyTheme,
    setSelected = function(rowKey, choiceKey)
      lineByKey[rowKey].selected = choiceKey
      paintLine(lineByKey[rowKey])
    end,
    setWidth = function(nextWidth)
      if type(nextWidth) == "number" and nextWidth > 0 then
        width = nextWidth
        layout()
      end
    end,
  }
end

ns.NotificationSettingsUnreadCountTable = UnreadCountTable
return UnreadCountTable
