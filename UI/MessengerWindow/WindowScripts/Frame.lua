local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local LayoutBuilder = ns.MessengerWindowLayoutBuilder or require("WhisperMessenger.UI.MessengerWindow.LayoutBuilder")
local ConversationPane = ns.ConversationPane or require("WhisperMessenger.UI.ConversationPane")
local WindowResize = ns.MessengerWindowWindowScriptsFrameWindowResize
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.WindowResize")
local ContactsResize = ns.MessengerWindowWindowScriptsFrameContactsResize
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.ContactsResize")
local ScriptBindings = ns.MessengerWindowWindowScriptsFrameScriptBindings
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.ScriptBindings")
local ResizeBounds = ns.MessengerWindowWindowScriptsFrameResizeBounds
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.ResizeBounds")
local unpackValues = table.unpack or _G.unpack

local Frame = {}

local RESIZE_PREVIEW_FILL_ALPHA = 0.20
local RESIZE_PREVIEW_BORDER_ALPHA = 0.85
local RESIZE_DRAG_FRAME_ALPHA = 0.08

local function effectiveScaleOrOne(target)
  if target and type(target.GetEffectiveScale) == "function" then
    local scale = target:GetEffectiveScale()
    if ResizeBounds.IsPositiveFiniteNumber(scale) then
      return scale
    end
  end
  return 1
end

