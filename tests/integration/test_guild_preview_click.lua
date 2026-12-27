-- A click on the widget preview opens the chat the card shows, guild chat
-- included, and the guild card's icon.
local ConversationKey = require("WhisperMessenger.Core.Ingest.GroupChatIngest.ConversationKey")
local FindUI = require("tests.helpers.find_ui")
local Rig = require("tests.helpers.guild_preview_rig")
local Theme = require("WhisperMessenger.UI.Theme")

local GUILD, WHISPER = Rig.GUILD, Rig.WHISPER

local function clickCard(runtime)
  local card = runtime.icon.previewFrame
  card:GetScript("OnMouseUp")(card, "LeftButton")
end

local function assertOpen(runtime, key, tab, message)
  assert(runtime.isWindowVisible(), message .. ": the messenger is open")
  assert(runtime.activeConversationKey == key, message .. ": expected " .. key .. ", got " .. tostring(runtime.activeConversationKey))
  assert(runtime.window.getTabMode() == tab, message .. ": expected the tab " .. tab .. ", got " .. runtime.window.getTabMode())
end

local function inCombat(body)
  local saved = rawget(_G, "InCombatLockdown")
  rawset(_G, "InCombatLockdown", function()
    return true
  end)
  local ok, err = pcall(body)
  rawset(_G, "InCombatLockdown", saved)
  assert(ok, err)
end

local function withoutGuildName(rig)
  rig.guildName = nil
end

-- The next lines are stored, but no card is redrawn for them.
local function holdRedraws(runtime)
  runtime.scheduleIncomingRefresh = function() end
  runtime.scheduleWhisperRefresh = function() end
  runtime.refreshWindow = function() end
end

