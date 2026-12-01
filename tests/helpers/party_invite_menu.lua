-- Fakes for the group invite row of WM's own contact menu
-- (UI/ContactsList/PartyInviteMenuEntry.lua). Setup(inviteType) installs fresh
-- game globals and returns `calls`, which records every invite API call as
-- "Api:arg" and every system message as "Message:text". Runner() returns a
-- run(name, fn) that puts every touched global back after each test.
local PartyInviteMenu = {}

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
  "ChatFrameUtil",
  "issecretvalue",
  "PARTY_INVITE",
  "SUGGEST_INVITE",
  "REQUEST_INVITE",
  "ERR_GROUP_FULL",
}

function PartyInviteMenu.NewRoot()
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

function PartyInviteMenu.WowItem(status)
  return { channel = "WOW", displayName = "Arthas", guid = "Player-1-A", availability = status and { status = status } or nil }
end

function PartyInviteMenu.BnItem()
  return { channel = "BN", displayName = "Jaina", battleTag = "Jaina#1", bnetAccountID = 7 }
end

function PartyInviteMenu.OnlyButton(root)
  assert(#root.buttons == 1, "one invite row, got " .. #root.buttons)
  return root.buttons[1]
end

-- The party is full: suggestions must print the game's message instead.
function PartyInviteMenu.FillGroup()
  _G.C_PartyInfo.IsPartyFull = function()
    return true
  end
end

-- The game finds `guid` in your group (the GUID check catches cross-realm).
function PartyInviteMenu.GroupedByGuid(guid)
  _G.C_PartyInfo.IsGUIDInGroup = function(candidate)
    return candidate == guid
  end
end

-- The game treats `value` as a secret value.
function PartyInviteMenu.MarkSecret(value)
  rawset(_G, "issecretvalue", function(candidate)
    return candidate == value
  end)
end

function PartyInviteMenu.Setup(inviteType)
  local calls = {}
  local function record(api)
    return function(arg)
      calls[#calls + 1] = api .. ":" .. tostring(arg)
    end
  end
  _G.C_PartyInfo = { InviteUnit = record("InviteUnit"), RequestInviteFromUnit = record("RequestInviteFromUnit") }
  _G.C_BattleNet = {
    GetAccountInfoByID = function(id)
      if id ~= 7 then
        return nil
      end
      return { gameAccountInfo = { playerGuid = "Player-2-J", gameAccountID = 42, characterName = "Jaina" } }
    end,
    InviteFriend = record("InviteFriend"),
  }
  _G.BNRequestInviteFriend = record("BNRequestInviteFriend")
  _G.ChatFrameUtil = { DisplaySystemMessageInPrimary = record("Message") }
  _G.GetDisplayedInviteType = function()
    return inviteType or "INVITE"
  end
  _G.PARTY_INVITE = "Invite"
  _G.SUGGEST_INVITE = "Suggest Invite"
  _G.REQUEST_INVITE = "Request Invite"
  _G.ERR_GROUP_FULL = "Your party is full."
  return calls
end

function PartyInviteMenu.Runner()
  local saved = {}
  for _, key in ipairs(GLOBALS) do
    saved[key] = _G[key]
  end
  return function(name, fn)
    local ok, err = pcall(fn)
    for _, key in ipairs(GLOBALS) do
      _G[key] = saved[key]
    end
    if not ok then
      error(name .. ": " .. tostring(err), 0)
    end
  end
end

return PartyInviteMenu
