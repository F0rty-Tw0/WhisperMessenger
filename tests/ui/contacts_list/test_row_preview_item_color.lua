local RowElements = require("WhisperMessenger.UI.ContactsList.RowElements")
local RowTooltip = require("WhisperMessenger.UI.ContactsList.RowTooltip")
local FakeUI = require("tests.helpers.fake_ui")
local ItemQualityStub = require("tests.helpers.item_quality_stub")

-- A Battle.net friend's item link arrives without its quality colour; the
-- contact row preview and its tooltip show it coloured, like the bubble.

local BARE_GLOVES = "|Hitem:123::::|h[Gloves]|h"
local COLOURED = ItemQualityStub.RARE_HEX .. "|Hitem:123"

local function itemWithLink()
  local conversation = { messages = { { text = BARE_GLOVES, direction = "in", kind = "user" } } }
  return { conversationKey = "bnet::friend", displayName = "Friend", lastPreview = BARE_GLOVES, conversation = conversation }
end

local function test_row_preview_colours_bare_item_link()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(260, 400)
  local row = factory.CreateFrame("Frame", nil, parent)
  row.classIconFrame = factory.CreateFrame("Frame", nil, row)
  local item = itemWithLink()
  RowElements.createPreview(row, item, 260)
  RowElements.updatePreview(row, item, 260, false)
  local shown = tostring(row.preview.text)
  assert(string.find(shown, COLOURED, 1, true) ~= nil, "row preview colours the item link, got " .. shown)
end

local function test_row_tooltip_colours_bare_item_link()
  local found = false
  for _, line in ipairs(RowTooltip.Lines(itemWithLink(), false)) do
    found = found or string.find(tostring(line.text), COLOURED, 1, true) ~= nil
  end
  assert(found, "tooltip last line colours the item link")
end

return function()
  ItemQualityStub.WithRareItems(function()
    test_row_preview_colours_bare_item_link()
    test_row_tooltip_colours_bare_item_link()
  end)
end
