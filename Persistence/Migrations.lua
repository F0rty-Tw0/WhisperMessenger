local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Migrations = {
  CURRENT_VERSION = 8,
}

-- Versions up to 2.2.2 saved a contact's faction in the client's language,
-- while every reader compares it with the English token. Each locale
-- catalog's "Alliance" / "Horde" text maps back to the token.
local TRANSLATED_FACTIONS = {
  ["Allianz"] = "Alliance",
  ["Alianza"] = "Alliance",
  ["Alleanza"] = "Alliance",
  ["Aliança"] = "Alliance",
  ["Альянс"] = "Alliance",
  ["얼라이언스"] = "Alliance",
  ["联盟"] = "Alliance",
  ["聯盟"] = "Alliance",
  ["Horda"] = "Horde",
  ["Orda"] = "Horde",
  ["Орда"] = "Horde",
  ["호드"] = "Horde",
  ["部落"] = "Horde",
}

-- Runs on every load: cheap, and repairs saves an older version wrote again.
local function restoreFactionTokens(conversations)
  for _, conv in pairs(conversations) do
    if type(conv) == "table" and type(conv.factionName) == "string" then
      conv.factionName = TRANSLATED_FACTIONS[conv.factionName] or conv.factionName
    end
  end
end

local function isFlatChannelShape(channelMessages)
  if type(channelMessages) ~= "table" then
    return false
  end
  if type(channelMessages.entries) == "table" then
    return true
  end
  if next(channelMessages) == nil then
    return true
  end
  return false
end

local function entrySequence(entry)
  return tonumber(entry and entry.sequence) or 0
end

local function shouldReplace(existing, candidate)
  if existing == nil then
    return true
  end
  local existingSentAt = existing.sentAt or 0
  local candidateSentAt = candidate.sentAt or 0
  if existingSentAt ~= candidateSentAt then
    return existingSentAt < candidateSentAt
  end
  return entrySequence(existing) < entrySequence(candidate)
end

local function flattenPerProfileChannelMessages(legacy)
  local flat = { entries = {}, nextSequence = 0 }
  for _, bucket in pairs(legacy) do
    if type(bucket) == "table" then
      local bucketSequence = tonumber(bucket.nextSequence)
      if bucketSequence and bucketSequence > flat.nextSequence then
        flat.nextSequence = bucketSequence
      end
      local bucketEntries = type(bucket.entries) == "table" and bucket.entries or nil
      if bucketEntries then
        for key, entry in pairs(bucketEntries) do
          if type(entry) == "table" and type(entry.sentAt) == "number" then
            if shouldReplace(flat.entries[key], entry) then
              flat.entries[key] = entry
            end
            local seq = entrySequence(entry)
            if seq > flat.nextSequence then
              flat.nextSequence = seq
            end
          end
        end
      end
    end
  end
  return flat
end

-- Settings that no longer exist; dropped on every load so old saves get cleaned.
-- Sender names are always class-coloured now, so classColorSenderNames is gone.
-- The screen edge glow always uses the theme's accent, so its colour keys are gone.
local function dropRetiredSettings(settings)
  if type(settings) ~= "table" then
    return
  end
  settings.classColorSenderNames = nil
  settings.edgeGlowColor = nil
  settings.edgeGlowCustom = nil
end

-- Account tables that were saved but never read; dropped on every load so old
-- saves get cleaned. Versions before this one put both back as empty tables.
local function dropRetiredAccountKeys(accountState)
  accountState.contacts = nil
  accountState.pendingHydration = nil
end

-- Player levels became default-on on 2026-12-02, and the owner chose to turn
-- them on once for everyone: a "hide levels" saved before schema 7 goes back
-- to unset (shown). A choice saved after this update is kept.
-- Fixed on purpose: tying it to CURRENT_VERSION would reset the choice again
-- at every later schema bump.
local PLAYER_LEVELS_RESET_VERSION = 7

local function resetPlayerLevelsOptOut(accountState, incomingVersion)
  if type(incomingVersion) ~= "number" or incomingVersion >= PLAYER_LEVELS_RESET_VERSION then
    return
  end
  if type(accountState.settings) == "table" and accountState.settings.showPlayerLevels == false then
    accountState.settings.showPlayerLevels = nil
  end
end

function Migrations.Apply(accountState, schema)
  accountState = accountState or schema.NewAccountState()
  local incomingVersion = accountState.schemaVersion

  if accountState.schemaVersion == nil then
    accountState.schemaVersion = Migrations.CURRENT_VERSION
  end

  if accountState.conversations == nil then
    accountState.conversations = {}
  end

  if accountState.channelMessages == nil then
    accountState.channelMessages = {}
  elseif not isFlatChannelShape(accountState.channelMessages) then
    accountState.channelMessages = flattenPerProfileChannelMessages(accountState.channelMessages)
  end

  -- Strip legacy AFK/DND system messages from saved conversations
  for _, conv in pairs(accountState.conversations) do
    if conv.messages then
      local filtered = {}
      for _, msg in ipairs(conv.messages) do
        if msg.eventName ~= "CHAT_MSG_AFK" and msg.eventName ~= "CHAT_MSG_DND" then
          filtered[#filtered + 1] = msg
        end
      end
      conv.messages = filtered
    end
  end

  -- Whisper records use WOW and BN everywhere outside the group-channel
  -- model. Convert the v5 typed values on every load because users who
  -- already reached v5 still need this repair.
  for key, conv in pairs(accountState.conversations) do
    if type(conv) == "table" then
      if conv.channel == "WHISPER" then
        conv.channel = "WOW"
      elseif conv.channel == "BN_WHISPER" then
        conv.channel = "BN"
      elseif conv.channel == nil and type(key) == "string" then
        if string.find(key, "wow::", 1, true) == 1 or string.find(key, "::WOW::", 1, true) then
          conv.channel = "WOW"
        elseif string.find(key, "bnet::", 1, true) == 1 or string.find(key, "::BN::", 1, true) then
          conv.channel = "BN"
        end
      end
    end
  end

  restoreFactionTokens(accountState.conversations)
  resetPlayerLevelsOptOut(accountState, incomingVersion)
  dropRetiredSettings(accountState.settings)
  dropRetiredAccountKeys(accountState)

  accountState.schemaVersion = Migrations.CURRENT_VERSION
  return accountState
end

ns.Migrations = Migrations

return Migrations
