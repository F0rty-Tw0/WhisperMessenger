local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Buttons = ns.MessengerWindowChromeBuilderButtons or require("WhisperMessenger.UI.MessengerWindow.ChromeBuilder.Buttons")
local ContactsTabFilter = ns.ContactsTabFilter or require("WhisperMessenger.UI.ContactsList.ContactsTabFilter")

local DeleteAllButton = {}

-- Chats "Delete all" removes: the current tab's items, ignoring the search
-- box, minus pinned chats.
function DeleteAllButton.DeletableChats(allContacts, tabMode, showGroupChats)
  local result = {}
  for _, item in ipairs(ContactsTabFilter.Apply(allContacts, tabMode, showGroupChats)) do
    if item.pinned ~= true then
      result[#result + 1] = item
    end
  end
  return result
end

-- Creates the "Delete all" title-bar button (trash icon). Size and anchor
-- come from TitleBarLayout. Starts hidden; the window shows it (setShown)
-- while the current tab has a deletable chat. The click is wired by the
-- window scripts.
function DeleteAllButton.Create(factory, frame, theme)
  local deleteAll = Buttons.CreatePlainIcon(factory, frame, theme, "title_delete_all_icon", "Delete all")
  local button = deleteAll.button
  button:Hide()

  return {
    button = button,
    setShown = function(shown)
      button:SetShown(shown == true)
    end,
    applyTheme = deleteAll.applyTheme,
  }
end

ns.MessengerWindowChromeBuilderDeleteAllButton = DeleteAllButton

return DeleteAllButton
