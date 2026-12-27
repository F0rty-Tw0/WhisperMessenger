local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end
local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local IncomingPreview = ns.ToggleIconIncomingPreview or require("WhisperMessenger.UI.ToggleIcon.IncomingPreview")
local Desaturation = ns.ToggleIconDesaturation or require("WhisperMessenger.UI.ToggleIcon.Desaturation")
local IconArt = ns.ToggleIconIconArt or require("WhisperMessenger.UI.ToggleIcon.IconArt")
local IconFace = ns.ToggleIconIconFace or require("WhisperMessenger.UI.ToggleIcon.IconFace")
local IconInteraction = ns.ToggleIconIconInteraction or require("WhisperMessenger.UI.ToggleIcon.IconInteraction")
local IconTooltip = IconInteraction.IconTooltip
local IconScripts = IconInteraction.IconScripts
local IconRide = ns.ToggleIconIconRide or require("WhisperMessenger.UI.ToggleIcon.IconRide")
local IconLooks = ns.ToggleIconIconLooks or require("WhisperMessenger.UI.ToggleIcon.IconLooks")
local DockedLook = IconLooks.DockedLook
local IconTransparency = IconLooks.IconTransparency
local CompetitiveIndicator = IconLooks.CompetitiveIndicator
local LockGlyph = IconLooks.LockGlyph
local PulseState = IconLooks.PulseState

local UnreadSummary = ns.UnreadSummary or require("WhisperMessenger.UI.Shared.UnreadSummary")

local ToggleIcon = {}

