local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local NearbyChat = ns.NearbyChat or require("WhisperMessenger.Core.NearbyChat")
local NearbyIngest = ns.NearbyIngest or require("WhisperMessenger.Core.Ingest.NearbyIngest")
local IncomingAlerts = ns.BootstrapEventBridgeIncomingAlerts or require("WhisperMessenger.Core.Bootstrap.EventBridge.IncomingAlerts")

-- Looked up at call time: RestrictedActions loads later in the TOC.
local function isSuspended()
  local RestrictedActions = ns.BootstrapRestrictedActions or require("WhisperMessenger.Core.Bootstrap.RestrictedActions")
  return RestrictedActions.IsSuspended()
end

-- Listens to what players say and yell for the Nearby chat. Owns its frame so
-- these events never pass through the main event chain. NPC speech has its own
-- events and never arrives here.
local NearbyEvents = {}

local EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL" }

local ipairs = ipairs

---@type table|nil
local runtime = nil
local frame = nil
local enabled = false

-- A mute silences mentions too, as in the other channel chats.
local function alertAndRefresh(rt, conversation, meta)
  if meta and meta.mention and not conversation.muted then
    IncomingAlerts.Notify(rt.accountState.settings, "mention")
  end
  rt.scheduleIncomingRefresh(conversation.conversationKey)
end

-- Arguments: 1 text, 2 playerName, 3 languageName, 11 lineID, 12 guid.
-- During a pause (a boss fight, a PvP match, a chat lock) the events stay
-- registered and the lines are dropped here, so nothing has to register them
-- again when it ends.
local function onEvent(_self, eventName, text, playerName, languageName, _, _, _, _, _, _, _, lineID, guid)
  local rt = runtime
  if rt == nil or not NearbyChat.IsTicked(rt) or rt.isChannelIngestSuspended() then
    return
  end
  local _, conversation, meta = NearbyIngest.HandleEvent(rt, eventName, {
    text = text,
    playerName = playerName,
    languageName = languageName,
    lineID = lineID,
    guid = guid,
  })
  if conversation then
    alertAndRefresh(rt, conversation, meta)
  end
end

function NearbyEvents.SetEnabled(on)
  if frame == nil or enabled == on then
    return
  end
  enabled = on
  for _, event in ipairs(EVENTS) do
    if on then
      frame:RegisterEvent(event)
    else
      frame:UnregisterEvent(event)
    end
  end
end

-- Follows the tick; off for the whole Mythic+ suspend.
function NearbyEvents.Refresh()
  if runtime == nil then
    return
  end
  NearbyEvents.SetEnabled(NearbyChat.IsTicked(runtime) and not isSuspended())
end

function NearbyEvents.Init(rt)
  runtime = rt
  rt.nearbyEvents = NearbyEvents
  if frame == nil then
    frame = _G.CreateFrame("Frame")
    frame:SetScript("OnEvent", onEvent)
  end
  NearbyEvents.Refresh()
end

ns.NearbyEvents = NearbyEvents
return NearbyEvents
