local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- An addon panel hides the chat panes while the window stays shown, and the
-- settings window can sit over them when there is no room beside the
-- messenger. Either way the selected chat may not be on screen, so a whisper
-- to it is not read, shows its preview and unread number, and sends no receipt.
local ChatCover = {}

--- True when the window says its chat is not readable (isChatReadable), or,
-- for a window without that method, that its chat panes are hidden. A window
-- with neither method (or no window) counts as readable.
function ChatCover.IsCovered(window)
  if window == nil then
    return false
  end
  if type(window.isChatReadable) == "function" then
    return window.isChatReadable() == false
  end
  return type(window.isConversationPaneShown) == "function" and window.isConversationPaneShown() == false
end

-- Skip intermediate selections while clearing panels. The caller selects the target.
function ChatCover.ShowTab(window, mode, key)
  if not window then
    return
  end
  if window.hidePanel then
    window.hidePanel(true)
  end
  if window.setTabMode then
    window.setTabMode(mode, key)
  end
end

--- Window callback for "the chat panes came back on screen": selecting the
-- active chat marks it read, refreshes every surface and syncs receipts. A
-- hidden window ignores it (closing the window closes the panel first).
function ChatCover.OnUncovered(options)
  local runtime = options.runtime
  local isWindowVisible = options.isWindowVisible
  local selectConversation = options.selectConversation

  return function()
    local conversationKey = runtime.activeConversationKey
    if conversationKey == nil or not isWindowVisible() then
      return
    end
    selectConversation(conversationKey)
  end
end

ns.BootstrapWindowCoordinatorChatCover = ChatCover
return ChatCover
