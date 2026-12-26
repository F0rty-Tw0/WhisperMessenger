local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ContactsList = ns.ContactsList or require("WhisperMessenger.UI.ContactsList")
local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView")
local Navigation = ns.ScrollViewNavigation or require("WhisperMessenger.UI.ScrollView.Navigation")
local DragController = ns.MessengerWindowDragController or require("WhisperMessenger.UI.MessengerWindow.DragController")
local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local ItemLinkColor = ns.UIHyperlinksItemLinkColor or require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")
local sizeValue = UIHelpers.sizeValue

local ContactsController = {}

-- A refresh skips rows whose contact did not change, so previews drawn before
-- their item loaded get its colour here.
local function colourPreviewLinks(controller)
  for _, row in ipairs(controller.rows) do
    ItemLinkColor.Refresh(row.preview)
  end
end

-- Creates contact management state and wires infinite-scroll hooks.
--
-- factory       : frame factory
-- contactsView  : ScrollView created for the contacts pane
-- initialContacts : initial list of contacts (table)
-- options       : { onSelect, initialSelectedKey, rowActions } where
--                 rowActions is the window's row actions table
--
-- Returns:
--   { rows, refresh, loadMore, content, scrollFrame, scrollBar, view }
function ContactsController.Create(factory, contactsView, initialContacts, options)
  options = options or {}

  local rowActions = options.rowActions or {}
  local currentContacts = initialContacts or {}
  local currentSelectedKey = options.initialSelectedKey
  local viewportH = contactsView.viewportHeight or 0
  -- Base height: rows only grow with the font, so this never undercounts.
  local rowH = Theme.LAYOUT.CONTACT_ROW_HEIGHT
  local visibleCount = math.max(10, math.ceil(viewportH / rowH) + 1)

  local controller = {
    rows = {},
    content = contactsView.content,
    scrollFrame = contactsView.scrollFrame,
    scrollBar = contactsView.scrollBar,
    view = contactsView,
  }
  ItemLinkColor.Watch(controller, colourPreviewLinks)

  local dragHandlers = DragController.Create(factory, controller, function()
    return currentContacts
  end, {
    onReorder = options.onReorder,
  })
  -- Built once and mutated in place. refresh() runs on every background status
  -- tick, and a fresh table plus five wrapper closures per call was pure churn.
  -- Pin, Remove, Mark unread and the prefs entries show on every row even
  -- when the window has no callback for them, so those four stay wrapped.
  local rowOptions = {
    onSelect = function(item)
      if options.onSelect then
        options.onSelect(item)
      end
    end,
    onPin = function(item)
      if rowActions.onPin then
        rowActions.onPin(item)
      end
    end,
    onRemove = function(item)
      if rowActions.onRemove then
        rowActions.onRemove(item)
      end
    end,
    onMarkUnread = function(item)
      if rowActions.onMarkUnread then
        rowActions.onMarkUnread(item)
      end
    end,
    onUpdatePrefs = function(item, changes)
      if rowActions.onUpdatePrefs then
        rowActions.onUpdatePrefs(item, changes)
      end
    end,
    onDragStart = dragHandlers.handleDragStart,
    onDragStop = dragHandlers.handleDragStop,
  }
  -- Every other row action reaches the row as the window gave it, absent
  -- ones included, so a new action needs no line here.
  for name, action in pairs(rowActions) do
    if rowOptions[name] == nil then
      rowOptions[name] = action
    end
  end

  local function refresh(nextContacts, selectedKey, resetPaging)
    if nextContacts ~= nil then
      currentContacts = nextContacts
    end
    if selectedKey ~= nil then
      currentSelectedKey = selectedKey
    end
    if resetPaging then
      -- Drop prior loadMore() expansions but keep the viewport-based floor
      -- so tall windows still paint a full first page instead of 10 rows.
      local liveViewportH = contactsView.viewportHeight or viewportH
      visibleCount = math.max(10, math.ceil(liveViewportH / rowH) + 1)
      ScrollView.SetVerticalScroll(contactsView, 0)
    end

    rowOptions.selectedConversationKey = currentSelectedKey
    rowOptions.visibleCount = visibleCount
    rowOptions.hideMessagePreview = type(options.getHideMessagePreview) == "function" and options.getHideMessagePreview()
      or options.hideMessagePreview
    rowOptions.compact = type(options.getCompact) == "function" and options.getCompact() == true

    local boundWidth = sizeValue(controller.content, "GetWidth", "width", 0)
    controller.rows = ContactsList.Refresh(factory, controller.content, controller.rows, currentContacts, rowOptions)
    -- One wheel notch = one row; Sync pushes the step to the scroll bar.
    contactsView.step = Theme.ContactRowHeight()
    ScrollView.Sync(contactsView)
    -- Gaining or losing overflow resizes the content around the scrollbar;
    -- rebind so the rows end beside the bar instead of under it.
    if sizeValue(controller.content, "GetWidth", "width", 0) ~= boundWidth then
      controller.rows = ContactsList.Refresh(factory, controller.content, controller.rows, currentContacts, rowOptions)
    end
    -- Contacts refreshed: let the gamepad UI re-scan the rows.
    if type(options.onNavTargetsChanged) == "function" then
      options.onNavTargetsChanged()
    end

    return controller.rows
  end

  local function loadMore()
    if not ContactsList.HasMore(controller.content) then
      return
    end
    visibleCount = visibleCount + 10
    -- selectedKey is managed by the facade; pass nil to keep current selection
    refresh(nil, nil)
  end

  local function fillViewport(newHeight)
    local needed = math.ceil(newHeight / rowH) + 1
    if needed > visibleCount then
      visibleCount = needed
      refresh(nil, nil)
    end
  end

  controller.refresh = refresh
  controller.loadMore = loadMore
  controller.fillViewport = fillViewport

  -- Infinite scroll: load more contacts when scrolling near the bottom.
  -- Require offset > 0 so the trigger only fires in response to an actual
  -- user scroll. Without this guard, initial Sync calls (which invoke
  -- SetValue(0) on the scrollBar to mirror the current offset) satisfy the
  -- `offset >= range - ROW_HEIGHT` check whenever range is less than one
  -- row height (the +1 visible-row safety margin produces exactly that),
  -- pumping visibleCount all the way up to #contacts before any user input.
  local function checkLoadMore()
    local range = ScrollView.GetRange(contactsView)
    local offset = ScrollView.GetOffset(contactsView)
    if range > 0 and offset > 0 and offset >= range - Theme.ContactRowHeight() then
      loadMore()
    end
  end

  Navigation.InstallPostScrollHook(contactsView, checkLoadMore)

  return controller
end

ns.MessengerWindowContactsController = ContactsController

return ContactsController
