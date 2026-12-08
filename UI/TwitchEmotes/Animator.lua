local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Source = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local Markup = ns.TwitchEmoteMarkup or require("WhisperMessenger.UI.TwitchEmotes.Markup")

local floor = math.floor
local find, sub = string.find, string.sub
local concat = table.concat
local pairs, ipairs, next = pairs, ipairs, next

-- Steps animated Twitch emotes by rewriting their FontStrings' text from one
-- hidden-with-the-window driver frame, only when a frame index changes.
local TwitchEmoteAnimator = {}

local TICK_SECONDS = 0.033

local entries = {}
local driver
local sinceTick = 0

local function replaceAll(text, markup, replacement)
  local parts, init = {}, 1
  while true do
    local first, last = find(text, markup, init, true)
    if first == nil then
      break
    end
    parts[#parts + 1] = sub(text, init, first - 1)
    parts[#parts + 1] = replacement
    init = last + 1
  end
  if init == 1 then
    return text
  end
  parts[#parts + 1] = sub(text, init)
  return concat(parts)
end

local function frameAt(item, now)
  local anim = item.anim
  return floor(now * anim.framerate) % anim.nFrames
end

local function anyFrameChanged(entry, now)
  local frames = entry.frames
  for i, item in ipairs(entry.animated) do
    if frameAt(item, now) ~= frames[i] then
      return true
    end
  end
  return false
end

-- Runs every tick for every visible entry: allocates only when a frame changes.
local function step(fontString, entry, now)
  if not anyFrameChanged(entry, now) then
    return
  end
  local frames = entry.frames
  local text = entry.baseText
  for i, item in ipairs(entry.animated) do
    local frame = frameAt(item, now)
    frames[i] = frame
    text = replaceAll(text, item.markup, Markup.Build(item, item.height, item.width, frame))
  end
  fontString:SetText(text)
end

local function stopIfEmpty()
  if driver and next(entries) == nil then
    driver:SetScript("OnUpdate", nil)
  end
end

local function onUpdate(_self, elapsed)
  sinceTick = sinceTick + elapsed
  if sinceTick < TICK_SECONDS then
    return
  end
  sinceTick = 0
  -- Animation turned off in TwitchEmotes while playing: back to frame 0, stop.
  if not Source.AnimationOn() then
    for fontString, entry in pairs(entries) do
      fontString:SetText(entry.baseText)
      entries[fontString] = nil
    end
    stopIfEmpty()
    return
  end
  local now = _G.GetTime()
  for fontString, entry in pairs(entries) do
    if not fontString:IsShown() then
      entries[fontString] = nil
    elseif fontString:IsVisible() then
      step(fontString, entry, now)
    end
  end
  stopIfEmpty()
end

local function startIfNeeded()
  if driver and next(entries) ~= nil and driver:GetScript("OnUpdate") == nil then
    driver:SetScript("OnUpdate", onUpdate)
  end
end

function TwitchEmoteAnimator.Attach(parentFrame, factory)
  if driver == nil then
    driver = factory.CreateFrame("Frame", nil, parentFrame)
    driver:Show()
  else
    driver:SetParent(parentFrame)
  end
  startIfNeeded()
  return driver
end

function TwitchEmoteAnimator.Unregister(fontString)
  entries[fontString] = nil
  stopIfEmpty()
end

function TwitchEmoteAnimator.Register(fontString, baseText, animated)
  if animated == nil or animated[1] == nil or not Source.AnimationOn() then
    TwitchEmoteAnimator.Unregister(fontString)
    return
  end
  local frames = {}
  for i = 1, #animated do
    frames[i] = 0
  end
  entries[fontString] = { baseText = baseText, animated = animated, frames = frames }
  startIfNeeded()
end

ns.TwitchEmoteAnimator = TwitchEmoteAnimator
return TwitchEmoteAnimator