return function()
  -- test_the_card_opens_its_own_chat_after_a_newer_line_arrived
  Rig.Run(nil, function(rig, runtime)
    rig.whisper("Hello!")
    holdRedraws(runtime)
    rig.guild("Newer")
    rig.expect("Hello!", "not redrawn yet")
    clickCard(runtime)
    assertOpen(runtime, WHISPER, "whispers", "whisper card, newer guild line")
  end)
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Raid at eight")
    holdRedraws(runtime)
    rig.whisper("Newer")
    rig.expect("Raid at eight", "not redrawn yet")
    clickCard(runtime)
    assertOpen(runtime, GUILD, "groups", "guild card, newer whisper")
  end)

  -- test_a_guild_card_opens_the_guild_chat_from_closed_and_clears
  for _, compact in ipairs({ false, true }) do
    Rig.Run({ compactLayout = compact }, function(rig, runtime)
      rig.guild("Raid at eight")
      clickCard(runtime)
      assertOpen(runtime, GUILD, "groups", "from closed")
      assert(rig.chat().unreadCount == 0, "the guild chat is read")
      rig.expect(nil, "the card is gone")
    end)
  end

  -- test_a_guild_card_opens_the_guild_chat_from_the_open_whispers_tab
  Rig.Run(nil, function(rig, runtime)
    runtime.toggle()
    assert(runtime.window.getTabMode() == "whispers")
    runtime.window.setOptionsVisible(true)
    rig.guild("Raid at eight")
    rig.expect("Raid at eight", "settings cover the whispers")
    clickCard(runtime)
    assertOpen(runtime, GUILD, "groups", "from Whispers")
  end)

  -- test_a_guild_card_over_an_open_messenger_leaves_an_unread_whisper_card
  Rig.Run(nil, function(rig, runtime)
    rig.openOnParty()
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    clickCard(runtime)
    assertOpen(runtime, GUILD, "groups", "from the party chat")
    rig.expect("Hello!", "the whisper was never dismissed")
  end)

  -- test_the_widget_button_opens_the_guild_card_before_an_older_whisper
  Rig.Run(nil, function(rig, runtime)
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    FindUI.click(runtime.icon.frame)
    assertOpen(runtime, GUILD, "groups", "button click")
    assert(rig.chat(WHISPER).unreadCount == 3, "the whisper stays unread")
  end)

  -- test_a_guild_card_click_is_refused_in_combat_while_closed
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Raid at eight")
    inCombat(function()
      clickCard(runtime)
    end)
    assert(not runtime.isWindowVisible(), "nothing opens in combat")
    rig.expect("Raid at eight", "the card stays")
  end)

  -- test_a_guild_card_click_in_combat_works_with_the_messenger_open
  Rig.Run(nil, function(rig, runtime)
    rig.openOnParty()
    rig.guild("Raid at eight")
    inCombat(function()
      clickCard(runtime)
    end)
    assertOpen(runtime, GUILD, "groups", "in combat, already open")
  end)

  -- test_a_guild_card_click_is_refused_under_content_restrictions
  for _, restricted in ipairs({ "isCompetitiveContent", "isMythicLockdown" }) do
    Rig.Run(nil, function(rig, runtime)
      rig.guild("Raid at eight")
      runtime[restricted] = function()
        return true
      end
      clickCard(runtime)
      assert(not runtime.isWindowVisible(), "nothing opens under " .. restricted)
      assert(rig.chat().unreadCount == 1, "the line stays unread")
    end)
  end

  -- test_the_button_opens_the_guild_card_where_a_card_click_is_refused
  for _, compact in ipairs({ false, true }) do
    for _, refused in ipairs({ "combat", "isCompetitiveContent", "isMythicLockdown" }) do
      Rig.Run({ compactLayout = compact }, function(rig, runtime)
        rig.whisper("Hello!")
        rig.guild("Raid at eight")
        local function click()
          FindUI.click(runtime.icon.frame)
        end
        if refused == "combat" then
          inCombat(click)
        else
          runtime[refused] = function()
            return true
          end
          click()
        end
        assertOpen(runtime, GUILD, "groups", "button click, " .. refused)
        assert(rig.chat(WHISPER).unreadCount == 3, "the whisper stays unread, " .. refused)
      end)
    end
  end

  -- test_the_minimap_button_opens_its_guild_card_before_an_older_whisper
  for _, compact in ipairs({ false, true }) do
    Rig.Run({ compactLayout = compact, iconMode = "minimap" }, function(rig, runtime)
      rig.whisper("Hello!")
      rig.guild("Raid at eight")
      rig.expectOn(rig.minimap, "Raid at eight", "minimap card")
      FindUI.click(rig.minimap.frame)
      assertOpen(runtime, GUILD, "groups", "minimap button")
      assert(rig.chat(WHISPER).unreadCount == 3, "the whisper stays unread")
    end)
  end

  -- test_the_button_opens_the_waiting_whisper_once_the_guild_card_is_closed
  Rig.Run(nil, function(rig, runtime)
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    rig.close()
    FindUI.click(runtime.icon.frame)
    assertOpen(runtime, WHISPER, "whispers", "no card shows")
  end)

  -- test_after_a_guild_card_the_widget_still_opens_a_waiting_whisper
  Rig.Run(nil, function(rig, runtime)
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    clickCard(runtime)
    runtime.toggle()
    rig.expect(nil, "closing the messenger clears the cards")
    FindUI.click(runtime.icon.frame)
    assertOpen(runtime, WHISPER, "whispers", "widget click after Guild")
  end)

  -- test_the_login_card_opens_the_named_guild_after_the_name_arrived
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    rig.guildName = "Knights"
    rig.guildEvent()
    clickCard(runtime)
    assertOpen(runtime, GUILD, "groups", "card redrawn for the named chat")
  end, withoutGuildName)
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    holdRedraws(runtime)
    rig.guildName = "Knights"
    rig.guild("First named line")
    rig.expect("Early line", "not redrawn yet")
    clickCard(runtime)
    assertOpen(runtime, GUILD, "groups", "card still drawn for the login chat")
    assert(#rig.chat().messages == 2, "both lines are in the named chat")
  end, withoutGuildName)

  -- test_the_login_card_opens_the_unnamed_chat_before_the_name_arrives
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    local pending = assert(runtime.store.pendingGuildKey)
    clickCard(runtime)
    assertOpen(runtime, pending, "groups", "the name is not known yet")
  end, withoutGuildName)

  -- test_the_widget_leaves_a_renamed_guild_for_a_waiting_whisper
  Rig.Run({ showWidgetMessagePreview = false }, function(rig, runtime)
    rig.guild("Early line")
    runtime.guildChat.openGuildKey(runtime.store.pendingGuildKey)
    rig.guildName = "Knights"
    rig.guildEvent()
    runtime.toggle()
    assert(runtime.guildChat.isGuildSelected(), "the renamed guild chat is still the selected one")
    FindUI.click(runtime.icon.frame)
    assertOpen(runtime, WHISPER, "whispers", "widget click after the rename")
  end, withoutGuildName)

  -- test_the_key_of_a_renamed_chat_is_never_given_to_the_next_guild
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    local pending = assert(runtime.store.pendingGuildKey)
    rig.guildName = "Knights"
    rig.guildEvent()
    assert(ConversationKey.Follow(runtime, pending) == GUILD, "the old key leads to the named guild")
    rig.guildName = nil
    rig.guild("Next guild")
    assert(runtime.store.pendingGuildKey ~= pending, "the next guild's chat gets a key of its own")
    assert(ConversationKey.Follow(runtime, pending) == GUILD, "the old key still leads to the first guild")
  end, withoutGuildName)

  -- test_a_guild_card_shows_the_guild_icon_only_without_a_class
  Rig.Run(nil, function(rig, runtime)
    runtime.playerInfoByGUID = function(guid)
      if guid == "Player-1-Thrall-Area52" then
        return "Shaman", "SHAMAN", "Orc", "Orc"
      end
    end
    local function iconShown(path)
      return FindUI.find(runtime.icon.previewFrame, function(node)
        return node.texturePath == path
      end) ~= nil
    end
    rig.guild("Who am I?", { sender = "Unknown-Area52" })
    assert(iconShown(Theme.ChannelIcon("GUILD")), "the guild icon of the Groups list")
    rig.guild("For the Horde", { sender = "Thrall-Area52" })
    assert(iconShown(Theme.ClassIcon("SHAMAN")), "the sender's class icon")
  end)
end
