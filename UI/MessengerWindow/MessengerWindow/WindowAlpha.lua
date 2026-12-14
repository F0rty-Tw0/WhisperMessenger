local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local WindowAlpha = {}

-- How long a move of the inactive-opacity slider shows that opacity.
local PEEK_SECONDS = 1.5

function WindowAlpha.Create(options)
  options = options or {}

  local alphaController = options.alphaController
  local frame = options.frame
  local composerInput = options.composerInput
  local settingsConfig = options.settingsConfig or {}

  local windowState = { isDimmed = false }
  -- The opening animation owns the alpha while held: the 10-a-second ticker
  -- and focus changes would otherwise pop the window through it.
  local held = false

  -- Reused across calls to avoid allocating a table 10x/sec on the alpha
  -- ticker; caller only reads the fields synchronously, never retains it.
  local alphaSettings = {}

  local function getAlphaSettings()
    alphaSettings.dimWhenMoving = settingsConfig.dimWhenMoving
    alphaSettings.windowOpacityActive = settingsConfig.windowOpacityActive
    alphaSettings.windowOpacityInactive = settingsConfig.windowOpacityInactive
    return alphaSettings
  end

  -- While a peek runs the window shows the inactive opacity, whatever focus
  -- and movement say; the ticker ends it once PEEK_SECONDS pass.
  local peekUntil = nil
  local peekConfig = {}

  local function refreshWindowAlpha(forceOpaque)
    if held then
      return
    end
    if peekUntil ~= nil then
      if _G.GetTime() < peekUntil then
        peekConfig.active = settingsConfig.windowOpacityActive
        peekConfig.inactive = settingsConfig.windowOpacityInactive
        alphaController.applyWindowAlpha(frame, true, windowState, peekConfig)
        return
      end
      peekUntil = nil
    end
    alphaController.refreshWindowAlpha(frame, composerInput, windowState, forceOpaque, getAlphaSettings())
  end

  local function peekInactive()
    local getTime = _G.GetTime
    if type(getTime) ~= "function" then
      return
    end
    peekUntil = getTime() + PEEK_SECONDS
    refreshWindowAlpha()
  end

  alphaController.hookScript(composerInput, "OnEditFocusGained", function()
    refreshWindowAlpha(true)
  end)

  alphaController.hookScript(composerInput, "OnEditFocusLost", function()
    refreshWindowAlpha(false)
  end)

  return {
    refreshWindowAlpha = refreshWindowAlpha,
    peekInactive = peekInactive,
    setHeld = function(nextHeld)
      held = nextHeld == true
    end,
  }
end

ns.MessengerWindowWindowAlpha = WindowAlpha

return WindowAlpha
