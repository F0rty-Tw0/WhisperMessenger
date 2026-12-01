local PartyInviteMenuEntry = require("WhisperMessenger.UI.ContactsList.PartyInviteMenuEntry")
local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")

-- The Invite / Suggest Invite / Request Invite row of WM's own contact menu
-- (WoW: Forever with the gamepad UI on), which stands in for the game's
-- player menu and so must offer the game's group invite.

local GLOBALS = {
  "C_PartyInfo",
  "C_BattleNet",
  "BNRequestInviteFriend",
  "CanGroupWithAccount",
  "GetDisplayedInviteType",
  "UnitInParty",
  "UnitInRaid",
  "UnitGUID",
  "UnitName",
  "GetPlayerInfoByGUID",
  "PARTY_INVITE",
  "SUGGEST_INVITE",
  "REQUEST_INVITE",
}

local function newRoot()
  local root = { buttons = {} }
  function root:CreateButton(text, callback)
    local button = { text = text, callback = callback, enabled = true }
    function button:SetEnabled(enabled)
      self.enabled = enabled
    end
    self.buttons[#self.buttons + 1] = button
    return button
  end
  return root
end

local function wowItem(status)
  return { channel = "WOW", displayName = "Arthas", guid = "Player-1-A", availability = status and { status = status } or nil }
end

local function bnItem()
  return { channel = "BN", displayName = "Jaina", battleTag = "Jaina#1", bnetAccountID = 7 }
end

-- Fresh fakes per test: calls records every invite API call as "Api:arg".
local function setup(inviteType)
  local calls = {}
  _G.C_PartyInfo = {
    InviteUnit = function(name)
      calls[#calls + 1] = "InviteUnit:" .. name
    end,
    RequestInviteFromUnit = function(name)
      calls[#calls + 1] = "RequestInviteFromUnit:" .. name
    end,
  }
  _G.C_BattleNet = {
    GetAccountInfoByID = function(id)
      if id ~= 7 then
        return nil
      end
      return { gameAccountInfo = { playerGuid = "Player-2-J", gameAccountID = 42, characterName = "Jaina" } }
    end,
    InviteFriend = function(gameAccountID)
      calls[#calls + 1] = "InviteFriend:" .. gameAccountID
    end,
  }
  _G.BNRequestInviteFriend = function(gameAccountID)
    calls[#calls + 1] = "BNRequestInviteFriend:" .. gameAccountID
  end
  _G.GetDisplayedInviteType = function()
    return inviteType or "INVITE"
  end
  _G.PARTY_INVITE = "Invite"
  _G.SUGGEST_INVITE = "Suggest Invite"
  _G.REQUEST_INVITE = "Request Invite"
  return calls
end

local function onlyButton(root)
  assert(#root.buttons == 1, "one invite row, got " .. #root.buttons)
  return root.buttons[1]
end

return function()
  local saved = {}
  for _, key in ipairs(GLOBALS) do
    saved[key] = _G[key]
  end

  local function run(name, fn)
    local ok, err = pcall(fn)
    for _, key in ipairs(GLOBALS) do
      _G[key] = saved[key]
    end
    if not ok then
      error(name .. ": " .. tostring(err), 0)
    end
  end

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
    _G.C_PartyInfo.IsGUIDInGroup = function(guid)
      return guid == "Player-1-A"
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    assert(onlyButton(root).enabled == false, "a cross-realm member matches by GUID")
  end)

  run("test_suggest_to_full_group_sends_nothing", function()
    local calls = setup("SUGGEST_INVITE")
    _G.C_PartyInfo.IsPartyFull = function()
      return true
    end
    local root = newRoot()
    PartyInviteMenuEntry.Add(root, wowItem())
    onlyButton(root).callback()
    assert(#calls == 0, "full group: no suggestion sent, got " .. tostring(calls[1]))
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
