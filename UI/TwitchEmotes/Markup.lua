local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Source = ns.TwitchEmoteSource or require("WhisperMessenger.UI.TwitchEmotes.Source")
local ReactionAssets = ns.ChatBubbleReactionAssets or require("WhisperMessenger.UI.ChatBubble.ReactionAssets")

local floor, max, min = math.floor, math.max, math.min
local find, sub = string.find, string.sub

-- Sizes TwitchEmotes entries and turns emote names in chat text into our own
-- |T...|t markup. Escape sequences are copied through unscanned.
local TwitchEmoteMarkup = {}

local MIN_HEIGHT = 4
local DEFAULT_WIDTH_FACTOR = 4
-- TwitchEmotes' word delimiters plus the escape bar.
local WORD_AT = "^[^%s,'<>?%-%.!|]+"
local COLOUR_CODE = "^%x%x%x%x%x%x%x%x$"
local COLOUR_CODE_LENGTH = 8
-- Retail's named colour form: |cnGREEN_FONT_COLOR:text|r.
local NAMED_COLOUR_AT = "^|cn[^:|]*:"
-- Escape codes with a body, and the code that closes it.
local ESCAPE_CLOSERS = { T = "|t", A = "|a", K = "|k" }

function TwitchEmoteMarkup.Size(entry, height, maxWidth)
  local aspect = entry.aspect
  local width = max(1, floor(height * aspect + 0.5))
  -- Bubble widths can be fractional; |T sizes must be whole pixels.
  local cap = max(MIN_HEIGHT, floor(maxWidth or DEFAULT_WIDTH_FACTOR * height))
  if width <= cap then
    return height, width
  end
  local scaled = max(MIN_HEIGHT, floor(height * cap / width + 0.5))
  return scaled, min(cap, floor(scaled * aspect + 0.5))
end

function TwitchEmoteMarkup.Build(entry, height, width, frame)
  local anim = entry.anim
  if anim == nil then
    return "|T" .. entry.path .. ":" .. height .. ":" .. width .. "|t"
  end
  local top = (frame % anim.nFrames) * anim.frameH
  local crop = anim.texW .. ":" .. anim.texH .. ":0:" .. anim.right .. ":" .. top .. ":" .. (top + anim.frameH)
  return "|T" .. entry.path .. ":" .. height .. ":" .. width .. ":0:0:" .. crop .. "|t"
end

local function linkEnd(text, pipeAt)
  local _, dataEnd = find(text, "|h", pipeAt + 2, true)
  if dataEnd == nil then
    return #text
  end
  local _, stop = find(text, "|h", dataEnd + 1, true)
  return stop or #text
end

-- Last byte of the escape sequence that starts at pipeAt. Only the colour
-- code itself is skipped for |c, so the coloured text is still scanned.
local function escapeEnd(text, pipeAt)
  local code = sub(text, pipeAt + 1, pipeAt + 1)
  if code == "|" or code == "r" then
    return pipeAt + 1
  end
  if code == "H" then
    return linkEnd(text, pipeAt)
  end
  local closer = ESCAPE_CLOSERS[code]
  if closer then
    local _, stop = find(text, closer, pipeAt + 2, true)
    return stop or #text
  end
  if code == "c" then
    local hexCode = sub(text, pipeAt + 2, pipeAt + 1 + COLOUR_CODE_LENGTH)
    if find(hexCode, COLOUR_CODE) then
      return pipeAt + 1 + COLOUR_CODE_LENGTH
    end
    local _, namedEnd = find(text, NAMED_COLOUR_AT, pipeAt)
    if namedEnd then
      return namedEnd
    end
  end
  -- Any other code (|n, a bad |c) is two bytes, so its letter is not read as text.
  return min(pipeAt + 1, #text)
end

local function collect(animated, entry, markup, height, width)
  for _, item in ipairs(animated) do
    if item.markup == markup then
      return
    end
  end
  animated[#animated + 1] = { markup = markup, path = entry.path, height = height, width = width, anim = entry.anim }
end

local function emoteMarkup(entry, opts)
  local wanted = opts and opts.emoteHeight or ReactionAssets.GetIconSize()
  local height, width = TwitchEmoteMarkup.Size(entry, wanted, opts and opts.maxWidth)
  local markup = TwitchEmoteMarkup.Build(entry, height, width, 0)
  local animated = opts and opts.animated
  if entry.anim and type(animated) == "table" then
    collect(animated, entry, markup, height, width)
  end
  return markup
end

-- opts, all optional: emoteHeight (default: our emoji size), maxWidth, and
-- animated, a list that collects the animated emotes for the Animator.
function TwitchEmoteMarkup.Replace(text, opts)
  if type(text) ~= "string" or not Source.IsActive() then
    return text
  end
  local output = nil
  local copied = 1
  local cursor = 1
  local length = #text
  while cursor <= length do
    if sub(text, cursor, cursor) == "|" then
      cursor = escapeEnd(text, cursor) + 1
    else
      local _, stop = find(text, WORD_AT, cursor)
      if stop == nil then
        cursor = cursor + 1
      else
        local entry = Source.Lookup(sub(text, cursor, stop))
        if entry then
          output = output or {}
          output[#output + 1] = sub(text, copied, cursor - 1)
          output[#output + 1] = emoteMarkup(entry, opts)
          copied = stop + 1
        end
        cursor = stop + 1
      end
    end
  end
  if output == nil then
    return text
  end
  output[#output + 1] = sub(text, copied)
  return table.concat(output)
end

ns.TwitchEmoteMarkup = TwitchEmoteMarkup
return TwitchEmoteMarkup
