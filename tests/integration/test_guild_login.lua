local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local Lifecycle = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local FindUI = require("tests.helpers.find_ui")
local Store = require("WhisperMessenger.Model.ConversationStore")
local ConversationKey = require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")

local function receive(runtime, id)
  EventBridge.RouteGroupEvent(runtime, "CHAT_MSG_GUILD", "Hello " .. id, "Jaina-Area52", "", "", "", "", 0, 0, "", 0, id, "Player-1-JAINA")
end

local function update(runtime)
  Lifecycle.Handle({ runtime = runtime }, "PLAYER_GUILD_UPDATE", {}, "player")
end

return function()
  local savedInfo, savedMembership = _G.GetGuildInfo, _G.IsInGuild
  local name, member = nil, true
  rawset(_G, "GetGuildInfo", function()
    return name
  end)
  rawset(_G, "IsInGuild", function()
    return member
  end)

  -- test_login_messages_appear_once_when_the_guild_name_becomes_available
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, 1)
    receive(runtime, 2)
    name = "Knights"
    update(runtime)
    update(runtime)
    local guild = assert(Store.Find(runtime.store, "guild::knights"), "early guild messages must follow the live guild")
    assert(#guild.messages == 2 and guild.unreadCount == 2)
    local button = FindUI.guildWidget()
    assert(FindUI.text(button, "2"), "the badge should include both lines")
    assert(not FindUI.text(button, "Hello 2"), "a roster refresh must not replay previews")
    FindUI.click(button)
    assert(guild.unreadCount == 0 and runtime.activeConversationKey == "guild::knights")
  end)

  -- test_first_named_message_merges_with_saved_guild_history_without_moving_legacy_lines
  name = nil
  CompactRuntime.Run(nil, function(runtime)
    local oldKey = "guild::" .. runtime.localProfileId
    local function seed(key, text)
      Store.AppendIncoming(runtime.store, key, { text = text, kind = "user", direction = "in", channel = "GUILD", sentAt = 0 })
    end
    seed(oldKey, "Old guild")
    seed("guild::knights", "Saved")
    receive(runtime, 3)
    name = "Knights"
    receive(runtime, 4)
    local guild = assert(Store.Find(runtime.store, "guild::knights"))
    assert(#guild.messages == 3 and guild.unreadCount == 3, "include this login and previously saved Knights history")
    local old = assert(Store.Find(runtime.store, oldKey))
    assert(#old.messages == 1 and old.messages[1].text == "Old guild", "leave unidentified history untouched")
  end)

  -- test_resolving_a_saved_guild_at_capacity_does_not_evict_an_unrelated_chat
  name = nil
  CompactRuntime.Run({ maxConversations = 3 }, function(runtime)
    local store = runtime.store
    store.conversations[CompactRuntime.KEY].lastActivityAt = os.time() - 60
    Store.AppendIncoming(store, "guild::knights", { channel = "GUILD", text = "Saved", sentAt = os.time() })
    receive(runtime, 6)
    name = "Knights"
    update(runtime)
    assert(Store.Find(store, CompactRuntime.KEY), "a temporary guild key must not evict the oldest whisper")
  end)

  -- test_a_new_guild_uses_a_history_slot_once_identified
  name = nil
  CompactRuntime.Run({ maxConversations = 2 }, function(runtime)
    local store = runtime.store
    store.conversations[CompactRuntime.KEY].lastActivityAt = os.time() - 60
    receive(runtime, 7)
    name = "Knights"
    update(runtime)
    assert(not Store.Find(store, CompactRuntime.KEY) and Store.Find(store, "guild::knights"))
  end)

  -- test_an_open_early_chat_stays_selected_when_the_name_arrives
  name = nil
  CompactRuntime.Run(nil, function(runtime)
    receive(runtime, 8)
    runtime.toggle()
    runtime.window.setTabMode("groups")
    assert(runtime.window.selectConversation("guild::" .. runtime.localProfileId))
    name = "Knights"
    update(runtime)
    receive(runtime, 9)
    assert(runtime.activeConversationKey == "guild::knights")
    local guild = assert(Store.Find(runtime.store, "guild::knights"))
    assert(guild.unreadCount == 0, "visible lines stay read")
  end)

  -- test_logout_keeps_unidentified_messages_in_character_history
  name = nil
  CompactRuntime.Run(nil, function(runtime)
    local key = "guild::" .. runtime.localProfileId
    Store.AppendIncoming(runtime.store, key, { channel = "GUILD", text = "Older", sentAt = 0 })
    receive(runtime, 10)
    ConversationKey.RefreshGuild(runtime, true)
    local fallback = assert(Store.Find(runtime.store, key))
    assert(#fallback.messages == 2)
    name = "Raiders"
    update(runtime)
    assert(not Store.Find(runtime.store, "guild::raiders"))
  end)

  -- test_leaving_before_resolution_never_assigns_old_messages_to_the_next_guild
  name = nil
  CompactRuntime.Run({ showGuildWidget = true }, function(runtime)
    receive(runtime, 5)
    member = false
    update(runtime)
    name, member = "Raiders", true
    update(runtime)
    assert(not Store.Find(runtime.store, "guild::raiders"))
    local fallback = assert(Store.Find(runtime.store, "guild::" .. runtime.localProfileId))
    assert(fallback.unreadCount == 1)
  end)
  -- test_login_collision_belongs_to_the_current_character_in_both_list_and_composer
  name = nil
  CompactRuntime.Run(nil, function(runtime)
    local policy = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GroupSendPolicy").Create({ runtime = runtime })
    local oldKey = "guild::" .. runtime.localProfileId
    Store.AppendIncoming(runtime.store, oldKey, { channel = "GUILD", text = "Last login", sentAt = os.time() })
    receive(runtime, 13)
    local pending = assert(runtime.store.pendingGuildKey)
    assert(pending ~= oldKey)
    runtime.toggle()
    runtime.window.setTabMode("groups")
    local item
    for _, row in ipairs(runtime.window.contacts.rows) do
      if row.item and row.item.conversationKey == pending then
        item = row.item
      end
    end
    assert(item and not item.ownerProfileId, "pending row looks foreign")
    assert(not policy.isForeignCharacterGroup(Store.Find(runtime.store, pending)), "pending chat is read-only")
  end)

  -- test_text_typed_immediately_after_guild_identification_stays_in_the_open_chat
  for _, compact in ipairs({ false, true }) do
    name = nil
    CompactRuntime.Run({ compactLayout = compact }, function(runtime)
      receive(runtime, 14)
      runtime.toggle()
      local window = runtime.window
      window.setTabMode("groups")
      assert(window.selectConversation(runtime.store.pendingGuildKey))
      CompactRuntime.FinishSlide(runtime)
      name = "Knights"
      update(runtime)
      local input = window.composer.input
      input:SetText("Ready to go")
      input.scripts.OnTextChanged(input)
      assert(Store.Find(runtime.store, "guild::knights").draft == "Ready to go", "draft lost on guild name resolution")
    end)
  end

  -- test_first_named_line_rebinds_the_composer_before_the_delayed_chat_refresh
  name = nil
  local savedTimer = _G.C_Timer
  rawset(_G, "C_Timer", { After = function() end })
  CompactRuntime.Run({ compactLayout = false }, function(runtime)
    receive(runtime, 15)
    runtime.toggle()
    local window = runtime.window
    window.setTabMode("groups")
    assert(window.selectConversation(runtime.store.pendingGuildKey))
    name = "Knights"
    receive(runtime, 16)
    local input = window.composer.input
    input:SetText("After first line")
    input.scripts.OnTextChanged(input)
    assert(Store.Find(runtime.store, "guild::knights").draft == "After first line", "draft lost before the timer ran")
  end)
  rawset(_G, "C_Timer", savedTimer)

  -- Types into the temporary login chat while the saved guild chat holds an
  -- older draft, then lets the guild name arrive.
  local function resolveWithSavedDraft(typed)
    name = nil
    local draft, shown
    CompactRuntime.Run({ compactLayout = false }, function(runtime)
      Store.AppendIncoming(runtime.store, "guild::knights", { channel = "GUILD", text = "Saved", sentAt = 0 })
      Store.Find(runtime.store, "guild::knights").draft = "Old draft"
      receive(runtime, 17)
      runtime.toggle()
      local window = runtime.window
      window.setTabMode("groups")
      assert(window.selectConversation(runtime.store.pendingGuildKey))
      local input = window.composer.input
      input:SetText(typed)
      input.scripts.OnTextChanged(input)
      name = "Knights"
      update(runtime)
      draft, shown = Store.Find(runtime.store, "guild::knights").draft, input:GetText()
    end)
    return draft, shown
  end

  -- test_text_typed_during_login_replaces_an_older_saved_draft
  local draft, shown = resolveWithSavedDraft("Typed just now")
  assert(draft == "Typed just now" and shown == "Typed just now", "typed text lost, kept " .. tostring(draft))

  -- test_an_empty_login_chat_keeps_the_saved_draft
  draft, shown = resolveWithSavedDraft("  ")
  assert(draft == "Old draft" and shown == "Old draft", "saved draft lost, kept " .. tostring(draft))

  rawset(_G, "GetGuildInfo", savedInfo)
  rawset(_G, "IsInGuild", savedMembership)
end
