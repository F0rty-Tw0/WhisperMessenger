local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local Guards = ns.PublicApiGuards or require("WhisperMessenger.Core.PublicApi.Guards")

local GroupChatOpen = {}

-- An icon click with no whisper waiting: opener(contacts) opens the messenger
-- on the first group chat the icons count. Same refusals as PreviewOpen.
-- runtime members are read at click time: they are bound after this is built.
-- Returns true when a chat was opened.
function GroupChatOpen.Create(options)
  local runtime = options.runtime
  local selectConversation = options.selectConversation

  return function(contacts)
    if Guards.IsRefused(runtime) then
      return false
    end

    local conversationKey = BadgeFilter.FirstIconGroupKey(contacts)
    if conversationKey == nil then
      return false
    end

    runtime.ensureWindow()
    local window = runtime.window
    -- The tab changes before the window shows, so the whisper open on the
    -- Whispers tab never comes on screen and does not count as seen. The
    -- Whispers tab remembers that whisper as it is left. Every counted group
    -- chat lives on the Groups tab (channel chats never count on the icons),
    -- and the key keeps the tab from selecting its last chat, which would mark
    -- that one read.
    if window and window.setTabMode then
      window.setTabMode("groups", conversationKey)
    end
    runtime.setWindowVisible(true, { selectionFollows = true })
    if window and window.hidePanel then
      window.hidePanel(true)
    end
    selectConversation(conversationKey)

    return true
  end
end

ns.BootstrapWindowRuntimeGroupChatOpen = GroupChatOpen

return GroupChatOpen
