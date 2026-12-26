local FakeUI = require("tests.helpers.fake_ui")
local IncomingPreview = require("WhisperMessenger.UI.ToggleIcon.IncomingPreview")
local ItemQualityStub = require("tests.helpers.item_quality_stub")

-- A Battle.net friend's item link the game has not loaded yet draws white on
-- the widget's card; it gets its quality colour once the item arrives.

local GLOVES = "|Hitem:123::::|h[Gloves]|h"
local COLOURED = ItemQualityStub.RARE_HEX .. GLOVES .. "|r"

local function newPreview()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  parent:SetSize(48, 48)
  return IncomingPreview.Create(factory, parent, {})
end

local function test_shown_card_colours_the_link_once_the_item_loads()
  ItemQualityStub.WithUnloadedItems(function(load)
    local preview = newPreview()
    preview.setIncomingPreview("Friend", "look " .. GLOVES, "MAGE")
    load(123)
    assert(preview.messageLabel.text == "look " .. COLOURED, "card: " .. tostring(preview.messageLabel.text))
  end)
end

local function test_dismissed_card_stays_hidden_when_the_item_loads()
  ItemQualityStub.WithUnloadedItems(function(load)
    local preview = newPreview()
    preview.setIncomingPreview("Friend", GLOVES, "MAGE")
    preview.setIncomingPreview(nil, nil, nil)
    load(123)
    assert(preview.frame.shown == false and preview.messageLabel.text == "", "card came back: " .. tostring(preview.messageLabel.text))
  end)
end

return function()
  test_shown_card_colours_the_link_once_the_item_loads()
  test_dismissed_card_stays_hidden_when_the_item_loads()
end
