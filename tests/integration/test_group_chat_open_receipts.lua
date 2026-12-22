local CompactRuntime = require("tests.helpers.compact_runtime")
local Rig = require("tests.helpers.unread_counts_rig")
local TabParts = require("tests.helpers.tab_toggle_parts")
local LivePresence = require("WhisperMessenger.Model.LivePresence")

-- An icon click that opens a waiting guild chat while the whisper that was open
-- last has a new line: the other player must not be told it was seen.

local WHISPER_KEY = CompactRuntime.KEY
local SEEN = "1|S|in1"

-- The payloads the addon sends from here on.
local function recordAddonMessages(runtime)
  local payloads = {}
  runtime.chatApi = {
    RegisterAddonMessagePrefix = function()
      return true
    end,
    SendAddonMessage = function(_prefix, payload)
      payloads[#payloads + 1] = payload
      return true
    end,
  }
  return payloads
end

local function countSeen(payloads)
  local count = 0
  for _, payload in ipairs(payloads) do
    if payload == SEEN then
      count = count + 1
    end
  end
  return count
end

local function closeMessenger(runtime)
  runtime.toggle()
  assert(not runtime.isWindowVisible(), "the messenger is closed")
end

local function closeOnTheWhisper(runtime)
  runtime.toggle()
  CompactRuntime.ClickRow(runtime, WHISPER_KEY)
  closeMessenger(runtime)
end

-- An empty Groups tab leaves the whisper as the active chat.
local function closeOnTheGroupsTab(runtime)
  runtime.toggle()
  CompactRuntime.ClickRow(runtime, WHISPER_KEY)
  runtime.window.setTabMode("groups")
  closeMessenger(runtime)
end

-- After a reload the last chat is still the active one and no window exists.
local function reloadOnTheWhisper(runtime)
  runtime.store.conversations[WHISPER_KEY].unreadCount = 0
  runtime.activeConversationKey = WHISPER_KEY
  assert(runtime.window == nil, "no window yet")
end

-- A guild chat with a line in it before the messenger closes is already in the
-- window's own list at the click; without it the list has yet to hear of it.
local function withReadGuildChat(leave)
  return function(runtime)
    Rig.GuildLine(runtime)
    leave(runtime)
    runtime.store.conversations[Rig.GUILD_KEY].unreadCount = 0
  end
end

local function clickWhispersTab(runtime)
  local tab = TabParts.whispers(runtime.window.tabToggle).btn
  tab.scripts.OnClick(tab)
  CompactRuntime.FinishSlide(runtime)
end

-- leave(runtime) puts the messenger away; check(runtime, payloads) runs after
-- the icon click opened the guild chat.
local function runCase(label, compact, leave, check)
  local settings = {
    compactLayout = compact,
    unreadCountWhispers = "list",
    unreadCountGuild = "widget",
    showWidgetMessagePreview = false,
  }
  Rig.Run(settings, function(runtime)
    local payloads = recordAddonMessages(runtime)
    LivePresence.RecordPeer(runtime, WHISPER_KEY)
    leave(runtime)

    local whisper = runtime.store.conversations[WHISPER_KEY]
    if runtime.window then
      CompactRuntime.ReceiveWhisper(runtime)
    else
      whisper.unreadCount = 1
    end
    whisper.messages[#whisper.messages].wireId = "in1"
    Rig.GuildLine(runtime)
    assert(whisper.unreadCount == 1, label .. ": the whisper waits, got " .. whisper.unreadCount)

    Rig.ClickIcon(runtime)
    assert(runtime.isWindowVisible(), label .. ": the messenger opens")
    assert(countSeen(payloads) == 0, label .. ": no Seen for a whisper nobody read")
    assert(whisper.unreadCount == 1, label .. ": the whisper stays unread, got " .. whisper.unreadCount)
    assert(runtime.window.getTabMode() == "groups", label .. ": on the Groups tab")
    assert(runtime.window.conversation._selectedConversationKey == Rig.GUILD_KEY, label .. ": the guild chat is on screen")
    assert(runtime.store.conversations[Rig.GUILD_KEY].unreadCount == 0, label .. ": the guild chat is read")
    check(runtime, payloads)
  end)
end

local LEAVES = {
  { label = "closed on the whisper", run = closeOnTheWhisper },
  { label = "closed on the whisper, guild chat known", run = withReadGuildChat(closeOnTheWhisper) },
  { label = "closed on the empty Groups tab", run = closeOnTheGroupsTab },
  { label = "after a reload", run = reloadOnTheWhisper },
}

return function()
  for _, leave in ipairs(LEAVES) do
    -- test_classic_sends_no_seen_and_the_whispers_tab_comes_back_to_the_whisper
    runCase("classic, " .. leave.label, false, leave.run, function(runtime, payloads)
      clickWhispersTab(runtime)
      assert(runtime.activeConversationKey == WHISPER_KEY, leave.label .. ": the Whispers tab comes back to the whisper")
      assert(countSeen(payloads) == 1, leave.label .. ": reading it sends the Seen")
    end)

    -- test_compact_sends_no_seen_and_the_guild_chat_fills_the_window
    runCase("compact, " .. leave.label, true, leave.run, function(runtime, payloads)
      assert(runtime.window.contentPane.shown and not runtime.window.contactsPane.shown, leave.label .. ": the chat fills the window")
      clickWhispersTab(runtime)
      CompactRuntime.ClickRow(runtime, WHISPER_KEY)
      assert(countSeen(payloads) == 1, leave.label .. ": reading it sends the Seen")
    end)
  end
end
