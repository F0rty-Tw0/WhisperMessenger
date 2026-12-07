-- tests/ui/twitch_emotes/test_animator.lua
local FakeUI = require("tests.helpers.fake_ui")
local FakeClock = require("tests.helpers.fake_clock")
local TwitchEmoteMarkup = require("WhisperMessenger.UI.TwitchEmotes.Markup")
local TwitchEmoteAnimator = require("WhisperMessenger.UI.TwitchEmotes.Animator")

-- An item shaped like Replace's output. The path has Lua pattern characters
-- ("-", "(", ")"), so only a plain find can replace it.
local ANIM = { nFrames = 4, framerate = 10, frameH = 32, right = 32, texW = 32, texH = 128 }
local ITEM = { path = "Interface\\AddOns\\Pack-1\\wave(1).tga", height = 14, width = 14, anim = ANIM }
ITEM.markup = TwitchEmoteMarkup.Build(ITEM, 14, 14, 0)
local TICK = 0.05 -- over the 0.033 s throttle

local function at(frame)
  return TwitchEmoteMarkup.Build(ITEM, 14, 14, frame)
end
-- Spec: frame = floor(GetTime() * framerate) % nFrames.
local function timeOfFrame(n)
  return (n + 0.5) / ANIM.framerate
end

return function()
  local savedSettings = _G.Emoticons_Settings
  _G.Emoticons_Settings = { ENABLE_ANIMATEDEMOTES = true }
  FakeClock.Install(0)
  local factory = FakeUI.NewFactory()
  local window = factory.CreateFrame("Frame", nil, nil)
  window:Show()

  -- Fake frames start hidden; WoW creates them shown.
  local function newText()
    local holder = factory.CreateFrame("Frame", nil, window)
    holder:Show()
    local fs = holder:CreateFontString(nil, "OVERLAY")
    fs:Show()
    local calls, set = 0, fs.SetText
    ---@diagnostic disable-next-line: duplicate-set-field
    fs.SetText = function(self, text)
      calls = calls + 1
      set(self, text)
    end
    return fs, holder, function()
      return calls
    end
  end

  -- test_entry_registered_before_any_window_starts_on_attach
  local early = newText()
  TwitchEmoteAnimator.Register(early, ITEM.markup, { ITEM })
  local driver = TwitchEmoteAnimator.Attach(window, factory)
  assert(driver:GetScript("OnUpdate") ~= nil, "an entry from before Attach starts the driver")
  TwitchEmoteAnimator.Unregister(early)

  -- test_attach_parents_a_shown_driver_to_the_window_with_no_onupdate
  assert(driver:GetParent() == window and driver:IsShown(), "driver inside the window, shown")
  assert(driver:GetScript("OnUpdate") == nil, "no entries, no OnUpdate")

  -- test_register_sets_onupdate_and_unregister_clears_it
  do
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, "hi " .. ITEM.markup, { ITEM })
    assert(driver:GetScript("OnUpdate") ~= nil, "OnUpdate set on first entry")
    TwitchEmoteAnimator.Unregister(fs)
    assert(driver:GetScript("OnUpdate") == nil, "OnUpdate cleared when empty")
  end

  -- test_frame_change_sets_text_once_and_same_frame_does_nothing
  do
    local fs, _, calls = newText()
    TwitchEmoteAnimator.Register(fs, "a " .. ITEM.markup .. " b", { ITEM })
    assert(calls() == 0, "Register does not SetText")
    FakeClock.Set(timeOfFrame(2))
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == "a " .. at(2) .. " b", "frame 2 coords: " .. tostring(fs:GetText()))
    assert(calls() == 1, "one SetText")
    FakeClock.Tick(driver, TICK)
    assert(calls() == 1, "same frame, no SetText")
    FakeClock.Set(timeOfFrame(5)) -- 5 % 4 = 1: wraps
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == "a " .. at(1) .. " b", "wrapped to frame 1")
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_ticks_under_the_throttle_add_up_before_processing
  do
    local fs, _, calls = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    FakeClock.Set(timeOfFrame(3))
    FakeClock.Tick(driver, 0.01)
    assert(calls() == 0, "0.01 s is under the throttle")
    FakeClock.Tick(driver, 0.03)
    assert(calls() == 1 and fs:GetText() == at(3), "0.04 s in total processes")
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_every_copy_of_a_markup_is_replaced
  do
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup .. " x " .. ITEM.markup, { ITEM })
    FakeClock.Set(timeOfFrame(1))
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == at(1) .. " x " .. at(1), "both copies: " .. tostring(fs:GetText()))
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_register_replaces_the_entry_for_the_same_fontstring
  do
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, "one " .. ITEM.markup, { ITEM })
    TwitchEmoteAnimator.Register(fs, "two " .. ITEM.markup, { ITEM })
    FakeClock.Set(timeOfFrame(2))
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == "two " .. at(2), "latest base text wins")
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_register_with_no_animated_items_unregisters
  do
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    TwitchEmoteAnimator.Register(fs, "plain", {})
    assert(driver:GetScript("OnUpdate") == nil, "empty list removes the entry")
  end

  -- test_animation_setting_off_does_not_register
  do
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = false
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    assert(driver:GetScript("OnUpdate") == nil, "TwitchEmotes animation off: no entry")
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = true
  end

  -- test_animation_turned_off_while_playing_puts_frame_zero_back
  do
    local fs = newText()
    TwitchEmoteAnimator.Register(fs, "a " .. ITEM.markup, { ITEM })
    FakeClock.Set(timeOfFrame(2))
    FakeClock.Tick(driver, TICK)
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = false
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == "a " .. ITEM.markup, "frame 0 back: " .. tostring(fs:GetText()))
    assert(driver:GetScript("OnUpdate") == nil, "registry emptied")
    _G.Emoticons_Settings.ENABLE_ANIMATEDEMOTES = true
  end

  -- test_hidden_fontstring_is_dropped
  do
    local fs, _, calls = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    fs:Hide() -- pool release hides regions
    FakeClock.Set(timeOfFrame(3))
    FakeClock.Tick(driver, TICK)
    assert(driver:GetScript("OnUpdate") == nil, "dropped, registry empty")
    fs:Show()
    FakeClock.Tick(driver, TICK)
    assert(calls() == 0, "a dropped entry never writes again")
  end

  -- test_shown_but_invisible_entry_is_kept_and_skipped
  do
    local fs, holder, calls = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    holder:Hide()
    FakeClock.Set(timeOfFrame(2))
    FakeClock.Tick(driver, TICK)
    assert(calls() == 0 and driver:GetScript("OnUpdate") ~= nil, "skipped, kept")
    holder:Show()
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == at(2), "resumes once visible")
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_hidden_window_stops_the_driver_and_show_resumes_it
  do
    local fs, _, calls = newText()
    TwitchEmoteAnimator.Register(fs, ITEM.markup, { ITEM })
    window:Hide()
    FakeClock.Set(timeOfFrame(3))
    FakeClock.Tick(driver, TICK)
    assert(calls() == 0, "no OnUpdate while the window is hidden")
    window:Show()
    FakeClock.Tick(driver, TICK)
    assert(fs:GetText() == at(3), "animation resumes on show")
    TwitchEmoteAnimator.Unregister(fs)
  end

  -- test_second_attach_moves_the_same_driver
  do
    local other = factory.CreateFrame("Frame", nil, nil)
    assert(TwitchEmoteAnimator.Attach(other, factory) == driver and driver:GetParent() == other, "one driver, re-parented")
    TwitchEmoteAnimator.Attach(window, factory)
  end

  FakeClock.Uninstall()
  _G.Emoticons_Settings = savedSettings
end
