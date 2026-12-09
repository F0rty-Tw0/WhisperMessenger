local ConversationPane = require("WhisperMessenger.UI.ConversationPane")
local TranscriptView = require("WhisperMessenger.UI.ConversationPane.TranscriptView")
local ItemLinkColor = require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")
local FakeUI = require("tests.helpers.fake_ui")

-- After a /reload the game has not loaded item data yet, so a bubble draws a
-- Battle.net item link white. When the data arrives the pane rebuilds its
-- bubbles so the link gets its quality colour.

return function()
  local factory = FakeUI.NewFactory()
  local savedItem = _G.C_Item
  _G.C_Item = {
    GetItemQualityByID = function()
      return nil
    end,
  }

  local parent = factory.CreateFrame("Frame", "Parent", nil)
  parent:SetSize(600, 420)
  local messages = { { id = "m1", direction = "in", text = "|Hitem:4768::::|h[Adept's Gloves]|h", sentAt = 1 } }
  local view = ConversationPane.Create(factory, parent, { displayName = "MrGank", channel = "BN" }, { messages = messages })

  local savedRender = ConversationPane.RenderTranscript
  local renderedWith
  ConversationPane.RenderTranscript = function(transcript, allMessages, renderOptions)
    renderedWith = renderOptions
    return savedRender(transcript, allMessages, renderOptions)
  end

  -- Marks the item as one a bubble waits for.
  ItemLinkColor.Apply("|Hitem:4768::::|h[Adept's Gloves]|h")
  ItemLinkColor.HandleItemInfo(4768, true)

  ConversationPane.RenderTranscript = savedRender
  _G.C_Item = savedItem

  -- test_loaded_item_data_rebuilds_every_bubble
  assert(renderedWith == TranscriptView.FORCE_RENDER, "expected a forced re-render, got " .. tostring(renderedWith))
  assert(view.transcript._allMessages ~= nil, "transcript keeps its messages")
end
