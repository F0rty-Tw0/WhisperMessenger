local PublicApi = require("WhisperMessenger.Core.PublicApi")
local SeenWorld = require("tests.helpers.seen_world")

-- The messenger is closed with one whisper open last, that player writes
-- again, then something opens the messenger on another chat or an addon page.
-- The player never saw the new line: no "Seen" goes out and it stays unread.

local LAST, TARGET = SeenWorld.LAST, SeenWorld.TARGET
local LAYOUTS = { classic = { compactLayout = false }, compact = { compactLayout = true } }

-- Ways to open the messenger on the target chat.
local OPENS = {
  preview = function(runtime)
    assert(runtime.icon.openShownPreview() == true, "the preview opens its chat")
  end,
  ["auto-open"] = function(runtime)
    runtime.onAutoOpen(TARGET)
  end,
  ["auto-open outgoing"] = function(runtime)
    runtime.accountState.settings.autoOpenOutgoing = true
    assert(runtime.onAutoOpenOutgoing(TARGET) == true)
  end,
  ["reply key"] = function(runtime)
    assert(runtime.autoOpenHooks.onReplyTell() == true)
  end,
  -- In combat the reply hook declines, so the command opens the chat itself.
  ["reply command in combat"] = function(runtime)
    rawset(_G, "InCombatLockdown", function()
      return true
    end)
    _G.SlashCmdList.WHISPERMESSENGER_REPLY()
  end,
  OpenConversation = function(runtime)
    assert(PublicApi.Build(runtime).OpenConversation("Arthas-Area52") == true)
  end,
}

local function openPage(runtime)
  local api = PublicApi.Build(runtime)
  assert(api.RegisterPanel("page", { title = "Page", onShow = function() end }) == true)
  assert(api.ShowPanel("page") == true)
end

local function run(name, settings, body)
  local ok, err = pcall(SeenWorld.Run, settings, body)
  assert(ok, name .. ": " .. tostring(err))
end

local function assertOnTarget(runtime)
  assert(runtime.activeConversationKey == TARGET, "on " .. tostring(runtime.activeConversationKey))
  assert(runtime.store.conversations[TARGET].unreadCount == 0, "the opened chat is read")
end

return function()
  for layout, settings in pairs(LAYOUTS) do
    for closing, close in pairs(SeenWorld.CLOSINGS) do
      local where = ", " .. layout .. ", closed " .. closing

      -- test_opening_on_another_chat_leaves_the_last_chat_unread_and_unseen
      for path, open in pairs(OPENS) do
        run(path .. where, settings, function(runtime, seen)
          close(runtime)
          SeenWorld.Receive(runtime, LAST)
          SeenWorld.Receive(runtime, TARGET)
          open(runtime)
          SeenWorld.AssertUnseen(runtime, seen, SeenWorld.TARGET_SEEN)
          assertOnTarget(runtime)
        end)
      end

      -- test_opening_on_an_addon_page_leaves_the_last_chat_unread_and_unseen
      run("addon page" .. where, settings, function(runtime, seen)
        close(runtime)
        SeenWorld.Receive(runtime, LAST)
        openPage(runtime)
        SeenWorld.AssertUnseen(runtime, seen, "")
      end)
    end
  end

  -- test_toggle_onto_a_newer_unread_whisper_leaves_the_last_chat_unread_and_unseen
  for _, closing in ipairs({ "on the Whispers tab", "before a reload" }) do
    run("toggle, closed " .. closing, LAYOUTS.classic, function(runtime, seen)
      SeenWorld.CLOSINGS[closing](runtime)
      SeenWorld.Receive(runtime, LAST)
      SeenWorld.Receive(runtime, TARGET)
      runtime.store.conversations[TARGET].lastActivityAt = os.time() + 60
      runtime.toggle()
      SeenWorld.AssertUnseen(runtime, seen, SeenWorld.TARGET_SEEN)
      assertOnTarget(runtime)
    end)
  end
end
