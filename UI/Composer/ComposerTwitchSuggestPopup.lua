local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local PickerStyles = ns.PickerStyles or require("WhisperMessenger.UI.Shared.PickerStyles")
local PickerPopup = ns.PickerPopup or require("WhisperMessenger.UI.Shared.PickerPopup")
local ReactionAssets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local TwitchEmoteSource = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteMarkup = ns.TwitchEmoteMarkup or require("WhisperMessenger.UI.TwitchEmotes.Markup")
local ComposerTwitchSuggest = ns.ComposerTwitchSuggest or require("WhisperMessenger.UI.Composer.ComposerTwitchSuggest")

-- Frames of the `:query` Twitch emote list above the message box: a panel
-- of up to ComposerTwitchSuggest.LIMIT rows (icon + name), one highlighted.
local ComposerTwitchSuggestPopup = {}

local POPUP_WIDTH = 220
local ROW_PAD = 4
local PADDING = 4
local LABEL_INSET = 6
local ANCHOR_GAP = 4

local function rowText(name, iconSize)
  local entry = TwitchEmoteSource.Lookup(name)
  if entry == nil then
    return name
  end
  local height, width = TwitchEmoteMarkup.Size(entry, iconSize, nil)
  return TwitchEmoteMarkup.Build(entry, height, width, 0) .. " " .. name
end

local function createRow(factory, frame, index, onPick)
  local row = factory.CreateFrame("Button", nil, frame)
  row.highlight = PickerPopup.CreateHoverFill(row)
  local label = row:CreateFontString(nil, "OVERLAY", Theme.FONTS.icon_label)
  label:SetPoint("LEFT", row, "LEFT", LABEL_INSET, 0)
  label:SetJustifyH("LEFT")
  UIHelpers.setTextColor(label, Theme.COLORS.text_primary)
  row.label = label
  row:SetScript("OnClick", function()
    onPick(index)
  end)
  row:Hide()
  return row
end

function ComposerTwitchSuggestPopup.Create(factory, parent, anchor, onPick)
  -- Built unparented, then parented: on Forever each CreateFrame under the
  -- pad-registered window re-scans it.
  local frame = PickerPopup.CreatePanel(factory, nil, nil, "DIALOG")
  local rows = {}
  for index = 1, ComposerTwitchSuggest.LIMIT do
    rows[index] = createRow(factory, frame, index, onPick)
  end
  frame:SetParent(parent)
  frame:SetFrameStrata("DIALOG")
  frame:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, ANCHOR_GAP)
  local offset = PADDING + PickerPopup.BorderInset(frame)

  local popup = { frame = frame, rows = rows }

  function popup.select(selected)
    for index, row in ipairs(rows) do
      row.highlight:SetShown(index == selected)
    end
  end

  function popup.show(names, selected)
    PickerStyles.ApplyPanelTheme(frame, frame._border)
    local iconSize = ReactionAssets.GetPickerIconSize()
    local rowHeight = iconSize + ROW_PAD
    for index, row in ipairs(rows) do
      local name = names[index]
      if name then
        row:SetSize(POPUP_WIDTH - offset * 2, rowHeight)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", offset, -offset - (index - 1) * rowHeight)
        row.label:SetText(rowText(name, iconSize))
        row:Show()
      else
        row:Hide()
      end
    end
    frame:SetSize(POPUP_WIDTH, #names * rowHeight + offset * 2)
    popup.select(selected)
    frame:Show()
  end

  function popup.hide()
    frame:Hide()
  end

  return popup
end

ns.ComposerTwitchSuggestPopup = ComposerTwitchSuggestPopup
return ComposerTwitchSuggestPopup
