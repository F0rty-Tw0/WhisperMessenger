local LinkHooksEnv = require("tests.helpers.link_hooks_env")
local RestrictionState = require("tests.helpers.restriction_state")

-- Questie's tracker line on click (TrackerLine.lua): a link click inserts the
-- plain `[Name (id)]` quest text through ChatEdit_InsertLink, any other click
-- runs Questie's bound shortcut (share quest by default).
local KEY_GLOBALS = { "QuestieLoader", "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown" }

return function()
  local saved = {}
  for _, key in ipairs(KEY_GLOBALS) do
    saved[key] = rawget(_G, key)
  end
  local shortcuts = {
    -- Never true here, so every link comes from the wrap.
    IsLinkClick = function(_button)
      return false
    end,
  }
  rawset(_G, "QuestieLoader", {
    ImportModule = function(_loader, _name)
      return shortcuts
    end,
  })
  rawset(_G, "IsShiftKeyDown", function()
    return true
  end)
  rawset(_G, "IsControlKeyDown", function()
    return false
  end)
  rawset(_G, "IsAltKeyDown", function()
    return false
  end)

  local env = LinkHooksEnv.New()
  local input = env.NewInput()
  env.LinkHooks.RegisterInput(input)

  local function trackerClick()
    if shortcuts.IsLinkClick("LeftButton") then
      _G.ChatEdit_InsertLink("[Kill Bears (123)]")
      return "link"
    end
    return "share"
  end

  -- test_questie_tracker_click_links_quest_into_focused_composer
  env.Reset()
  input.focused = true
  local focusedAction = trackerClick()
  local focusedInsert = env.inserts[1]

  -- test_questie_tracker_click_shares_when_composer_unfocused
  env.Reset()
  input.focused = false
  local unfocusedAction = trackerClick()

  -- test_questie_tracker_click_keeps_questie_result_with_blizzard_chat_box_open
  env.Reset()
  input.focused = true
  env.blizzardActiveWindow = {}
  local blizzardBoxAction = trackerClick()
  env.blizzardActiveWindow = nil

  -- test_questie_tracker_click_shares_while_messenger_is_suspended
  env.Reset()
  RestrictionState.SetSuspended(true)
  local suspendedAction = trackerClick()

  env.Restore()
  for _, key in ipairs(KEY_GLOBALS) do
    rawset(_G, key, saved[key])
  end

  assert(focusedAction == "link", "a focused composer should turn the click into a link click, got " .. focusedAction)
  assert(focusedInsert == "|cffffff00|Hquest:123:0|h[Kill Bears]|h|r", "expected the quest link in the composer, got " .. tostring(focusedInsert))
  assert(unfocusedAction == "share", "an unfocused composer must leave Questie's shortcut alone, got " .. unfocusedAction)
  assert(blizzardBoxAction == "share", "an open Blizzard chat box must leave the result to Questie, got " .. blizzardBoxAction)
  assert(suspendedAction == "share", "a suspended messenger must leave Questie's shortcut alone, got " .. suspendedAction)
end
