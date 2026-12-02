local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local GameWhisperTab = ns.BootstrapWindowRuntimeGameWhisperTab or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GameWhisperTab")

-- Deletes chats from the store without refreshing the window, so a caller
-- removing many refreshes once.
local ChatRemoval = {}

function ChatRemoval.RemoveOne(runtime, accountState, key)
  if key == nil then
    return
  end
  local conversation = Store.Find(runtime.store, key)
  -- The store's removal hook drops the selection, pending reactions and
  -- session state kept for the key.
  Store.Remove(runtime.store, key)
  if type(accountState.settings) == "table" and accountState.settings.closeGameWhisperTab == true then
    GameWhisperTab.CloseFor(key, conversation)
  end
end

function ChatRemoval.RemoveChats(runtime, accountState, items)
  for _, item in ipairs(items or {}) do
    ChatRemoval.RemoveOne(runtime, accountState, item.conversationKey)
  end
end

ns.BootstrapWindowRuntimeChatRemoval = ChatRemoval

return ChatRemoval
