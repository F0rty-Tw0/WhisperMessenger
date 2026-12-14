local FakeUI = require("tests.helpers.fake_ui")
local SearchBox = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SearchBox")

-- A bound box with no C_Timer, so a typed query reaches onQuery at once.
local function build()
  rawset(_G, "C_Timer", nil)
  local factory = FakeUI.NewFactory()
  local t = { queries = {}, blanks = 0, clears = 0, hidden = 0 }
  t.input = factory.CreateFrame("EditBox", nil, nil)
  t.clearButton = factory.CreateFrame("Button", nil, nil)
  t.placeholder = t.input:CreateFontString(nil, "OVERLAY")
  t.placeholder:Show()
  t.box = SearchBox.New({
    input = t.input,
    clearButton = t.clearButton,
    placeholder = t.placeholder,
    hideWindow = function()
      t.hidden = t.hidden + 1
    end,
    onQuery = function(text)
      t.queries[#t.queries + 1] = text
    end,
    onBlank = function()
      t.blanks = t.blanks + 1
    end,
    onClear = function()
      t.clears = t.clears + 1
    end,
  })
  t.box.bind()

  return t
end

-- The fake SetText fires no OnTextChanged, so fire it here.
local function typeText(t, text)
  t.input:SetText(text)
  t.input.scripts.OnTextChanged(t.input)
end

local function test_placeholder_and_clear_button_follow_the_text()
  local t = build()
  assert(t.placeholder:IsShown() and not t.clearButton:IsShown())
  typeText(t, "opa")
  assert(not t.placeholder:IsShown() and t.clearButton:IsShown())
  typeText(t, "")
  assert(t.placeholder:IsShown() and not t.clearButton:IsShown())
end

local function test_typing_a_query_hands_on_the_box_text()
  local t = build()
  typeText(t, "opacity")
  assert(#t.queries == 1 and t.queries[1] == "opacity")
end

local function test_typing_the_box_blank_calls_on_blank_without_a_query()
  local t = build()
  typeText(t, "   ")
  assert(t.blanks == 1 and #t.queries == 0)
end

local function test_clear_button_calls_on_clear()
  local t = build()
  t.clearButton.scripts.OnClick(t.clearButton)
  assert(t.clears == 1)
end

local function test_escape_with_text_calls_on_clear_and_keeps_the_window()
  local t = build()
  typeText(t, "opa")
  t.input.scripts.OnEscapePressed(t.input)
  assert(t.clears == 1 and t.hidden == 0)
end

local function test_escape_on_an_empty_box_clears_focus_and_hides_the_window()
  local t = build()
  t.input:SetFocus()
  t.input.scripts.OnEscapePressed(t.input)
  assert(t.input:HasFocus() == false and t.hidden == 1 and t.clears == 0)
end

local function test_clear_empties_the_box_and_resyncs()
  local t = build()
  typeText(t, "opa")
  t.box.clear()
  assert(t.input:GetText() == "")
  assert(t.placeholder:IsShown() and not t.clearButton:IsShown())
end

return function()
  local previousTimer = rawget(_G, "C_Timer")
  test_placeholder_and_clear_button_follow_the_text()
  test_typing_a_query_hands_on_the_box_text()
  test_typing_the_box_blank_calls_on_blank_without_a_query()
  test_clear_button_calls_on_clear()
  test_escape_with_text_calls_on_clear_and_keeps_the_window()
  test_escape_on_an_empty_box_clears_focus_and_hides_the_window()
  test_clear_empties_the_box_and_resyncs()
  rawset(_G, "C_Timer", previousTimer)
end
