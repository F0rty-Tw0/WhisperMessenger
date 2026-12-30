local FakeUI = require("tests.helpers.fake_ui")
local ScrollView = require("WhisperMessenger.UI.ScrollView")
local ContactsRuntime = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactsRuntime")

-- The open tab is saved per character, but group chats are turned off for the
-- whole account: a saved Groups tab may be gone when the window is built.

local function tabOnOpen(settingsConfig)
  local factory = FakeUI.NewFactory()
  local window = factory.CreateFrame("Frame", nil, nil)
  local pane = factory.CreateFrame("Frame", nil, window)
  pane:SetSize(200, 400)
  local runtime = ContactsRuntime.Create(factory, {
    contactsPane = pane,
    contactsView = ScrollView.Create(factory, pane, { width = 200, height = 400 }),
    settingsConfig = settingsConfig,
    initialTabMode = "groups",
  })
  return runtime.getTabMode()
end

local function test_saved_groups_mode_falls_back_when_group_chats_are_off()
  local mode = tabOnOpen({ showGroupChats = false })
  assert(mode == "whispers", "a saved Groups tab opens on Whispers with group chats off, got " .. mode)
end

local function test_saved_groups_mode_opens_while_group_chats_are_on()
  local mode = tabOnOpen({})
  assert(mode == "groups", "the saved Groups tab opens, got " .. mode)
end

return function()
  test_saved_groups_mode_opens_while_group_chats_are_on()
  test_saved_groups_mode_falls_back_when_group_chats_are_off()
end
