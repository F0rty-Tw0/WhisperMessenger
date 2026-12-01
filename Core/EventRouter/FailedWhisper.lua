local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PendingOutgoing = ns.EventRouterPendingOutgoing or require("WhisperMessenger.Core.EventRouter.PendingOutgoing")
local OutgoingDelivery = ns.OutgoingDelivery or require("WhisperMessenger.Model.OutgoingDelivery")
local Store = ns.ConversationStore or require("WhisperMessenger.Model.ConversationStore")
local RosterLookup = ns.RosterLookup or require("WhisperMessenger.Model.RosterLookup")
local BNetResolver = ns.BNetResolver or require("WhisperMessenger.Transport.BNetResolver")
local Availability = ns.Availability or require("WhisperMessenger.Transport.Availability")

-- A character whisper to someone offline or nonexistent gets no echo; the
-- game only prints "No player named '%s' is currently playing.". That line,
-- for a target we have a pending send to, is the one positive signal that a
-- send failed, so only it marks a message failed. Unmatched pending sends
-- still just expire.
local FailedWhisper = {}

local function namedBy(template, text, name)
  return type(name) == "string" and name ~= "" and string.format(template, name) == text
end

-- No echo means no GUID, so a chat started from a bare name would show no
-- class. An offline guild or community member can still be identified from
-- the roster.
local function applyRosterIdentity(state, record)
  record.guid = record.guid or RosterLookup.FindGUIDByName(state.clubApi or _G["C_Club"], record.target)
  local playerInfo = BNetResolver.ResolvePlayerInfo(state.playerInfoByGUID, record.guid)
  if playerInfo then
    record.className = playerInfo.className
    record.classTag = playerInfo.classTag
    record.raceName = playerInfo.raceName
    record.raceTag = playerInfo.raceTag
  end
end

-- The game just said they are not playing: that beats an earlier whisper's
-- proof of life, which would otherwise keep them online for minutes.
local function markOffline(state, guid)
  if guid == nil then
    return
  end
  state.availabilityByGUID = state.availabilityByGUID or {}
  local existing = state.availabilityByGUID[guid]
  local offline = Availability.FromStatus("Offline")
  -- time() like a /who answer's whoAreaAt: only a newer /who shows them again.
  offline.notPlayingAt = type(_G.time) == "function" and _G.time() or nil
  state.availabilityByGUID[guid] = offline
  if (existing == nil or existing.status ~= "Offline") and type(state.onAvailabilityChanged) == "function" then
    state.onAvailabilityChanged(guid)
  end
end

-- text has already passed the router's secret-value guard.
function FailedWhisper.Handle(state, text)
  local template = _G.ERR_CHAT_PLAYER_NOT_FOUND_S
  if type(text) ~= "string" or type(template) ~= "string" or type(state.pendingOutgoing) ~= "table" then
    return nil
  end
  local now = state.now and state.now() or nil
  local conversationKey, entry = PendingOutgoing.ConsumeWhere(state, function(pending)
    if (pending.channel or "WOW") ~= "WOW" or pending.reactionControl ~= nil then
      return false
    end
    return namedBy(template, text, pending.target) or namedBy(template, text, pending.displayName)
  end, now)
  if entry == nil then
    return nil
  end
  -- Every part of a long whisper fails the same way: one record with the
  -- whole message, so Retry sends all of it again.
  if entry.wireId ~= nil and (entry.partCount or 1) > 1 then
    PendingOutgoing.DropWire(state, entry.wireId)
    entry.text = entry.fullText or entry.text
  end
  local sentAt = entry.createdAt or now or 0
  local record = OutgoingDelivery.BuildRecord(entry, sentAt, "failed", "Player not found")
  applyRosterIdentity(state, record)
  Store.AppendOutgoing(state.store, conversationKey, record)
  local conversation = state.store.conversations[conversationKey]
  if conversation then
    conversation.conversationKey = conversationKey
  end
  markOffline(state, record.guid or (conversation and conversation.guid))
  return conversation
end

ns.EventRouterFailedWhisper = FailedWhisper
return FailedWhisper
