-- "Delete all" asks first: the popup names the open tab and how many chats
-- go. Accepting deletes the open tab's unpinned chats as they are then.
local ContactsList = require("WhisperMessenger.UI.ContactsList")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")
local FakeUI = require("tests.helpers.fake_ui")
local Localization = require("WhisperMessenger.Locale.Localization")
local RuntimeFactory = require("WhisperMessenger.Core.Bootstrap.RuntimeFactory")
local Store = require("WhisperMessenger.Model.ConversationStore")
local WindowCallbacks = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.WindowCallbacks")

local DIALOG = "WHISPER_MESSENGER_DELETE_TAB_CHATS"
local DIALOG_KEY = "Delete every chat on the %s tab (%d in total)?\n\nPinned chats are kept."
-- Unpinning expires against the real clock, so the fixture uses it too.
local NOW = os.time()
local ARTHAS = "me::WOW::arthas"
local JAINA = "me::WOW::jaina"
local THRALL = "me::WOW::thrall"
local VARIAN = "me::WOW::varian"
local PARTY = "me::PARTY::party"

local function chat(key, pinned)
  return { conversationKey = key, displayName = key, channel = "WOW", lastActivityAt = NOW, unreadCount = 0, messages = {}, pinned = pinned }
end

-- Two unpinned whispers and a pinned one (Thrall).
local function whispers(extraKey)
  local conversations = { [ARTHAS] = chat(ARTHAS), [JAINA] = chat(JAINA), [THRALL] = chat(THRALL, true) }
  if extraKey then
    conversations[extraKey] = chat(extraKey)
  end
  return ContactsList.BuildItems(conversations)
end

local function keysOf(items)
  local keys = {}
  for index, item in ipairs(items) do
    keys[index] = item.conversationKey
  end
  table.sort(keys)
  return table.concat(keys, ",")
end

