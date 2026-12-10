local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local WindowVisibility = {}

-- An addon panel (options.panelHost) replaces the contacts and conversation
-- panes; settings live in their own window and leave the panes alone.
function WindowVisibility.Create(options)
  local optionsPanel = options.optionsPanel
  local contactsPane = options.contactsPane
  local contentPane = options.contentPane
  local frame = options.frame
  local panelHost = options.panelHost
  local onOptionsVisibilityChanged = options.onOptionsVisibilityChanged
  local onPanelVisibilityChanged = options.onPanelVisibilityChanged
  local onConversationUncovered = options.onConversationUncovered
  local onPanesShown = options.onPanesShown
  local onNavTargetsChanged = options.onNavTargetsChanged
  local settingsWindow = options.settingsWindow
  local openPanel = nil
  local closing = false
  local hidingQuietly = false

  -- True while the selected chat's panes are up: no addon panel replaces
  -- them. Settings never do (layout, Back, compact width).
  local function isConversationPaneShown()
    return openPanel == nil
  end

  -- True while a whisper to the selected chat counts as read. The settings
  -- window can sit over the chat when there is no room beside the messenger,
  -- so settings hold read state as a panel does.
  local function isChatReadable()
    return openPanel == nil and not optionsPanel:IsShown()
  end

  -- The chat just became readable (a panel or settings closed). Not while the
  -- window itself closes, and not when one cover only replaced another.
  local function reportIfUncovered(wasCovered, quiet)
    if not wasCovered or quiet or closing or not onConversationUncovered then
      return
    end
    if isChatReadable() then
      onConversationUncovered()
    end
  end

  -- The visible panes changed: the gamepad UI re-scans its buttons.
  local function reportNavTargetsChanged()
    if type(onNavTargetsChanged) == "function" then
      onNavTargetsChanged()
    end
  end

  local function setInsetShown(inset, shown)
    if inset and inset.SetShown then
      inset:SetShown(shown)
    end
  end

  -- The Retail HUD's panel insets paint the pane backgrounds.
  local function setPanesAndInsets(shown)
    contactsPane:SetShown(shown)
    contentPane:SetShown(shown)
    if frame then
      setInsetShown(frame.contactsInset, shown)
      setInsetShown(frame.conversationInset, shown)
    end
    if shown and onPanesShown then
      onPanesShown()
    end
  end

  local function closeOpenPanel()
    if openPanel == nil then
      return false
    end
    local key = openPanel
    openPanel = nil
    panelHost.hide(key)
    setPanesAndInsets(true)
    if onPanelVisibilityChanged then
      onPanelVisibilityChanged(false)
    end
    return true
  end

  local function applyOptionsVisible(nextVisible)
    if nextVisible then
      optionsPanel:Show()
    else
      optionsPanel:Hide()
    end
    if onOptionsVisibilityChanged then
      onOptionsVisibilityChanged(nextVisible)
    end
  end

  -- The settings frame's OnShow/OnHide is the one reporter: the options pane
  -- mirrors the frame, whoever showed or hid it (gear, ESC, its close button).
  -- Settings leave any open panel and the chat panes alone; closing them makes
  -- the chat readable again.
  local function onSettingsShown(shown)
    local wasCovered = not isChatReadable()
    applyOptionsVisible(shown)
    reportIfUncovered(wasCovered, hidingQuietly)
    reportNavTargetsChanged()
  end
  settingsWindow.onVisibilityChanged(onSettingsShown)

  -- quiet: hide without the uncover report. A frame already in the asked state
  -- fires no OnShow/OnHide, so the pane syncs and reports here instead.
  local function setOptionsVisible(nextVisible, quiet)
    local visible = nextVisible == true
    hidingQuietly = quiet == true
    local ok, err = pcall(function()
      if settingsWindow.isShown() == visible then
        onSettingsShown(visible)
      elseif visible then
        settingsWindow.show()
      else
        settingsWindow.hide()
      end
    end)
    hidingQuietly = false
    if not ok then
      error(err, 0)
    end
  end

  -- key opens that panel (closing another panel first; settings stay open);
  -- nil closes the open one. Nil with nothing open touches nothing, so a
  -- window hide leaves the options pane as it was.
  local function applyPanelVisible(key)
    if key == nil then
      return closeOpenPanel()
    end
    if panelHost == nil then
      return false
    end
    if openPanel ~= nil and openPanel ~= key then
      closeOpenPanel()
    end
    if openPanel == key then
      return true
    end
    -- Tracked before the host runs the panel's onShow: a panel that opens
    -- another one from there closes this one first, so one stays tracked.
    openPanel = key
    if not panelHost.show(key) then
      if openPanel == key then
        openPanel = nil
      end
      setPanesAndInsets(true)
      return false
    end
    if openPanel ~= key then
      return true
    end
    setPanesAndInsets(false)
    if onPanelVisibilityChanged then
      onPanelVisibilityChanged(true, key)
    end
    return true
  end

  -- quiet: close without the uncover report (a mode-tab click that moves to
  -- another tab selects that tab's chat itself).
  local function setPanelVisible(key, quiet)
    local wasCovered = not isConversationPaneShown()
    local result = applyPanelVisible(key)
    reportIfUncovered(wasCovered, quiet)
    reportNavTargetsChanged()
    return result
  end

  local function getVisiblePanel()
    return openPanel
  end

  -- The options pane and any panel close first, but the chat does not come
  -- back on screen: the window goes with them. A throwing onClose still
  -- clears the guard, then the error carries on.
  local function closeWindow()
    closing = true
    local ok, err = pcall(function()
      setOptionsVisible(false)
      setPanelVisible(nil)
      if options.onClose then
        options.onClose()
      elseif options.frame and options.frame.Hide then
        options.frame:Hide()
      end
    end)
    closing = false
    if not ok then
      error(err, 0)
    end
  end

  return {
    setOptionsVisible = setOptionsVisible,
    setPanelVisible = setPanelVisible,
    getVisiblePanel = getVisiblePanel,
    isConversationPaneShown = isConversationPaneShown,
    isChatReadable = isChatReadable,
    closeWindow = closeWindow,
  }
end

ns.MessengerWindowWindowVisibility = WindowVisibility

return WindowVisibility
