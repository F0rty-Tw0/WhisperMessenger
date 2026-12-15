local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local IconMode = ns.BootstrapWindowRuntimeIconMode or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconMode")
local IconRuntime = ns.BootstrapWindowRuntimeIconRuntime or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.IconRuntime")
local GuildWidgetRuntime = ns.BootstrapWindowRuntimeGuildWidgetRuntime or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GuildWidgetRuntime")
local MinimapIconRuntime = ns.BootstrapWindowRuntimeMinimapIconRuntime or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.MinimapIconRuntime")
local IconSurfaces = ns.BootstrapWindowCoordinatorIconSurfaces or require("WhisperMessenger.Core.Bootstrap.WindowCoordinator.IconSurfaces")
local EdgeWiring = ns.MessengerWindowEdgeWiring or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.EdgeWiring")
local ScreenEdgeSurface = ns.ToggleIconScreenEdgeSurface or require("WhisperMessenger.UI.ToggleIcon.ScreenEdgeSurface")
local DetachedPreviewRuntime = ns.BootstrapWindowRuntimeDetachedPreviewRuntime
  or require("WhisperMessenger.Core.Bootstrap.WindowRuntime.DetachedPreviewRuntime")

-- Owns every surface outside the window: the widget icon, the minimap button
-- with its data broker object, the detached preview and the addon compartment
-- entry. Each is built on first need and once. The icon mode decides which
-- one a caller gets; the built ones stay, hidden, when the mode leaves them.
local Surfaces = {}

local function repaint(surface)
  if surface and surface.refreshTheme then
    surface.refreshTheme()
  end
end

local function createIcon(options, handlers, isExternalShownElsewhere)
  return IconRuntime.Create({
    positionSlots = options.positionSlots,
    accountState = options.accountState,
    characterState = options.characterState,
    uiFactory = options.uiFactory,
    toggleIcon = options.toggleIcon,
    tableUtils = options.tableUtils,
    runtime = options.runtime,
    buildContacts = options.buildContacts,
    buildLatestIncomingPreview = options.buildLatestIncomingPreview,
    acknowledgeLatestWidgetPreview = handlers.acknowledgeLatestWidgetPreview,
    refreshWindow = handlers.refreshWindow,
    onToggle = handlers.onToggle,
    onOpenPreview = handlers.onOpenPreview,
    onMarkAllRead = handlers.onMarkAllRead,
    quickReply = handlers.quickReply,
    isExternalShownElsewhere = isExternalShownElsewhere,
  })
end

local function createMinimap(options, handlers)
  return (options.minimapIconRuntime or MinimapIconRuntime).Create({
    positionSlots = options.positionSlots,
    accountState = options.accountState,
    characterState = options.characterState,
    uiFactory = options.uiFactory,
    tableUtils = options.tableUtils,
    runtime = options.runtime,
    buildContacts = options.buildContacts,
    acknowledgeLatestWidgetPreview = handlers.acknowledgeLatestWidgetPreview,
    refreshWindow = handlers.refreshWindow,
    onToggle = handlers.onToggle,
    onOpenPreview = handlers.onOpenPreview,
    onMarkAllRead = handlers.onMarkAllRead,
    quickReply = handlers.quickReply,
  })
end

local function createDetachedPreview(options, handlers, getWidgetIcon)
  return DetachedPreviewRuntime.Create({
    positionSlots = options.positionSlots,
    uiFactory = options.uiFactory,
    uiParent = options.uiParent,
    accountState = options.accountState,
    characterState = options.characterState,
    buildContacts = options.buildContacts,
    acknowledgeLatestWidgetPreview = handlers.acknowledgeLatestWidgetPreview,
    refreshWindow = handlers.refreshWindow,
    onOpenPreview = handlers.onOpenPreview,
    quickReply = handlers.quickReply,
    getWidgetIcon = getWidgetIcon,
  })
end

