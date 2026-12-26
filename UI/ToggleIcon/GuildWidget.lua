local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local UnreadSummary = ns.UnreadSummary or require("WhisperMessenger.UI.Shared.UnreadSummary")
local KeybindHints = ns.KeybindHints or require("WhisperMessenger.UI.Shared.KeybindHints")
local Badge = ns.Badge or require("WhisperMessenger.UI.Badge")
local IncomingPreview = ns.ToggleIconIncomingPreview or require("WhisperMessenger.UI.ToggleIcon.IncomingPreview")
local IconArt = ns.ToggleIconIconArt or require("WhisperMessenger.UI.ToggleIcon.IconArt")
local IconBorder = ns.ToggleIconIconBorder or require("WhisperMessenger.UI.ToggleIcon.IconBorder")
local IconRide = ns.ToggleIconIconRide or require("WhisperMessenger.UI.ToggleIcon.IconRide")
local IconInteraction = ns.ToggleIconIconInteraction or require("WhisperMessenger.UI.ToggleIcon.IconInteraction")
local IconClick = ns.ToggleIconIconClick or require("WhisperMessenger.UI.ToggleIcon.IconClick")
local IconLooks = ns.ToggleIconIconLooks or require("WhisperMessenger.UI.ToggleIcon.IconLooks")

local GuildWidget = {}

local BADGE_CLEARANCE = 20
local BADGE_OFFSET = 6
local CREST_INSET = 0.08

-- Start beside the whisper widget's saved home, even while it is docked.
function GuildWidget.DefaultSpot(home, size)
  home = home or {}
  local anchor = home.anchorPoint or "CENTER"
  local relative = home.relativePoint or anchor
  local gap = (size or Theme.LAYOUT.ICON_SIZE) + BADGE_CLEARANCE
  local y = home.y or 0
  local above = relative:find("BOTTOM") or (not relative:find("TOP") and y < 0)
  return { anchorPoint = anchor, relativePoint = relative, x = home.x or 0, y = y + (above and gap or -gap) }
end

local function attachInteraction(frame, settings, callbacks)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  local function isLocked()
    return settings.lockToggleIcon == true
  end
  local drag = IconInteraction.IconDrag.Attach(frame, isLocked, callbacks)
  frame:SetScript("OnClick", IconClick.Create({ onToggle = callbacks.onToggle, onMarkAllRead = callbacks.onMarkRead }))
  local hover = { active = false }
  local transparency = IconLooks.IconTransparency.Create(frame, {
    hover = hover,
    getWidgetTransparency = function()
      return settings.widgetTransparency
    end,
  })
  local lock = IconLooks.LockGlyph.Create(frame, settings.iconSize or Theme.LAYOUT.ICON_SIZE, { isLocked = isLocked, hover = hover })
  return isLocked, drag, hover, transparency, lock
end

local function createCrest(frame)
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(Theme.ChannelIcon("GUILD"))
  icon:SetPoint("CENTER", frame, "CENTER", 0, 0)
  icon:SetTexCoord(CREST_INSET, 1 - CREST_INSET, CREST_INSET, 1 - CREST_INSET)
  local background
  if frame.CreateMaskTexture and icon.AddMaskTexture then
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(IconArt.CIRCLE_TEX)
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  else
    -- Fit the square guild crest inside a round face on clients without masks.
    background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetTexture(IconArt.CIRCLE_TEX)
    background:SetAllPoints(frame)
  end
  local ratio = background and IconBorder.FULL_RING_GLYPH_RATIO or 1
  local border = IconBorder.Create(frame, {
    glyph = icon,
    glyphRatio = ratio,
    ringScale = IconBorder.RIM_SCALE,
    ringGlyphRatio = ratio,
  })
  return icon, background, border
end