-- The whispers plus one unpinned party chat (Groups tab).
local function whispersAndGroup()
  local items = whispers()
  items[#items + 1] = { conversationKey = PARTY, displayName = PARTY, channel = "PARTY", lastActivityAt = NOW, unreadCount = 0 }
  return items
end

-- Records StaticPopup_Show calls while run(shown) runs.
local function withPopupSpy(run)
  local shown = {}
  local saved = rawget(_G, "StaticPopup_Show")
  rawset(_G, "StaticPopup_Show", function(name, text1, text2, data)
    shown.name, shown.text1, shown.text2, shown.data = name, text1, text2, data
  end)
  local ok, err = pcall(run, shown)
  rawset(_G, "StaticPopup_Show", saved)
  assert(ok, tostring(err))
end

local function click(window)
  local button = window.deleteAllButton
  button:GetScript("OnClick")(button)
end

-- StaticPopup calls OnAccept(dialog, data) with the data given to Show.
local function accept(shown)
  _G.StaticPopupDialogs[DIALOG].OnAccept({}, shown and shown.data)
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_click_asks_with_the_tab_label_and_the_count_ignoring_search
  do
    local received = nil
    local window = MessengerWindow.Create(FakeUI.NewFactory(), {
      contacts = whispers(),
      onDeleteChats = function(items)
        received = items
      end,
    })
    local search = window.contactsSearchInput
    search:SetText("arthas")
    search:GetScript("OnTextChanged")(search)
    -- The search pass is debounced; a refresh applies the query right away.
    window.refreshContacts(whispers())
    local listed = 0
    for _, row in ipairs(window.contacts.rows) do
      if row:IsShown() then
        listed = listed + 1
      end
    end
    assert(listed == 1, "the search narrows the list to Arthas, got " .. listed)
    withPopupSpy(function(shown)
      click(window)
      assert(shown.name == DIALOG, "click opens the delete dialog, got " .. tostring(shown.name))
      assert(shown.text1 == "Whispers", "dialog names the open tab, got " .. tostring(shown.text1))
      assert(shown.text2 == 2, "dialog counts the unpinned chats, search ignored, got " .. tostring(shown.text2))
    end)
    assert(received == nil, "nothing is deleted before the player accepts")
  end

  -- test_accept_deletes_the_chats_on_the_tab_at_accept_time
  do
    local received = nil
    local window = MessengerWindow.Create(FakeUI.NewFactory(), {
      contacts = whispers(),
      onDeleteChats = function(items)
        received = items
      end,
    })
    local popup
    withPopupSpy(function(shown)
      click(window)
      popup = shown
    end)
    window.refreshContacts(whispers(VARIAN))
    accept(popup)
    assert(received ~= nil, "accept hands the chats to onDeleteChats")
    assert(keysOf(received) == table.concat({ ARTHAS, JAINA, VARIAN }, ","), "unpinned chats as of accept time, got " .. keysOf(received))
  end

  -- test_accept_deletes_the_tab_the_popup_named_after_a_tab_switch
  do
    local received = nil
    local window = MessengerWindow.Create(FakeUI.NewFactory(), {
      contacts = whispersAndGroup(),
      onDeleteChats = function(items)
        received = items
      end,
    })
    local popup
    withPopupSpy(function(shown)
      click(window)
      popup = shown
    end)
    window.setTabMode("groups")
    accept(popup)
    assert(received ~= nil, "accept hands the chats to onDeleteChats")
    assert(keysOf(received) == table.concat({ ARTHAS, JAINA }, ","), "the tab the popup named, not Groups, got " .. keysOf(received))
  end

  -- test_click_on_groups_names_the_groups_tab
  do
    local window = MessengerWindow.Create(FakeUI.NewFactory(), { contacts = whispersAndGroup() })
    window.setTabMode("groups")
    withPopupSpy(function(shown)
      click(window)
      assert(shown.text1 == "Groups", "dialog names the Groups tab, got " .. tostring(shown.text1))
      assert(shown.text2 == 1, "dialog counts the one group chat, got " .. tostring(shown.text2))
    end)
  end

  -- test_language_switch_rewords_the_dialog
  do
    local window = MessengerWindow.Create(FakeUI.NewFactory(), { contacts = whispers() })
    Localization.Configure({ language = "ruRU" })
    window.refreshLanguage()
    local text = _G.StaticPopupDialogs[DIALOG].text
    Localization.Configure({ language = "enUS" })
    window.refreshLanguage()
    assert(text == Localization.Text(DIALOG_KEY, "ruRU"), "dialog text follows the language, got " .. tostring(text))
    assert(_G.StaticPopupDialogs[DIALOG].text == DIALOG_KEY, "switching back restores English")
  end

  -- test_accept_with_the_real_callbacks_keeps_the_pinned_chat
  do
    local accountState = { settings = {}, conversations = { [ARTHAS] = chat(ARTHAS), [JAINA] = chat(JAINA), [THRALL] = chat(THRALL) } }
    local characterState = {}
    local runtime = RuntimeFactory.CreateRuntimeState(accountState, characterState, "me", {
      now = function()
        return NOW
      end,
    })
    Store.Pin(runtime.store, THRALL)
    local refreshes = 0
    local callbacks = WindowCallbacks.Create({
      runtime = runtime,
      accountState = accountState,
      characterState = characterState,
      refreshWindow = function()
        refreshes = refreshes + 1
      end,
    })
    local window = MessengerWindow.Create(FakeUI.NewFactory(), {
      contacts = ContactsList.BuildItems(runtime.store.conversations),
      onDeleteChats = callbacks.onDeleteChats,
    })
    local popup
    withPopupSpy(function(shown)
      click(window)
      popup = shown
    end)
    accept(popup)
    local conversations = runtime.store.conversations
    assert(conversations[THRALL] ~= nil, "pinned chat stays")
    assert(conversations[ARTHAS] == nil and conversations[JAINA] == nil, "unpinned chats are deleted")
    assert(refreshes == 1, "one window refresh for the whole batch, got " .. refreshes)
  end
end
