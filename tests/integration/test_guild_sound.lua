local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local FindUI = require("tests.helpers.find_ui")

local BELL = 5275
local CHIME = 6674

local function receive(runtime, id, event, text)
  local route = EventBridge.RouteGroupEvent
  route(runtime, event or "CHAT_MSG_GUILD", text or "Ready?", "Jaina-Area52", "", "", "", "", 0, 0, "", 0, id, "Player-1-JAINA")
end

return function()
  local savedPlay, savedInfo = _G.PlaySound, _G.GetGuildInfo
  local played = {}
  rawset(_G, "PlaySound", function(id)
    played[#played + 1] = id
  end)
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)

  -- test_guild_alert_uses_its_own_sound_without_whisper_sounds_or_a_widget
  CompactRuntime.Run({ playSoundOnGuild = true, guildSound = "chime", showGuildWidget = false, playSoundOnWhisper = false }, function(runtime)
    receive(runtime, 1)
    assert(#played == 1 and played[1] == CHIME, "expected one Guild chime")
  end)

  -- test_guild_alert_starts_off_and_defaults_to_bell_when_enabled
  CompactRuntime.Run({ playSoundOnWhisper = true }, function(runtime)
    played = {}
    receive(runtime, 1)
    assert(#played == 0, "existing users must opt in")
    runtime.accountState.settings.playSoundOnGuild = true
    receive(runtime, 2)
    assert(#played == 1 and played[1] == BELL, "default to Bell")
  end)

  -- test_mute_all_sounds_silences_guild_without_losing_unread
  CompactRuntime.Run({ playSoundOnGuild = true, muteAllSounds = true }, function(runtime)
    played = {}
    receive(runtime, 1)
    assert(#played == 0 and runtime.store.conversations["guild::knights"].unreadCount == 1)
  end)

  -- test_muted_guild_only_plays_the_existing_mention_alert
  CompactRuntime.Run({ playSoundOnGuild = true, playSoundOnWhisper = true, mentionSound = "chime" }, function(runtime)
    receive(runtime, 1)
    runtime.store.conversations["guild::knights"].muted = true
    played = {}
    receive(runtime, 2)
    assert(#played == 0, "muted Guild")
    local savedName = _G.UnitName
    rawset(_G, "UnitName", function()
      return "Arthas"
    end)
    receive(runtime, 3, "CHAT_MSG_GUILD", "Arthas, ready?")
    rawset(_G, "UnitName", savedName)
    assert(#played == 1 and played[1] == CHIME, "a mention still breaks through mute")
  end)

  -- test_guild_mention_uses_one_sound_even_if_whisper_sounds_are_off
  for _, whispers in ipairs({ true, false }) do
    CompactRuntime.Run({ playSoundOnGuild = true, playSoundOnWhisper = whispers, mentionSound = "chime" }, function(runtime)
      played = {}
      local savedName = _G.UnitName
      rawset(_G, "UnitName", function()
        return "Arthas"
      end)
      receive(runtime, 1, "CHAT_MSG_GUILD", "Arthas, ready?")
      rawset(_G, "UnitName", savedName)
      assert(#played == 1 and played[1] == (whispers and CHIME or BELL), "one alert per mention, whispers " .. tostring(whispers))
    end)
  end

  -- test_own_messages_and_officer_chat_never_trigger_guild_sound
  CompactRuntime.Run({ playSoundOnGuild = true }, function(runtime)
    played = {}
    receive(runtime, 1, "CHAT_MSG_OFFICER")
    runtime.localPlayerGuid = "Player-1-JAINA"
    receive(runtime, 2)
    assert(#played == 0, "only incoming Guild messages should play")
  end)

  -- test_visible_guild_chat_stays_quiet
  CompactRuntime.Run({ playSoundOnGuild = true, showGuildWidget = true }, function(runtime)
    FindUI.click(FindUI.guildWidget())
    CompactRuntime.FinishSlide(runtime)
    played = {}
    receive(runtime, 1)
    assert(#played == 0, "already reading Guild")
  end)

  -- test_selecting_a_guild_sound_previews_it_and_uses_it_for_the_next_message
  CompactRuntime.Run({ showGuildWidget = false, notificationSound = "ping" }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.notificationsTab)
    local page = runtime.window.notificationSettings.frame
    local toggle = FindUI.toggle(page, "Play sound on guild message")
    assert(not FindUI.isToggleOn(toggle), "guild sound is opt-in")
    FindUI.click(toggle)
    local choices = FindUI.dropdownOptions(FindUI.byLabel(page, "Guild message sound"))
    local whispers = FindUI.dropdownOptions(FindUI.byLabel(page, "Notification sound"))
    assert(#choices == #whispers and #choices > 0)
    for index, button in ipairs(choices) do
      assert(button.label.text == whispers[index].label.text)
    end
    played = {}
    FindUI.click(choices[3])
    assert(#played == 1 and played[1] == CHIME, "preview the chosen sound")
    assert(runtime.accountState.settings.notificationSound == "ping", "keep the whisper pick")
    receive(runtime, 1)
    assert(#played == 2 and played[2] == CHIME, "use the pick immediately")
  end)

  -- test_notifications_restores_the_saved_guild_sound_and_toggle
  CompactRuntime.Run({ playSoundOnGuild = true, guildSound = "orb" }, function(runtime)
    runtime.toggle()
    runtime.window.setOptionsVisible(true)
    FindUI.click(runtime.window.notificationsTab)
    local page = runtime.window.notificationSettings.frame
    assert(FindUI.isToggleOn(FindUI.toggle(page, "Play sound on guild message")), "restore the Guild toggle")
    local row = FindUI.byLabel(page, "Guild message sound")
    assert(FindUI.ofType(row, "Button")[1].label.text == "Orb", "restore the Guild sound")
  end)

  rawset(_G, "PlaySound", savedPlay)
  rawset(_G, "GetGuildInfo", savedInfo)
end
