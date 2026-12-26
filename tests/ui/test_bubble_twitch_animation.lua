local FakeUI = require("tests.helpers.fake_ui")
local FakeClock = require("tests.helpers.fake_clock")
local FakeTwitchEmotes = require("tests.helpers.fake_twitch_emotes")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local FramePool = require("WhisperMessenger.UI.ChatBubble.FramePool")
local ReactionAssets = require("WhisperMessenger.UI.ChatBubble.ReactionAssets")
local TwitchEmoteSource = require("WhisperMessenger.UI.TwitchEmotes.Source")
local TwitchEmoteMarkup = require("WhisperMessenger.UI.TwitchEmotes.Markup")
local TwitchEmoteAnimator = require("WhisperMessenger.UI.TwitchEmotes.Animator")

local TICK = 0.05

local function count(text, needle)
  local n, init = 0, 1
  while true do
    local first, last = string.find(text, needle, init, true)
    if not first then
      return n
    end
    n, init = n + 1, last + 1
  end
end

return function()
  local saved = { _G.Emoticons_Settings, _G.UnitName, _G.UnitClass, _G.RAID_CLASS_COLORS }
  FakeTwitchEmotes.Install()
  TwitchEmoteSource.SetEnabled(true)
  _G.Emoticons_Settings = { ENABLE_ANIMATEDEMOTES = true }
  rawset(_G, "UnitName", function()
    return "Arthas"
  end)
  rawset(_G, "UnitClass", function()
    return "Paladin", "PALADIN"
  end)
  _G.RAID_CLASS_COLORS = { PALADIN = { r = 244 / 255, g = 140 / 255, b = 186 / 255 } }
  FakeClock.Install(0)

  local entry = assert(TwitchEmoteSource.Lookup("modCheck"), "fixture has modCheck")
  local h, w = TwitchEmoteMarkup.Size(entry, ReactionAssets.GetIconSize() * 2, nil)
  local function at(frame)
    return TwitchEmoteMarkup.Build(entry, h, w, frame)
  end
  local function timeOfFrame(n)
    return (n + 0.5) / entry.anim.framerate
  end

  local factory = FakeUI.NewFactory()

  -- test_bubble_built_before_any_window_does_not_error
  do
    local loose = factory.CreateFrame("Frame", nil, nil)
    BubbleFrame.CreateBubble(factory, loose, { text = "modCheck", kind = "user", direction = "in" }, { paneWidth = 400 })
  end

  local window = factory.CreateFrame("Frame", nil, nil)
  window:Show()
  local driver = TwitchEmoteAnimator.Attach(window, factory)
  local content = factory.CreateFrame("Frame", nil, window)
  content:SetSize(400, 600)
  content:Show()
  FramePool.initPool(content)
  local pooled = FramePool.getFactory(factory, content)
  -- Fake regions start hidden; WoW creates them shown. persistentFactory as
  -- Layout.lua:209 passes it, so only the bubble frame itself is pooled.
  local function build(message)
    local bubble = BubbleFrame.CreateBubble(pooled, content, message, { paneWidth = 400, persistentFactory = factory })
    bubble.frame:Show()
    bubble.text:Show()
    return bubble
  end
  local function flush() -- release every bubble and let a tick drop them
    FramePool.releaseAll(content)
    FakeClock.Tick(driver, TICK)
  end

  -- test_animated_emote_bubble_plays_frames
  do
    local b = build({ text = "look modCheck", kind = "user", direction = "in" })
    assert(b.text:GetText() == "look " .. at(0), "frame 0 at build: " .. tostring(b.text:GetText()))
    FakeClock.Set(timeOfFrame(3))
    FakeClock.Tick(driver, TICK)
    assert(b.text:GetText() == "look " .. at(3), "frame 3 after a tick: " .. tostring(b.text:GetText()))
    flush()
  end

  -- test_two_copies_with_a_mention_highlight_both_animate (Review Focus 1)
  do
    local b = build({ text = "modCheck hi Arthas modCheck", kind = "user", direction = "in", mention = true })
    FakeClock.Set(timeOfFrame(5))
    FakeClock.Tick(driver, TICK)
    local shown = b.text:GetText()
    assert(count(shown, at(5)) == 2, "both copies on frame 5: " .. tostring(shown))
    assert(count(shown, at(0)) == 0, "no copy left on frame 0")
    assert(string.find(shown, "|cfff48cbaArthas|r", 1, true), "mention colour kept")
    flush()
  end

  -- test_released_bubble_is_dropped
  do
    build({ text = "modCheck", kind = "user", direction = "in" })
    FramePool.releaseAll(content) -- hides regions (FramePool.lua releaseFrame)
    FakeClock.Set(timeOfFrame(7))
    FakeClock.Tick(driver, TICK)
    assert(driver:GetScript("OnUpdate") == nil, "released bubble dropped, registry empty")
  end

  -- test_bubble_rebuilt_without_emotes_unregisters
  do
    local first = build({ text = "modCheck", kind = "user", direction = "in" })
    FramePool.releaseAll(content)
    local second = build({ text = "plain words", kind = "user", direction = "in" })
    assert(second.frame == first.frame, "precondition: pool reused the frame")
    FakeClock.Set(timeOfFrame(2))
    FakeClock.Tick(driver, TICK)
    assert(second.text:GetText() == "plain words", "old entry must not repaint: " .. tostring(second.text:GetText()))
    assert(driver:GetScript("OnUpdate") == nil, "no entry left")
    flush()
  end

  -- test_hidden_window_pauses_then_resumes
  do
    local b = build({ text = "modCheck", kind = "user", direction = "in" })
    window:Hide()
    FakeClock.Set(timeOfFrame(4))
    FakeClock.Tick(driver, TICK)
    assert(b.text:GetText() == at(0), "no frame change while hidden")
    window:Show()
    FakeClock.Tick(driver, TICK)
    assert(b.text:GetText() == at(4), "resumes on show")
    flush()
  end

  -- test_twitch_animation_setting_off_keeps_frame_zero
  do
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = false
    local b = build({ text = "modCheck", kind = "user", direction = "in" })
    assert(driver:GetScript("OnUpdate") == nil, "nothing registered")
    FakeClock.Set(timeOfFrame(6))
    FakeClock.Tick(driver, TICK)
    assert(b.text:GetText() == at(0), "still frame 0")
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = true
    flush()
  end

  FakeClock.Uninstall()
  FakeTwitchEmotes.Uninstall()
  _G.Emoticons_Settings = saved[1]
  rawset(_G, "UnitName", saved[2])
  rawset(_G, "UnitClass", saved[3])
  _G.RAID_CLASS_COLORS = saved[4]
end
