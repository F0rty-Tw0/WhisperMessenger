local PartyInviteMenuEntry = require("WhisperMessenger.UI.ContactsList.PartyInviteMenuEntry")
local Fixture = require("tests.helpers.party_invite_menu")

-- The group invite row of WM's own contact menu for a Battle.net friend:
-- it invites the friend's logged-in game account.

local newRoot, bnItem, onlyButton, setup = Fixture.NewRoot, Fixture.BnItem, Fixture.OnlyButton, Fixture.Setup

return function()
  local run = Fixture.Runner()

  run("test_bnet_friend_invites_the_game_account", function()
    local calls = setup("INVITE")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    onlyButton(root).callback()
    assert(calls[1] == "InviteFriend:42", "invites the friend's game account, got " .. tostring(calls[1]))
  end)

  run("test_bnet_request_invite", function()
    local calls = setup("REQUEST_INVITE")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    onlyButton(root).callback()
    assert(calls[1] == "BNRequestInviteFriend:42", "asks to join the friend, got " .. tostring(calls[1]))
  end)

  run("test_bnet_suggest_to_full_group_sends_nothing", function()
    local calls = setup("SUGGEST_INVITE")
    Fixture.FillGroup()
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    onlyButton(root).callback()
    assert(calls[1] == "Message:Your party is full." and calls[2] == nil, "full group: message only, got " .. tostring(calls[1]))
  end)

  run("test_bnet_greyed_out_when_grouped_by_guid", function()
    setup()
    Fixture.GroupedByGuid("Player-2-J")
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    assert(onlyButton(root).enabled == false, "the friend's character is in your group: greyed out")
  end)

  run("test_no_row_for_bnet_friend_not_in_game", function()
    setup()
    _G.C_BattleNet.GetAccountInfoByID = function()
      return { gameAccountInfo = {} }
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    assert(#root.buttons == 0, "no invite for a friend on the app only")
  end)

  run("test_bnet_greyed_out_when_cannot_group", function()
    setup()
    _G.CanGroupWithAccount = function()
      return false
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, bnItem())
    assert(onlyButton(root).enabled == false, "the game says no grouping: greyed out")
  end)
end
