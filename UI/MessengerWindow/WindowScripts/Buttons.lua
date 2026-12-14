local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local SettingsTabs = ns.MessengerWindowWindowScriptsButtonsSettingsTabs
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Buttons.SettingsTabs")
local StartConversationDialog = ns.MessengerWindowWindowScriptsButtonsStartConversationDialog
  or require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Buttons.StartConversationDialog")

local Buttons = {}

local DELETE_TAB_CHATS_DIALOG = "WHISPER_MESSENGER_DELETE_TAB_CHATS"
-- Tab mode -> the tab strip's label, named in the Delete all popup.
local TAB_LABEL_KEYS = { whispers = "Whispers", groups = "Groups", channels = "Channels", requests = "Requests" }

-- Title-bar "Delete all": the click asks first, naming the open tab and how
-- many chats go. The popup carries that tab as its data, so a tab switch while
-- it is open does not change what goes. Accept deletes that tab's unpinned
-- chats as they are then, so a whisper that arrived meanwhile goes too.
-- Returns the function that re-registers the popup after a language switch.
local function wireDeleteAll(deleteAllButton, options)
  local function registerPopup()
    _G.StaticPopupDialogs[DELETE_TAB_CHATS_DIALOG] = {
      text = Localization.Text("Delete every chat on the %s tab (%d in total)?\n\nPinned chats are kept."),
      button1 = Localization.Text("Delete"),
      button2 = Localization.Text("Cancel"),
      OnAccept = function(_self, tabMode)
        if options.onDeleteChats then
          options.onDeleteChats(options.getDeletableChats(tabMode))
        end
      end,
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,
    }
  end
  registerPopup()

  deleteAllButton:SetScript("OnClick", function()
    local tabMode = options.getTabMode()
    local labelKey = TAB_LABEL_KEYS[tabMode] or TAB_LABEL_KEYS.whispers
    _G.StaticPopup_Show(DELETE_TAB_CHATS_DIALOG, Localization.Text(labelKey), #options.getDeletableChats(tabMode), tabMode)
  end)
  return registerPopup
end

-- Wire close, options, reset-window, reset-icon, clear-all-chats, delete-all
-- and settings tab buttons.
--
-- refs:
--   closeButton, optionsButton, backButton, newConversationButton,
--   resetWindowButton, resetIconButton, clearAllChatsButton, deleteAllButton,
--   optionsPanel, settingsPanels, settingsTabs
--
-- options:
--   onClose, onStartConversation, onResetWindowPosition, onWindowMoved,
--   onResetIconPosition, onClearAllChats, getDeletableChats, getTabMode,
--   onDeleteChats, setOptionsVisible, setPanelVisible (Back closes the open
--   panel), onBack, isShown, applyState, refreshSelection
function Buttons.WireButtons(refs, options)
  local closeButton = refs.closeButton
  local optionsButton = refs.optionsButton
  local backButton = refs.backButton
  local newConversationButton = refs.newConversationButton
  local resetWindowButton = refs.resetWindowButton
  local resetIconButton = refs.resetIconButton
  local clearAllChatsButton = refs.clearAllChatsButton
  local optionsPanel = refs.optionsPanel
  local settingsPanels = refs.settingsPanels or {}
  local settingsTabs = refs.settingsTabs or {}
  local optionsScrollView = refs.optionsScrollView

  if closeButton and closeButton.SetScript then
    closeButton:SetScript("OnClick", function()
      options.onClose()
    end)
  end

  if optionsButton and optionsButton.SetScript then
    optionsButton:SetScript("OnClick", function()
      options.setOptionsVisible(not options.isShown(optionsPanel))
    end)
  end

  if backButton and backButton.SetScript then
    backButton:SetScript("OnClick", function()
      -- onBack: true when it took the click (the compact layout's open chat).
      if options.onBack and options.onBack() then
        return
      end
      if options.setPanelVisible then
        options.setPanelVisible(nil)
      end
    end)
  end

  if resetWindowButton and resetWindowButton.SetScript then
    resetWindowButton:SetScript("OnClick", function()
      if options.onResetWindowPosition == nil then
        return
      end
      local nextState = options.onResetWindowPosition()
      if nextState ~= nil then
        options.applyState(nextState)
      end
      -- The window is where the reset left it: a docked button follows.
      if options.onWindowMoved then
        options.onWindowMoved()
      end
    end)
  end

  if resetIconButton and resetIconButton.SetScript then
    resetIconButton:SetScript("OnClick", function()
      if options.onResetIconPosition then
        options.onResetIconPosition()
      end
    end)
  end

  local startConversationResult = StartConversationDialog.Wire(newConversationButton, {
    onStartConversation = options.onStartConversation,
  }) or {}

  if not _G.StaticPopupDialogs then
    _G.StaticPopupDialogs = {}
  end

  local deleteAllPopupSetLanguage = function() end
  if refs.deleteAllButton and refs.deleteAllButton.SetScript then
    deleteAllPopupSetLanguage = wireDeleteAll(refs.deleteAllButton, options)
  end

  local clearAllPopupSetLanguage = function() end
  if clearAllChatsButton and clearAllChatsButton.SetScript then
    local dialogName = "WHISPER_MESSENGER_CLEAR_ALL_CHATS"
    -- Build (or rebuild) the dialog table from current Localization. Stored
    -- as a function so a runtime language switch can re-register without a
    -- /reload — the StaticPopupDialogs entry is read literally each Show.
    local function registerPopup()
      _G.StaticPopupDialogs[dialogName] = {
        text = Localization.Text("Are you sure you want to clear all chats?\n\nThis will permanently delete all conversation history."),
        button1 = Localization.Text("Clear All"),
        button2 = Localization.Text("Cancel"),
        OnAccept = function()
          if options.onClearAllChats then
            options.onClearAllChats()
            options.refreshSelection({
              contacts = {},
              selectedContact = nil,
              conversation = nil,
              status = nil,
            }, true)
          end
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
      }
    end
    registerPopup()
    clearAllPopupSetLanguage = registerPopup

    clearAllChatsButton:SetScript("OnClick", function()
      _G.StaticPopup_Show(dialogName)
    end)
  end

  local tabsResult = SettingsTabs.Wire({
    optionsPanel = optionsPanel,
    optionsScrollView = optionsScrollView,
    settingsTabs = settingsTabs,
    settingsPanels = settingsPanels,
  }) or {}

  return {
    selectSettingsTab = tabsResult.selectTab,
    setLanguage = function()
      clearAllPopupSetLanguage()
      deleteAllPopupSetLanguage()
      if startConversationResult.setLanguage then
        startConversationResult.setLanguage()
      end
    end,
  }
end

ns.MessengerWindowWindowScriptsButtons = Buttons

return Buttons