function ToggleIcon.Create(factory, options)
  options = options or {}

  local parent = options.parent or _G.UIParent
  local state = options.state or {}
  local anchorPoint = state.anchorPoint or "CENTER"
  local relativePoint = state.relativePoint or anchorPoint
  local x = state.x or 0
  local y = state.y or 0

  local ICON_SIZE = options.iconSize or Theme.LAYOUT.ICON_SIZE

  local frame = factory.CreateFrame("Button", "WhisperMessengerToggleIcon", parent)
  frame:SetSize(ICON_SIZE, ICON_SIZE)
  frame:SetPoint(anchorPoint, parent, relativePoint, x, y)
  frame:SetMovable(true)
  if frame.SetClampedToScreen then
    frame:SetClampedToScreen(true)
  end
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  -- The Widget layer setting; HIGH floats above action bars and bags, like the minimap icon.
  if frame.SetFrameStrata then
    frame:SetFrameStrata(IconRide.ResolveStrata(options.getWidgetStrata and options.getWidgetStrata()))
  end

  -- Riding the window the button wears the default circle; the saved look returns on landing.
  local docked = false
  local dockedLook = DockedLook.Wrap(options, function()
    return docked
  end)
  local face = IconFace.Create(factory, frame, {
    iconSize = ICON_SIZE,
    getIconBackground = dockedLook.getIconBackground,
    getWidgetShape = dockedLook.getWidgetShape,
    getIconBorder = dockedLook.getIconBorder,
    getIconBorderThemed = dockedLook.getIconBorderThemed,
  })
  local art = face.art
  local background = art.background
  local chatIcon = art.chatIcon
  local border = face.border
  local pulseGlow = face.pulseGlow
  local squareLook = face.squareLook
  local badgeResult = face.badgeResult
  local badge = badgeResult.frame
  local innerSetUnreadCount = badgeResult.setCount

  -- Competitive content indicator via CompetitiveIndicator submodule
  local competitiveResult = CompetitiveIndicator.Create(factory, frame)
  local innerSetCompetitiveActive = competitiveResult.setActive
  local isCompetitiveActive = false

  local function setCompetitiveContent(active)
    isCompetitiveActive = active == true
    innerSetCompetitiveActive(isCompetitiveActive)
  end

  local pulseState
  local incomingPreview = IncomingPreview.Create(factory, frame, {
    theme = Theme,
    getPreviewPosition = options.getPreviewPosition,
    getPreviewAutoDismissSeconds = options.getPreviewAutoDismissSeconds,
    onDismissPreview = options.onDismissPreview,
    onOpenPreview = options.onOpenPreview,
    quickReply = options.quickReply,
    onExternalChanged = function()
      pulseState.refresh()
    end,
  })
  pulseState = PulseState.New({
    start = pulseGlow.start,
    stop = pulseGlow.stop,
    getBadgePulse = options.getBadgePulse,
    isExternalShown = function()
      local shownElsewhere = options.isExternalShownElsewhere
      return incomingPreview.isExternalShown() or (shownElsewhere ~= nil and shownElsewhere() == true)
    end,
  })

  local getShowUnreadBadge = options.getShowUnreadBadge
  local getBadgePulse = options.getBadgePulse
  local getIconDesaturated = options.getIconDesaturated
  local getIsLocked = options.getIsLocked
  local getWidgetTransparency = options.getWidgetTransparency

  local function isLocked()
    return type(getIsLocked) == "function" and getIsLocked() == true
  end

  -- Hover state shared with the lock glyph, which shows only while hovered.
  local hover = { active = false }
  local lock = LockGlyph.Create(frame, ICON_SIZE, { isLocked = isLocked, hover = hover })
  local syncLockGlyphVisibility = lock.syncVisibility
  local refreshLockGlyph = lock.refresh

  local transparency = IconTransparency.Create(frame, {
    hover = hover,
    getWidgetTransparency = getWidgetTransparency,
  })

  local desaturation = Desaturation.Create({ getIconDesaturated = getIconDesaturated })

  -- count is the number shown; pulseCount (whispers, default count) starts the glow; groups is for the tooltip.
  local unreadSummary = ""
  local refreshDesaturation
  local function setUnreadCount(count, pulseCount, groups)
    unreadSummary = UnreadSummary.Format(UnreadSummary.Split(count, pulseCount, groups))
    local showBadge = not getShowUnreadBadge or getShowUnreadBadge()
    local allowPulse = not getBadgePulse or getBadgePulse()
    local unreadCount = tonumber(count) or 0
    if showBadge then
      innerSetUnreadCount(count)
    else
      innerSetUnreadCount(0)
    end

    pulseState.setUnreadWants((tonumber(pulseCount or count) or 0) > 0 and allowPulse and showBadge)

    desaturation.update(unreadCount)
    refreshDesaturation()
    transparency.setHasUnread(unreadCount > 0)
  end

  local tooltip = IconTooltip.Create(frame, { badge = badge, isLocked = isLocked, options = options })
  local drag = IconScripts.Attach(frame, {
    hover = hover,
    syncLockGlyphVisibility = syncLockGlyphVisibility,
    refreshTransparency = transparency.refresh,
    art = art,
    squareLook = squareLook,
    tooltip = tooltip,
    getUnreadSummary = function()
      return unreadSummary
    end,
    getCompetitiveActive = function()
      return isCompetitiveActive
    end,
    isLocked = isLocked,
    options = options,
  })

  -- The badge's level is set by number, so it does not follow the frame's.
  local setDocked
  local ride = IconRide.Create(frame, {
    theme = Theme,
    parent = parent,
    isLocked = isLocked,
    onPositionChanged = options.onPositionChanged,
    onRidingChanged = function(riding)
      incomingPreview.setSuppressed(riding)
      setDocked(riding)
    end,
    onLevel = function(level)
      badge:SetFrameLevel(level + IconFace.BADGE_LEVEL_OFFSET)
    end,
  })

  refreshDesaturation = function()
    IconArt.PaintFace(art, hover.active)
    squareLook.apply(desaturation.isActive())
  end

  setDocked = function(value)
    local nextDocked = value == true
    if nextDocked == docked then
      return
    end

    docked = nextDocked
    refreshDesaturation()
  end

  local function refreshTheme()
    badgeResult.paint()
    pulseGlow.applyTheme(Theme)
    incomingPreview.applyTheme(Theme)
    refreshDesaturation()
  end

  local function applyIconSize(newSize)
    newSize = tonumber(newSize) or ICON_SIZE
    frame:SetSize(newSize, newSize)
    art.applySize(newSize)
    lock.applyLayout(newSize)
    refreshDesaturation() -- glows sized from the glyph
  end

  setUnreadCount(options.unreadCount)
  incomingPreview.setIncomingPreview(options.previewSenderName, options.previewMessageText, options.previewClassTag)
  refreshTheme()
  refreshLockGlyph()
  transparency.refresh()

  return {
    frame = frame,
    background = background,
    ring = border.ring,
    squareFrame = border.squareFrame,
    accentGlyph = squareLook.accentGlyph,
    hoverGlow = squareLook.hoverGlow,
    glyphOutline = squareLook.outline,
    squareHover = squareLook.hoverEffect,
    squarePushed = squareLook.pushEffect,
    squareBackdrop = squareLook.backdrop,
    squareHoverEdges = squareLook.hoverEdges,
    squarePushedEdges = squareLook.pushEdges,
    squareMask = squareLook.mask,
    pulseTexture = pulseGlow.glowTexture,
    label = chatIcon,
    badge = badge,
    badgeBackground = badgeResult.background,
    badgeOutline = badgeResult.outline,
    badgeLabel = badgeResult.label,
    previewFrame = incomingPreview.frame,
    previewSenderLabel = incomingPreview.senderLabel,
    previewMessageLabel = incomingPreview.messageLabel,
    previewDetailLabel = incomingPreview.detailLabel,
    previewDismissButton = incomingPreview.dismissButton,
    previewDismissLabel = incomingPreview.dismissLabel,
    previewClassIcon = incomingPreview.classIcon,
    previewClassIconFrame = incomingPreview.classIconFrame,
    setUnreadCount = setUnreadCount,
    setCompetitiveContent = setCompetitiveContent,
    setIncomingPreview = incomingPreview.setIncomingPreview,
    setExternalPreview = incomingPreview.setExternalPreview,
    isExternalPreviewShown = incomingPreview.isExternalShown,
    openShownPreview = incomingPreview.openShownPreview,
    shownPreviewKey = incomingPreview.shownPreviewKey,
    setExternalPulse = pulseState.setExternal,
    refreshPulse = pulseState.refresh,
    applyPreviewPosition = incomingPreview.applyPreviewPosition,
    applyIconSize = applyIconSize,
    refreshDesaturation = refreshDesaturation,
    refreshTheme = refreshTheme,
    lockGlyph = lock.texture,
    refreshLockGlyph = refreshLockGlyph,
    refreshTransparency = transparency.refresh,
    setDocked = setDocked,
    rideTo = ride.rideTo,
    rideHome = ride.rideHome,
    isRiding = ride.isRiding,
    adoptRidePosition = ride.adoptRidePosition,
    setRideHome = ride.setHome,
    setRideStrata = ride.setStrata,
    applyStrata = ride.setHomeStrata,
    setRideHandlers = drag.setRideHandlers,
  }
end

ns.ToggleIcon = ToggleIcon
return ToggleIcon
