local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BubbleColors = ns.ThemeBubbleColors or require("WhisperMessenger.UI.Theme.BubbleColors")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local LauncherButton = ns.ComposerLauncherButton or require("WhisperMessenger.UI.Composer.LauncherButton")
local PickerStyles = ns.PickerStyles or require("WhisperMessenger.UI.Shared.PickerStyles")

-- The Nearby chat's Say / Yell switch: a "!" in the normal icon color for Say
-- and in the game's yell color for Yell. The choice is never saved.
local SpeechButton = {}

local SAY, YELL = "SAY", "YELL"
local TOOLTIPS = { [SAY] = "Say", [YELL] = "Yell" }
local HINTS = { [SAY] = "Click to yell the next message.", [YELL] = "Click to go back to say." }

local function ownsTooltip(button)
  local tooltip = _G.GameTooltip
  return tooltip ~= nil and type(tooltip.IsOwned) == "function" and tooltip:IsOwned(button)
end

-- options = { isEnabled = fn, onChanged = fn } (onChanged runs after a click)
function SpeechButton.Create(factory, pane, options)
  local speech = SAY
  local button

  local function paintMark()
    UIHelpers.setTextColor(button.icon, speech == YELL and BubbleColors.YellColor() or LauncherButton.IconColor())
  end

  local function setSpeech(nextSpeech)
    speech = nextSpeech
    paintMark()
  end

  button = LauncherButton.Create(factory, pane, {
    glyph = "!",
    tooltip = function()
      return TOOLTIPS[speech]
    end,
    hint = function()
      return HINTS[speech]
    end,
    isEnabled = options.isEnabled,
    onClick = function()
      setSpeech(speech == SAY and YELL or SAY)
      options.onChanged()
    end,
  })

  function button.current()
    return speech
  end

  function button.reset()
    if speech == YELL and ownsTooltip(button) then
      -- It still says "Yell".
      PickerStyles.HideTooltip()
    end
    setSpeech(SAY)
  end

  button.refreshTheme = paintMark

  paintMark()
  return button
end

ns.ComposerSpeechButton = SpeechButton
return SpeechButton
