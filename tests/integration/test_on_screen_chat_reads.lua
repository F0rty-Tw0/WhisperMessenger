local SeenWorld = require("tests.helpers.seen_world")

-- A chat counts as read exactly when the player can see it: not while its tab
-- is left for one with no chat open.

local LAST = SeenWorld.LAST
local CLASSIC = { compactLayout = false }

local function openLast(runtime)
  runtime.toggle()
  SeenWorld.Select(runtime, LAST)
end

local function assertRead(runtime, seen)
  local unread = runtime.store.conversations[LAST].unreadCount
  local sent = table.concat(seen, ", ")
  assert(unread == 0 and sent == SeenWorld.LAST_SEEN, "sent [" .. sent .. "], Jaina unread " .. unread)
end

local function test_a_whisper_on_a_tab_with_no_chat_open_stays_unread_until_its_tab_returns()
  SeenWorld.Run(CLASSIC, function(runtime, seen)
    openLast(runtime)
    runtime.window.setTabMode("groups")
    SeenWorld.Receive(runtime, LAST)
    assert(runtime.isConversationOpen(LAST) == false, "the whisper is on the other tab")
    SeenWorld.AssertUnseen(runtime, seen, "")
    runtime.window.setTabMode("whispers")
    assertRead(runtime, seen)
  end)
end

local function test_a_group_chat_on_its_own_tab_counts_as_open()
  SeenWorld.Run(CLASSIC, function(runtime)
    runtime.toggle()
    local guildKey = SeenWorld.OpenGuild(runtime)
    assert(runtime.isConversationOpen(guildKey) == true, "the guild chat is on screen")
  end)
end

return function()
  test_a_whisper_on_a_tab_with_no_chat_open_stays_unread_until_its_tab_returns()
  test_a_group_chat_on_its_own_tab_counts_as_open()
end
