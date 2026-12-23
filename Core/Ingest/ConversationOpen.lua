local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Whether a chat is on screen now. A chat stays selected while the window is
-- closed or settings or a panel cover it, so the window's own answer wins when
-- it gives one; without it, the selected chat counts as open.
local ConversationOpen = {}

function ConversationOpen.Is(state, conversationKey)
  if state.isConversationOpen then
    return state.isConversationOpen(conversationKey) == true
  end
  return state.activeConversationKey == conversationKey
end

ns.IngestConversationOpen = ConversationOpen
return ConversationOpen
