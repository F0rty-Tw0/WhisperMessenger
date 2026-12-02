local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ContactsRuntime = ns.MessengerWindowContactsRuntime or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactsRuntime")
local TabSelectionMemory = ns.MessengerWindowTabSelectionMemory or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.TabSelectionMemory")
local ContactsRail = ns.MessengerWindowContactsRail or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactsRail")
local MarkAllReadButton = ns.MessengerWindowChromeBuilderMarkAllReadButton
  or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.MarkAllReadButton")
local DeleteAllButton = ns.MessengerWindowChromeBuilderDeleteAllButton or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.DeleteAllButton")

local ContactsWiring = {}

-- Builds the contacts runtime (rows, paging, scroll hooks) with its per-tab
-- selection memory, and binds the search input scripts.
-- The conversation pane and selection controller are built after the
-- contacts, so the callbacks reach them through getters at call time.
-- options: layout, frame, chrome, settingsConfig, windowGeometry,
-- windowOptions (MessengerWindow.Create options), rowActions (the window's
-- row actions table), getSelectionController, getConversation,
-- getSelectedConversationKey
function ContactsWiring.Create(factory, options)
  local layout = options.layout
  local chrome = options.chrome
  local windowOptions = options.windowOptions or {}
  local getSelectionController = options.getSelectionController
  local getConversation = options.getConversation

  -- Declared before Create so getCurrentContacts captures THIS local; Lua
  -- local scope begins after the declaration statement completes.
  local contactsRuntime
  -- Full contact list from the last refresh (search ignored), so Delete all
  -- can recompute its chats at click and accept time.
  local latestAllContacts = {}
  -- tabMode: the tab to delete from (the popup's); nil means the open tab.
  local function deletableChats(tabMode)
    local showGroupChats = (options.settingsConfig or {}).showGroupChats ~= false
    return DeleteAllButton.DeletableChats(latestAllContacts, tabMode or contactsRuntime.getTabMode(), showGroupChats)
  end
  local tabSelectionMemory = TabSelectionMemory.Create({
    rememberSelections = windowOptions.compactLayout ~= true,
    clearSelection = windowOptions.compactLayout == true and windowOptions.onSelectConversation and function()
      windowOptions.onSelectConversation(nil)
    end or nil,
    getSelectedConversationKey = options.getSelectedConversationKey,
    getCurrentContacts = function()
      if contactsRuntime and contactsRuntime.getCurrentContacts then
        return contactsRuntime.getCurrentContacts() or {}
      end
      return {}
    end,
    handleContactSelected = function(item)
      local selectionController = getSelectionController()
      if selectionController then
        selectionController.handleContactSelected(item)
      end
    end,
    refreshSelection = function(nextState)
      local selectionController = getSelectionController()
      if selectionController then
        selectionController.refresh(nextState)
      end
    end,
  })
  contactsRuntime = ContactsRuntime.Create(factory, {
    contactsPane = layout.contactsPane,
    windowFrame = options.frame,
    nativeChrome = layout.nativeChrome == true,
    contactsView = layout.contactsView,
    initialContacts = windowOptions.contacts or {},
    settingsConfig = options.settingsConfig,
    isCompact = options.windowGeometry.isCollapsed,
    initialTabMode = windowOptions.initialTabMode,
    onTabModeChanged = function(mode)
      local conversation = getConversation()
      if conversation and conversation.headerEmpty then
        conversation.headerEmpty.setMode(mode)
      end
      if windowOptions.onTabModeChanged then
        windowOptions.onTabModeChanged(mode)
      end
    end,
    onTabModeSwapSelection = tabSelectionMemory.onTabModeSwapSelection,
    onSelect = tabSelectionMemory.onSelect,
    onContactClicked = windowOptions.onContactClicked,
    rowActions = options.rowActions,
    onReorder = windowOptions.onReorder,
    onAllContactsRefreshed = function(allContacts)
      chrome.setMarkAllReadShown(MarkAllReadButton.HasUnread(allContacts))
      latestAllContacts = allContacts or {}
      chrome.setDeleteAllShown(#deletableChats() > 0)
    end,
    onSearchAvailableChanged = function(available)
      ContactsRail.SetSearchAvailable(layout, available)
    end,
    contactsSearchInput = layout.contactsSearchInput,
    contactsSearchClearButton = layout.contactsSearchClearButton,
    contactsSearchPlaceholder = layout.contactsSearchPlaceholder,
    getSelectedConversationKey = options.getSelectedConversationKey,
    onNavTargetsChanged = options.onNavTargetsChanged,
  })
  layout.contactsTabStrip = contactsRuntime.tabToggle and contactsRuntime.tabToggle.frame or nil
  contactsRuntime.bindInputScripts()
  contactsRuntime.getDeletableChats = deletableChats
  return contactsRuntime
end

ns.MessengerWindowContactsWiring = ContactsWiring

return ContactsWiring
