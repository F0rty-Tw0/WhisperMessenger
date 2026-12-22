local UnreadSummary = require("WhisperMessenger.UI.Shared.UnreadSummary")
local Localization = require("WhisperMessenger.Locale.Localization")

return function()
  -- test_whispers_only_text_is_the_plain_unread_count
  do
    assert(UnreadSummary.Format(2, 0, 0) == "2 unread", "got " .. tostring(UnreadSummary.Format(2, 0, 0)))
    assert(UnreadSummary.Format(2) == "2 unread", "group and panel counts are optional")
  end

  -- test_whispers_and_panel_items_are_split
  do
    local text = UnreadSummary.Format(2, 0, 1)
    assert(text == "2 unread, 1 in addon pages", "got " .. tostring(text))
  end

  -- test_panel_items_alone_leave_out_the_unread_part
  do
    local text = UnreadSummary.Format(0, 0, 1)
    assert(text == "1 in addon pages", "got " .. tostring(text))
  end

  -- test_group_chats_sit_between_whispers_and_panel_items
  do
    local text = UnreadSummary.Format(2, 3, 1)
    assert(text == "2 unread, 3 in group chats, 1 in addon pages", "all three, in this order; got " .. tostring(text))
    text = UnreadSummary.Format(0, 3, 0)
    assert(text == "3 in group chats", "zero parts are left out; got " .. tostring(text))
  end

  -- test_nothing_to_report_is_an_empty_string
  do
    assert(UnreadSummary.Format(0, 0, 0) == "", "nothing waiting")
    assert(UnreadSummary.Format(nil, nil, nil) == "", "nil counts are zero")
  end

  -- test_split_derives_panel_items_from_the_total_and_its_parts
  do
    local whispers, groups, panel = UnreadSummary.Split(3, 1)
    assert(whispers == 1 and groups == 0 and panel == 2, "3 total, 1 whisper -> 1 + 0 + 2; got panel " .. tostring(panel))
    whispers, groups, panel = UnreadSummary.Split(6, 2, 3)
    assert(whispers == 2 and groups == 3 and panel == 1, "the rest is addon pages; got panel " .. tostring(panel))
    whispers, groups, panel = UnreadSummary.Split(2)
    assert(whispers == 2 and groups == 0 and panel == 0, "no parts given: all whispers")
    _, _, panel = UnreadSummary.Split(0, 2, 3)
    assert(panel == 0, "parts above the total never give negative panel items")
  end

  -- test_text_is_translated
  do
    Localization.Configure({ language = "deDE" })
    local text = UnreadSummary.Format(2, 3, 1)
    Localization.Configure({ language = "enUS" })
    assert(text == "2 ungelesen, 3 in Gruppenchats, 1 auf Addon-Seiten", "deDE text, got " .. tostring(text))
  end
end
