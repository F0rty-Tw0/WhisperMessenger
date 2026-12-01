local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local IgnoreList = ns.IgnoreList or require("WhisperMessenger.Model.Filters.IgnoreList")
local LocalPlayer = ns.LocalPlayer or require("WhisperMessenger.Core.LocalPlayer")
local SecretValue = ns.SecretValue or require("WhisperMessenger.Util.SecretValue")
-- stylua: ignore start
local GuildInviteMenuEntry = ns.ContactsListGuildInviteMenuEntry or require("WhisperMessenger.UI.ContactsList.GuildInviteMenuEntry")
-- stylua: ignore end

-- The group invite row of WM's own contact menu (WoW: Forever with the
-- gamepad UI on). That menu stands in for the game's player menu, so it offers
-- the game's row too: Invite, Suggest Invite or Request Invite, whichever the
-- game would show (its GetDisplayedInviteType picks from both groups).
local PartyInviteMenuEntry = {}

-- Label: the game's own translated text, English when it is missing.
local KINDS = {
  INVITE = { label = "PARTY_INVITE", fallback = "Invite" },
  SUGGEST_INVITE = { label = "SUGGEST_INVITE", fallback = "Suggest Invite" },
  REQUEST_INVITE = { label = "REQUEST_INVITE", fallback = "Request Invite" },
}

-- A missing, throwing or secret answer is nil.
local function safely(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, result = pcall(fn, ...)
  if not ok or SecretValue.Is(result) then
    return nil
  end
  return result
end

local function inviteKind(guid)
  local kind = safely(_G.GetDisplayedInviteType, guid)
  return KINDS[kind] and kind or "INVITE"
end

local function label(kind)
  local text = _G[KINDS[kind].label]
  if type(text) == "string" and text ~= "" then
    return text
  end
  return KINDS[kind].fallback
end

-- By GUID first, as the game does: a bare name misses cross-realm members.
local function inGroupWith(name, guid)
  local partyInfo = _G.C_PartyInfo
  if guid ~= nil and type(partyInfo) == "table" and safely(partyInfo.IsGUIDInGroup, guid) == true then
    return true
  end
  return safely(_G.UnitInParty, name) == true or safely(_G.UnitInRaid, name) ~= nil
end

-- Like the game: a suggestion to a full group prints "group full" instead.
local function groupFullForSuggest(kind)
  local partyInfo = _G.C_PartyInfo
  if kind ~= "SUGGEST_INVITE" or type(partyInfo) ~= "table" or safely(partyInfo.IsPartyFull) ~= true then
    return false
  end
  local chatUtil, message = _G.ChatFrameUtil, _G["ERR_GROUP_FULL"]
  if type(chatUtil) == "table" and type(message) == "string" then
    safely(chatUtil.DisplaySystemMessageInPrimary, message)
  end
  return true
end

local function addButton(root, kind, onClick, enabled)
  local button = root:CreateButton(label(kind), onClick)
  if not enabled and button and type(button.SetEnabled) == "function" then
    button:SetEnabled(false)
  end
end

local function addCharacter(root, item)
  local partyInfo = _G.C_PartyInfo
  if item.displayName == nil or type(partyInfo) ~= "table" then
    return
  end
  if type(item.availability) == "table" and item.availability.status == "Offline" then
    return
  end
  local name = IgnoreList.CharacterName(item.displayName, item.guid)
  if SecretValue.Is(name) or LocalPlayer.IsSelf(name, item.guid) then
    return
  end
  local kind = inviteKind(item.guid)
  local invite = kind == "REQUEST_INVITE" and partyInfo.RequestInviteFromUnit or partyInfo.InviteUnit
  if type(invite) ~= "function" then
    return
  end
  local target = GuildInviteMenuEntry.InviteName(name)
  addButton(root, kind, function()
    if not groupFullForSuggest(kind) then
      invite(target)
    end
  end, not inGroupWith(target, item.guid))
end

-- The friend's logged-in character, or nil when they are not in game.
local function bnGameAccount(item)
  local battleNet = _G.C_BattleNet
  if item.bnetAccountID == nil or type(battleNet) ~= "table" then
    return nil
  end
  local info = safely(battleNet.GetAccountInfoByID, item.bnetAccountID)
  local game = type(info) == "table" and info.gameAccountInfo or nil
  if type(game) ~= "table" or game.playerGuid == nil or game.gameAccountID == nil then
    return nil
  end
  return game
end

local function addBnetFriend(root, item)
  local game = bnGameAccount(item)
  if game == nil then
    return
  end
  local kind = inviteKind(game.playerGuid)
  local invite = _G.C_BattleNet.InviteFriend
  if kind == "REQUEST_INVITE" then
    invite = _G.BNRequestInviteFriend
  end
  if type(invite) ~= "function" then
    return
  end
  local canGroup = type(_G.CanGroupWithAccount) ~= "function" or safely(_G.CanGroupWithAccount, item.bnetAccountID) == true
  local grouped = game.characterName ~= nil and inGroupWith(game.characterName, game.playerGuid)
  addButton(root, kind, function()
    if not groupFullForSuggest(kind) then
      invite(game.gameAccountID)
    end
  end, canGroup and not grouped)
end

function PartyInviteMenuEntry.Add(root, item)
  if type(item) ~= "table" then
    return
  end
  if item.channel == "WOW" then
    addCharacter(root, item)
  elseif item.channel == "BN" then
    addBnetFriend(root, item)
  end
end

ns.ContactsListPartyInviteMenuEntry = PartyInviteMenuEntry
return PartyInviteMenuEntry
