local Rig = require("tests.helpers.twitch_suggest_rig")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")

local function opened(options)
  local t = Rig.Build(options)
  t.type("hi :wmsug")
  return t
end

local function withModifier(fn)
  local saved = rawget(_G, "IsModifierKeyDown")
  rawset(_G, "IsModifierKeyDown", function()
    return true
  end)
  local ok, err = pcall(fn)
  rawset(_G, "IsModifierKeyDown", saved)
  if not ok then
    error(err, 0)
  end
end

local function click(t, index)
  local row = t.suggest.rows[index]
  row.scripts.OnClick(row)
end

return function()
  -- test_down_moves_the_selection
  do
    local t = opened()
    t.key("DOWN")
    assert(t.suggest.selected() == 2, "Down selects the next suggestion")
  end

  -- test_up_from_the_first_wraps_to_the_last
  do
    local t = opened()
    t.key("UP")
    assert(t.suggest.selected() == #Rig.ORDER, "Up wraps to the last")
  end

  -- test_down_from_the_last_wraps_to_the_first
  do
    local t = opened()
    t.key("UP")
    t.key("DOWN")
    assert(t.suggest.selected() == 1, "Down wraps to the first")
  end

  -- test_arrow_taken_by_the_list_is_not_passed_on
  do
    local t = Rig.Bare()
    t.type("hi :wmsug")
    t.key("DOWN")
    assert(t.calls.OnKeyDown == 0, "older OnKeyDown not called")
  end

  -- test_arrow_puts_the_cursor_back_at_the_query_end
  do
    local t = opened()
    t.input:SetCursorPosition(0)
    t.key("DOWN")
    assert(t.input:GetCursorPosition() == 9, "cursor back at the query end")
  end

  -- test_modified_arrow_passes_on_and_keeps_the_list
  do
    local t = Rig.Bare()
    t.type("hi :wmsug")
    withModifier(function()
      t.key("DOWN")
    end)
    assert(t.calls.OnKeyDown == 1 and t.suggest.isOpen() and t.suggest.selected() == 1, "Shift/Ctrl/Alt arrows pass on")
  end

  -- test_after_setting_off_arrows_close_and_pass_on
  for _, key in ipairs({ "UP", "DOWN" }) do
    local t = Rig.Bare()
    t.type("hi :wmsug")
    Source.SetEnabled(false)
    t.key(key)
    assert(not t.suggest.isOpen() and t.calls.OnKeyDown == 1, key .. " closes and reaches the older handler")
  end

  -- test_closed_arrow_passes_on
  do
    local t = Rig.Bare()
    t.key("UP")
    assert(t.calls.OnKeyDown == 1, "closed list leaves arrows alone")
  end

  -- test_closed_up_still_recalls_sent_history
  do
    local t = Rig.Build({ entries = { "e1", "e2" } })
    t.key("UP")
    assert(t.input:GetText() == "e1", "Up on an empty box recalls the newest line")
  end

  -- test_tab_puts_the_selected_name_and_a_space
  do
    local t = opened()
    t.key("DOWN")
    t.tab()
    assert(t.input:GetText() == "hi wmSuggestB ", "Tab puts the selected name, got " .. tostring(t.input:GetText()))
  end

  -- test_tab_puts_the_cursor_after_the_space
  do
    local t = opened()
    t.tab()
    assert(t.input:GetCursorPosition() == #"hi WmSuggestA ", "cursor after the inserted space")
  end

  -- test_pick_before_a_later_query_stays_closed (the game's SetText re-runs OnTextChanged, cursor at the end)
  do
    local t = Rig.Build({ echo = true })
    t.type("hi :wmsug :wmsu", 9)
    t.tab()
    assert(t.input:GetText() == "hi WmSuggestA  :wmsu", "pick replaces the first query, got " .. tostring(t.input:GetText()))
    assert(t.input:GetCursorPosition() == #"hi WmSuggestA ", "cursor after the space, got " .. t.input:GetCursorPosition())
    assert(not t.suggest.isOpen(), "the pick's own text change opens nothing")
  end

  -- test_tab_closes_the_list
  do
    local t = opened()
    t.tab()
    assert(not t.suggest.isOpen() and not t.suggest.frame:IsShown(), "Tab closes")
  end

  -- test_open_tab_skips_the_older_handler
  do
    local t = Rig.Bare()
    t.type("hi :wmsug")
    t.tab()
    assert(t.calls.OnTabPressed == 0, "older Tab not called while open")
  end

  -- test_closed_tab_calls_the_older_handler
  do
    local t = Rig.Bare()
    t.tab()
    assert(t.calls.OnTabPressed == 1, "closed Tab passes on")
  end

  -- test_enter_picks_instead_of_sending
  do
    local t = opened()
    t.enter()
    assert(t.input:GetText() == "hi WmSuggestA " and #t.sent == 0, "Enter picks; nothing sent")
  end

  -- test_enter_closes_the_list
  do
    local t = opened()
    t.enter()
    assert(not t.suggest.isOpen(), "Enter closes")
  end

  -- test_closed_enter_sends
  do
    local t = Rig.Build()
    t.type("hello")
    t.enter()
    assert(#t.sent == 1, "closed list: Enter sends as today")
  end

  -- test_escape_closes_only_the_list
  do
    local t = opened()
    t.escape()
    assert(not t.suggest.isOpen() and t.escaped == 0 and t.input:GetText() == "hi :wmsug", "Esc closes the list only")
  end

  -- test_closed_escape_runs_the_old_escape
  do
    local t = Rig.Build()
    t.escape()
    assert(t.escaped == 1, "closed list: Esc as today")
  end

  -- test_row_click_puts_that_name
  do
    local t = opened()
    click(t, 3)
    assert(t.input:GetText() == "hi :wmsuggestc: ", "click puts the clicked name as registered")
  end

  -- test_row_click_keeps_focus
  do
    local t = opened()
    t.input:SetFocus()
    t.suggest.frame.mouseOver = true
    t.input:ClearFocus()
    click(t, 1)
    assert(t.input:HasFocus() and not t.suggest.isOpen(), "focus back in the box, list closed")
  end
end
