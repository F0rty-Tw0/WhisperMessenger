local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local Theme = require("WhisperMessenger.UI.Theme")
local Fonts = require("WhisperMessenger.UI.Theme.Fonts")
local PickerPopup = require("WhisperMessenger.UI.Shared.PickerPopup")
local DropdownOptionRow = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownOptionRow")
local DropdownSelector = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")

local EXPRESSWAY = "Interface\\AddOns\\SharedMedia\\Expressway.ttf"
local MORPHEUS = "Fonts\\MORPHEUS.TTF"
local WHITE = { 1, 1, 1, 1 }
local PALETTE = { bg = WHITE, bgActive = WHITE, bgHover = WHITE, text = WHITE, textActive = WHITE, textHover = WHITE }
local FONTS = {
  { key = "default", label = "Default" },
  { key = "Expressway", label = "Expressway", fontPath = EXPRESSWAY },
}

local function recorder()
  local calls = {}
  return calls, function(key)
    calls[#calls + 1] = key == nil and "nil" or key
  end
end

local function newRow(native, onHover)
  local factory = FakeUI.NewFactory()
  local content = factory.CreateFrame("Frame", nil, nil)
  return DropdownOptionRow.Create(factory, content, PALETTE, function()
    return nil
  end, function() end, native, onHover)
end

-- Own dropdown reporting hover; returns handle, parent, menu, hover calls.
local function newSelector()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local calls, onHover = recorder()
  local handle = DropdownSelector.Create(factory, parent, {
    labelText = "Font Family",
    optionsList = FONTS,
    fallbackKey = "default",
    initial = "default",
    onHover = onHover,
  })
  return handle, parent, FindUI.dropdownMenu(handle.row), calls
end

local function hoverSecondRow(handle)
  FindUI.click(handle.button)
  local row = FindUI.dropdownOptions(handle.row)[2]
  row:GetScript("OnEnter")(row)
  return row
end

return function()
  Fonts.Initialize("default") -- creates the WM_ font objects rows read their size from
  local systemPath, systemSize, systemFlags = _G[Theme.FONTS.system_text]:GetFont()

  -- test_fill_lists_the_row_with_its_key_header_and_label
  do
    local row = newRow()
    row._hovered = true
    DropdownOptionRow.Fill(row, { key = "a", label = "Alpha" })
    assert(row._key == "a" and row._listed == true and row._header == false and row._hovered == false, "row state")
    assert(row.label.text == "Alpha", "label text")
  end

  -- test_fill_draws_the_label_in_the_option_font_at_the_row_size
  do
    local row = newRow()
    DropdownOptionRow.Fill(row, FONTS[2])
    local path, size, flags = row.label:GetFont()
    assert(path == EXPRESSWAY and size == systemSize and flags == systemFlags, "own row in its face, got " .. tostring(path))
  end

  -- test_native_row_takes_its_size_from_the_menu_font
  do
    local row = newRow(true)
    DropdownOptionRow.Fill(row, FONTS[2])
    local path, size = row.label:GetFont()
    assert(path == EXPRESSWAY and size == select(2, _G[PickerPopup.MENU_FONT]:GetFont()), "native row size")
  end

  -- test_reused_row_without_a_font_path_returns_to_its_font_object
  do
    local row = newRow()
    DropdownOptionRow.Fill(row, FONTS[2])
    DropdownOptionRow.Fill(row, FONTS[1])
    assert(row.label:GetFont() == systemPath, "pooled Default row drops the face")
    assert(row.label:GetFontObject() == _G[Theme.FONTS.system_text], "back on the row font object")
  end

  -- test_a_font_the_game_cannot_load_keeps_the_row_font
  do
    local row = newRow()
    DropdownOptionRow.Fill(row, FONTS[2])
    row.label.SetFont = function()
      return false
    end
    DropdownOptionRow.Fill(row, { key = "Broken", label = "Broken", fontPath = MORPHEUS })
    assert(row.label:GetFont() == systemPath, "failed SetFont falls back to the row font")
  end

  -- test_rows_report_their_key_on_enter_and_nil_on_leave
  do
    local calls, onHover = recorder()
    local row = newRow(false, onHover)
    DropdownOptionRow.Fill(row, FONTS[2])
    row:GetScript("OnEnter")(row)
    row:GetScript("OnLeave")(row)
    assert(table.concat(calls, ",") == "Expressway,nil", "got " .. table.concat(calls, ","))
  end

  -- test_header_rows_do_not_report_hover
  do
    local calls, onHover = recorder()
    local row = newRow(false, onHover)
    DropdownOptionRow.Fill(row, { header = true, label = "SharedMedia" })
    row:GetScript("OnEnter")(row)
    row:GetScript("OnLeave")(row)
    assert(#calls == 0, "headers stay silent")
  end

  -- test_selector_rows_draw_their_font
  do
    local handle = newSelector()
    FindUI.click(handle.button)
    local rows = FindUI.dropdownOptions(handle.row)
    assert(rows[2].label:GetFont() == EXPRESSWAY and rows[1].label:GetFont() == systemPath, "faces in the list")
  end

  -- test_closing_the_menu_on_a_hovered_row_clears_the_hover (ESC / click outside)
  do
    local handle, _, menu, calls = newSelector()
    hoverSecondRow(handle)
    menu:Hide()
    assert(calls[#calls - 1] == "Expressway" and calls[#calls] == "nil", "got " .. table.concat(calls, ","))
  end

  -- test_hiding_the_page_clears_the_hover_without_a_menu_on_hide
  do
    local handle, parent, menu, calls = newSelector()
    hoverSecondRow(handle)
    menu.Hide = function(self) -- the game fires no OnHide for an already invisible menu
      self.shown = false
    end
    parent:Hide()
    assert(calls[#calls] == "nil", "page hide clears the hover, got " .. table.concat(calls, ","))
  end
end
