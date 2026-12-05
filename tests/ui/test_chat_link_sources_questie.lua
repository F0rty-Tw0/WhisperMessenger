-- Questie's quest tracker links a line on Shift + Left Click only while a
-- Blizzard chat box is open (TrackerShortcuts.IsLinkClick); otherwise that
-- click runs Questie's own shortcut (share quest by default). Once Questie has
-- loaded, IsLinkClick is wrapped so the click also links while our composer
-- takes links; Questie then calls ChatEdit_InsertLink, which our post-hook
-- routes into the composer.
local ChatLinkSourcesEnv = require("tests.helpers.chat_link_sources_env")

local MODULE = "WhisperMessenger.UI.Composer.ChatLinkSourcesAddOns"
local GLOBALS = { "QuestieLoader", "IsShiftKeyDown", "IsControlKeyDown", "IsAltKeyDown" }

local function installKeys(env)
  env.keys = { shift = true }
  rawset(_G, "IsShiftKeyDown", function()
    return env.keys.shift == true
  end)
  rawset(_G, "IsControlKeyDown", function()
    return env.keys.ctrl == true
  end)
  rawset(_G, "IsAltKeyDown", function()
    return env.keys.alt == true
  end)
end

local function installQuestie(env, importModule)
  env.originalResult = false
  env.shortcuts = {
    IsLinkClick = function(_button)
      return env.originalResult
    end,
  }
  rawset(_G, "QuestieLoader", {
    ImportModule = importModule or function(_loader, name)
      if name == "TrackerShortcuts" then
        return env.shortcuts
      end
      return nil
    end,
  })
end

-- Questie is already loaded (no EventUtil): the wrap happens at Register.
local function withQuestie(body)
  ChatLinkSourcesEnv.With(MODULE, GLOBALS, function(env)
    installKeys(env)
    installQuestie(env)
  end, body)
end

local function isLinkClick(env, button)
  return env.shortcuts.IsLinkClick(button)
end

return function()
  -- test_questie_shift_left_click_links_while_composer_takes_links
  withQuestie(function(env)
    assert(isLinkClick(env, "LeftButton") == true, "shift + left click should link into the composer")
  end)

  -- test_questie_click_keeps_original_result_when_composer_does_not_take_links
  withQuestie(function(env)
    env.composerTakesLinks = false
    assert(isLinkClick(env, "LeftButton") == false, "without the composer the original result must stand")
  end)

  -- test_questie_original_link_click_stays_a_link_click
  withQuestie(function(env)
    env.composerTakesLinks = false
    env.originalResult = true
    assert(isLinkClick(env, "LeftButton") == true, "an open Blizzard chat box must still get the link")
  end)

  -- test_questie_click_with_ctrl_held_keeps_original_result
  withQuestie(function(env)
    env.keys.ctrl = true
    assert(isLinkClick(env, "LeftButton") == false, "shift + ctrl is not a link click")
  end)

  -- test_questie_click_with_alt_held_keeps_original_result
  withQuestie(function(env)
    env.keys.alt = true
    assert(isLinkClick(env, "LeftButton") == false, "shift + alt is not a link click")
  end)

  -- test_questie_click_without_shift_keeps_original_result
  withQuestie(function(env)
    env.keys.shift = false
    assert(isLinkClick(env, "LeftButton") == false, "a plain left click is not a link click")
  end)

  -- test_questie_right_click_keeps_original_result
  withQuestie(function(env)
    assert(isLinkClick(env, "RightButton") == false, "shift + right click is not a link click")
  end)

  -- test_questie_link_click_waits_for_questie_to_load
  ChatLinkSourcesEnv.With(MODULE, GLOBALS, function(env)
    env.DeferAddOns()
    installKeys(env)
    installQuestie(env)
  end, function(env)
    local callback = env.pendingAddOns.Questie
    assert(callback ~= nil, "the Questie wrap should wait for Questie")
    assert(isLinkClick(env, "LeftButton") == false, "nothing is wrapped before Questie loads")
    callback()
    assert(isLinkClick(env, "LeftButton") == true, "the wrap should apply once Questie loads")
  end)

  -- test_questie_link_click_is_wrapped_once
  withQuestie(function(env)
    local wrapped = env.shortcuts.IsLinkClick
    env.Register()
    assert(env.shortcuts.IsLinkClick == wrapped, "a second Register must not wrap IsLinkClick again")
  end)

  -- test_questie_missing_loader_or_module_wraps_nothing
  ChatLinkSourcesEnv.With(MODULE, GLOBALS, function(env)
    installKeys(env)
  end, function(env)
    assert(rawget(_G, "QuestieLoader") == nil and env.backing.QuestieLoader == nil, "no Questie loaded")
  end)
  ChatLinkSourcesEnv.With(MODULE, GLOBALS, function(env)
    installKeys(env)
    installQuestie(env, function()
      error("Module TrackerShortcuts not found")
    end)
  end, function(env)
    assert(isLinkClick(env, "LeftButton") == false, "an ImportModule error must leave Questie alone")
  end)
  ChatLinkSourcesEnv.With(MODULE, GLOBALS, function(env)
    installKeys(env)
    env.bareModule = {}
    installQuestie(env, function()
      return env.bareModule
    end)
  end, function(env)
    assert(rawget(env.bareModule, "IsLinkClick") == nil, "a module without IsLinkClick gets no wrapper")
  end)
end
