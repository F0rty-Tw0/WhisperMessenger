local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local LocalPlayer = ns.LocalPlayer or require("WhisperMessenger.Core.LocalPlayer")
local SenderLevel = ns.SenderLevel or require("WhisperMessenger.Model.SenderLevel")
local DisplayName = ns.DisplayName or require("WhisperMessenger.Util.DisplayName")
local SeenLevelEvents = ns.SeenLevelEvents or require("WhisperMessenger.Core.SeenLevelEvents")
local Mention = ns.GroupChatIngestMention or require("WhisperMessenger.Model.Mention")

-- The stored form of a line in a channel chat: a public channel or Nearby.
local ChannelMessage = {}

local CHANNEL = "CHANNEL"

-- Shared and read-only, so a line without player info allocates nothing.
local NO_PLAYER_INFO = {}

-- playerInfo: the sender's class and race (BNetResolver.ResolvePlayerInfo), or
-- nil when the game does not know them.
function ChannelMessage.Build(payload, direction, sentAt, playerInfo)
  playerInfo = playerInfo or NO_PLAYER_INFO
  local message = {
    id = tostring(payload.lineID or sentAt),
    direction = direction,
    kind = "user",
    text = payload.text,
    sentAt = sentAt,
    lineID = payload.lineID,
    guid = payload.guid,
    playerName = payload.playerName,
    channel = CHANNEL,
    -- Class icon and colour for the bubble, as on group lines.
    className = playerInfo.className,
    classTag = playerInfo.classTag,
    raceName = playerInfo.raceName,
    raceTag = playerInfo.raceTag,
  }
  if direction == "out" then
    -- Same frozen sender fields as the player's own group lines.
    message.senderClassTag = playerInfo.classTag or LocalPlayer.ClassTag()
    message.senderName = LocalPlayer.Name()
  else
    if Mention.Matches(payload.text, Mention.PlayerName()) then
      message.mention = true
    end
    -- Only while levels are shown: busy Trade chat pays nothing when off.
    if payload.guid and DisplayName.ShowPlayerLevels() then
      message.senderLevel = SenderLevel.Lookup(payload.guid, payload.playerName)
      SeenLevelEvents.Record(payload.guid, payload.playerName, message.senderLevel)
    end
  end
  return message
end

ns.ChannelMessage = ChannelMessage
return ChannelMessage