local function createOverlays(factory, parent, frame, callbacks, isLocked)
  local badge = Badge.Create(factory, frame, { outline = true })
  local preview = IncomingPreview.Create(factory, frame, {
    fallbackIcon = Theme.ChannelIcon("GUILD"),
    getPreviewPosition = callbacks.getPreviewPosition,
    getPreviewAutoDismissSeconds = callbacks.getPreviewAutoDismissSeconds,
    onOpenPreview = callbacks.onOpenPreview,
  })
  badge.frame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", BADGE_OFFSET, BADGE_OFFSET)
  local ride = IconRide.Create(frame, {
    theme = Theme,
    parent = parent,
    isLocked = isLocked,
    onPositionChanged = callbacks.onPositionChanged,
    onRidingChanged = preview.setSuppressed,
    onLevel = function(level)
      badge.frame:SetFrameLevel(level + 1)
    end,
  })
  return badge, preview, ride
end

local function showTooltip(frame, settings, unread)
  local tooltip = _G.GameTooltip
  if not (tooltip and tooltip.SetOwner and tooltip.SetText and tooltip.Show) then
    return
  end
  local title = Localization.Text("Guild")
  if unread > 0 and settings.showUnreadBadge ~= false then
    title = title .. " — " .. UnreadSummary.Format(unread)
  end
  tooltip:SetOwner(frame, "ANCHOR_BOTTOM")
  tooltip:SetText(title)
  KeybindHints.AddGuildHints(tooltip)
  tooltip:Show()
end

local function attachHover(frame, hover, lock, updateBadge)
  frame:SetScript("OnEnter", function()
    hover.active = true
    lock.syncVisibility()
    updateBadge()
  end)
  local function leave()
    if not hover.active then
      return
    end
    hover.active = false
    lock.syncVisibility()
    updateBadge()
    if _G.GameTooltip and _G.GameTooltip.Hide then
      _G.GameTooltip:Hide()
    end
  end
  frame:SetScript("OnLeave", leave)
  frame:SetScript("OnHide", leave)
end

function GuildWidget.Create(factory, parent, settings, callbacks)
  local frame = factory.CreateFrame("Button", "WhisperMessengerGuildWidget", parent)
  local isLocked, drag, hover, transparency, lock = attachInteraction(frame, settings, callbacks)
  local icon, background, border = createCrest(frame)
  local badge, preview, ride = createOverlays(factory, parent, frame, callbacks, isLocked)
  local unread = 0

  local function updateBadge()
    badge.setCount(settings.showUnreadBadge ~= false and unread or 0)
    transparency.setHasUnread(unread > 0)
    icon:SetDesaturated(settings.iconDesaturated ~= false and unread == 0 and not hover.active)
    if hover.active then
      showTooltip(frame, settings, unread)
    end
  end

  attachHover(frame, hover, lock, updateBadge)

  local function setUnreadCount(count)
    if count ~= unread then
      unread = count
      if unread == 0 then
        preview.setIncomingPreview(nil)
      end
      updateBadge()
    end
  end

  local function refreshTheme()
    badge.paint()
    preview.applyTheme(Theme)
    if background then
      UIHelpers.applyVertexColor(background, Theme.COLORS.toggle_icon_bg)
    end
    local size = settings.iconSize or Theme.LAYOUT.ICON_SIZE
    frame:SetSize(size, size)
    lock.applyLayout(size)
    lock.refresh()
    ride.setHomeStrata(settings.widgetStrata)
    border.paint(settings.iconBorder == false and "none" or "ring", settings.iconBorderThemed ~= false)
    updateBadge()
  end

  refreshTheme()
  return {
    frame = frame,
    refreshTheme = refreshTheme,
    setUnreadCount = setUnreadCount,
    applyPreviewPosition = preview.applyPreviewPosition,
    hidePreview = function()
      preview.setIncomingPreview(nil)
    end,
    showPreview = function(message)
      preview.setIncomingPreview(message.playerName, message.text, message.classTag, message)
    end,
    rideTo = ride.rideTo,
    rideHome = ride.rideHome,
    isRiding = ride.isRiding,
    adoptRidePosition = ride.adoptRidePosition,
    setRideHome = ride.setHome,
    setRideStrata = ride.setStrata,
    setRideHandlers = drag.setRideHandlers,
  }
end

ns.GuildWidget = GuildWidget
return GuildWidget
