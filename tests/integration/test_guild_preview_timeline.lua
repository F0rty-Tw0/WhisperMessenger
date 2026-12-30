-- Guild lines and whispers share one timeline: the newest shows, and what was
-- closed, timed out or seen in the messenger does not come back.
local FindUI = require("tests.helpers.find_ui")
local Rig = require("tests.helpers.guild_preview_rig")
local Store = require("WhisperMessenger.Model.ConversationStore")

local GUILD, WHISPER = Rig.GUILD, Rig.WHISPER

return function()
  -- test_reading_guild_in_an_open_messenger_brings_the_unread_whisper_back
  Rig.Run(nil, function(rig, runtime)
    rig.openOnParty()
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    assert(runtime.window.selectConversation(GUILD))
    assert(rig.chat(GUILD).unreadCount == 0, "guild is read")
    rig.expect("Hello!", "the waiting whisper")
  end)

  -- test_reading_guild_does_not_bring_a_dismissed_whisper_back
  Rig.Run(nil, function(rig, runtime)
    rig.openOnParty()
    rig.whisper("Hello!")
    rig.close()
    rig.guild("Raid at eight")
    assert(runtime.window.selectConversation(GUILD))
    rig.expect(nil, "the dismissed whisper")
  end)

  -- test_a_read_whisper_leaves_only_newer_guild_lines
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Older guild line")
    rig.whisper("Hello!")
    rig.chat(WHISPER).unreadCount = 0
    runtime.updateIconSurfaces()
    rig.expect(nil, "nothing older takes the place of a read whisper")
    rig.guild("Newer guild line")
    rig.expect("Newer guild line", "newer than the read whisper")
  end)

  -- test_in_the_same_second_the_higher_line_id_wins
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!", { lineID = 200 })
    rig.guild("Guild second", { sameSecond = true, lineID = 201 })
    rig.expect("Guild second", "guild has the higher line ID")
  end)
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!", { lineID = 201 })
    rig.guild("Guild first", { sameSecond = true, lineID = 200 })
    rig.expect("Hello!", "the whisper has the higher line ID")
  end)

  -- test_in_the_same_second_a_missing_line_id_counts_as_lowest
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    rig.guild("No line ID", { sameSecond = true, lineID = false })
    rig.expect("Hello!", "guild without a line ID")
  end)
  Rig.Run(nil, function(rig)
    rig.whisper("No line ID", { lineID = false })
    rig.guild("Raid at eight", { sameSecond = true })
    rig.expect("Raid at eight", "a whisper without a line ID")
  end)

  -- test_closing_a_card_keeps_a_newer_guild_line_it_did_not_show_yet
  for _, finish in ipairs({ "close", "timeOut" }) do
    for _, first in ipairs({ "whisper", "guild" }) do
      Rig.Run(nil, function(rig, runtime)
        rig[first]("On the card")
        local schedule = runtime.scheduleIncomingRefresh
        runtime.scheduleIncomingRefresh = function() end
        rig.guild("Not drawn yet")
        runtime.scheduleIncomingRefresh = schedule
        rig.expect("On the card", "the redraw still waits")
        rig[finish]()
        rig.expect("Not drawn yet", finish .. " of a " .. first .. " card")
        rig[finish]()
        rig.expect(nil, "the newer line was closed too")
      end)
    end
  end

  -- test_the_minimap_and_the_detached_card_keep_a_newer_guild_line_too
  for _, settings in ipairs({ { iconMode = "minimap" }, { widgetPreviewPosition = "detached" } }) do
    Rig.Run(settings, function(rig, runtime)
      local where = settings.iconMode or settings.widgetPreviewPosition
      rig.whisper("On the card")
      local surface = settings.iconMode and rig.minimap or runtime.getActivePreviewSurface()
      local schedule = runtime.scheduleIncomingRefresh
      runtime.scheduleIncomingRefresh = function() end
      rig.guild("Not drawn yet")
      runtime.scheduleIncomingRefresh = schedule
      rig.expectOn(surface, "On the card", where .. ", the redraw still waits")
      rig.timeOut()
      rig.expectOn(surface, "Not drawn yet", where)
      rig.timeOut()
      assert(not surface.previewFrame:IsVisible(), where .. ": the newer line was closed too")
    end)
  end

  -- test_a_repeated_guild_line_restarts_the_timer
  Rig.Run(nil, function(rig)
    rig.guild("inv")
    local started = #rig.timers
    rig.guild("inv")
    assert(#rig.timers == started + 1, "a new line with the same text gets its own time")
  end)

  -- test_a_repeated_whisper_restarts_the_timer
  Rig.Run(nil, function(rig)
    rig.whisper("hi")
    local started = #rig.timers
    rig.whisper("hi")
    assert(#rig.timers == started + 1, "a second hi gets its own time")
  end)

  -- test_a_redraw_does_not_restart_the_timer
  Rig.Run(nil, function(rig, runtime)
    rig.guild("inv")
    local started = #rig.timers
    runtime.updateIconSurfaces()
    assert(#rig.timers == started, "same line, same timer")
  end)

  -- test_answering_a_guild_card_brings_no_older_card_back
  Rig.Run({ widgetPreviewReply = true }, function(rig, runtime)
    local sent = {}
    runtime.chatApi = {
      SendChatMessage = function(text, channel)
        sent[#sent + 1] = channel .. ":" .. text
      end,
    }
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    local input = assert(FindUI.find(runtime.icon.previewFrame, function(node)
      return node.frameType == "EditBox"
    end))
    input:SetText("On my way")
    input.scripts.OnEnterPressed(input)
    assert(#sent == 1 and sent[1] == "GUILD:On my way", "answered in guild chat, got " .. tostring(sent[1]))
    runtime.updateIconSurfaces()
    rig.expect(nil, "the older whisper stays away")
  end)

  -- test_nothing_seen_with_the_messenger_open_shows_after_a_change
  local function quietThenBack(settings, quiet, back)
    Rig.Run(settings, function(rig, runtime)
      quiet(rig)
      rig.guild("Seen earlier")
      rig.expect(nil, "quiet")
      runtime.toggle()
      runtime.toggle()
      back(rig)
      runtime.updateIconSurfaces()
      rig.expect(nil, "a line from before the messenger was opened")
      rig.guild("New line")
      rig.expect("New line", "a later line shows")
    end)
  end
  local function nothing() end

  -- switching on
  quietThenBack({ widgetPreviewGuild = false }, nothing, function(rig)
    rig.set("widgetPreviewGuild", true)
  end)
  -- undoing "Hidden"
  quietThenBack({ unreadCountGuild = "hidden" }, nothing, function(rig)
    rig.set("unreadCountGuild", "list")
  end)
  -- unmuting
  quietThenBack(nil, function(rig)
    rig.guild("Before the mute")
    rig.close()
    rig.chat().muted = true
  end, function(rig)
    rig.chat().muted = nil
  end)

  -- test_switching_group_chats_back_on_shows_nothing_seen_before
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Seen earlier")
    rig.set("showGroupChats", false)
    runtime.toggle()
    runtime.toggle()
    rig.set("showGroupChats", true)
    rig.expect(nil, "a line from before the messenger was opened")
  end)

  -- test_the_login_chat_shows_and_keeps_its_card_when_the_name_arrives
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    rig.expect("Early line", "the guild name is not known yet")
    local pending = assert(runtime.store.pendingGuildKey)
    local shownKey
    local setPreview = runtime.icon.setIncomingPreview
    runtime.icon.setIncomingPreview = function(sender, text, classTag, meta)
      shownKey = meta and meta.conversationKey
      setPreview(sender, text, classTag, meta)
    end
    local started = #rig.timers
    rig.guildName = "Knights"
    rig.guildEvent("GUILD_ROSTER_UPDATE")
    rig.expect("Early line", "after the name arrived")
    assert(rig.chat(pending) == nil and shownKey == GUILD, "the card is redrawn for the named chat, got " .. tostring(shownKey))
    assert(#rig.timers == started, "the timer goes on")
  end, function(rig)
    rig.guildName = nil
  end)

  -- test_the_login_card_returns_when_a_redraw_came_between_the_name_and_its_event
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Early line")
    rig.guildName = "Knights"
    runtime.updateIconSurfaces()
    rig.guildEvent()
    rig.expect("Early line", "after the event")
  end, function(rig)
    rig.guildName = nil
  end)

  -- test_an_unread_line_from_before_a_reload_shows_unless_it_was_dismissed
  for _, dismissed in ipairs({ false, true }) do
    Rig.Run(nil, function(rig, runtime)
      Store.AppendIncoming(runtime.store, GUILD, {
        text = "Before the reload",
        playerName = "Jaina-Area52",
        kind = "user",
        direction = "in",
        channel = "GUILD",
        sentAt = rig.now,
      })
      runtime.accountState.widgetPreviewAcknowledgedAt = dismissed and rig.now or rig.now - 1
      rig.guildName = "Knights"
      rig.guildEvent("GUILD_ROSTER_UPDATE")
      rig.expect(not dismissed and "Before the reload" or nil, "dismissed: " .. tostring(dismissed))
    end, function(rig)
      rig.guildName = nil
    end)
  end

  -- test_another_addons_card_gives_way_to_a_newer_guild_line
  Rig.Run(nil, function(rig, runtime)
    rig.guild("Older")
    runtime.externalPreview.set("other", { sender = "Addon", text = "Addon news" })
    runtime.updateIconSurfaces()
    rig.expect("Addon news", "the addon's card is newer")
    rig.guild("Newer")
    rig.expect("Newer", "a newer guild line")
  end)

  -- test_leaving_before_the_name_arrives_clears_the_login_card
  Rig.Run(nil, function(rig)
    rig.guildEvent()
    rig.guild("Early line")
    rig.inGuild = false
    rig.guildEvent()
    rig.expect(nil, "the player left the guild")
  end, function(rig)
    rig.guildName = nil
  end)

  -- test_roster_updates_redraw_only_when_the_guild_changes
  Rig.Run(nil, function(rig, runtime)
    local redraws = 0
    local update = runtime.updateIconSurfaces
    runtime.updateIconSurfaces = function()
      redraws = redraws + 1
      update()
    end
    rig.guildEvent("GUILD_ROSTER_UPDATE")
    redraws = 0
    for _ = 1, 5 do
      rig.guildEvent("GUILD_ROSTER_UPDATE")
    end
    assert(redraws == 0, "same guild, no redraw, got " .. redraws)
    rig.guildName = "Raiders"
    rig.guildEvent("GUILD_ROSTER_UPDATE")
    rig.guildEvent("GUILD_ROSTER_UPDATE")
    assert(redraws == 1, "one redraw for the new guild, got " .. redraws)
  end)
end
