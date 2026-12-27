-- Guild messages in the widget preview: one test per row of the state table.
-- The qualifying rules are in test_guild_preview_rules.lua, the shared
-- timeline in test_guild_preview_timeline.lua.
local Rig = require("tests.helpers.guild_preview_rig")

local GUILD, WHISPER = Rig.GUILD, Rig.WHISPER

return function()
  -- test_closed_messenger_shows_a_guild_line_and_a_whisper
  Rig.Run(nil, function(rig)
    rig.guild("Dungeon tonight?")
    rig.expect("Dungeon tonight?", "guild line, messenger closed")
  end)
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    rig.expect("Hello!", "whisper, messenger closed")
  end)

  -- test_a_guild_line_replaces_a_whisper_card_and_the_whisper_stays_unread
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    local unread = rig.chat(WHISPER).unreadCount
    rig.guild("Raid at eight")
    rig.expect("Raid at eight", "the newest message wins")
    assert(rig.chat(WHISPER).unreadCount == unread, "the whisper stays unread")
  end)

  -- test_a_newer_whisper_replaces_a_whisper_card
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    rig.whisper("Are you there?")
    rig.expect("Are you there?", "newer whisper")
  end)

  -- test_a_newer_guild_line_replaces_a_guild_card_and_restarts_the_timer
  Rig.Run(nil, function(rig)
    rig.guild("First")
    local timer = rig.timers[#rig.timers]
    rig.guild("Second")
    rig.expect("Second", "newer guild line")
    assert(timer.cancelled and rig.timers[#rig.timers] ~= timer, "the card gets its full time again")
  end)

  -- test_a_whisper_replaces_a_guild_card_and_guild_stays_unread
  Rig.Run(nil, function(rig)
    rig.guild("Raid at eight")
    rig.whisper("Hello!")
    rig.expect("Hello!", "the newest message wins")
    assert(rig.chat(GUILD).unreadCount == 1, "guild stays unread")
  end)

  -- test_no_older_card_returns_after_closing_or_timing_out
  for _, finish in ipairs({ "close", "timeOut" }) do
    Rig.Run(nil, function(rig, runtime)
      rig.whisper("Hello!")
      rig.guild("Raid at eight")
      rig[finish]()
      runtime.refreshWindow()
      rig.expect(nil, "the whisper under a guild card, " .. finish)
      assert(rig.chat(GUILD).unreadCount == 1, "unread counts stay")
    end)
    Rig.Run(nil, function(rig, runtime)
      rig.guild("Raid at eight")
      rig.whisper("Hello!")
      rig[finish]()
      runtime.refreshWindow()
      rig.expect(nil, "the guild line under a whisper card, " .. finish)
    end)
  end

  -- test_no_card_while_the_whispers_tab_is_on_screen
  Rig.Run(nil, function(rig, runtime)
    runtime.toggle()
    assert(runtime.window.getTabMode() == "whispers")
    rig.guild("Raid at eight")
    rig.expect(nil, "guild line on the Whispers tab")
    rig.whisper("Hello!")
    rig.expect(nil, "whisper on the Whispers tab")
  end)

  -- test_a_guild_line_in_the_open_guild_chat_is_read_without_a_card
  Rig.Run(nil, function(rig, runtime)
    runtime.guildChat.toggle()
    rig.guild("Raid at eight")
    rig.expect(nil, "the line is on screen")
    assert(rig.chat(GUILD).unreadCount == 0, "the line is read")
    rig.whisper("Hello!")
    rig.expect("Hello!", "a whisper still shows over the guild chat")
  end)

  -- test_another_group_chat_on_screen_shows_the_card_until_closed_or_timed_out
  for _, finish in ipairs({ "close", "timeOut" }) do
    Rig.Run(nil, function(rig, runtime)
      rig.openOnParty()
      rig.whisper("Hello!")
      rig.expect("Hello!", "whisper over the party chat")
      rig.guild("Raid at eight")
      rig.expect("Raid at eight", "guild line over the party chat")
      rig[finish]()
      runtime.refreshWindow()
      rig.expect(nil, "an older one does not return, " .. finish)
    end)
  end

  -- test_the_requests_and_channels_tabs_show_the_card
  for _, tab in ipairs({ "requests", "channels" }) do
    Rig.Run({ requestsInbox = true }, function(rig, runtime)
      runtime.toggle()
      runtime.window.setTabMode(tab)
      assert(runtime.window.getTabMode() == tab)
      rig.guild("Raid at eight")
      rig.expect("Raid at eight", "guild line on " .. tab)
      rig.close()
      runtime.refreshWindow()
      rig.expect(nil, "closed on " .. tab)
    end)
  end

  -- test_settings_over_the_chat_show_the_card_until_closed
  for _, tab in ipairs({ "whispers", "groups" }) do
    Rig.Run(nil, function(rig, runtime)
      if tab == "groups" then
        runtime.guildChat.toggle()
      else
        runtime.toggle()
      end
      runtime.window.setOptionsVisible(true)
      rig.whisper("Hello!")
      rig.expect("Hello!", "whisper under the settings, " .. tab)
      rig.guild("Raid at eight")
      rig.expect("Raid at eight", "guild line under the settings, " .. tab)
      rig.close()
      runtime.refreshWindow()
      rig.expect(nil, "an older one does not return, " .. tab)
    end)
  end

  -- test_a_docked_widget_shows_no_card_but_the_minimap_and_the_detached_card_do
  Rig.Run({ iconDock = true, iconMode = "both" }, function(rig, runtime)
    rig.openOnParty()
    assert(runtime.icon.isRiding(), "the widget is docked")
    rig.guild("Raid at eight")
    rig.expect(nil, "docked widget")
    rig.expectOn(rig.minimap, "Raid at eight", "minimap card")
  end)
  Rig.Run({ iconDock = true, widgetPreviewPosition = "detached" }, function(rig, runtime)
    rig.openOnParty()
    rig.guild("Raid at eight")
    rig.expect(nil, "docked widget")
    rig.expectOn(runtime.getActivePreviewSurface(), "Raid at eight", "detached card")
  end)

  -- test_the_whispers_tab_hides_the_card_and_leaving_it_brings_it_back
  Rig.Run(nil, function(rig, runtime)
    rig.openOnParty()
    rig.guild("Raid at eight")
    runtime.window.setTabMode("whispers")
    rig.expect(nil, "on the Whispers tab")
    runtime.window.setTabMode("groups")
    rig.expect("Raid at eight", "back on Groups")
    rig.timeOut()
    runtime.window.setTabMode("whispers")
    runtime.window.setTabMode("groups")
    rig.expect(nil, "a timed out card stays away")
  end)

  -- test_switching_off_removes_the_guild_card_and_shows_a_waiting_whisper
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    rig.guild("Raid at eight")
    rig.set("widgetPreviewGuild", false)
    rig.expect("Hello!", "the waiting whisper")
  end)
  Rig.Run(nil, function(rig)
    rig.whisper("Hello!")
    rig.close()
    rig.guild("Raid at eight")
    rig.set("widgetPreviewGuild", false)
    rig.expect(nil, "a dismissed whisper stays away")
  end)

  -- test_a_muted_guild_shows_only_lines_that_name_the_player
  Rig.Run(nil, function(rig)
    rig.guild("Before the mute")
    rig.close()
    rig.chat().muted = true
    rig.whisper("Hello!")
    rig.guild("Ordinary")
    rig.expect("Hello!", "an ordinary line leaves the card alone")
    rig.guild("Arthas, ready?")
    rig.expect("Arthas, ready?", "a line naming the player")
    local timer = rig.timers[#rig.timers]
    rig.guild("Ordinary again")
    rig.expect("Arthas, ready?", "the mention stays up")
    assert(not timer.cancelled, "and keeps its time")
    rig.whisper("Still there?")
    rig.expect("Still there?", "a newer whisper replaces it")
    rig.close()
    rig.guild("One more")
    rig.expect(nil, "closed")
  end)

  -- test_leaving_the_guild_clears_the_card_while_the_messenger_is_closed
  Rig.Run(nil, function(rig)
    rig.guild("Raid at eight")
    rig.guildName, rig.inGuild = nil, false
    rig.guildEvent()
    rig.expect(nil, "a guild the player left")
  end)

  -- test_leaving_the_guild_redraws_the_icon_count_at_once
  Rig.Run({ unreadCountGuild = "widget" }, function(rig, runtime)
    rig.guild("Raid at eight")
    local badge = runtime.icon.badgeLabel
    assert(badge.text == "3", "two whispers and a guild line, got " .. tostring(badge.text))
    -- From here on delayed redraws never run.
    rawset(_G.C_Timer, "After", function() end)
    rig.guildName, rig.inGuild = nil, false
    rig.guildEvent()
    assert(badge.text == "2", "the left guild no longer counts, got " .. tostring(badge.text))
  end)

  -- test_a_late_guild_name_keeps_the_card_and_counts_the_named_chat_at_once
  Rig.Run({ unreadCountGuild = "widget" }, function(rig, runtime)
    rig.guild("Early line")
    rawset(_G.C_Timer, "After", function() end)
    rig.guildName = "Knights"
    rig.guildEvent()
    rig.expect("Early line", "the guild name arrived")
    assert(runtime.icon.badgeLabel.text == "3" and rig.chat(GUILD).unreadCount == 1, "the count stays")
  end, function(rig)
    rig.guildName = nil
  end)
end
