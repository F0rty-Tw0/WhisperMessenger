-- The live client exposes a global `require` that throws for unknown modules,
-- so every file's `ns.X or require(...)` fallback must never be reached:
-- each dependency has to load earlier in the TOC.
local FakeUI = require("tests.helpers.fake_ui")
local FakeTwitchEmotes = require("tests.helpers.fake_twitch_emotes")

return function()
  local savedRequire = require
  local savedCreateFrame = _G.CreateFrame
  local factory = FakeUI.NewFactory()

  rawset(_G, "CreateFrame", factory.CreateFrame)
  _G.require = function(moduleName)
    error("Invalid import: No module with that name exists (" .. tostring(moduleName) .. ")")
  end

  local ns = {}
  local ok, err = pcall(function()
    for line in io.lines("WhisperMessenger.toc") do
      if line ~= "" and string.sub(line, 1, 2) ~= "##" and not string.match(line, "%.xml$") then
        local chunk = assert(loadfile(line))
        local loaded, loadErr = pcall(chunk, "WhisperMessenger", ns)
        assert(loaded, line .. ": " .. tostring(loadErr))
      end
    end
    -- Emote markup is looked up at call time: that lookup must not reach require either.
    FakeTwitchEmotes.Install()
    local shown = ns.ChatBubbleReactionAssets.FormatTextForDisplay("gg Kappa")
    assert(string.find(shown, "Kappa.tga", 1, true), "emotes render from TOC-loaded modules")
  end)

  _G.require = savedRequire
  rawset(_G, "CreateFrame", savedCreateFrame)
  FakeTwitchEmotes.Uninstall()

  assert(ok, tostring(err))
end
