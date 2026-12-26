local Bootstrap = require("WhisperMessenger.Bootstrap")
local SeenWorld = require("tests.helpers.seen_world")

-- This character was left on the Groups tab, then group chats were turned off
-- on another one.
local function runOnSavedGroupsTab(body)
  local initialize = Bootstrap.Initialize
  Bootstrap.Initialize = function(factory, options)
    options.characterState.contactsTabMode = "groups"
    return initialize(factory, options)
  end
  local ok, err = pcall(SeenWorld.Run, { compactLayout = false, showGroupChats = false }, body)
  Bootstrap.Initialize = initialize
  assert(ok, err)
end

local function test_an_opened_whisper_stays_on_screen_and_read_when_a_line_arrives()
  runOnSavedGroupsTab(function(runtime)
    runtime.toggle()
    SeenWorld.Select(runtime, SeenWorld.LAST)
    SeenWorld.Receive(runtime, SeenWorld.LAST)
    local shown = runtime.window.conversation._selectedContact
    local shownKey = shown and shown.conversationKey
    local unread = runtime.store.conversations[SeenWorld.LAST].unreadCount
    assert(shownKey == SeenWorld.LAST and unread == 0, "chat shown: " .. tostring(shownKey) .. ", unread " .. unread)
  end)
end

return function()
  test_an_opened_whisper_stays_on_screen_and_read_when_a_line_arrives()
end
