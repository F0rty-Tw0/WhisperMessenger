local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local EventRouter = require("WhisperMessenger.Core.EventRouter")
local World = require("tests.helpers.character_merge_world")

-- Lua 5.1 (CI) has no `table.unpack`; Lua 5.3+ has no global `unpack`.
local unpackArgs = table.unpack or unpack

-- With the game's "New Whispers: New Tab" option, the game opens (and on a
-- sent whisper selects) a temporary whisper tab for the partner, keyed by the
-- line's sender. While WhisperMessenger hides whispers from the game chat
-- that tab stays blank, so it is closed on the next frame.

local WHISPER_ARGS = { "hello", "Arthas", "", "", "", "", "", "", "", "", 1, "Player-1-ABC" }
-- A Battle.net line's sender is the account name the game shows, |K…|k.
local BNET_ARGS = { "hello", "|Kq7|k", "", "", "", "", "", "", "", "", 1, "Player-1-DEF", 42 }

local GLOBALS = { "CHAT_FRAMES", "ChatFrame11", "FCF_PopInWindow", "C_Timer", "C_BattleNet", "InCombatLockdown" }

-- Every stub is a rawset: no field of _G is assigned in source form.
local function stubGlobals(frame, poppedIn, queue)
  rawset(_G, "CHAT_FRAMES", { "ChatFrame11" })
  rawset(_G, "ChatFrame11", frame)
  rawset(_G, "FCF_PopInWindow", function(closedFrame)
    poppedIn[#poppedIn + 1] = closedFrame
  end)
  rawset(_G, "C_Timer", {
    After = function(_delay, callback)
      if queue then
        queue[#queue + 1] = callback
      else
        callback()
      end
    end,
  })
  rawset(_G, "C_BattleNet", {
    GetAccountInfoByID = function(id)
      return id == 42 and { accountName = "|Kq7|k", battleTag = "Friend#1234" } or nil
    end,
  })
  rawset(_G, "InCombatLockdown", function()
    return false
  end)
end

-- options.queue: timers wait in it instead of running at once; the tab is
-- closed (FCF_PopInWindow still stubbed) only by running them via flush().
local function route(eventName, args, options)
  local saved = {}
  for _, name in ipairs(GLOBALS) do
    saved[name] = rawget(_G, name)
  end
  local poppedIn = {}
  stubGlobals(options.frame, poppedIn, options.queue)

  local runtime = options.runtime
    or {
      store = { conversations = {}, config = {} },
      localProfileId = "me",
      now = function()
        return 100
      end,
      availabilityByGUID = {},
      accountState = { settings = {} },
      pendingOutgoing = {},
    }
  runtime.isHidingWhispers = function()
    return options.hiding
  end
  local ok, err = pcall(EventBridge.RouteLiveEvent, runtime, nil, eventName, unpackArgs(args))
  local countBeforeFlush = #poppedIn
  if options.beforeFlush then
    options.beforeFlush()
  end
  if options.queue then
    for _, callback in ipairs(options.queue) do
      callback()
    end
  end

  for _, name in ipairs(GLOBALS) do
    rawset(_G, name, saved[name])
  end
  assert(ok, tostring(err))
  return poppedIn, countBeforeFlush
end

local function whisperTab(chatType, chatTarget, isTemporary)
  return { isTemporary = isTemporary, inUse = true, chatType = chatType, chatTarget = chatTarget }
end

return function()
  -- test_sent_whisper_closes_blank_game_tab_while_hiding
  do
    local frame = whisperTab("WHISPER", "Arthas", true)
    local poppedIn = route("CHAT_MSG_WHISPER_INFORM", WHISPER_ARGS, { frame = frame, hiding = true })
    assert(#poppedIn == 1 and poppedIn[1] == frame, "blank game tab popped in, got " .. #poppedIn)
  end

  -- test_received_whisper_closes_blank_game_tab_while_hiding
  do
    local frame = whisperTab("WHISPER", "Arthas", true)
    local poppedIn = route("CHAT_MSG_WHISPER", WHISPER_ARGS, { frame = frame, hiding = true })
    assert(#poppedIn == 1 and poppedIn[1] == frame, "blank game tab popped in, got " .. #poppedIn)
  end

  -- test_blank_game_tab_closes_on_the_next_frame
  -- The game makes the tab while it handles the same event, maybe after us.
  do
    local frame = whisperTab("WHISPER", "Arthas", true)
    local poppedIn, countBeforeFlush = route("CHAT_MSG_WHISPER_INFORM", WHISPER_ARGS, { frame = frame, hiding = true, queue = {} })
    assert(countBeforeFlush == 0, "nothing closes during the event, got " .. countBeforeFlush)
    assert(#poppedIn == 1 and poppedIn[1] == frame, "the timer closes the tab, got " .. #poppedIn)
  end

  -- test_tab_stays_when_hiding_stops_before_the_next_frame
  -- e.g. a Mythic+ run starts: the game chat shows whispers again, so its
  -- whisper tab is the player's to keep.
  do
    local options = { frame = whisperTab("WHISPER", "Arthas", true), hiding = true, queue = {} }
    function options.beforeFlush()
      options.hiding = false
    end
    local poppedIn = route("CHAT_MSG_WHISPER_INFORM", WHISPER_ARGS, options)
    assert(#poppedIn == 0, "tab may show the whisper, so it stays, got " .. #poppedIn)
  end

  -- test_whisper_the_router_drops_still_closes_its_blank_tab
  -- e.g. a hidden addon greeting: hidden from game chat, never stored.
  do
    local handleEvent = EventRouter.HandleEvent
    rawset(EventRouter, "HandleEvent", function()
      return nil
    end)
    local frame = whisperTab("WHISPER", "Arthas", true)
    local ok, poppedIn = pcall(route, "CHAT_MSG_WHISPER", WHISPER_ARGS, { frame = frame, hiding = true })
    rawset(EventRouter, "HandleEvent", handleEvent)
    assert(ok, tostring(poppedIn))
    assert(#poppedIn == 1 and poppedIn[1] == frame, "dropped whisper's tab popped in, got " .. #poppedIn)
  end

  -- test_game_tab_stays_when_whispers_show_in_game_chat
  do
    local poppedIn = route("CHAT_MSG_WHISPER_INFORM", WHISPER_ARGS, { frame = whisperTab("WHISPER", "Arthas", true), hiding = false })
    assert(#poppedIn == 0, "tab shows the whisper, so it stays")
  end

  -- test_player_made_chat_window_stays
  do
    local poppedIn = route("CHAT_MSG_WHISPER_INFORM", WHISPER_ARGS, { frame = whisperTab("WHISPER", "Arthas", false), hiding = true })
    assert(#poppedIn == 0, "non-temporary window is never closed")
  end

  -- test_battle_net_sent_whisper_closes_blank_bn_tab
  do
    local frame = whisperTab("BN_WHISPER", "|Kq7|k", true)
    local poppedIn = route("CHAT_MSG_BN_WHISPER_INFORM", BNET_ARGS, { frame = frame, hiding = true })
    assert(#poppedIn == 1 and poppedIn[1] == frame, "blank Battle.net tab popped in, got " .. #poppedIn)
  end

  -- test_merged_character_whisper_closes_the_characters_game_tab
  -- The line lands in the Battle.net chat, but the game opened a character tab.
  for _, eventName in ipairs({ "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM" }) do
    local runtime = World.MergedState()
    local frame = whisperTab("WHISPER", World.NAME, true)
    local args = { "hi", World.NAME, "", "", "", "", "", "", "", "", 1, "Player-1" }
    local poppedIn = route(eventName, args, { frame = frame, hiding = true, runtime = runtime })
    assert(runtime.store.conversations[World.B] ~= nil and runtime.store.conversations[World.K] == nil, "line lands in the Battle.net chat")
    assert(#poppedIn == 1 and poppedIn[1] == frame, eventName .. ": character tab popped in, got " .. #poppedIn)
  end
end
