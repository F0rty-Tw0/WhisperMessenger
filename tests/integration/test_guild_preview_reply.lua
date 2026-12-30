-- The reply box under a guild card.
local ConversationStore = require("WhisperMessenger.Model.ConversationStore")
local FindUI = require("tests.helpers.find_ui")
local Localization = require("WhisperMessenger.Locale.Localization")
local Rig = require("tests.helpers.guild_preview_rig")

local GUILD, WHISPER = Rig.GUILD, Rig.WHISPER

-- body(rig, runtime, box): replies on, and what the player sent in rig.sent.
local function run(body, before)
  Rig.Run({ widgetPreviewReply = true }, function(rig, runtime)
    rig.sent = {}
    runtime.chatApi = {
      SendChatMessage = function(text, channel)
        rig.sent[#rig.sent + 1] = channel .. ":" .. text
      end,
    }
    local box = {}
    local function input()
      return FindUI.find(runtime.icon.previewFrame, function(node)
        return node.frameType == "EditBox"
      end)
    end
    function box.type(text)
      input():SetFocus()
      input():SetText(text)
      input().scripts.OnTextChanged(input())
    end
    function box.blur()
      input():ClearFocus()
    end
    function box.enter()
      input().scripts.OnEnterPressed(input())
    end
    function box.text()
      return input():GetText()
    end
    body(rig, runtime, box)
  end, before)
end

local function withoutGuildName(rig)
  rig.guildName = nil
end

local function clickCard(runtime)
  local card = runtime.icon.previewFrame
  card:GetScript("OnMouseUp")(card, "LeftButton")
end

-- Types into the login card, then lets the guild name arrive.
local function typeDuringLogin(rig, box, text)
  rig.guild("Early line")
  box.type(text)
  rig.guildName = "Knights"
  rig.guildEvent()
  assert(box.text() == text, "the typed text stays in the box")
end

return function()
  -- test_text_that_could_not_be_sent_stays_in_the_box
  run(function(rig, runtime, box)
    rig.guild("Raid at eight")
    box.type("On my way")
    runtime.isCompetitiveContent = function()
      return true
    end
    box.enter()
    assert(#rig.sent == 0 and box.text() == "On my way", "nothing sent, nothing lost")
    assert(#rig.chat().messages == 1, "and nothing queued")
    rig.expect("Raid at eight", "the card stays")
  end)

  -- test_a_chat_lock_disables_the_reply_box_with_its_reason
  run(function(rig, runtime)
    runtime.isMythicLockdown = function()
      return true
    end
    rig.guild("Raid at eight")
    assert(FindUI.text(runtime.icon.previewFrame, Localization.Text("Mythic Lockdown")), "the reason shows in the box")
  end)

  -- test_a_guild_card_stays_while_a_reply_is_typed
  run(function(rig, _runtime, box)
    rig.guild("Raid at eight")
    box.type("On my")
    rig.whisper("Hello!")
    rig.expect("Raid at eight", "the card stays on guild")
    box.type("On my way")
    box.enter()
    assert(rig.sent[1] == "GUILD:On my way", "sent to guild, got " .. tostring(rig.sent[1]))
    rig.expect("Hello!", "the whisper that waited")
  end)

  -- test_a_reply_typed_for_a_guild_the_player_left_never_reaches_the_next_one
  run(function(rig, _runtime, box)
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    box.type("Only for Knights")
    rig.inGuild, rig.guildName = false, nil
    rig.guildEvent()
    rig.inGuild, rig.guildName = true, "Raiders"
    rig.guildEvent()
    box.enter()
    assert(#rig.sent == 0, "sent to the wrong guild: " .. tostring(rig.sent[1]))
    assert(box.text() == "Only for Knights", "the text stays in the box")
  end)

  -- test_a_reply_typed_before_the_guild_name_arrived_never_reaches_the_next_guild
  run(function(rig, _runtime, box)
    rig.whisper("Hello!")
    rig.guild("Early line")
    box.type("Only for my guild")
    rig.inGuild = false
    rig.guildEvent()
    rig.inGuild, rig.guildName = true, "Raiders"
    rig.guildEvent()
    box.enter()
    assert(#rig.sent == 0, "sent to the wrong guild: " .. tostring(rig.sent[1]))
    assert(box.text() == "Only for my guild", "the text stays in the box")
  end, withoutGuildName)

  -- test_a_reply_never_reaches_the_next_guild_whose_first_line_comes_before_its_name
  for _, firstGuild in ipairs({ "Knights", false }) do
    run(function(rig, _runtime, box)
      rig.whisper("Hello!")
      rig.guild("Early line")
      box.type("Only for my guild")
      rig.guildName = firstGuild or nil
      rig.guildEvent()
      rig.inGuild, rig.guildName = false, nil
      rig.guildEvent()
      rig.inGuild = true
      rig.guildEvent()
      rig.guild("Next guild's line")
      box.enter()
      assert(#rig.sent == 0, "sent to the wrong guild: " .. tostring(rig.sent[1]))
    end, function(rig)
      rig.guildName = nil
    end)
  end

  -- test_a_reply_never_reaches_the_next_guild_after_its_own_chat_was_deleted
  for _, olderHistory in ipairs({ false, true }) do
    run(function(rig, runtime, box)
      if olderHistory then
        ConversationStore.AppendIncoming(runtime.store, "guild::me", { text = "Old line", sentAt = rig.now, channel = "GUILD" }, false)
      end
      rig.whisper("Hello!")
      rig.guild("Early line")
      box.type("Only for my guild")
      rig.inGuild = false
      rig.guildEvent()
      ConversationStore.Remove(runtime.store, "guild::me")
      runtime.refreshWindow()
      rig.inGuild = true
      rig.guildEvent()
      rig.guild("Next guild's line")
      box.enter()
      assert(#rig.sent == 0, "sent to the wrong guild: " .. tostring(rig.sent[1]))
    end, withoutGuildName)
  end

  -- test_the_button_moves_a_typed_reply_to_the_guild_chat_in_a_lockdown
  run(function(rig, runtime, box)
    rig.guild("Raid at eight")
    box.type("On my")
    runtime.isMythicLockdown = function()
      return true
    end
    FindUI.click(runtime.icon.frame)
    assert(runtime.activeConversationKey == GUILD, "opens guild, got " .. tostring(runtime.activeConversationKey))
    assert(rig.chat().draft == "On my", "with the typed text, got " .. tostring(rig.chat().draft))
  end)

  -- test_opening_a_held_guild_card_moves_the_text_and_shows_the_waiting_whisper
  run(function(rig, runtime, box)
    rig.openOnParty()
    rig.guild("Raid at eight")
    box.type("On my")
    rig.whisper("Hello!")
    clickCard(runtime)
    assert(runtime.activeConversationKey == GUILD and rig.chat().draft == "On my", "the text moves to the guild chat")
    rig.expect("Hello!", "the read guild card is gone")
    assert(rig.chat(WHISPER).unreadCount == 1, "the whisper stays unread")
  end)

  -- test_a_reply_typed_during_login_is_sent_after_the_name_arrives
  run(function(rig, _runtime, box)
    typeDuringLogin(rig, box, "Hi all")
    box.enter()
    assert(rig.sent[1] == "GUILD:Hi all", "sent to guild, got " .. tostring(rig.sent[1]))
    rig.expect(nil, "the answered card goes away")
  end, withoutGuildName)

  -- test_a_reply_typed_during_login_becomes_the_named_guilds_draft
  for _, finish in ipairs({ "close", "timeOut" }) do
    run(function(rig, _runtime, box)
      typeDuringLogin(rig, box, "Hi al")
      -- The cursor in the box holds the timer.
      box.blur()
      rig[finish]()
      assert(rig.chat().draft == "Hi al", finish .. ": expected the draft, got " .. tostring(rig.chat().draft))
    end, withoutGuildName)
  end

  -- test_a_reply_typed_during_login_opens_the_named_guild
  run(function(rig, runtime, box)
    typeDuringLogin(rig, box, "Hi al")
    clickCard(runtime)
    assert(runtime.activeConversationKey == GUILD, "opens the named guild, got " .. tostring(runtime.activeConversationKey))
    assert(rig.chat().draft == "Hi al", "with the typed text")
  end, withoutGuildName)
end
