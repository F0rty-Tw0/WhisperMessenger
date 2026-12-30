local FakeUI = require("tests.helpers.fake_ui")
local ContactsController = require("WhisperMessenger.UI.MessengerWindow.ContactsController")
local ScrollView = require("WhisperMessenger.UI.ScrollView")
local ItemQualityStub = require("tests.helpers.item_quality_stub")

-- A Battle.net friend's item link the game has not loaded yet draws white in
-- the chat list. A refresh skips rows whose contact did not change, so the
-- row recolours its preview itself once the item arrives.

local GLOVES = "|Hitem:123::::|h[Gloves]|h"
local COLOURED = ItemQualityStub.RARE_HEX .. GLOVES .. "|r"

local function contact(key, text)
  return { conversationKey = key, displayName = key, channel = "BN", lastPreview = text, lastActivityAt = 1, unreadCount = 0 }
end

-- The list showing "friend" (item link) and "other" (plain text); created
-- counts the frames its factory made.
local function newList()
  local factory = FakeUI.NewFactory()
  local created = { count = 0 }
  local createFrame = factory.CreateFrame
  factory.CreateFrame = function(...)
    created.count = created.count + 1
    return createFrame(...)
  end
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(260, 400)
  local view = ScrollView.Create(factory, parent, { width = 260, height = 400 })
  local contacts = { contact("friend", GLOVES), contact("other", "hello") }
  local list = ContactsController.Create(factory, view, contacts, {})
  list.refresh(contacts, "friend")
  return list, created
end

local function test_row_preview_colours_the_link_once_the_item_loads()
  ItemQualityStub.WithUnloadedItems(function(load)
    local list = newList()
    load(123)
    assert(list.rows[1].preview.text == COLOURED, "row preview: " .. tostring(list.rows[1].preview.text))
  end)
end

local function test_a_loaded_item_redraws_only_the_label_that_shows_it()
  ItemQualityStub.WithUnloadedItems(function(load)
    local list, created = newList()
    local framesBefore, drawn = created.count, {}
    for index, row in ipairs(list.rows) do
      local setText = row.preview.SetText
      row.preview.SetText = function(label, text)
        drawn[#drawn + 1] = index
        return setText(label, text)
      end
    end
    load(123)
    assert(table.concat(drawn, ",") == "1", "redrawn rows: " .. table.concat(drawn, ","))
    assert(created.count == framesBefore, "new frames: " .. created.count - framesBefore)
  end)
end

return function()
  test_row_preview_colours_the_link_once_the_item_loads()
  test_a_loaded_item_redraws_only_the_label_that_shows_it()
end
