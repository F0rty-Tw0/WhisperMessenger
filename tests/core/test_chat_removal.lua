local RuntimeFactory = require("WhisperMessenger.Core.Bootstrap.RuntimeFactory")
local ChatRemoval = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.ChatRemoval")
local WindowCallbacks = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.WindowCallbacks")

local NOW = os.time()
local JAINA = "wow::WOW::jaina"
local THRALL = "wow::WOW::thrall"
local ARTHAS = "wow::WOW::arthas"

local function chat(key)
  return { conversationKey = key, channel = "WOW", messages = {}, lastActivityAt = NOW }
end

-- A real runtime (the removal hook lives there) with three whisper chats.
-- Pinned chats are filtered before removal (DeleteAllButton.DeletableChats).
local function build(settings, activeKey)
  local accountState = {
    settings = settings or {},
    conversations = {
      [JAINA] = chat(JAINA),
      [THRALL] = chat(THRALL),
      [ARTHAS] = chat(ARTHAS),
    },
  }
  local characterState = { activeConversationKey = activeKey }
  local runtime = RuntimeFactory.CreateRuntimeState(accountState, characterState, "me", {
    now = function()
      return NOW
    end,
  })
  local refreshes = { count = 0 }
  local callbacks = WindowCallbacks.Create({
    runtime = runtime,
    accountState = accountState,
    characterState = characterState,
    refreshWindow = function()
      refreshes.count = refreshes.count + 1
    end,
  })
  return runtime, accountState, callbacks, refreshes, characterState
end

-- Game temporary whisper tabs for Jaina and Thrall; returns the frames closed.
local function withGameTabs(run)
  local savedFrames, savedClose = _G.CHAT_FRAMES, _G.FCF_Close
  local closed = {}
  _G.ChatFrame11 = { isTemporary = true, inUse = true, chatType = "WHISPER", chatTarget = "Jaina" }
  _G.ChatFrame12 = { isTemporary = true, inUse = true, chatType = "WHISPER", chatTarget = "Thrall" }
  _G.CHAT_FRAMES = { "ChatFrame11", "ChatFrame12" }
  rawset(_G, "FCF_Close", function(frame)
    closed[#closed + 1] = frame
  end)
  local ok, err = pcall(run)
  _G.CHAT_FRAMES, _G.ChatFrame11, _G.ChatFrame12 = savedFrames, nil, nil
  rawset(_G, "FCF_Close", savedClose)
  assert(ok, tostring(err))
  return closed
end

local function items(...)
  local list = {}
  for index, key in ipairs({ ... }) do
    list[index] = { conversationKey = key }
  end
  return list
end

return function()
  -- test_remove_chats_removes_exactly_the_given_keys
  do
    local runtime, accountState = build()

    ChatRemoval.RemoveChats(runtime, accountState, items(JAINA, THRALL))

    assert(runtime.store.conversations[JAINA] == nil, "Jaina's chat is removed")
    assert(runtime.store.conversations[THRALL] == nil, "Thrall's chat is removed")
    assert(runtime.store.conversations[ARTHAS] ~= nil, "a chat not in the list stays")
  end

  -- test_remove_chats_skips_nil_key
  do
    local runtime, accountState = build()
    local list = { { conversationKey = JAINA }, {}, { conversationKey = THRALL } }

    local ok, err = pcall(ChatRemoval.RemoveChats, runtime, accountState, list)

    assert(ok, tostring(err))
    assert(runtime.store.conversations[JAINA] == nil, "the chat before the hole is removed")
    assert(runtime.store.conversations[THRALL] == nil, "the chat after the hole is removed")
  end

  -- test_remove_chats_leaves_game_tabs_when_setting_off
  do
    local runtime, accountState = build({})
    local closed = withGameTabs(function()
      ChatRemoval.RemoveChats(runtime, accountState, items(JAINA, THRALL))
    end)

    assert(#closed == 0, "off by default: game tabs stay")
  end

  -- test_remove_chats_closes_game_tab_per_chat_when_setting_on
  do
    local runtime, accountState = build({ closeGameWhisperTab = true })
    local closed = withGameTabs(function()
      ChatRemoval.RemoveChats(runtime, accountState, items(JAINA, THRALL))
    end)

    assert(#closed == 2, "one game tab closed per chat, got " .. #closed)
  end

  -- test_on_delete_chats_refreshes_window_once
  do
    local runtime, _, callbacks, refreshes = build()

    callbacks.onDeleteChats(items(JAINA, THRALL, ARTHAS))

    assert(runtime.store.conversations[ARTHAS] == nil, "the chats are removed")
    assert(refreshes.count == 1, "one refresh for the batch, got " .. refreshes.count)
  end

  -- test_on_delete_chats_with_empty_list_refreshes_once
  do
    local _, _, callbacks, refreshes = build()

    local ok, err = pcall(callbacks.onDeleteChats, {})

    assert(ok, tostring(err))
    assert(refreshes.count == 1, "one refresh, got " .. refreshes.count)
  end

  -- test_on_delete_chats_clears_selection_of_removed_chat
  do
    local runtime, _, callbacks, _, characterState = build({}, THRALL)

    callbacks.onDeleteChats(items(JAINA, THRALL))

    assert(runtime.activeConversationKey == nil, "runtime selection is cleared")
    assert(characterState.activeConversationKey == nil, "saved selection is cleared")
  end
end
