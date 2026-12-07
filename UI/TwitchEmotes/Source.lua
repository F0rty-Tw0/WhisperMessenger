local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ReactionAssets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")

-- Reads the TwitchEmotes addon's globals at call time. Never writes them.
local TwitchEmoteSource = {}

local SQUARE_SUFFIXES = { [""] = true, [":LARGE"] = true, [":XLARGE"] = true, [":XXLARGE"] = true }
local METADATA_FIELDS = { "nFrames", "framerate", "frameWidth", "frameHeight", "imageWidth", "imageHeight" }

local enabled = true
local cachedNames = nil

local function isPositiveNumber(value)
  return type(value) == "number" and value > 0
end

local function staticAspect(suffix)
  if SQUARE_SUFFIXES[suffix] then
    return 1
  end
  local h, w = suffix:match("^:(%d+):(%d+)$")
  h, w = tonumber(h), tonumber(w)
  if not (isPositiveNumber(h) and isPositiveNumber(w)) then
    return nil
  end
  return w / h
end

local function readAnimation(meta)
  for _, field in ipairs(METADATA_FIELDS) do
    if not isPositiveNumber(meta[field]) then
      return nil
    end
  end
  local imageFrameHeight = meta.imageFrameHeight
  if imageFrameHeight ~= nil and not isPositiveNumber(imageFrameHeight) then
    return nil
  end
  local anim = {
    nFrames = meta.nFrames,
    framerate = meta.framerate,
    frameH = imageFrameHeight or meta.frameHeight,
    right = imageFrameHeight and meta.imageWidth or meta.frameWidth,
    texW = meta.imageWidth,
    texH = meta.imageHeight,
  }
  return anim, meta.frameWidth / meta.frameHeight
end

function TwitchEmoteSource.IsAvailable()
  return type(_G.TwitchEmotes_emoticons) == "table" and type(_G.TwitchEmotes_defaultpack) == "table"
end

function TwitchEmoteSource.SetEnabled(value)
  enabled = value ~= false
end

function TwitchEmoteSource.IsActive()
  return enabled and TwitchEmoteSource.IsAvailable()
end

function TwitchEmoteSource.Lookup(word)
  if type(word) ~= "string" or not TwitchEmoteSource.IsAvailable() then
    return nil
  end
  local id = _G.TwitchEmotes_emoticons[word]
  local value = id ~= nil and _G.TwitchEmotes_defaultpack[id] or nil
  if type(value) ~= "string" then
    return nil
  end
  local path, suffix = value:match("^([^:]+)(.*)$")
  if not path then
    return nil
  end
  local allMeta = _G.TwitchEmotes_animation_metadata
  local meta = type(allMeta) == "table" and allMeta[path] or nil
  local anim, aspect
  if type(meta) == "table" then
    anim, aspect = readAnimation(meta)
    if not anim then
      return nil
    end
  else
    aspect = staticAspect(suffix)
    if not aspect then
      return nil
    end
  end
  return { name = word, path = path, aspect = aspect, anim = anim }
end

local function hiddenNames()
  local hidden = {}
  local excluded = _G.TwitchEmotes_ExcludedSuggestions
  if type(excluded) == "table" then
    for _, name in ipairs(excluded) do
      hidden[name] = true
    end
  end
  for _, key in ipairs(ReactionAssets.KEYS) do
    hidden[":" .. key .. ":"] = true
  end
  return hidden
end

local function sortKey(name)
  return string.lower(name:match("^:?(.-):?$"))
end

local function compareNames(a, b)
  local ka, kb = sortKey(a), sortKey(b)
  if ka ~= kb then
    return ka < kb
  end
  return a < b
end

function TwitchEmoteSource.Names()
  if not TwitchEmoteSource.IsAvailable() then
    return {}
  end
  if cachedNames then
    return cachedNames
  end
  local hidden = hiddenNames()
  local names = {}
  for name in pairs(_G.TwitchEmotes_emoticons) do
    if type(name) == "string" and not hidden[name] and TwitchEmoteSource.Lookup(name) then
      names[#names + 1] = name
    end
  end
  table.sort(names, compareNames)
  cachedNames = names
  return names
end

function TwitchEmoteSource.Invalidate()
  cachedNames = nil
end

function TwitchEmoteSource.AnimationOn()
  local settings = _G.Emoticons_Settings
  if type(settings) ~= "table" then
    return true
  end
  return settings.ENABLE_ANIMATEDEMOTES ~= false
end

ns.TwitchEmoteSource = TwitchEmoteSource
return TwitchEmoteSource
