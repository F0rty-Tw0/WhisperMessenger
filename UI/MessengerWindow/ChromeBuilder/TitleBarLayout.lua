local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Sizes and anchors every title-bar button (and the title under the custom
-- chrome). Custom chrome: one hit size, one gap, everything centred on the
-- title bar vertically, the title centred horizontally in the bar space right
-- of the docked button's slot (like the native HUD),
-- outer glyph ink mirrored on both edges. Native WoW HUD (the
-- Blizzard template) keeps its own compact offsets.
local TitleBarLayout = {}

local HUD_GAP = 2
-- Native WoW HUD: the title strip's top edge, and where the Classic left
-- cluster starts inside it.
local HUD_LEFT_X = 6
local HUD_TOP_Y = -3

local function place(region, point, relativeTo, relativePoint, x, y)
  region:ClearAllPoints()
  region:SetPoint(point, relativeTo, relativePoint, x, y)
end

local function sizeButtons(buttons, size, glyphSize)
  for _, button in ipairs(buttons) do
    button:SetSize(size, size)
    if button._wmGlyph then
      button._wmGlyph:SetSize(glyphSize, glyphSize)
    end
  end
end

-- Room the left cluster leaves for the docked button: the corner spot's clearance.
local function leftRoom(parts)
  return parts.leftClearance or 0
end

-- Left cluster after new-whisper: what's new, mark all read, then delete all.
-- Mark all read hides while nothing is unread; delete all then closes up to
-- what's new instead of leaving a gap. The compact layout has no room next to
-- the title, so delete all sits left of the gear there (Back shares that
-- spot, but the two never show at once).
local function placeLeftCluster(parts, gap)
  local markAllRead = parts.markAllReadButton
  place(parts.patchNotesButton, "LEFT", parts.newConversationButton, "RIGHT", gap, 0)
  place(markAllRead, "LEFT", parts.patchNotesButton, "RIGHT", gap, 0)
  local deleteAll = parts.deleteAllButton
  if not deleteAll then
    return
  end
  if parts.compactLayout then
    place(deleteAll, "RIGHT", parts.optionsButton, "LEFT", -gap, 0)
    return
  end
  local prev = markAllRead:IsShown() and markAllRead or parts.patchNotesButton
  place(deleteAll, "LEFT", prev, "RIGHT", gap, 0)
end

local function applyModern(parts, L)
  local gap = L.TITLE_BUTTON_GAP
  sizeButtons(parts.buttons, L.TITLE_BUTTON_SIZE, L.TITLE_ICON_SIZE)
  -- Buttons are siblings of the title bar; at an equal frame level its
  -- near-opaque background can paint over the glyphs, so lift them above it.
  local buttonLevel = parts.titleBar:GetFrameLevel() + 1
  for _, button in ipairs(parts.buttons) do
    button:SetFrameLevel(buttonLevel)
  end
  place(parts.title, "CENTER", parts.titleBar, "CENTER", leftRoom(parts) / 2, 0)
  place(parts.closeButton, "RIGHT", parts.titleBar, "RIGHT", -L.TITLE_BAR_INSET_X, 0)
  place(parts.newConversationButton, "LEFT", parts.titleBar, "LEFT", L.TITLE_BAR_INSET_X + leftRoom(parts), 0)
  place(parts.optionsButton, "RIGHT", parts.closeButton, "LEFT", -gap, 0)
  place(parts.backButton, "RIGHT", parts.optionsButton, "LEFT", -gap, 0)
  placeLeftCluster(parts, gap)
end

-- The template owns the close button and title; the gear sits left of the X.
local function placeHudGear(parts, L)
  -- The HUD's title bar is thinner, so its glyphs are smaller.
  sizeButtons(parts.buttons, L.CHROME_BUTTON_SIZE, L.HUD_TITLE_ICON_SIZE)
  if parts.closeButton then
    place(parts.optionsButton, "RIGHT", parts.closeButton, "LEFT", -HUD_GAP, 0)
  else
    place(parts.optionsButton, "TOPRIGHT", parts.frame, "TOPRIGHT", -28, -4)
  end
