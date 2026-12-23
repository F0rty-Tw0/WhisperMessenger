local FakeUI = require("tests.helpers.fake_ui")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local NearbyChat = require("WhisperMessenger.Core.NearbyChat")
local Localization = require("WhisperMessenger.Locale.Localization")
local Store = require("WhisperMessenger.Model.ConversationStore")

local OWN_KEY = "channel::arthas-area52::nearby"
local ALT_KEY = "channel::thrall-draenor::nearby"

local function newRuntime(enabledChannels)
  local function now()
    return 100
  end
  return {
    localProfileId = "arthas-area52",
    store = Store.New({ maxConversations = 2 }, now),
    accountState = { settings = { enabledChannels = enabledChannels } },
  }
end

local function countRows(runtime)
  local count = 0
  for _ in pairs(runtime.store.conversations) do
    count = count + 1
  end
  return count
end

local function putRow(runtime, key, fields)
  local record = Store.NewRecord(key, { channel = "CHANNEL", displayName = "old name" })
  for name, value in pairs(fields or {}) do
    record[name] = value
  end
  runtime.store.conversations[key] = record
  return record
end

local function oneMessage()
  return { { id = "1", kind = "user", direction = "in", text = "hi", sentAt = 1 } }
end

-- Logs in with a stand-in window; returns the row names, by key, that existed
-- when the window was built.
local function boot(options)
  local savedWindowRuntime = package.loaded["Core.Bootstrap.WindowRuntime"]
  local savedUIParent = _G.UIParent
  local rowsAtWindowBuild
  package.loaded["Core.Bootstrap.WindowRuntime"] = {
    Create = function(windowOptions)
      rowsAtWindowBuild = {}
      for key, conversation in pairs(windowOptions.runtime.store.conversations) do
        rowsAtWindowBuild[key] = conversation.displayName
      end
      return {
        getIcon = function() end,
        getWindow = function() end,
        isWindowVisible = function()
          return false
        end,
      }
    end,
  }
  local factory = FakeUI.NewFactory()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  local ok, err = pcall(Bootstrap.Initialize, factory, options)
  package.loaded["Core.Bootstrap.WindowRuntime"] = savedWindowRuntime
  _G.UIParent = savedUIParent
  assert(ok, err)
  return rowsAtWindowBuild
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_is_ticked_reads_only_true
  do
    assert(NearbyChat.IsTicked(newRuntime({ nearby = true })) == true, "true is ticked")
    assert(NearbyChat.IsTicked(newRuntime({ nearby = false })) == false, "false is unticked")
    assert(NearbyChat.IsTicked(newRuntime({})) == false, "undecided is unticked")
    assert(NearbyChat.IsTicked(newRuntime(nil)) == false, "no table is unticked")
  end

  -- test_ticked_creates_the_own_row
  do
    local runtime = newRuntime({ nearby = true })
    NearbyChat.Sync(runtime)
    local row = runtime.store.conversations[OWN_KEY]
    assert(NearbyChat.Key(runtime) == OWN_KEY, "key of the own row")
    assert(countRows(runtime) == 1 and row ~= nil, "one row at the own key")
    assert(row.conversationKey == OWN_KEY and row.channel == "CHANNEL", "a channel chat")
    assert(row.displayName == "Nearby", "named Nearby, got " .. tostring(row.displayName))
    assert(row.ownerProfileId == "arthas-area52", "owned by this character")
    assert(#row.messages == 0, "no messages")
  end

  -- test_creating_the_row_at_the_chat_limit_keeps_every_chat
  do
    local runtime = newRuntime({ nearby = true })
    putRow(runtime, "wow::WOW::jaina-proudmoore", { messages = oneMessage() })
    putRow(runtime, "wow::WOW::anduin-stormrage", { messages = oneMessage() })
    NearbyChat.Sync(runtime)
    local conversations = runtime.store.conversations
    assert(conversations["wow::WOW::jaina-proudmoore"] ~= nil, "first chat kept")
    assert(conversations["wow::WOW::anduin-stormrage"] ~= nil, "second chat kept")
    assert(countRows(runtime) == 3, "three rows in all")
  end

  -- test_the_chat_limit_skips_the_row_until_its_first_line
  do
    local runtime = newRuntime({ nearby = true })
    local store = runtime.store
    local conversations = store.conversations
    local function append(key, sentAt)
      Store.AppendIncoming(store, key, { id = key .. sentAt, kind = "user", direction = "in", text = "hi", sentAt = sentAt })
      Store.ApplyRetention(store, 100, nil)
    end
    putRow(runtime, "wow::WOW::jaina-proudmoore", { messages = oneMessage(), lastActivityAt = 10 })
    putRow(runtime, "wow::WOW::anduin-stormrage", { messages = oneMessage(), lastActivityAt = 20 })
    NearbyChat.Sync(runtime)
    Store.ApplyRetention(store, 100, nil)
    assert(conversations[OWN_KEY] ~= nil, "empty Nearby row kept at the limit")
    assert(countRows(runtime) == 3, "both whispers kept, got " .. countRows(runtime))

    append("wow::WOW::varian-wrynn", 30)
    assert(conversations["wow::WOW::jaina-proudmoore"] == nil, "oldest whisper evicted")
    assert(conversations[OWN_KEY] ~= nil and countRows(runtime) == 3, "Nearby row and two whispers left")

    append(OWN_KEY, 40)
    assert(conversations["wow::WOW::anduin-stormrage"] == nil, "a used Nearby row counts")
    assert(conversations[OWN_KEY] ~= nil and countRows(runtime) == 2, "Nearby row and one whisper left")

    append("wow::WOW::varian-wrynn", 50)
    append("wow::WOW::uther-lightbringer", 60)
    assert(conversations[OWN_KEY] == nil and countRows(runtime) == 2, "the oldest chat goes, also when it is Nearby")
  end

  -- test_a_second_sync_keeps_the_row_and_its_messages
  do
    local runtime = newRuntime({ nearby = true })
    NearbyChat.Sync(runtime)
    local row = runtime.store.conversations[OWN_KEY]
    local messages = oneMessage()
    row.messages = messages
    NearbyChat.Sync(runtime)
    assert(countRows(runtime) == 1 and runtime.store.conversations[OWN_KEY] == row, "still the same row")
    assert(row.messages == messages and #messages == 1, "messages untouched")
  end

  -- test_unticked_removes_the_own_empty_row
  do
    local runtime = newRuntime({ nearby = false })
    putRow(runtime, OWN_KEY)
    local removedKey
    runtime.store.onConversationRemoved = function(key)
      removedKey = key
    end
    NearbyChat.Sync(runtime)
    assert(countRows(runtime) == 0, "empty row removed")
    assert(removedKey == OWN_KEY, "removed through the store, so an open chat is closed")
  end

  -- test_unticked_keeps_a_row_the_player_used
  for reason, fields in pairs({
    message = { messages = oneMessage() },
    draft = { draft = "hello" },
    pinned = { pinned = true },
    muted = { muted = true },
  }) do
    local runtime = newRuntime({ nearby = false })
    local row = putRow(runtime, OWN_KEY, fields)
    NearbyChat.Sync(runtime)
    assert(runtime.store.conversations[OWN_KEY] == row, "row kept because of: " .. reason)
  end

  -- test_another_characters_empty_row_is_removed
  do
    local runtime = newRuntime({ nearby = true })
    putRow(runtime, ALT_KEY, { ownerProfileId = "thrall-draenor" })
    NearbyChat.Sync(runtime)
    assert(runtime.store.conversations[ALT_KEY] == nil, "empty alt row removed")
    assert(runtime.store.conversations[OWN_KEY] ~= nil, "own row stays")
  end

  -- test_another_characters_row_with_history_is_kept_and_named
  do
    local runtime = newRuntime({ nearby = true })
    local row = putRow(runtime, ALT_KEY, { ownerProfileId = "thrall-draenor", messages = oneMessage() })
    NearbyChat.Sync(runtime)
    assert(runtime.store.conversations[ALT_KEY] == row, "alt row with history kept")
    assert(row.displayName == "Nearby", "alt row named, got " .. tostring(row.displayName))
    assert(row.ownerProfileId == "thrall-draenor", "still the alt's row")
  end

  -- test_a_custom_channel_named_nearby_is_left_alone
  do
    local runtime = newRuntime({ nearby = false })
    local row = putRow(runtime, "channel::arthas-area52::c:nearby")
    NearbyChat.Sync(runtime)
    assert(runtime.store.conversations["channel::arthas-area52::c:nearby"] == row, "custom channel kept")
    assert(row.displayName == "old name", "custom channel not renamed")
  end

  -- test_a_language_change_renames_every_nearby_row
  do
    local runtime = newRuntime({ nearby = true })
    putRow(runtime, ALT_KEY, { messages = oneMessage() })
    NearbyChat.Sync(runtime)
    Localization.Configure({ language = "deDE" })
    NearbyChat.Sync(runtime)
    Localization.Configure({ language = "enUS" })
    local conversations = runtime.store.conversations
    assert(conversations[OWN_KEY].displayName == "In der Nähe", "own row in German")
    assert(conversations[ALT_KEY].displayName == "In der Nähe", "alt row in German")
  end

  -- test_missing_enabled_channels_creates_nothing
  do
    local runtime = newRuntime(nil)
    NearbyChat.Sync(runtime)
    assert(countRows(runtime) == 0, "no row without the setting")
  end

  -- test_bare_runtimes_are_ignored
  do
    NearbyChat.Sync({ store = { config = {} }, localProfileId = "arthas-area52" })
    local runtime = newRuntime({ nearby = true })
    runtime.localProfileId = nil
    NearbyChat.Sync(runtime)
    assert(countRows(runtime) == 0, "no row without a character")
  end

  -- test_login_syncs_before_the_window_is_built
  do
    local rows = boot({
      localProfileId = "arthas-area52",
      accountState = {
        schemaVersion = 1,
        conversations = {},
        settings = { firstRunTipShown = true, interfaceLanguage = "deDE", enabledChannels = { nearby = true } },
      },
      characterState = { window = {}, icon = {} },
    })
    Localization.Configure({ language = "enUS" })
    assert(rows[OWN_KEY] == "In der Nähe", "named own row at login, got " .. tostring(rows[OWN_KEY]))
  end
end
