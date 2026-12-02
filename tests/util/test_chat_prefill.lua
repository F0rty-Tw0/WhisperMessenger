local ChatPrefill = require("WhisperMessenger.Util.ChatPrefill")

-- Protected commands (/use, /target): the game's IsSecureCmd knows them.

return function()
  local savedIsSecureCmd = rawget(_G, "IsSecureCmd")

  local ok, err = pcall(function()
    rawset(_G, "IsSecureCmd", function(command)
      return string.upper(command) == "/USE"
    end)

    -- test_is_protected_command_asks_the_game
    assert(ChatPrefill.IsProtectedCommand("/use Hearthstone") == true, "/use is protected")
    assert(ChatPrefill.IsProtectedCommand("/roll 100") == false, "/roll is not protected")

    -- test_is_protected_command_blocks_guild_invite_by_any_alias
    -- The game blocks C_GuildInfo.Invite from addon code but IsSecureCmd
    -- does not list /ginvite, so its aliases come from SLASH_GUILD_INVITEn.
    rawset(_G, "SLASH_GUILD_INVITE1", "/ginvite")
    rawset(_G, "SLASH_GUILD_INVITE2", "/gildeeinladen")
    assert(ChatPrefill.IsProtectedCommand("/ginvite Kuqii") == true, "/ginvite is protected")
    assert(ChatPrefill.IsProtectedCommand("/GInvite Kuqii") == true, "alias match ignores case")
    assert(ChatPrefill.IsProtectedCommand("/gildeeinladen Kuqii") == true, "localized alias is protected")
    assert(ChatPrefill.IsProtectedCommand("/ginv Kuqii") == false, "a prefix is not an alias")
    rawset(_G, "SLASH_GUILD_INVITE1", nil)
    rawset(_G, "SLASH_GUILD_INVITE2", nil)

    -- test_is_protected_command_blocks_guild_roster_commands
    local rosterAliases = {
      GUILD_UNINVITE = "/gremove",
      GUILD_PROMOTE = "/gpromote",
      GUILD_DEMOTE = "/gdemote",
      GUILD_LEADER = "/gleader",
      GUILD_LEAVE = "/gquit",
    }
    for key, alias in pairs(rosterAliases) do
      rawset(_G, "SLASH_" .. key .. "1", alias)
      assert(ChatPrefill.IsProtectedCommand(alias .. " Kuqii") == true, alias .. " is protected")
      rawset(_G, "SLASH_" .. key .. "1", nil)
    end
    rawset(_G, "SLASH_GUILD_MOTD1", "/gmotd")
    assert(ChatPrefill.IsProtectedCommand("/gmotd Hi") == false, "/gmotd is not in the list")
    rawset(_G, "SLASH_GUILD_MOTD1", nil)

    -- test_is_protected_command_needs_a_slash_command
    assert(ChatPrefill.IsProtectedCommand(nil) == false, "nil is not protected")
    assert(ChatPrefill.IsProtectedCommand("use Hearthstone") == false, "plain text is not protected")

    -- test_is_protected_command_answers_no_when_the_game_check_throws
    rawset(_G, "IsSecureCmd", function()
      error("boom")
    end)
    assert(ChatPrefill.IsProtectedCommand("/use Hearthstone") == false, "throwing IsSecureCmd -> not protected")

    -- test_is_protected_command_answers_no_without_the_game_check
    rawset(_G, "IsSecureCmd", nil)
    assert(ChatPrefill.IsProtectedCommand("/use Hearthstone") == false, "no IsSecureCmd -> not protected")
  end)

  rawset(_G, "IsSecureCmd", savedIsSecureCmd)
  assert(ok, err)
end
