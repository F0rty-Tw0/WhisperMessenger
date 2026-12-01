local PartyInviteMenuEntry = require("WhisperMessenger.UI.ContactsList.PartyInviteMenuEntry")
local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local Fixture = require("tests.helpers.party_invite_menu")

-- The Invite / Suggest Invite / Request Invite row of WM's own contact menu
-- (WoW: Forever with the gamepad UI on), which stands in for the game's
-- player menu and so must offer the game's group invite. Character contacts;
-- Battle.net friends are in test_party_invite_menu_entry_bnet.lua.

local newRoot, wowItem, onlyButton, setup = Fixture.NewRoot, Fixture.WowItem, Fixture.OnlyButton, Fixture.Setup

return function()
  local run = Fixture.Runner()

  run("test_label_is_the_game_text", function()
    setup("INVITE")
    _G.PARTY_INVITE = "Einladen"
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).text == "Einladen", "the game's translated label, got " .. tostring(root.buttons[1].text))
  end)

  run("test_forever_invites_without_realm", function()
    local calls = setup("INVITE")
    local wasForever = FlavorCompat.isForever
    FlavorCompat.isForever = true
    local ok, err = pcall(function()
      local root = newRoot()
      PartyInviteMenuEntry.Add(root, { channel = "WOW", displayName = "Arthas-Area52", guid = "Player-1-A" })
      onlyButton(root).callback()
    end)
    FlavorCompat.isForever = wasForever
    assert(ok, err)
    assert(calls[1] == "InviteUnit:Arthas", "Forever invites the bare name, got " .. tostring(calls[1]))
  end)

  run("test_greyed_out_when_grouped_by_guid", function()
    setup()
    Fixture.GroupedByGuid("Player-1-A")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).enabled == false, "a cross-realm member matches by GUID")
  end)

  run("test_suggest_to_full_group_sends_nothing", function()
    local calls = setup("SUGGEST_INVITE")
    Fixture.FillGroup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    onlyButton(root).callback()
    assert(calls[1] ~= "InviteUnit:Arthas" and calls[2] == nil, "full group: no suggestion sent, got " .. tostring(calls[1]))
  end)

  run("test_suggest_to_full_group_says_group_full", function()
    local calls = setup("SUGGEST_INVITE")
    Fixture.FillGroup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    onlyButton(root).callback()
    assert(calls[1] == "Message:Your party is full.", "the game's group-full message, got " .. tostring(calls[1]))
  end)

  run("test_invite_to_full_group_still_sends", function()
    local calls = setup("INVITE")
    Fixture.FillGroup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    onlyButton(root).callback()
    assert(calls[1] == "InviteUnit:Arthas", "a leader's invite is not blocked, got " .. tostring(calls[1]))
  end)

  run("test_invite_row_invites_the_character", function()
    local calls = setup("INVITE")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    local button = onlyButton(root)
    assert(button.text == "Invite", "label, got " .. tostring(button.text))
    button.callback()
    assert(calls[1] == "InviteUnit:Arthas", "invites the character, got " .. tostring(calls[1]))
  end)

  run("test_suggest_invite_when_not_leader", function()
    local calls = setup("SUGGEST_INVITE")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    local button = onlyButton(root)
    assert(button.text == "Suggest Invite", "label, got " .. tostring(button.text))
    button.callback()
    assert(calls[1] == "InviteUnit:Arthas", "a suggestion goes through InviteUnit, got " .. tostring(calls[1]))
  end)

  run("test_request_invite_when_they_lead_a_group", function()
    local calls = setup("REQUEST_INVITE")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    local button = onlyButton(root)
    assert(button.text == "Request Invite", "label, got " .. tostring(button.text))
    button.callback()
    assert(calls[1] == "RequestInviteFromUnit:Arthas", "asks to join, got " .. tostring(calls[1]))
  end)

  run("test_no_row_for_offline_character", function()
    setup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem("Offline"))
    assert(#root.buttons == 0, "no invite for an offline player")
  end)

  run("test_no_row_for_yourself", function()
    setup()
    _G.UnitGUID = function()
      return "Player-1-A"
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(#root.buttons == 0, "no invite for yourself")
  end)

  run("test_greyed_out_when_already_grouped", function()
    setup()
    _G.UnitInParty = function(name)
      return name == "Arthas"
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).enabled == false, "already in your group: greyed out")
  end)

  run("test_greyed_out_when_in_your_raid", function()
    setup()
    _G.UnitInRaid = function(name)
      return name == "Arthas" and 3 or nil
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).enabled == false, "already in your raid: greyed out")
  end)

  run("test_secret_raid_answer_counts_as_unknown", function()
    setup()
    local secret = {}
    Fixture.MarkSecret(secret)
    _G.UnitInRaid = function()
      return secret
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).enabled == true, "a secret answer is not proof of grouping")
  end)

  run("test_no_row_for_group_channel", function()
    setup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, { channel = "PARTY", displayName = "Party" })
    assert(#root.buttons == 0, "group chats have no invite")
  end)

  run("test_no_row_without_party_api", function()
    setup()
    _G.C_PartyInfo = nil
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(#root.buttons == 0, "no invite API, no row")
  end)
end