-- Wire OnShow, OnHide, OnEnter, OnLeave, OnUpdate, OnSizeChanged,
-- OnDragStart, OnDragStop on the main frame, plus OnMouseDown/OnMouseUp
-- on both resize handles.
--
-- refs:
--   frame, resizeGrip, contactsResizeHandle
--
-- options:
--   refreshWindowAlpha, layout, composer, contactsController, conversation,
--   buildState, onPositionChanged, Theme
--   relayout (optional), refreshContactsLayout (optional),
--   getCursorX/getCursorY (optional), getFrameLeft/getFrameTop (optional)
--   isContactsCollapsed/setContactsCollapsed (optional): contacts rail snap
function Frame.WireFrame(refs, options)
  local frame = refs.frame
  local resizeGrip = refs.resizeGrip
  local contactsResizeHandle = refs.contactsResizeHandle

  local frameTheme = options.Theme or Theme
  local suppressSizeChangedRelayout = false
  local function pack(...)
    return { n = select("#", ...), ... }
  end

  local function withSizeChangedRelayoutSuppressed(callback)
    local wasSuppressed = suppressSizeChangedRelayout
    suppressSizeChangedRelayout = true
    local results = pack(pcall(callback))
    suppressSizeChangedRelayout = wasSuppressed
    if not results[1] then
      error(results[2], 0)
    end
    return unpackValues(results, 2, results.n)
  end

  local function relayoutWindow(w, h, requestedContactsWidth, refreshContactsLayout)
    if options.relayout then
      options.relayout(w, h, requestedContactsWidth, refreshContactsLayout)
      return
    end

    if options.layout and options.layout.contactsPane then
      LayoutBuilder.Relayout(options.layout, w, h, requestedContactsWidth)
    end

    local contentW = w - frameTheme.CONTACTS_WIDTH - frameTheme.DIVIDER_THICKNESS
    if options.composer and options.composer.relayout then
      options.composer.relayout(contentW)
    end
    local contactsH = h - frameTheme.TOP_BAR_HEIGHT
    if options.contactsController and options.contactsController.fillViewport then
      options.contactsController.fillViewport(contactsH)
    end
    local composerH = (options.layout and options.layout.composerHeight) or frameTheme.COMPOSER_HEIGHT
    local threadH = contactsH - composerH - frameTheme.DIVIDER_THICKNESS
    if options.conversation then
      ConversationPane.Relayout(options.conversation, contentW, threadH)
    end
    if refreshContactsLayout and options.refreshContactsLayout then
      options.refreshContactsLayout()
    end
  end

  local function frameWidth()
    if frame and frame.GetWidth then
      return frame:GetWidth()
    end
    return frameTheme.WINDOW_WIDTH
  end

  local function frameHeight()
    if frame and frame.GetHeight then
      return frame:GetHeight()
    end
    return frameTheme.WINDOW_HEIGHT
  end

  local function cursorPosition()
    if type(_G.GetCursorPosition) ~= "function" then
      return nil, nil
    end

    local cursorX, cursorY = _G.GetCursorPosition()
    local scale = 1
    if frame and frame.GetEffectiveScale then
      local effectiveScale = frame:GetEffectiveScale()
      if type(effectiveScale) == "number" and effectiveScale > 0 then
        scale = effectiveScale
      end
    end
    local scaledCursorX = type(cursorX) == "number" and (cursorX / scale) or nil
    local scaledCursorY = type(cursorY) == "number" and (cursorY / scale) or nil
    return scaledCursorX, scaledCursorY
  end

  local function getCursorX()
    if options.getCursorX then
      return options.getCursorX()
    end
    local cursorX = cursorPosition()
    return cursorX
  end

  local function getFrameLeft()
    if options.getFrameLeft then
      return options.getFrameLeft()
    end
    if frame and frame.GetLeft then
      return frame:GetLeft()
    end
    return nil
  end

  local function getCursorY()
    if options.getCursorY then
      return options.getCursorY()
    end
    local _, cursorY = cursorPosition()
    return cursorY
  end

  local function getFrameTop()
    if options.getFrameTop then
      return options.getFrameTop()
    end
    if frame and frame.GetTop then
      return frame:GetTop()
    end
    return nil
  end

  local function getFrameParent()
    if frame and type(frame.GetParent) == "function" then
      local parent = frame:GetParent()
      if parent ~= nil then
        return parent
      end
    end
    return _G.UIParent
  end

  local function clampWindowSize(width, height)
    return ResizeBounds.Clamp(frame, frameTheme, width, height)
  end

  -- Keeps the top-left corner (or moves the left edge to `newLeft`, in the
  -- frame's own units, e.g. to keep a widened window on screen).
  local function applyCommittedWindowSize(nextWidth, nextHeight, newLeft)
    local stableLeft = newLeft or getFrameLeft()
    local stableTop = getFrameTop()
    local parent = getFrameParent()
    local parentLeft = 0
    local parentBottom = 0
    if parent and type(parent.GetLeft) == "function" then
      local left = parent:GetLeft()
      if type(left) == "number" then
        parentLeft = left
      end
    end
    if parent and type(parent.GetBottom) == "function" then
      local bottom = parent:GetBottom()
      if type(bottom) == "number" then
        parentBottom = bottom
      end
    end
    local frameScale = effectiveScaleOrOne(frame)
    local parentScale = effectiveScaleOrOne(parent)

    withSizeChangedRelayoutSuppressed(function()
      if frame and frame.SetSize then
        frame:SetSize(nextWidth, nextHeight)
      end
      if frame and frame.ClearAllPoints and frame.SetPoint and type(stableLeft) == "number" and type(stableTop) == "number" then
        local commitX = stableLeft - parentLeft * parentScale / frameScale
        local commitY = stableTop - parentBottom * parentScale / frameScale
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", commitX, commitY)
      end
    end)
    relayoutWindow(nextWidth, nextHeight, nil, false)
  end

  local windowResize = WindowResize.New({
    frame = frame,
    resizeGrip = resizeGrip,
    frameTheme = frameTheme,
    previewFillAlpha = RESIZE_PREVIEW_FILL_ALPHA,
    previewBorderAlpha = RESIZE_PREVIEW_BORDER_ALPHA,
    dragFrameAlpha = RESIZE_DRAG_FRAME_ALPHA,
    getCursorX = getCursorX,
    getCursorY = getCursorY,
    getFrameLeft = getFrameLeft,
    getFrameTop = getFrameTop,
    getFrameParent = getFrameParent,
    frameWidth = frameWidth,
    frameHeight = frameHeight,
    clampWindowSize = clampWindowSize,
    applyCommittedSize = applyCommittedWindowSize,
    buildState = options.buildState,
    onPositionChanged = options.onPositionChanged,
  })

  local contactsResize = ContactsResize.New({
    frame = frame,
    contactsResizeHandle = contactsResizeHandle,
    frameTheme = frameTheme,
    layout = options.layout,
    getCursorX = getCursorX,
    getFrameLeft = getFrameLeft,
    frameWidth = frameWidth,
    frameHeight = frameHeight,
    relayoutWindow = relayoutWindow,
    isCollapsed = options.isContactsCollapsed,
    setCollapsed = options.setContactsCollapsed,
    buildState = options.buildState,
    onPositionChanged = options.onPositionChanged,
  })

  local bindResult = ScriptBindings.Bind({
    frame = frame,
    resizeGrip = resizeGrip,
    contactsResizeHandle = contactsResizeHandle,
    frameTheme = frameTheme,
    windowResize = windowResize,
    contactsResize = contactsResize,
    relayoutWindow = relayoutWindow,
    isSuppressSizeChangedRelayout = function()
      return suppressSizeChangedRelayout
    end,
    refreshWindowAlpha = options.refreshWindowAlpha,
    composerInput = options.composerInput,
    getAutoFocusChatInput = options.getAutoFocusChatInput,
    getEscapeClosesWindow = options.getEscapeClosesWindow,
    isWindowLocked = options.isWindowLocked,
    onStrataChanged = options.onStrataChanged,
    isWindowPart = options.isWindowPart,
    isPinned = options.isPinned,
    hideWindow = options.hideWindow,
    buildState = options.buildState,
    onPositionChanged = options.onPositionChanged,
  })
  return {
    withSizeChangedRelayoutSuppressed = withSizeChangedRelayoutSuppressed,
    applyWindowSize = applyCommittedWindowSize,
    refreshEscape = bindResult.refreshEscape,
  }
end

ns.MessengerWindowWindowScriptsFrame = Frame

return Frame
