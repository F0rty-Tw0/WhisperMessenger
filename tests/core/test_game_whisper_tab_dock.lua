local GameWhisperTab = require("WhisperMessenger.Core.Bootstrap.WindowRuntime.GameWhisperTab")

-- Closing the selected docked tab makes the game select its first docked tab
-- (General). Closing the game's blank whisper tab puts the player back on the
-- tab they had before the game selected the whisper tab.

local SAVED_GLOBALS = {
  "CHAT_FRAMES",
  "ChatFrame11",
  "GENERAL_CHAT_DOCK",
  "FCFDock_SelectWindow",
  "FCF_SelectDockFrame",
  "FCF_PopInWindow",
  "FCF_Close",
  "hooksecurefunc",
}

local function removeItem(list, item)
  for index, value in ipairs(list) do
    if value == item then
      table.remove(list, index)
      return
    end
  end
end

-- Fakes of the game's dock: selecting goes through FCFDock_SelectWindow, and
-- closing the selected tab selects the first docked tab, as the game does.
local function installFakeDock()
  rawset(_G, "FCFDock_SelectWindow", function(dock, frame)
    dock.selected = frame
  end)
  rawset(_G, "FCF_SelectDockFrame", function(frame)
    _G.FCFDock_SelectWindow(_G.GENERAL_CHAT_DOCK, frame)
  end)
  rawset(_G, "FCF_Close", nil)
  rawset(_G, "FCF_PopInWindow", function(frame)
    local dock = _G.GENERAL_CHAT_DOCK
    frame.inUse = false
    removeItem(dock.DOCKED_CHAT_FRAMES, frame)
    if dock.selected == frame then
      _G.FCFDock_SelectWindow(dock, dock.DOCKED_CHAT_FRAMES[1])
    end
  end)
  rawset(_G, "hooksecurefunc", function(name, hook)
    local original = _G[name]
    rawset(_G, name, function(...)
      original(...)
      hook(...)
    end)
  end)
end

-- A fresh dock: General, Guild, and the game's whisper tab for Arthas.
local function newDock()
  local general, guild = { name = "General" }, { name = "Guild" }
  local whisper = { isTemporary = true, inUse = true, chatType = "WHISPER", chatTarget = "Arthas" }
  rawset(_G, "ChatFrame11", whisper)
  rawset(_G, "CHAT_FRAMES", { "ChatFrame11" })
  local dock = { DOCKED_CHAT_FRAMES = { general, guild, whisper }, selected = general }
  rawset(_G, "GENERAL_CHAT_DOCK", dock)
  return dock, general, guild, whisper
end

return function()
  local saved = {}
  for _, name in ipairs(SAVED_GLOBALS) do
    saved[name] = _G[name]
  end
  installFakeDock()
  newDock()
  GameWhisperTab.TrackDockSelection()

  local ok, err = pcall(function()
    -- test_closing_selected_whisper_tab_returns_to_the_players_tab
    do
      local dock, _, guild, whisper = newDock()
      _G.FCF_SelectDockFrame(guild)
      _G.FCF_SelectDockFrame(whisper)
      GameWhisperTab.CloseForSender("WHISPER", "Arthas")
      assert(dock.selected == guild, "back on Guild, got " .. tostring(dock.selected and dock.selected.name))
    end

    -- test_closing_unselected_whisper_tab_keeps_the_selection
    do
      local dock, _, guild, whisper = newDock()
      _G.FCF_SelectDockFrame(whisper)
      _G.FCF_SelectDockFrame(guild)
      GameWhisperTab.CloseForSender("WHISPER", "Arthas")
      assert(dock.selected == guild, "Guild stays selected, got " .. tostring(dock.selected and dock.selected.name))
    end

    -- test_closing_unselected_whisper_tab_never_goes_back_a_tab
    do
      local dock, general, guild = newDock()
      _G.FCF_SelectDockFrame(general)
      _G.FCF_SelectDockFrame(guild)
      GameWhisperTab.CloseForSender("WHISPER", "Arthas")
      assert(dock.selected == guild, "Guild stays selected, got " .. tostring(dock.selected and dock.selected.name))
    end

    -- test_reselecting_the_whisper_tab_keeps_the_players_tab
    -- The game selects the whisper tab again on each sent whisper.
    do
      local dock, _, guild, whisper = newDock()
      _G.FCF_SelectDockFrame(guild)
      _G.FCF_SelectDockFrame(whisper)
      _G.FCF_SelectDockFrame(whisper)
      GameWhisperTab.CloseForSender("WHISPER", "Arthas")
      assert(dock.selected == guild, "back on Guild, got " .. tostring(dock.selected and dock.selected.name))
    end

    -- test_previous_tab_no_longer_docked_leaves_the_games_choice
    do
      local dock, general, guild, whisper = newDock()
      _G.FCF_SelectDockFrame(guild)
      _G.FCF_SelectDockFrame(whisper)
      removeItem(dock.DOCKED_CHAT_FRAMES, guild)
      GameWhisperTab.CloseForSender("WHISPER", "Arthas")
      assert(dock.selected == general, "a closed tab is never selected, got " .. tostring(dock.selected and dock.selected.name))
    end
  end)

  for _, name in ipairs(SAVED_GLOBALS) do
    rawset(_G, name, saved[name])
  end
  assert(ok, tostring(err))
end
