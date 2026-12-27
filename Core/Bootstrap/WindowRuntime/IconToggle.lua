local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local BadgeFilter = ns.ToggleIconBadgeFilter or require("WhisperMessenger.UI.ToggleIcon.BadgeFilter")
local Panels = ns.PublicApiPanels or require("WhisperMessenger.Core.PublicApi.Panels")
local WhoTriggers = ns.BootstrapWindowRuntimeWhoTriggers or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.WhoTriggers")

-- The click handler for the widget, minimap and LDB icons. The Toggle Window
-- key asks /who through runtime.toggleTargetKey (Core/Bindings.lua); /wmsg
-- keeps the plain toggle.
local IconToggle = {}

-- Where the previews show: the detached card while the runtime reports one,
-- else the widget icon (nil in minimap mode).
local function activeSurface(runtime)
  if runtime.getActivePreviewSurface then
    return runtime.getActivePreviewSurface()
  end
  return runtime.getWidgetIcon and runtime.getWidgetIcon() or nil
end

-- The owner of the preview the active surface shows; nil when no preview is on
-- screen (no surface in this icon mode, or the frame hidden), since the slot
-- keeps its entry after the surface stops showing it.
local function shownPreviewKey(runtime)
  local surface = activeSurface(runtime)
  if surface == nil or surface.isExternalPreviewShown == nil or not surface.isExternalPreviewShown() then
    return nil
  end
  return runtime.externalPreview and runtime.externalPreview.keyOf() or nil
end

-- The panel of the addon whose preview is on the widget, else the first
-- panel with a badge. Read at click time: the preview exists only once the
-- runtime is bound.
local function targetPanelKey(runtime)
  local registry = runtime.panelRegistry
  local ownerKey = shownPreviewKey(runtime)
  if ownerKey ~= nil and registry.get(ownerKey) ~= nil then
    return ownerKey
  end
  return registry.firstBadgedKey()
end

-- The active surface's message card on screen opens its chat, as a click on
-- the card would. False when no such card shows, the open was refused, or the
-- widget sits docked on the window (it hides its card, even while the detached
-- card could open).
local function openShownMessagePreview(runtime)
  local widget = runtime.getWidgetIcon and runtime.getWidgetIcon() or nil
  if widget ~= nil and widget.isRiding ~= nil and widget.isRiding() then
    return false
  end
  local surface = activeSurface(runtime)
  return surface ~= nil and surface.openShownPreview ~= nil and surface.openShownPreview() == true
end

-- A guild card on screen that openShownMessagePreview left closed: refused in
-- combat or under content restrictions, or on the minimap button without a
-- widget. A whisper needs no such step: a waiting one opens below.
local function openShownGuildCard(runtime)
  local surface = activeSurface(runtime) or (runtime.getMinimapIcon and runtime.getMinimapIcon())
  local key = surface and surface.shownPreviewKey and surface.shownPreviewKey()
  return key ~= nil and runtime.guildChat ~= nil and runtime.guildChat.openGuildCard(key)
end

-- A whisper or guild card on the active surface opens its chat. The button
-- docked on an open window hides its card, so a click there closes the window
-- instead. Otherwise a visible window hides, and a hidden one opens on what
-- the icon shows or counts, in this order: a guild card, a waiting whisper,
-- the first waiting group chat, then an addon page with something waiting.
-- With none of these, or when opening them is refused, the plain toggle runs.
-- A toggle that opens onto a chat gets a /who for that chat first, inside this
-- click and before the window opens: openTargetKey names the chat the toggle
-- will select (nil: none, or no resolver, no ask).
function IconToggle.Wrap(runtime, toggle, buildContacts, openTargetKey, openGroupChat, openWhisper)
  local function open()
    local targetKey = openTargetKey and openTargetKey()
    if targetKey ~= nil then
      WhoTriggers.AskFor(runtime, targetKey)
    end

    return toggle()
  end

  return function()
    if openShownMessagePreview(runtime) then
      return
    end
    if runtime.isWindowVisible() then
      return toggle()
    end
    if openShownGuildCard(runtime) then
      return
    end
    local contacts = buildContacts()
    local whisper = BadgeFilter.FirstIconWhisper(contacts)
    if whisper then
      -- A user returning from Guild may have dismissed the card or disabled previews.
      local key = whisper.conversationKey
      if key and openWhisper and runtime.guildChat and runtime.guildChat.isGuildSelected() and openWhisper(key) then
        return
      end
      return open()
    end
    if openGroupChat ~= nil and openGroupChat(contacts) then
      return
    end
    local key = targetPanelKey(runtime)
    if key ~= nil and Panels.Open(runtime, key) then
      return
    end
    -- No target or a refused open changed nothing; a failed showPanel left
    -- the window open, so it must not be toggled shut.
    if not runtime.isWindowVisible() then
      return open()
    end
  end
end

ns.BootstrapWindowRuntimeIconToggle = IconToggle
return IconToggle