-- options: runtime, accountState, characterState, uiFactory, uiParent,
-- tableUtils, positionSlots, toggleIcon, minimapIconRuntime, buildContacts,
-- buildLatestIncomingPreview.
function Surfaces.Create(options)
  local runtime = options.runtime
  local accountState = options.accountState

  -- Bound once through setHandlers, before the first surface is built: the
  -- toggle, preview and reply flows are themselves built from the getters below.
  -- Left nil until then, so a surface built too early raises instead of
  -- getting no handlers.
  local handlers
  runtime.guildWidget = GuildWidgetRuntime.Create(options, function(key)
    handlers.selectConversation(key)
  end)
  local icon
  local minimapRuntime
  local minimapIcon
  local detachedPreview
  local compartment
  local edgeSurface

  local function resolveIconMode()
    return IconMode.Resolve(accountState.settings)
  end

  local function isPreviewDetached()
    return DetachedPreviewRuntime.IsDetached(accountState.settings)
  end

  local function getIcon()
    return icon
  end

  local function getMinimap()
    return minimapIcon
  end

  local function getWidgetIcon()
    return IconMode.ShowsWidget(resolveIconMode()) and icon or nil
  end

  local function getMinimapIcon()
    return IconMode.ShowsMinimap(resolveIconMode()) and minimapIcon or nil
  end

  local function getLdbObject()
    if resolveIconMode() == "none" then
      return nil
    end
    return minimapRuntime and minimapRuntime.getLdbObject() or nil
  end

  local function isExternalShownElsewhere()
    return detachedPreview ~= nil and isPreviewDetached() and detachedPreview.isExternalPreviewShown() == true
  end

  local function ensureIcon()
    if not icon then
      icon = createIcon(options, handlers, isExternalShownElsewhere)
      runtime.icon = icon
    end
    return icon
  end

  local function ensureMinimap()
    if not minimapRuntime then
      minimapRuntime = createMinimap(options, handlers)
      minimapIcon = minimapRuntime.minimapIcon
    end
    return minimapRuntime
  end

  local function ensureDetachedPreview()
    if not detachedPreview then
      detachedPreview = createDetachedPreview(options, handlers, getWidgetIcon)
    end
    return detachedPreview
  end

  local modeSurfaces = { ensureIcon = ensureIcon, ensureMinimap = ensureMinimap, getIcon = getIcon, getMinimap = getMinimap }

  -- Builds what the icon mode needs and shows or hides what exists. Called at
  -- startup and whenever the setting changes.
  local function applyIconMode()
    IconMode.Apply(resolveIconMode(), modeSurfaces)
    runtime.guildWidget.refresh()
  end

  -- The entry exists in every icon mode; nil where the game has no compartment.
  local function createCompartment()
    if compartment then
      return compartment
    end
    compartment = MinimapIconRuntime.CreateCompartment({
      accountState = accountState,
      runtime = runtime,
      buildContacts = options.buildContacts,
      onToggle = handlers.onToggle,
      onMarkAllRead = handlers.onMarkAllRead,
    })
    return compartment
  end

  -- Built once, only while a screen edge is set, and seeded with the current
  -- counts so unread whispers at login glow before the window exists.
  local function ensureEdgeSurface()
    if edgeSurface then
      return edgeSurface
    end
    local settings = accountState.settings
    if EdgeWiring.Side(settings) == nil then
      return nil
    end
    edgeSurface = ScreenEdgeSurface.Create(options.uiFactory, options.uiParent, {
      settings = settings,
      getSide = function()
        return EdgeWiring.Side(settings)
      end,
      -- A window sliding out at the edge is still shown: the glow lights once it hides.
      isWindowShown = function()
        local window = runtime.window
        return window ~= nil and window.frame:IsShown()
      end,
    })
    edgeSurface.setUnreadCount(IconSurfaces.Counts(options.buildContacts(), runtime.panelRegistry))
    return edgeSurface
  end

  -- Every built surface, shown or hidden: a hidden one comes back in the
  -- theme picked while it was away.
  local function refreshTheme()
    repaint(icon)
    repaint(runtime.guildWidget)
    repaint(minimapIcon)
    repaint(detachedPreview)
    repaint(edgeSurface)
  end

  return {
    setHandlers = function(nextHandlers)
      handlers = nextHandlers
    end,
    applyIconMode = applyIconMode,
    createCompartment = createCompartment,
    ensureEdgeSurface = ensureEdgeSurface,
    ensureDetachedPreview = ensureDetachedPreview,
    refreshTheme = refreshTheme,
    isPreviewDetached = isPreviewDetached,
    -- The built surface, whatever the icon mode.
    getIcon = getIcon,
    getMinimap = getMinimap,
    getDetachedPreview = function()
      return detachedPreview
    end,
    getCompartment = function()
      return compartment
    end,
    -- Built or not, whatever the side now.
    getEdgeSurface = function()
      return edgeSurface
    end,
    -- The surface only while the icon mode shows it.
    getWidgetIcon = getWidgetIcon,
    getMinimapIcon = getMinimapIcon,
    getLdbObject = getLdbObject,
  }
end

ns.BootstrapWindowRuntimeSurfaces = Surfaces
return Surfaces
