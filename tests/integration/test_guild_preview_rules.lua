-- Which guild lines may show in the widget preview.
local FindUI = require("tests.helpers.find_ui")
local Rig = require("tests.helpers.guild_preview_rig")
local Store = require("WhisperMessenger.Model.ConversationStore")

local GUILD = Rig.GUILD

local function savedGuildLine(rig, runtime, key, text)
  Store.AppendIncoming(runtime.store, key, {
    text = text,
    playerName = "Thrall-Area52",
    kind = "user",
    direction = "in",
    channel = "GUILD",
    sentAt = rig.now,
    lineID = 1,
  })
end

return function()
  -- test_the_switch_is_off_by_default
  Rig.Run({ widgetPreviewGuild = false }, function(rig, runtime)
    runtime.accountState.settings.widgetPreviewGuild = nil
    rig.guild("Raid at eight")
    runtime.updateIconSurfaces()
    rig.expect(nil, "unset means off")
  end)

  -- test_the_first_line_names_the_sender_and_guild
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Raid at eight", { sender = "Thrall-Area52" })
    assert(FindUI.text(runtime.icon.previewFrame, "Thrall-Area52 (Guild)"), "sender (Guild)")
  end)

  -- test_no_guild_card_while_the_preview_is_off
  Rig.Run({ showWidgetMessagePreview = false }, function(rig, runtime)
    rig.guild("Raid at eight")
    runtime.updateIconSurfaces()
    rig.expect(nil, "the preview is off")
  end)

  -- test_no_guild_card_once_group_chats_are_off
  Rig.Run(nil, function(rig)
    rig.guild("Raid at eight")
    rig.set("showGroupChats", false)
    rig.expect(nil, "group chats are off")
  end)

  -- test_other_group_chats_never_show
  for _, event in ipairs({ "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_RAID", "CHAT_MSG_INSTANCE_CHAT" }) do
    Rig.Run({ unreadCountGuild = "widget", unreadCountGroups = "widget" }, function(rig, runtime)
      rig.guild("Not guild chat", { event = event })
      runtime.updateIconSurfaces()
      rig.expect(nil, event)
    end)
  end

  -- test_an_alts_guild_never_shows
  Rig.Run(nil, function(rig, runtime)
    savedGuildLine(rig, runtime, "guild::raiders", "Alt news")
    runtime.updateIconSurfaces()
    rig.expect(nil, "an alt's guild")
  end)

  -- test_a_guild_the_player_left_never_shows
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Old guild")
    rig.guildName = "Raiders"
    runtime.updateIconSurfaces()
    rig.expect(nil, "the old guild after joining another")
  end)

  -- test_old_history_without_a_guild_name_never_shows
  Rig.Run(nil, function(rig, runtime)
    savedGuildLine(rig, runtime, "guild::" .. runtime.localProfileId, "Older login")
    runtime.updateIconSurfaces()
    rig.expect(nil, "history of an unknown guild")
  end, function(rig)
    rig.guildName = nil
  end)

  -- test_my_own_lines_never_make_or_replace_a_card
  Rig.Run(nil, function(rig, runtime)
    runtime.localPlayerGuid = "Player-1-Me-Area52"
    rig.guild("Mine", { sender = "Me-Area52" })
    rig.expect(nil, "my own line")
    rig.guild("Theirs")
    rig.guild("Mine again", { sender = "Me-Area52" })
    rig.expect("Theirs", "my reply leaves the card alone")
  end)

  -- test_hidden_guild_counts_show_nothing_but_a_mention
  Rig.Run({ unreadCountGuild = "hidden" }, function(rig)
    rig.guild("Ordinary")
    rig.expect(nil, "guild unread counts are hidden")
    rig.guild("Arthas, ready?")
    rig.expect("Arthas, ready?", "a mention breaks through")
  end)

  -- test_a_mention_read_before_the_mute_does_not_show_for_later_lines
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Arthas, ready?")
    runtime.guildChat.toggle()
    runtime.guildChat.toggle()
    rig.chat(GUILD).muted = true
    rig.guild("Ordinary")
    rig.expect(nil, "only unread mentions count")
  end)

  -- test_the_card_wears_the_class_of_the_lines_sender
  Rig.Run(nil, function(rig, runtime)
    local shownClass
    local setPreview = runtime.icon.setIncomingPreview
    runtime.icon.setIncomingPreview = function(sender, text, classTag, meta)
      shownClass = classTag
      setPreview(sender, text, classTag, meta)
    end
    runtime.playerInfoByGUID = function(guid)
      if guid == "Player-1-Thrall-Area52" then
        return "Shaman", "SHAMAN", "Orc", "Orc"
      end
    end
    rig.guild("For the Horde", { sender = "Thrall-Area52" })
    assert(shownClass == "SHAMAN", "the sender's class, got " .. tostring(shownClass))
    rig.guild("Who am I?", { sender = "Unknown-Area52" })
    assert(shownClass == nil, "never the class of an earlier sender, got " .. tostring(shownClass))
  end)
end
