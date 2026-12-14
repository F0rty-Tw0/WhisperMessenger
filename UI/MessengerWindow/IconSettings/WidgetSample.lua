local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local IconFace = ns.ToggleIconIconFace or require("WhisperMessenger.UI.ToggleIcon.IconFace")
local IconArt = ns.ToggleIconIconArt or require("WhisperMessenger.UI.ToggleIcon.IconArt")
local Desaturation = ns.ToggleIconDesaturation or require("WhisperMessenger.UI.ToggleIcon.Desaturation")
local IconLooks = ns.ToggleIconIconLooks or require("WhisperMessenger.UI.ToggleIcon.IconLooks")
local IconTransparency = IconLooks.IconTransparency

-- One non-interactive widget drawn from a resolved look, for the Widget settings page.
local WidgetSample = {}

local SAMPLE_UNREAD = 3

-- options.unread: draws the Unread sample (badge, pulse, opaque) instead of Idle.
-- options.getLook: () -> the resolved look, read on every render.
function WidgetSample.Create(factory, box, options)
  local unread = options.unread == true
  local getLook = options.getLook

  -- Plain and unnamed, mouse never enabled: no click, drag, tooltip or gamepad target.
  local frame = factory.CreateFrame("Frame", nil, box)
  frame:SetPoint("CENTER", box, "CENTER", 0, 0)

  local size = getLook().iconSize
  frame:SetSize(size, size)

  -- A getter that reads one key of the current look.
  local function lookField(key)
    return function()
      return getLook()[key]
    end
  end

  local face = IconFace.Create(factory, frame, {
    iconSize = size,
    getIconBackground = lookField("iconBackground"),
    getWidgetShape = lookField("widgetShape"),
    getIconBorder = lookField("iconBorder"),
    getIconBorderThemed = lookField("iconBorderThemed"),
  })

  local desaturation = Desaturation.Create({
    getIconDesaturated = lookField("iconDesaturated"),
  })

  -- Never hovered: the sample takes no mouse.
  local hover = { active = false }
  local transparency = IconTransparency.Create(frame, {
    hover = hover,
    getWidgetTransparency = lookField("widgetTransparency"),
  })

  local function render()
    local look = getLook()

    frame:SetSize(look.iconSize, look.iconSize)
    face.art.applySize(look.iconSize)

    local showBadge = unread and look.showUnreadBadge
    face.badgeResult.setCount(showBadge and SAMPLE_UNREAD or 0)

    if showBadge and look.badgePulse then
      face.pulseGlow.start()
    else
      face.pulseGlow.stop()
    end

    desaturation.update(unread and SAMPLE_UNREAD or 0)
    IconArt.PaintFace(face.art, false)
    face.squareLook.apply(desaturation.isActive())

    -- Re-reads the transparency getter, so slider moves show up.
    transparency.setHasUnread(unread)
  end

  local function refreshTheme()
    face.badgeResult.paint()
    face.pulseGlow.applyTheme(Theme)
    render()
  end

  -- A hidden frame can lose its playing pulse while start() still thinks it
  -- runs; stop first so render starts it again.
  local function restart()
    face.pulseGlow.stop()
    render()
  end

  render()

  local sample = {
    frame = frame,
    face = face,
    render = render,
    restart = restart,
    refreshTheme = refreshTheme,
  }

  return sample
end

ns.IconSettingsWidgetSample = WidgetSample
return WidgetSample
