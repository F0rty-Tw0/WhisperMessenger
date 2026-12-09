-- Fake TwitchEmotes globals with data copied from public TwitchEmotes mirrors.
-- Install(opts) rawsets fresh tables (tests may change them) and invalidates
-- the source cache. opts.animate (default true) sets Emoticons_Settings;
-- opts.extraEmotes (name -> pack string) adds more emotes.
-- Uninstall() clears every global and resets the source.
-- PATHS[name] is the texture path without the size suffix.

local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")

local B = "Interface\\AddOns\\TwitchEmotes\\Emotes\\"
local GLORP = "Interface\\AddOns\\TwitchEmotes_glorp\\emotes\\"

local PATHS = {
  Kappa = B .. "TwitchTV\\Kappa.tga",
  KappaPride = B .. "TwitchTV\\KappaPride.tga",
  modCheck = B .. "Custom\\modCheck.tga",
  [":hehe:"] = B .. "Custom\\hehe.tga",
  widestpeepoHappy = B .. "Pepes\\peepoHappy.tga",
  NickyQW = B .. "BTTV+FFZ\\NickyQ.tga",
  Jons = B .. "Custom\\Jons1.tga",
  [":heart:"] = B .. "Emoji\\emHeart.tga",
  peepoMphjens = B .. "TaurenDairyCo\\peepoMphjens.tga",
  Aldentge = GLORP .. "Aldentge.tga",
}

local SUFFIXES = {
  Kappa = ":28:28",
  KappaPride = ":28:28",
  modCheck = ":28:28",
  [":hehe:"] = ":28:28",
  widestpeepoHappy = ":28:224",
  NickyQW = ":LARGE",
  Jons = ":28:28",
  [":heart:"] = ":28:28",
  peepoMphjens = "",
  Aldentge = ":28:28",
}

local function buildTables(opts)
  local emoticons = { Broken = "noSuchId" }
  local defaultpack = {}
  for name, path in pairs(PATHS) do
    emoticons[name] = name
    defaultpack[name] = path .. SUFFIXES[name]
  end
  for name, value in pairs(opts.extraEmotes or {}) do
    emoticons[name] = name
    defaultpack[name] = value
  end
  local metadata = {
    [PATHS.modCheck] = {
      nFrames = 28,
      frameWidth = 32,
      frameHeight = 32,
      imageWidth = 32,
      imageHeight = 1024,
      framerate = 9,
    },
    [PATHS.Aldentge] = {
      nFrames = 103,
      frameWidth = 64,
      frameHeight = 32,
      imageWidth = 124,
      imageHeight = 6592,
      framerate = 18,
      imageFrameHeight = 64,
    },
  }
  return {
    TwitchEmotes_emoticons = emoticons,
    TwitchEmotes_defaultpack = defaultpack,
    TwitchEmotes_animation_metadata = metadata,
    TwitchEmotes_ExcludedSuggestions = { "Jons", "NickyQW" },
    Emoticons_Settings = { ENABLE_ANIMATEDEMOTES = opts.animate ~= false },
  }
end

local FakeTwitchEmotes = {}

-- Named assignments (not a loop) so LuaLS learns these globals.
local function setGlobals(t)
  _G.TwitchEmotes_emoticons = t.TwitchEmotes_emoticons
  _G.TwitchEmotes_defaultpack = t.TwitchEmotes_defaultpack
  _G.TwitchEmotes_animation_metadata = t.TwitchEmotes_animation_metadata
  _G.TwitchEmotes_ExcludedSuggestions = t.TwitchEmotes_ExcludedSuggestions
  _G.Emoticons_Settings = t.Emoticons_Settings
end

function FakeTwitchEmotes.Install(opts)
  setGlobals(buildTables(opts or {}))
  Source.Invalidate()
end

function FakeTwitchEmotes.Uninstall()
  setGlobals({})
  Source.SetEnabled(true)
  Source.Invalidate()
end

FakeTwitchEmotes.PATHS = PATHS

return FakeTwitchEmotes
