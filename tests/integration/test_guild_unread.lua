local CompactRuntime = require("tests.helpers.compact_runtime")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local MessageReactions = require("WhisperMessenger.Model.MessageReactions")
local Protocol = require("WhisperMessenger.Model.MessageReactionProtocol")

local GUILD_KEY = "guild::knights"

local function guildLine(runtime, lineID, text)
  EventBridge.RouteGroupEvent(runtime, "CHAT_MSG_GUILD", text, "Jaina-Area52", "", "", "", "", 0, 0, "", 0, lineID, "Player-1-JAINA")
end

local function openGuild(runtime)
  guildLine(runtime, 1, "Hello")
  runtime.toggle()
  runtime.window.setTabMode("groups")
  assert(runtime.window.selectConversation(GUILD_KEY), "expected to select Guild")
  if runtime.window.isCompactLayout then
    CompactRuntime.FinishSlide(runtime)
  end
  local guild = runtime.store.conversations[GUILD_KEY]
  assert(guild.unreadCount == 0, "opening Guild should clear the first message")
  return guild
end

return function()
  local savedGetGuildInfo = rawget(_G, "GetGuildInfo")
  rawset(_G, "GetGuildInfo", function()
    return "Knights"
  end)

  -- test_guild_line_after_closing_the_selected_guild_chat_stays_unread
  for _, compact in ipairs({ false, true }) do
    CompactRuntime.Run({ compactLayout = compact }, function(runtime)
      local guild = openGuild(runtime)
      runtime.toggle()
      assert(not runtime.isWindowVisible(), "the messenger should be closed")
      guildLine(runtime, 2, "Anyone online?")
      assert(guild.unreadCount == 1, "closed Guild should have one unread message, got " .. guild.unreadCount)
    end)
  end

  -- test_visible_guild_chat_reads_new_lines_immediately
  CompactRuntime.Run(nil, function(runtime)
    local guild = openGuild(runtime)
    guildLine(runtime, 2, "Anyone online?")
    assert(guild.unreadCount == 0, "a visible guild message should already be read")
  end)

  -- test_guild_lines_stay_unread_until_settings_close
  CompactRuntime.Run(nil, function(runtime)
    local guild = openGuild(runtime)
    runtime.window.setOptionsVisible(true)
    guildLine(runtime, 2, "Anyone online?")
    assert(guild.unreadCount == 1, "settings cover the guild chat")
    runtime.window.setOptionsVisible(false)
    assert(guild.unreadCount == 0, "returning to Guild should clear unread messages")
  end)

  -- test_unpaired_reaction_text_counts_when_it_appears_behind_settings
  CompactRuntime.Run(nil, function(runtime)
    local guild = openGuild(runtime)
    runtime.window.setOptionsVisible(true)
    guildLine(runtime, 2, Protocol.BuildGroupFallback("heart", "set", "Hello"))
    MessageReactions.Expire(runtime, runtime.now() + Protocol.PAIRING_TTL_SECONDS)
    assert(#guild.messages == 2, "the unpaired reaction should appear as a chat line")
    assert(guild.unreadCount == 1, "covered Guild should have one unread fallback, got " .. guild.unreadCount)
  end)

  rawset(_G, "GetGuildInfo", savedGetGuildInfo)
end
