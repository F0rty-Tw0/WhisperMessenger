local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Slash-command checks for text the player will send through the game's own
-- chat box. Addon code never fills that box: the game blocks the player's
-- Enter on a box the addon opened (seen in game for /use and /ginvite), so
-- callers show the command in the copy dialog instead.
local ChatPrefill = {}

-- Commands the game blocks from addon code that IsSecureCmd does not list,
-- by the key of their SLASH_<KEY>n alias globals (localized by the game).
-- GUILD_INVITE: C_GuildInfo.Invite raises ADDON_ACTION_FORBIDDEN (player
-- report, Retail). The other guild roster commands call the same family
-- (C_GuildInfo.Uninvite, Promote, Demote, SetLeader, Leave), so they go to
-- the copy dialog too rather than wait for their own report.
local BLOCKED_COMMAND_KEYS = {
  "GUILD_INVITE",
  "GUILD_UNINVITE",
  "GUILD_PROMOTE",
  "GUILD_DEMOTE",
  "GUILD_LEADER",
  "GUILD_LEAVE",
}

local function isBlockedAlias(command)
  local upper = string.upper(command)
  for _, key in ipairs(BLOCKED_COMMAND_KEYS) do
    local index = 1
    local alias = _G["SLASH_" .. key .. index]
    while type(alias) == "string" do
      if string.upper(alias) == upper then
        return true
      end
      index = index + 1
      alias = _G["SLASH_" .. key .. index]
    end
  end
  return false
end

local function isSecureCommand(command)
  if type(_G.IsSecureCmd) ~= "function" then
    return false
  end
  local ok, protected = pcall(_G.IsSecureCmd, command)
  return ok and protected == true
end

-- True when addon code running the text's command gets blocked: the game
-- lists it as protected (/use, /target, /cast, ...) or it is a known blocked
-- one (/ginvite). Any error answers "no".
function ChatPrefill.IsProtectedCommand(text)
  if type(text) ~= "string" then
    return false
  end
  local command = string.match(text, "^(/[^%s]+)")
  if command == nil then
    return false
  end
  return isBlockedAlias(command) or isSecureCommand(command)
end

ns.ChatPrefill = ChatPrefill
return ChatPrefill
