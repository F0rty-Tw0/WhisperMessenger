local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local CompactDock = ns.MessengerWindowCompactDock or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.CompactDock")
local GlideClock = ns.GlideClock or require("WhisperMessenger.UI.Shared.GlideClock")

-- The window at a screen edge sliding in from past the edge and back out, on
-- the compact list/chat slide's clock, ease and time. The real window moves:
-- no stand-in panel, no fade. Progress runs from 0 (flush) to 1 (one width
-- past the edge), so a resize mid-slide keeps the same share hidden.
--
-- Only hide() slides out. Any other Hide (ESC in combat through the game's
-- close-all) stays instant: wrapping the frame's Hide would put addon code in
-- the game's secure ESC path and taint it.
local EdgeSlide = {}

local function alwaysOn()
  return true
end

-- The x that puts a window of this width `progress` of the way past the edge.
function EdgeSlide.Offset(side, width, progress)
  local sign = side == "right" and 1 or -1
  return sign * width * progress
end

-- options: factory, frame, theme, side() (nil off the edge), isOn() (the
-- Window animation setting; absent counts as on).
function EdgeSlide.Create(options)
  local frame = options.frame
  local side = options.side
  local isOn = options.isOn or alwaysOn
  local duration = options.theme.LAYOUT.COMPACT_SLIDE_SECONDS
  -- The window's own OnUpdate belongs to its resize, so the slide ticks on a child.
  local clock = options.factory.CreateFrame("Frame", nil, frame)

  local progress = 0
  local from, target = 0, 0
  local sliding = false
  local hiding = false
  -- Between an OnShow and the OnHide that really hides it: Alt+Z hides and
  -- shows only the parent, and must not replay the slide.
  local isOpen = false

  local function offset(sideName)
    return EdgeSlide.Offset(sideName, frame:GetWidth(), progress)
  end

  local function place()
    local current = side()
    if current then
      CompactDock.PlaceAtEdge(frame, current, offset(current))
    end
  end

  -- A window clamped to the screen could not leave it; the clamp returns at rest.
  local function stopTicking()
    sliding = false
    GlideClock.Stop(clock)
    frame:SetClampedToScreen(true)
  end

  -- Snaps to where the slide was going; a slide out then really hides.
  local function finish()
    if not sliding then
      return
    end
    stopTicking()
    progress = target
    place()
    if hiding then
      hiding = false
      frame:Hide()
    end
  end

  local function step(_t, p)
    progress = from + (target - from) * p
    place()
  end

  -- From wherever the window is now, so a turn mid-slide does not jump.
  local function glideTo(nextTarget)
    from, target = progress, nextTarget
    if not sliding then
      sliding = true
      frame:SetClampedToScreen(false)
    end
    GlideClock.Run(clock, duration, step, finish)
  end

  local function animates()
    return side() ~= nil and isOn()
  end

  frame:HookScript("OnShow", function()
    if isOpen then
      return
    end
    isOpen = true
    if animates() then
      progress = 1
      place()
      glideTo(0)
    end
  end)

  frame:HookScript("OnHide", function()
    if frame:IsShown() then
      return
    end
    isOpen = false
    hiding = false
    if sliding then
      stopTicking()
    end
    progress = 0
  end)

  -- A text box inside the window keeps the keyboard while the window slides
  -- out: keys typed right after closing would land in it.
  local function releaseKeyboard()
    local getFocus = _G.GetCurrentKeyBoardFocus
    local focus = type(getFocus) == "function" and getFocus() or nil
    local region = focus
    while region ~= nil do
      -- A forbidden frame (the shop's box) must not be touched by addon code.
      if region.IsForbidden and region:IsForbidden() then
        return
      end
      if region == frame then
        if focus and focus.ClearFocus then
          focus:ClearFocus()
        end
        return
      end
      region = region.GetParent and region:GetParent() or nil
    end
  end

  -- The window's own close: slides out at the edge, then hides. A second
  -- close during the slide (ESC again) hides at once.
  local function hide()
    if not frame:IsShown() then
      return
    end
    if hiding then
      finish()
      return
    end
    if not animates() then
      frame:Hide()
      return
    end
    releaseKeyboard()
    hiding = true
    glideTo(1)
  end

  -- A show during the slide out: the window turns back in instead of hiding.
  local function cancelHide()
    if not hiding then
      return
    end
    hiding = false
    glideTo(0)
  end

  local function isHiding()
    return hiding
  end

  return {
    offset = offset,
    hide = hide,
    cancelHide = cancelHide,
    isHiding = isHiding,
    finish = finish,
    clock = clock,
  }
end

ns.MessengerWindowEdgeSlide = EdgeSlide

return EdgeSlide
