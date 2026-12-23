local FakeUI = require("tests.helpers.fake_ui")
local NewFeatureRig = require("tests.helpers.new_feature_rig")
local AppearanceSettings = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings")
local BehaviorSettings = require("WhisperMessenger.UI.MessengerWindow.BehaviorSettings")
local ChatsSettings = require("WhisperMessenger.UI.MessengerWindow.ChatsSettings")
local FiltersSettings = require("WhisperMessenger.UI.MessengerWindow.FiltersSettings")
local GeneralSettings = require("WhisperMessenger.UI.MessengerWindow.GeneralSettings")
local Hud = require("WhisperMessenger.UI.Theme.Hud")
local IconSettings = require("WhisperMessenger.UI.MessengerWindow.IconSettings")
local NativeControls = require("WhisperMessenger.UI.Helpers.NativeControls")
local NewFeatureLabels = require("WhisperMessenger.UI.Shared.NewFeatureLabels")
local NotificationSettings = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings")
local PatchNotesSettings = require("WhisperMessenger.UI.MessengerWindow.PatchNotesSettings")
local SettingsControls = require("WhisperMessenger.UI.Shared.SettingsControls")
local SettingsPanels = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsPanels")
local Theme = require("WhisperMessenger.UI.Theme")
local ToggleSwitch = require("WhisperMessenger.UI.Helpers.ToggleSwitch")
local Tracker = require("WhisperMessenger.Model.NewFeatureTracker")
local UIHelpers = require("WhisperMessenger.UI.Helpers")
local UnreadCountTable = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings.UnreadCountTable")
local WhispersSettings = require("WhisperMessenger.UI.MessengerWindow.WhispersSettings")

-- The one labelled name of each page, by page number; the other pages have none.
local LABELLED_NAMES = {
  [2] = "Unread Badge Colors",
  [3] = "Lock window position",
  [5] = "Nearby",
  [7] = "Unread counts",
}

local function buildPages()
  Tracker.Configure({}, false)
  NewFeatureLabels.Reset()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", nil, nil)
  parent:SetSize(500, 600)
  return SettingsPanels.Create(factory, {
    parent = parent,
    generalCreate = GeneralSettings.Create,
    appearanceCreate = AppearanceSettings.Create,
    behaviorCreate = BehaviorSettings.Create,
    whispersCreate = WhispersSettings.Create,
    chatsCreate = ChatsSettings.Create,
    filtersCreate = FiltersSettings.Create,
    notificationCreate = NotificationSettings.Create,
    iconCreate = IconSettings.Create,
    patchNotesCreate = PatchNotesSettings.Create,
  })
end

local function newToggle(width)
  local factory = FakeUI.NewFactory()
  return UIHelpers.createToggleRow(factory, factory.CreateFrame("Frame", nil, nil), "Name", false, {}, { width = width })
end

local function assertRoom(control, expected, context)
  local room = control.labelRoom()
  assert(room == expected, context .. ": expected " .. expected .. ", got " .. room)
end

return function()
  NewFeatureRig.UseFirstFeatures()
  Hud.Configure("off")

  -- test_each_new_row_gets_one_label_and_no_other_row_does
  do
    local pages = buildPages()
    for index = 1, SettingsPanels.PATCH_NOTES_INDEX do
      local labels = NewFeatureRig.LabelsBelow(pages.getPanel(index))
      local name = LABELLED_NAMES[index]
      assert(#labels == (name and 1 or 0), "page " .. index .. ": got " .. #labels .. " labels")
      if name then
        local anchoredTo = NewFeatureRig.Anchor(labels[1])
        assert(anchoredTo:GetText() == name, "page " .. index .. ": label at " .. tostring(anchoredTo:GetText()))
        assert(not labels[1]:IsShown(), "page " .. index .. ": hidden until the page opens")
      end
    end
  end

  -- test_a_toggles_name_has_the_row_up_to_the_switch
  do
    local toggle = newToggle(300)
    assertRoom(toggle, 300 - ToggleSwitch.TRACK_WIDTH - 8, "modern toggle")
    toggle.setWidth(400)
    assertRoom(toggle, 400 - ToggleSwitch.TRACK_WIDTH - 8, "after setWidth")
    Hud.Configure("classic")
    assertRoom(newToggle(300), 300 - NativeControls.CHECK_SIZE - 8, "native checkbox")
    Hud.Configure("off")
  end

  -- test_a_sliders_name_has_the_row_up_to_the_value
  do
    local factory = FakeUI.NewFactory()
    local slider = SettingsControls.CreateSliderRow(factory, factory.CreateFrame("Frame", nil, nil), {
      label = "Size",
      min = 1,
      max = 100,
      step = 1,
      initial = 50,
    })
    assertRoom(slider, Theme.LAYOUT.SETTINGS_CONTROL_WIDTH - 14 - 6, "value 50")
    slider.slider:SetValue(100)
    assertRoom(slider, Theme.LAYOUT.SETTINGS_CONTROL_WIDTH - 21 - 6, "value 100")
    slider.setWidth(400)
    assertRoom(slider, 400 - 21 - 6, "after setWidth")
  end

  -- test_the_unread_tables_name_has_the_row_up_to_the_first_column
  do
    local factory = FakeUI.NewFactory()
    local unreadTable = UnreadCountTable.Create(factory, factory.CreateFrame("Frame", nil, nil), {
      rowKeys = { "whispers" },
      choiceKeys = { "hidden", "list" },
      texts = { title = "Unread counts", columns = { "No", "Yes" }, rows = { { label = "Whispers", tooltips = { "a", "b" } } } },
      selected = { whispers = "list" },
      width = 350,
      onChange = function() end,
    })
    assert(unreadTable.label:GetText() == "Unread counts", "the header names the table")
    -- Two columns of a fifth each; the name starts 8 px in and stops 4 px short.
    assertRoom(unreadTable, 350 - 2 * 70 - 12, "width 350")
    unreadTable.setWidth(500)
    assertRoom(unreadTable, 500 - 2 * 100 - 12, "after setWidth")
  end

  -- test_a_page_relayout_places_the_label_again
  do
    Tracker.Configure({}, false)
    NewFeatureLabels.Reset()
    local panel = SettingsControls.NewPanelRegistry()
    local toggle = panel:bind(newToggle(350), { type = "toggle", key = "lockWindowPosition", default = false })
    local label = NewFeatureRig.LabelsBelow(toggle.row)[1]
    assert(label, "a row bound by its setting key gets its label")
    local _, _, before = NewFeatureRig.Anchor(label)
    toggle.label:SetText("A longer name")
    panel:refreshLayout(350)
    local _, _, after = NewFeatureRig.Anchor(label)
    assert(after > before, "the label moves right with the longer name")
  end
end
