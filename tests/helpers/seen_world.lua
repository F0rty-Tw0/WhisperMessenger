local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local GroupChatIngest = require("WhisperMessenger.Core.Ingest.GroupChatIngest")
local LivePresence = require("WhisperMessenger.Model.LivePresence")

-- The real runtime with two addon users, Jaina (the chat open last) and
-- Arthas (the chat to open), and a record of every "Seen" sent to them.
local SeenWorld = {}

SeenWorld.LAST = CompactRuntime.OTHER
SeenWorld.TARGET = CompactRuntime.KEY
SeenWorld.LAST_SEEN = "1|S|last1>Jaina-Area52"
SeenWorld.TARGET_SEEN = "1|S|target1>Arthas-Area52"

local NAMES = { [SeenWorld.LAST] = "Jaina-Area52", [SeenWorld.TARGET] = "Arthas-Area52" }
local WIRE_IDS = { [SeenWorld.LAST] = "last1", [SeenWorld.TARGET] = "target1" }
local LINE_IDS = { [SeenWorld.LAST] = 101, [SeenWorld.TARGET] = 102 }

function SeenWorld.FinishSlide(runtime)
  if runtime.window and runtime.window.compactViewport then
    CompactRuntime.FinishSlide(runtime)
  end
end

-- One live whisper; its sender runs the addon, so it can be told "Seen".
function SeenWorld.Receive(runtime, key)
  local lineID = LINE_IDS[key]
  -- stylua: ignore
  EventBridge.RouteLiveEvent(
    runtime, runtime.refreshWindow, "CHAT_MSG_WHISPER", "hello", NAMES[key],
    "", "", "", 0, 0, "", 0, lineID, lineID, "Player-1-" .. lineID
  )
  local messages = runtime.store.conversations[key].messages
  messages[#messages].wireId = WIRE_IDS[key]
  LivePresence.RecordPeer(runtime, key)
end

local function recordSeen(runtime)
  local seen = {}
  runtime.chatApi = {
    RegisterAddonMessagePrefix = function()
      return true
    end,
    SendAddonMessage = function(_prefix, payload, _channel, target)
      if string.sub(payload, 1, 4) == "1|S|" then
        seen[#seen + 1] = payload .. ">" .. target
      end
      return true
    end,
  }
  return seen
end

function SeenWorld.Select(runtime, key)
  assert(runtime.window.selectConversation(key), "opens " .. key)
  SeenWorld.FinishSlide(runtime)
end

-- Opens the guild chat on the Groups tab and returns its key.
function SeenWorld.OpenGuild(runtime)
  local _, guild = GroupChatIngest.HandleEvent(runtime, "CHAT_MSG_GUILD", {
    text = "Hi all",
    playerName = "Thrall-Area52",
    guid = "Player-1-THRALL",
    lineID = 1,
  })
  runtime.refreshWindow()
  runtime.window.setTabMode("groups")
  SeenWorld.Select(runtime, guild.conversationKey)
  return guild.conversationKey
end

-- How the messenger was closed, always with Jaina's whisper open last.
SeenWorld.CLOSINGS = {
  ["on the Whispers tab"] = function(runtime)
    runtime.toggle()
    SeenWorld.Select(runtime, SeenWorld.LAST)
    runtime.toggle()
  end,
  ["on the Groups tab"] = function(runtime)
    runtime.toggle()
    SeenWorld.Select(runtime, SeenWorld.LAST)
    SeenWorld.OpenGuild(runtime)
    runtime.toggle()
  end,
  ["before a reload"] = function(runtime)
    runtime.activeConversationKey = SeenWorld.LAST
    assert(runtime.window == nil, "no window is built yet")
  end,
}

-- body(runtime, seen) on a fresh boot, out of combat.
function SeenWorld.Run(settings, body)
  local saved = rawget(_G, "InCombatLockdown")
  rawset(_G, "InCombatLockdown", function()
    return false
  end)
  local ok, err = pcall(CompactRuntime.Run, settings, function(runtime)
    body(runtime, recordSeen(runtime))
  end)
  rawset(_G, "InCombatLockdown", saved)
  assert(ok, err)
end

-- Jaina's new line stays unread, and only `expected` was sent.
function SeenWorld.AssertUnseen(runtime, seen, expected)
  SeenWorld.FinishSlide(runtime)
  local unread = runtime.store.conversations[SeenWorld.LAST].unreadCount
  local sent = table.concat(seen, ", ")
  assert(sent == expected and unread == 1, "sent [" .. sent .. "], Jaina unread " .. unread)
end

return SeenWorld
