local FakeColorPicker = require("tests.helpers.fake_color_picker")
local ColorPicker = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.ColorPicker")
local PopupEscape = require("WhisperMessenger.UI.Shared.PopupEscape")

local START = "db1f1f"
local START_R, START_G, START_B = 0xdb / 255, 0x1f / 255, 0x1f / 255

-- Runs body(picker, open, kind) on a fresh picker of each kind. open(hex)
-- returns what Open returned plus the lists its two callbacks fill.
local function eachKind(body)
  for _, kind in ipairs({ "retail", "classic" }) do
    FakeColorPicker.With(kind, function(picker)
      local function open(hex)
        local colors, cancels = {}, {}
        local opened = ColorPicker.Open(hex, function(color)
          colors[#colors + 1] = color
        end, function()
          cancels[#cancels + 1] = true
        end)
        return opened, colors, cancels
      end
      local ok, err = pcall(body, picker, open, kind)
      ColorPicker.Close()
      assert(ok, kind .. ": " .. tostring(err))
    end)
  end
end

return function()
  -- test_opening_starts_on_the_color_and_reports_nothing
  eachKind(function(picker, open)
    local opened, colors = open(START)
    assert(opened == true and picker:IsShown(), "opened")
    assert(math.abs(picker.info.r - START_R) < 1e-9 and not picker.info.hasOpacity, "start color, no opacity")
    assert(#colors == 0 and ColorPicker.IsOpen(), "opening is not a pick")
  end)

  -- test_a_different_color_reported_while_opening_is_dropped
  eachKind(function(picker, open)
    -- Classic can open it again while it is still shown.
    open("00ff00")
    local setup = picker.SetupColorPickerAndShow
    function picker:SetupColorPickerAndShow(info)
      self.swatchFunc = info.swatchFunc
      self:drag(1, 1, 1)
      setup(self, info)
    end
    local _, colors = open(START)
    assert(#colors == 0, "the wheel's old color is not a pick")
    picker:drag(1, 1, 1)
    assert(table.concat(colors, ",") == "ffffff", "the same color dragged to later is")
  end)

  -- test_okay_without_a_change_reports_nothing (the picker hands back a rounded start color)
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    picker.rgb = { START_R + 0.0004, START_G, START_B }
    picker:okay()
    assert(#colors == 0 and #cancels == 0, "nothing was picked")
  end)

  -- test_an_upper_case_start_color_is_the_same_color
  eachKind(function(picker, open)
    local _, colors = open("DB1F1F")
    picker:okay()
    assert(#colors == 0, "nothing was picked")
  end)

  -- test_a_drag_reports_each_new_color_once
  eachKind(function(picker, open)
    local _, colors = open(START)
    picker:drag(1, 0, 0)
    picker:drag(1, 0, 0)
    picker:drag(0, 1, 0)
    picker:okay()
    assert(table.concat(colors, ",") == "ff0000,00ff00", "each color once, Okay adds nothing")
  end)

  -- test_a_color_event_on_the_hidden_picker_is_not_ours (another addon setting its color)
  for _, hide in ipairs({ "okay", "sweep" }) do
    eachKind(function(picker, open)
      local _, colors = open(START)
      picker:drag(1, 0, 0)
      picker[hide](picker)
      picker:drag(0, 0, 1)
      assert(table.concat(colors, ",") == "ff0000", hide .. ": got " .. table.concat(colors, ","))
    end)
  end

  -- test_cancel_in_another_addons_picker_is_not_ours (it set swatchFunc but left our cancelFunc)
  eachKind(function(picker, open)
    local _, _, cancels = open(START)
    picker:okay()
    picker.swatchFunc = function() end
    picker.shown = true
    picker:cancel()
    assert(#cancels == 0, "their Cancel does not undo our color")
  end)

  -- test_back_to_the_start_color_after_a_drag_is_a_pick
  eachKind(function(picker, open)
    local _, colors = open(START)
    picker:drag(1, 0, 0)
    picker:drag(START_R, START_G, START_B)
    assert(colors[2] == START, "the player went back by hand")
  end)

  -- test_cancel_reports_once_in_either_order
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    picker:drag(1, 0, 0)
    picker:cancel()
    assert(#cancels == 1 and not ColorPicker.IsOpen(), "cancelled")
    picker.info.cancelFunc()
    picker:drag(0, 1, 0)
    assert(#cancels == 1 and #colors == 1, "a Cancel ends the session")
  end)

  -- test_a_press_outside_cancels_on_retail_only
  eachKind(function(picker, open, kind)
    local _, _, cancels = open(START)
    picker:pressOutside()
    assert(#cancels == (kind == "retail" and 1 or 0), "Blizzard's rule per version")
  end)

  -- test_a_sweep_closes_it_without_a_cancel
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    picker:drag(1, 0, 0)
    picker:sweep()
    assert(not ColorPicker.IsOpen(), "hidden")
    assert(#colors == 1 and #cancels == 0, "the last color stays")
  end)

  -- test_close_ends_the_session
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    local info = picker.info
    ColorPicker.Close()
    assert(not picker:IsShown(), "hidden")
    picker.rgb = { 1, 0, 0 }
    info.swatchFunc()
    info.cancelFunc()
    assert(#colors == 0 and #cancels == 0, "late callbacks do nothing")
  end)

  -- test_a_callback_while_close_hides_the_picker_does_nothing
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    function picker:Hide()
      self.shown = false
      self.rgb = { 1, 0, 0 }
      self.swatchFunc()
      self.cancelFunc()
    end
    ColorPicker.Close()
    assert(#colors == 0 and #cancels == 0, "the session ended before the picker hid")
  end)

  -- test_opening_again_ends_the_first_session
  eachKind(function(picker, open)
    local _, firstColors, firstCancels = open(START)
    local first = picker.info
    local _, colors, cancels = open("0000ff")
    picker:drag(1, 0, 0)
    first.swatchFunc()
    first.cancelFunc()
    assert(#firstColors == 0 and #firstCancels == 0, "the first session is over")
    assert(table.concat(colors, ",") == "ff0000" and #cancels == 0, "only the second one reports")
    assert(ColorPicker.IsOpen(), "the first Cancel does not end the second session")
  end)

  -- test_a_picker_another_addon_took_over_is_left_alone
  eachKind(function(picker, open)
    local _, colors, cancels = open(START)
    picker:SetupColorPickerAndShow({ r = 0, g = 0, b = 0, swatchFunc = function() end })
    assert(not ColorPicker.IsOpen(), "not ours any more")
    picker:drag(1, 0, 0)
    ColorPicker.Close()
    assert(picker:IsShown(), "their picker stays open")
    assert(#colors == 0 and #cancels == 0, "their colors are not ours")
  end)

  -- test_escape_order_is_told_about_the_picker
  eachKind(function(picker, open)
    local reports = {}
    PopupEscape.SetEscapeFrameShownHandler(function(frame, isGameMenu)
      reports[#reports + 1] = { frame = frame, isGameMenu = isGameMenu, shown = frame:IsShown() }
    end, "test")
    local ok, err = pcall(open, START)
    PopupEscape.SetEscapeFrameShownHandler(nil, "test")
    assert(ok, err)
    assert(#reports == 1, "once per opening, got " .. #reports)
    assert(reports[1].frame == picker and reports[1].isGameMenu == true, "as a game menu")
    assert(reports[1].shown, "after it is shown")
  end)

  -- test_a_client_without_the_function_opens_nothing
  eachKind(function(picker, open)
    local clients = { false, {}, { GetColorRGB = picker.GetColorRGB }, { SetupColorPickerAndShow = picker.SetupColorPickerAndShow } }
    for index, client in ipairs(clients) do
      rawset(_G, "ColorPickerFrame", client or nil)
      assert(open(START) == false, "no usable picker, client " .. index)
      assert(ColorPicker.IsOpen() == false, "nothing is open, client " .. index)
      ColorPicker.Close()
    end
  end)
end
