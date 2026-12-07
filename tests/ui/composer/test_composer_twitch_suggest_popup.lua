local Rig = require("tests.helpers.twitch_suggest_rig")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local FakeTwitch = require("tests.helpers.fake_twitch_emotes")
local TextLimits = require("WhisperMessenger.Util.TextLimits")

local function sameList(actual, expected)
  if #actual ~= #expected then
    return false
  end
  for i = 1, #expected do
    if actual[i] ~= expected[i] then
      return false
    end
  end
  return true
end

return function()
  -- test_query_opens_the_list_with_the_first_selected
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    assert(t.suggest.isOpen() and t.suggest.frame:IsShown(), "query opens the list")
    assert(sameList(t.suggest.list(), Rig.ORDER) and t.suggest.selected() == 1, "spec order, first selected")
  end

  -- test_new_query_updates_the_list_and_selects_first
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.key("DOWN")
    t.type("hi :wmsuggestb")
    assert(sameList(t.suggest.list(), { "wmSuggestB" }) and t.suggest.selected() == 1, "list updated, first selected")
  end

  -- test_narrowed_list_hides_the_unused_rows
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.type("hi :wmsuggestb")
    assert(t.suggest.rows[1]:IsShown() and not t.suggest.rows[2]:IsShown(), "only one row shown")
  end

  -- test_list_height_follows_the_number_of_names
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    local three = t.suggest.frame:GetHeight()
    t.type("hi :wmsuggestb")
    assert(t.suggest.frame:GetHeight() < three, "one name: shorter panel than three")
  end

  -- test_down_moves_the_highlight
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.key("DOWN")
    local rows = t.suggest.rows
    assert(rows[2].highlight:IsShown() and not rows[1].highlight:IsShown(), "highlight on row 2 only")
  end

  -- test_close_stops_the_poll
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.escape()
    assert(t.suggest.frame.scripts.OnUpdate == nil, "no OnUpdate after close")
  end

  -- test_text_without_query_closes
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.type("hi ")
    assert(not t.suggest.isOpen() and not t.suggest.frame:IsShown(), "no query closes")
  end

  -- test_query_without_matches_closes
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.type("hi :wmsugzz")
    assert(not t.suggest.isOpen(), "0 matches closes")
  end

  -- test_list_holds_at_most_eight
  do
    local t = Rig.Build()
    for i = 1, 7 do
      Rig.AddEmote("wmSuggestExtra" .. i, "wmsx" .. i)
    end
    Source.Invalidate()
    t.type(":wmsug")
    assert(#t.suggest.list() == 8, "8 of 10 matches listed")
  end

  -- test_row_shows_the_emote_icon_then_the_name
  do
    local t = Rig.Build()
    t.type(":wmsug")
    local label = t.suggest.rows[1].label:GetText()
    assert(string.find(label, "wmsa.tga:", 1, true) ~= nil, "row 1 carries the emote texture")
    assert(string.sub(label, -#"WmSuggestA") == "WmSuggestA", "row 1 ends with the name")
  end

  -- test_focus_lost_closes
  do
    local t = Rig.Build()
    t.input:SetFocus()
    t.type(":wmsug")
    t.input:ClearFocus()
    assert(not t.suggest.isOpen(), "focus lost closes")
  end

  -- test_focus_lost_over_the_list_keeps_it
  do
    local t = Rig.Build()
    t.input:SetFocus()
    t.type(":wmsug")
    t.suggest.frame.mouseOver = true
    t.input:ClearFocus()
    assert(t.suggest.isOpen(), "a click on the list keeps it open")
  end

  -- test_mouse_leaving_the_list_after_focus_lost_closes (no row click landed)
  do
    local t = Rig.Build()
    t.type(":wmsug")
    t.suggest.frame.mouseOver = true
    t.input:ClearFocus()
    t.suggest.frame.mouseOver = false
    t.suggest.frame.scripts.OnUpdate(t.suggest.frame, 0.02)
    assert(not t.suggest.isOpen() and not t.suggest.frame:IsShown(), "no focus, mouse gone: closed")
  end

  -- test_hidden_window_closes
  do
    local t = Rig.Build()
    t.type(":wmsug")
    t.composer.frame:Hide()
    assert(not t.suggest.isOpen() and not t.suggest.frame:IsShown(), "window hidden closes")
  end

  -- test_setting_off_closes_the_open_list (Review Focus 3)
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    Source.SetEnabled(false)
    t.suggest.frame.scripts.OnUpdate(t.suggest.frame, 0.02)
    assert(not t.suggest.isOpen() and not t.suggest.frame:IsShown(), "setting off closes")
  end

  -- test_after_setting_off_enter_sends_again (Review Focus 3)
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    Source.SetEnabled(false)
    t.enter()
    assert(#t.sent == 1 and t.input:GetText() ~= "hi WmSuggestA ", "next key behaves like today")
    assert(not t.suggest.isOpen(), "the key closes the list")
  end

  -- test_setting_off_never_opens
  do
    local t = Rig.Build()
    Source.SetEnabled(false)
    t.type(":wmsug")
    assert(not t.suggest.isOpen(), "setting off: no autocomplete")
  end

  -- test_without_twitch_emotes_nothing_opens
  do
    local t = Rig.Build()
    FakeTwitch.Uninstall()
    Source.Invalidate()
    local ok, err = pcall(function()
      t.type(":wmsug")
      t.tab()
    end)
    assert(ok, "no error without TwitchEmotes: " .. tostring(err))
    assert(not t.suggest.isOpen() and t.input:GetText() == ":wmsug", "nothing opens or changes")
  end

  -- test_pick_over_the_byte_cap_changes_nothing (Review Focus 5)
  do
    local t = Rig.Build({ channel = "PARTY" })
    local text = string.rep("x", TextLimits.MESSAGE_MAX_BYTES - 7) .. " :wmsug"
    t.type(text)
    t.tab()
    assert(t.input:GetText() == text, "over the cap: text unchanged")
    assert(not t.suggest.isOpen(), "over the cap: list closed")
  end

  -- test_pick_up_to_the_byte_cap_fits
  do
    local t = Rig.Build({ channel = "PARTY" })
    local head = string.rep("x", TextLimits.MESSAGE_MAX_BYTES - 12)
    t.type(head .. " :wmsug")
    t.tab()
    assert(t.input:GetText() == head .. " WmSuggestA ", "exactly at the cap fits")
  end

  -- test_pick_replaces_the_query_seen_at_the_last_change
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.input:SetCursorPosition(0)
    t.tab()
    assert(t.input:GetText() == "hi WmSuggestA ", "range recorded at the text change")
  end

  -- test_pick_keeps_text_after_the_cursor
  do
    local t = Rig.Build()
    t.type("hi :wmsug there", 9)
    t.tab()
    assert(t.input:GetText() == "hi WmSuggestA  there", "only :query replaced")
    assert(t.input:GetCursorPosition() == #"hi WmSuggestA ", "cursor after the inserted space")
  end

  -- test_pick_saves_the_draft
  do
    local t = Rig.Build()
    t.type("hi :wmsug")
    t.tab()
    assert(t.saved[#t.saved] == "hi WmSuggestA ", "the picked text is the draft")
  end

  -- test_recalled_line_does_not_open_the_list
  do
    local t = Rig.Build({ entries = { "hi :wmsug", "e2" }, echo = true })
    t.key("UP")
    assert(not t.suggest.isOpen(), "a recalled line opens nothing")
    t.key("UP")
    assert(t.input:GetText() == "e2", "Up keeps stepping through history")
  end

  -- test_loaded_draft_without_focus_opens_nothing
  do
    local t = Rig.Build({ echo = true })
    t.composer.loadDraft("hi :wmsug")
    assert(t.input:GetText() == "hi :wmsug" and not t.suggest.isOpen(), "a loaded draft opens nothing")
  end

  -- test_reopened_window_lists_new_emotes
  do
    local t = Rig.Build()
    t.type(":wmsug")
    Rig.AddEmote("wmSuggestD", "wmsd")
    t.composer.frame:Hide()
    t.composer.frame:Show()
    t.type(":wmsuggestd")
    assert(sameList(t.suggest.list(), { "wmSuggestD" }), "names rebuilt when the window opens")
  end
end