end

local function applyHud(parts, L)
  placeHudGear(parts, L)
  place(parts.newConversationButton, "TOPLEFT", parts.frame, "TOPLEFT", HUD_LEFT_X + leftRoom(parts), HUD_TOP_Y)
  place(parts.backButton, "RIGHT", parts.optionsButton, "LEFT", -HUD_GAP, 0)
  placeLeftCluster(parts, HUD_GAP)
end

-- Retail: same arrangement as the other looks, but the left cluster starts
-- where the title bar clears the round portrait: the template's
-- TitleContainer begins there.
local RETAIL_LEFT_FALLBACK_X = 62

local function applyRetailHud(parts, L)
  placeHudGear(parts, L)
  -- The template's title-bar art sits on a high frame level and covers our
  -- buttons; match its close button, which it raises above that art.
  local closeLevel = parts.closeButton and parts.closeButton.GetFrameLevel and parts.closeButton:GetFrameLevel()
  if closeLevel then
    for _, button in ipairs(parts.buttons) do
      if button.SetFrameLevel and button:GetFrameLevel() < closeLevel then
        button:SetFrameLevel(closeLevel)
      end
    end
  end
  local room = leftRoom(parts)
  local titleContainer = parts.frame and parts.frame.TitleContainer
  if titleContainer then
    place(parts.newConversationButton, "LEFT", titleContainer, "LEFT", HUD_GAP + room, 0)
  else
    place(parts.newConversationButton, "TOPLEFT", parts.frame, "TOPLEFT", RETAIL_LEFT_FALLBACK_X + room, HUD_TOP_Y)
  end
  place(parts.backButton, "RIGHT", parts.optionsButton, "LEFT", -HUD_GAP, 0)
  placeLeftCluster(parts, HUD_GAP)
end

-- parts: frame, titleBar (custom chrome only), title, closeButton,
-- newConversationButton, patchNotesButton, markAllReadButton, deleteAllButton
-- (optional), optionsButton, backButton, compactLayout (bool),
-- blizzardChrome (bool), retailChrome (bool), leftClearance (px kept free at
-- the left of the title bar, for the docked floating button's corner spot).
function TitleBarLayout.Apply(parts, theme)
  TitleBarLayout.ApplyLook(parts, theme)
  -- Compact chat view: back takes the first left slot, like in a mobile app. The
  -- left cluster is hidden then, so nothing else is there.
  if parts.compactChatView then
    parts.backButton:ClearAllPoints()
    parts.backButton:SetPoint(parts.newConversationButton:GetPoint())
  end
end

-- Whether a button sits directly left of the gear: back outside the compact
-- chat view, or delete all in the compact layout.
function TitleBarLayout.IsGearSideTaken(parts)
  if parts.backButton:IsShown() and not parts.compactChatView then
    return true
  end
  return parts.compactLayout and parts.deleteAllButton ~= nil and parts.deleteAllButton:IsShown()
end

function TitleBarLayout.ApplyLook(parts, theme)
  if not parts.buttons then
    parts.buttons = {
      parts.newConversationButton,
      parts.patchNotesButton,
      parts.markAllReadButton,
      parts.optionsButton,
      parts.backButton,
    }
    -- Appended, not listed: a nil mid-table would cut ipairs short.
    if parts.deleteAllButton then
      table.insert(parts.buttons, parts.deleteAllButton)
    end
    if not parts.blizzardChrome then
      table.insert(parts.buttons, parts.closeButton)
    end
  end
  if parts.retailChrome then
    applyRetailHud(parts, theme.LAYOUT)
    return
  end
  if parts.blizzardChrome then
    applyHud(parts, theme.LAYOUT)
    return
  end
  applyModern(parts, theme.LAYOUT)
end

ns.MessengerWindowChromeBuilderTitleBarLayout = TitleBarLayout
return TitleBarLayout
