local ChannelType = require("WhisperMessenger.Model.Identity.ChannelType")
local TabSelectionMemory = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.TabSelectionMemory")

local function makeItem(channel, key, displayName)
  return { channel = channel, conversationKey = key, displayName = displayName }
end

-- Groups last had party::a, Whispers is the open tab. Returns the memory, the
-- keys selected since then, and a count of pane clears.
local function groupsLastHadParty()
  local contacts = {
    makeItem(ChannelType.WHISPER, "wow::jaina", "Jaina"),
    makeItem(ChannelType.PARTY, "party::a", "Party"),
    makeItem(ChannelType.GUILD, "guild::x", "Guild"),
  }
  local active
  local selected, cleared = {}, { count = 0 }
  local memory = TabSelectionMemory.Create({
    getSelectedConversationKey = function()
      return active
    end,
    getCurrentContacts = function()
      return contacts
    end,
    handleContactSelected = function(item)
      active = item.conversationKey
      selected[#selected + 1] = active
    end,
    refreshSelection = function()
      active = nil
      cleared.count = cleared.count + 1
    end,
  })
  memory.onSelect(contacts[2])
  memory.onTabModeSwapSelection("groups", "whispers")
  selected[1] = nil
  cleared.count = 0
  return memory, selected, cleared
end

local function test_a_tab_swap_with_a_target_opens_the_target_not_the_last_chat()
  local memory, selected = groupsLastHadParty()
  memory.onTabModeSwapSelection("whispers", "groups", "guild::x")
  assert(#selected == 1 and selected[1] == "guild::x", "party::a is never selected, so it stays unread")
end

local function test_the_target_becomes_the_tabs_last_chat()
  local memory, selected = groupsLastHadParty()
  memory.onTabModeSwapSelection("whispers", "groups", "guild::x")
  memory.onTabModeSwapSelection("groups", "whispers")
  memory.onTabModeSwapSelection("whispers", "groups")
  assert(selected[#selected] == "guild::x" and #selected == 2, "the target is restored, got " .. table.concat(selected, ","))
end

local function test_a_target_missing_from_the_list_clears_the_pane()
  local memory, selected, cleared = groupsLastHadParty()
  memory.onTabModeSwapSelection("whispers", "groups", "guild::gone")
  assert(#selected == 0 and cleared.count == 1, "nothing is selected, got " .. table.concat(selected, ","))
end

local function test_a_swap_without_a_target_still_restores_the_last_chat()
  local memory, selected = groupsLastHadParty()
  memory.onTabModeSwapSelection("whispers", "groups")
  assert(#selected == 1 and selected[1] == "party::a", "the last chat is restored, got " .. table.concat(selected, ","))
end

return function()
  test_a_tab_swap_with_a_target_opens_the_target_not_the_last_chat()
  test_the_target_becomes_the_tabs_last_chat()
  test_a_target_missing_from_the_list_clears_the_pane()
  test_a_swap_without_a_target_still_restores_the_last_chat()

  local contacts = {
    makeItem(ChannelType.WHISPER, "wow::WOW::Jaina", "Jaina"),
    makeItem(ChannelType.WHISPER, "wow::WOW::Thrall", "Thrall"),
    makeItem(ChannelType.PARTY, "PARTY::1", "Party"),
    makeItem(ChannelType.INSTANCE_CHAT, "INSTANCE::1", "Instance"),
  }

  local activeKey = "wow::WOW::Jaina"
  local currentContacts = contacts

  local function handleContactSelected(item)
    activeKey = item and item.conversationKey or nil
  end

  local memory = TabSelectionMemory.Create({
    getSelectedConversationKey = function()
      return activeKey
    end,
    getCurrentContacts = function()
      return currentContacts
    end,
    handleContactSelected = handleContactSelected,
    refreshSelection = function()
      activeKey = nil
    end,
  })

  memory.onTabModeSwapSelection("whispers", "groups")
  assert(activeKey == nil, "groups should clear when no remembered selection exists")

  memory.onSelect(contacts[3])
  assert(activeKey == "PARTY::1", "party should become active after group select")

  memory.onTabModeSwapSelection("groups", "whispers")
  assert(activeKey == "wow::WOW::Jaina", "whisper selection should restore on return")

  memory.onSelect(contacts[2])
  assert(activeKey == "wow::WOW::Thrall", "thrall should become active after whisper select")

  memory.onTabModeSwapSelection("whispers", "groups")
  assert(activeKey == "PARTY::1", "group selection should restore on return")

  memory.onTabModeSwapSelection("groups", "whispers")
  assert(activeKey == "wow::WOW::Thrall", "latest whisper selection should restore on return")

  -- test_channels_tab_remembers_its_own_selection
  local trade = { channel = ChannelType.CHANNEL, conversationKey = "CHANNEL::trade", displayName = "Trade", inChannelsTab = true }
  currentContacts[#currentContacts + 1] = trade
  memory.onTabModeSwapSelection("whispers", "channels")
  assert(activeKey == nil, "channels should clear when no remembered selection exists")
  memory.onSelect(trade)
  memory.onTabModeSwapSelection("channels", "groups")
  assert(activeKey == "PARTY::1", "groups keeps its own selection, not the channel chat")
  memory.onTabModeSwapSelection("groups", "channels")
  assert(activeKey == "CHANNEL::trade", "channel selection should restore on return")

  -- test_accepted_request_is_not_restored_on_the_requests_tab
  do
    -- Accepting moves the chat to Whispers; Requests then shows its empty
    -- state instead of the remembered chat.
    local stranger = makeItem(ChannelType.WHISPER, "wow::WOW::Chaos", "Chaos")
    stranger.isRequest = true
    local selected = nil
    local requestMemory = TabSelectionMemory.Create({
      getSelectedConversationKey = function()
        return selected
      end,
      getCurrentContacts = function()
        return { stranger }
      end,
      handleContactSelected = function(item)
        selected = item and item.conversationKey or nil
      end,
      refreshSelection = function()
        selected = nil
      end,
    })
    requestMemory.onSelect(stranger)
    stranger.isRequest = nil
    requestMemory.onTabModeSwapSelection("requests", "whispers")
    selected = nil
    requestMemory.onTabModeSwapSelection("whispers", "requests")
    assert(selected == nil, "Requests must not reopen a chat that moved to Whispers")

    -- The moved chat is forgotten for good, not just skipped once.
    stranger.isRequest = true
    requestMemory.onTabModeSwapSelection("requests", "whispers")
    requestMemory.onTabModeSwapSelection("whispers", "requests")
    assert(selected == nil, "Requests forgot the moved chat")
  end
end
