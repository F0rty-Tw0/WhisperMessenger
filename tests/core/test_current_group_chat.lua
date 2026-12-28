local GroupChatIngest = require("WhisperMessenger.Core.Ingest.GroupChatIngest")
local LifecycleHandlers = require("WhisperMessenger.Core.Bootstrap.LifecycleHandlers")
local RuntimeFactory = require("WhisperMessenger.Core.Bootstrap.RuntimeFactory")
local SavedState = require("WhisperMessenger.Persistence.SavedState")
local SettingReactions = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.SettingReactions")
local GroupSendPolicy = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GroupSendPolicy")
local DataBuilder = require("WhisperMessenger.UI.ContactsList.DataBuilder")
local Store = require("WhisperMessenger.Model.ConversationStore")

-- Joining a group gives it a chat to write in before anyone has said a word.
return function()
  local HOME, INSTANCE = 1, 2
  local GLOBALS = { "time", "date", "IsInGroup", "IsInRaid", "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE" }
  local saved = {}
  for _, name in ipairs(GLOBALS) do
    saved[name] = rawget(_G, name)
  end

  local clock = 1000000
  local grouped, raid = {}, {}
  rawset(_G, "date", saved.date or os.date)
  rawset(_G, "time", function()
    return clock
  end)
  rawset(_G, "LE_PARTY_CATEGORY_HOME", HOME)
  rawset(_G, "LE_PARTY_CATEGORY_INSTANCE", INSTANCE)
  rawset(_G, "IsInGroup", function(category)
    return grouped[category] == true
  end)
  rawset(_G, "IsInRaid", function(category)
    if category == nil then
      return raid[HOME] == true or raid[INSTANCE] == true
    end
    return raid[category] == true
  end)

  local PROFILE = "arthas-area52"
  local GUID = "Party-1-0000000000000001"
  local PARTY_KEY = "party::" .. PROFILE .. "::1::" .. GUID
  local RAID_KEY = "raid::" .. PROFILE .. "::1::" .. GUID
  local INSTANCE_KEY = "instance::" .. PROFILE .. "::2::" .. GUID

  local function setup(options)
    grouped, raid = {}, {}
    local accountState, characterState = SavedState.Initialize(nil, nil, PROFILE)
    local runtimeOptions = {
      now = function()
        return clock
      end,
      localPlayerGuid = "Player-1-42",
      chatApi = { SendChatMessage = function() end },
    }
    for field, value in pairs(options or {}) do
      runtimeOptions[field] = value
    end
    local runtime = RuntimeFactory.CreateRuntimeState(accountState, characterState, PROFILE, runtimeOptions)
    local refreshes = { count = 0 }
    runtime.refreshWindow = function()
      refreshes.count = refreshes.count + 1
    end
    return { runtime = runtime }, runtime.store.conversations, refreshes
  end

  local deps = {
    getContentDetector = function() end,
    getPresenceCache = function() end,
  }

  local function fire(Bootstrap, event, ...)
    LifecycleHandlers.Handle(Bootstrap, event, deps, ...)
  end

  local function join(Bootstrap, category)
    grouped[category] = true
    fire(Bootstrap, "GROUP_JOINED", category, GUID)
  end

  local function leave(Bootstrap, category)
    grouped[category] = nil
    fire(Bootstrap, "GROUP_LEFT", category, GUID)
  end

  local function say(Bootstrap, lineID)
    GroupChatIngest.HandleEvent(Bootstrap.runtime, "CHAT_MSG_PARTY", {
      text = "hello",
      playerName = "Thrall-Area52",
      guid = "Player-1-77",
      lineID = lineID,
    })
  end

  local function countOf(conversations)
    local count = 0
    for _ in pairs(conversations) do
      count = count + 1
    end
    return count
  end

  -- test_joining_a_party_opens_a_writable_chat
  do
    local Bootstrap, conversations, refreshes = setup()
    join(Bootstrap, HOME)
    local chat = conversations[PARTY_KEY]
    assert(chat ~= nil, "joining a party must create its chat")
    assert(chat.channel == "PARTY" and chat.ownerProfileId == PROFILE, "the chat belongs to this character's party")
    assert(chat.unreadCount == 0, "an empty chat is not unread")
    assert(refreshes.count == 1, "the list redraws once, got " .. refreshes.count)
    local policy = GroupSendPolicy.Create({ runtime = Bootstrap.runtime })
    assert(policy.getNotice(chat) == nil, "the chat must accept messages, got " .. tostring(policy.getNotice(chat)))
  end

  -- test_first_line_lands_in_the_opened_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    say(Bootstrap, 1)
    assert(countOf(conversations) == 1 and #conversations[PARTY_KEY].messages == 1, "the first line uses the opened chat")
  end

  -- test_joining_an_instance_group_opens_the_instance_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, INSTANCE)
    assert(conversations[INSTANCE_KEY] and conversations[INSTANCE_KEY].channel == "INSTANCE_CHAT", "an instance group gets its chat")
    assert(countOf(conversations) == 1, "and nothing else")
  end

  -- test_unused_party_chat_becomes_the_raid_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    raid[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[RAID_KEY] and conversations[RAID_KEY].channel == "RAID", "converting to a raid opens the raid chat")
    assert(conversations[PARTY_KEY] == nil, "the unused party chat goes away")
  end

  -- test_used_party_chat_survives_raid_conversion
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    say(Bootstrap, 2)
    raid[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[RAID_KEY] and conversations[PARTY_KEY], "party history stays next to the raid chat")
  end

  -- test_roster_updates_do_not_redraw_an_open_chat
  do
    local Bootstrap, _, refreshes = setup()
    join(Bootstrap, HOME)
    refreshes.count = 0
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(refreshes.count == 0, "nothing changed, nothing redraws")
  end

  -- test_roster_update_keeps_the_unused_instance_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, INSTANCE)
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[INSTANCE_KEY] ~= nil, "still in the instance group: its chat stays")
  end

  -- test_party_in_a_battleground_raid_keeps_its_party_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    raid[INSTANCE] = true
    join(Bootstrap, INSTANCE)
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[PARTY_KEY] and conversations[INSTANCE_KEY], "the party and the battleground each have a chat")
    assert(conversations[RAID_KEY] == nil, "a battleground raid is not the player's own raid")
  end

  -- test_roster_update_before_the_join_opens_one_chat
  do
    local Bootstrap, conversations = setup()
    grouped[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    join(Bootstrap, HOME)
    assert(conversations[PARTY_KEY] and countOf(conversations) == 1, "one chat, whatever event comes first")
  end

  -- test_rejoining_the_same_group_reopens_its_chat_and_redraws
  do
    local Bootstrap, conversations, refreshes = setup()
    join(Bootstrap, HOME)
    say(Bootstrap, 4)
    leave(Bootstrap, HOME)
    refreshes.count = 0
    join(Bootstrap, HOME)
    assert(conversations[PARTY_KEY].leftGroup == nil, "the same group's chat is writable again")
    assert(refreshes.count == 1, "the reopened chat redraws once, got " .. refreshes.count)
  end

  -- test_deleted_chat_stays_deleted_until_the_next_join
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    Store.Remove(Bootstrap.runtime.store, PARTY_KEY)
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    fire(Bootstrap, "PLAYER_ENTERING_WORLD")
    assert(conversations[PARTY_KEY] == nil, "a chat the player deleted must not come back by itself")
    join(Bootstrap, HOME)
    assert(conversations[PARTY_KEY] ~= nil, "joining again opens it again")
  end

  -- test_rejoining_a_raid_opens_its_deleted_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    raid[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    Store.Remove(Bootstrap.runtime.store, RAID_KEY)
    raid[HOME] = nil
    leave(Bootstrap, HOME)
    -- The join can come before the game says it is a raid.
    join(Bootstrap, HOME)
    raid[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[RAID_KEY] ~= nil, "joining again opens the raid chat too")
  end

  -- test_deleted_chat_that_a_line_created_stays_deleted
  do
    local Bootstrap, conversations = setup()
    grouped[HOME] = true
    Bootstrap.runtime.groupPartyGUIDsByCategory[HOME] = GUID
    say(Bootstrap, 5)
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    Store.Remove(Bootstrap.runtime.store, PARTY_KEY)
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[PARTY_KEY] == nil, "deleting a used chat holds too")
  end

  -- test_chat_that_aged_out_opens_again
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    say(Bootstrap, 6)
    clock = clock + 48 * 3600
    Store.ApplyRetention(Bootstrap.runtime.store, clock)
    assert(conversations[PARTY_KEY] == nil, "two silent days age the chat out")
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[PARTY_KEY] ~= nil, "still in the party: there is a chat to write in")
  end

  -- test_raid_turned_back_into_a_party_gets_its_party_chat_back
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    raid[HOME] = true
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    raid[HOME] = nil
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations[PARTY_KEY] and conversations[RAID_KEY] == nil, "the party chat replaces the unused raid chat")
  end

  -- test_leaving_removes_an_unused_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    leave(Bootstrap, HOME)
    assert(conversations[PARTY_KEY] == nil, "a chat nobody wrote in goes away on leave")
  end

  -- test_leaving_keeps_a_used_chat
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    say(Bootstrap, 3)
    leave(Bootstrap, HOME)
    assert(conversations[PARTY_KEY] and conversations[PARTY_KEY].leftGroup == true, "history stays, marked as left")
  end

  -- test_leaving_keeps_an_unsent_draft
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    conversations[PARTY_KEY].draft = "on my way"
    leave(Bootstrap, HOME)
    assert(conversations[PARTY_KEY] and conversations[PARTY_KEY].draft == "on my way", "typed text is never thrown away")
  end

  -- test_join_without_a_party_guid_opens_and_removes_the_plain_chat
  do
    local Bootstrap, conversations = setup()
    grouped[HOME] = true
    fire(Bootstrap, "GROUP_JOINED", HOME)
    assert(conversations["party::" .. PROFILE] ~= nil, "a client without party GUIDs gets a chat too")
    grouped[HOME] = nil
    fire(Bootstrap, "GROUP_ROSTER_UPDATE")
    assert(conversations["party::" .. PROFILE] == nil, "and it goes away unused")
  end

  -- test_reload_does_not_save_the_unused_chat_and_opens_it_again
  do
    local Bootstrap, conversations = setup()
    join(Bootstrap, HOME)
    fire(Bootstrap, "PLAYER_LOGOUT")
    assert(conversations[PARTY_KEY] == nil, "an unused chat must not show up on other characters")
    -- The game builds a new runtime from the saved variables.
    local old = Bootstrap.runtime
    Bootstrap.runtime = RuntimeFactory.CreateRuntimeState(old.accountState, old.characterState, PROFILE, { localPlayerGuid = "Player-1-42" })
    fire(Bootstrap, "PLAYER_ENTERING_WORLD")
    conversations = Bootstrap.runtime.store.conversations
    assert(conversations[PARTY_KEY] ~= nil, "still in the party after a reload: the chat is back")
  end

  -- test_no_chat_while_group_chats_are_off_and_one_when_turned_on
  do
    local Bootstrap, conversations = setup()
    local runtime = Bootstrap.runtime
    runtime.accountState.settings.showGroupChats = false
    join(Bootstrap, HOME)
    assert(countOf(conversations) == 0, "group chats off: no chat")
    runtime.accountState.settings.showGroupChats = true
    SettingReactions.TabVisibilitySetting.Apply(runtime, runtime.accountState.settings, "showGroupChats", true)
    assert(conversations[PARTY_KEY] ~= nil, "turning group chats on opens the current party's chat")
  end

  -- test_opening_a_chat_never_deletes_another_at_the_limit
  do
    local Bootstrap, conversations = setup({ maxConversations = 1 })
    conversations["wow::jaina"] = { channel = "WOW", messages = { { sentAt = clock, kind = "user" } }, lastActivityAt = clock }
    join(Bootstrap, HOME)
    assert(conversations["wow::jaina"] ~= nil, "an empty group chat must not push out a whisper")
  end

  -- test_new_chat_is_listed_above_older_groups
  do
    local Bootstrap, conversations = setup()
    conversations["party::" .. PROFILE .. "::1::Party-old"] = {
      channel = "PARTY",
      messages = {},
      lastActivityAt = clock - 60,
      leftGroup = true,
      ownerProfileId = PROFILE,
    }
    join(Bootstrap, HOME)
    local items = DataBuilder.BuildItemsForProfile(Bootstrap.runtime.accountState, PROFILE)
    assert(items[1].conversationKey == PARTY_KEY, "the current party is on top, got " .. tostring(items[1].conversationKey))
  end

  for _, name in ipairs(GLOBALS) do
    rawset(_G, name, saved[name])
  end
end
