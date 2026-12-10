local FakeUI = require("tests.helpers.fake_ui")
local FakeGamepad = require("tests.helpers.fake_gamepad")
local Flavor = require("tests.helpers.flavor")
local MessengerWindow = require("WhisperMessenger.UI.MessengerWindow")

-- Like the live client, SetScript drops the hooks HookScript added before it.
local function withLiveSetScript(factory)
  local create = factory.CreateFrame
  factory.CreateFrame = function(...)
    local frame = create(...)
    local setScript = frame.SetScript
    frame.SetScript = function(self, eventName, handler)
      if self._hookScripts then
        self._hookScripts[eventName] = nil
      end
      return setScript(self, eventName, handler)
    end
    return frame
  end
  return factory
end

local function build()
  local factory = withLiveSetScript(FakeUI.NewFactory())
  local savedUIParent = _G.UIParent
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.UIParent:SetSize(1280, 720)
  _G.UIParent:Show()
  local window = MessengerWindow.Create(factory, {})
  _G.UIParent = savedUIParent
  return window
end

-- Runs fn(env) on the given flavor with the fake gamepad UI installed;
-- withoutApi: true on a client that has no gamepad UI, "partial" on one
-- that has only part of it.
local function onFlavor(isRetail, isForever, fn, withoutApi)
  local env = FakeGamepad.New()
  env.install(withoutApi)
  local ok, err = pcall(Flavor.With, isRetail, isForever, function()
    fn(env)
  end)
  env.uninstall()
  assert(ok, err)
end

-- The FrameShown / FrameHidden calls as "<name>:<messenger|settings>".
local function regs(env, window)
  local names = { [window.frame] = "messenger", [window.settingsWindow.frame] = "settings" }
  local out = {}
  for _, c in ipairs(env.calls) do
    if c.name == "FrameShown" or c.name == "FrameHidden" then
      out[#out + 1] = c.name .. ":" .. (names[c.args[1]] or "other")
    end
  end
  return table.concat(out, ",")
end

-- Alt+Z / a cinematic hides or shows only the parent: both windows keep
-- IsShown, lose IsVisible, and their scripts fire in an order WoW picks.
local function fire(frame, eventName)
  local script = frame:GetScript(eventName)
  if script then
    script(frame)
  end
  for _, hook in ipairs((frame._hookScripts or {})[eventName] or {}) do
    hook(frame)
  end
end

local function toggleParent(window, eventName, messengerFirst)
  local parent = window.frame:GetParent()
  if eventName == "OnHide" then
    parent:Hide()
  else
    parent:Show()
  end
  local first, second = window.frame, window.settingsWindow.frame
  if not messengerFirst then
    first, second = second, first
  end
  fire(first, eventName)
  fire(second, eventName)
end

-- What stays registered: the last FrameShown / FrameHidden per frame.
local function registered(env, window)
  local names = { [window.frame] = "messenger", [window.settingsWindow.frame] = "settings" }
  local state = {}
  for _, c in ipairs(env.calls) do
    if names[c.args[1]] and (c.name == "FrameShown" or c.name == "FrameHidden") then
      state[names[c.args[1]]] = c.name == "FrameShown"
    end
  end
  return state
end

return function()
  -- test_alt_z_with_settings_open_leaves_one_pad_frame_registered
  for _, messengerFirst in ipairs({ true, false }) do
    onFlavor(false, true, function(env)
      local window = build()
      window.frame:Show()
      window.setOptionsVisible(true)
      env.calls = {}
      toggleParent(window, "OnHide", messengerFirst)
      local state = registered(env, window)
      assert(not state.messenger and not state.settings, "UI hidden: nothing registered (messengerFirst " .. tostring(messengerFirst) .. ")")
      env.calls = {}
      toggleParent(window, "OnShow", messengerFirst)
      state = registered(env, window)
      assert(state.settings and not state.messenger, "UI back: settings only (messengerFirst " .. tostring(messengerFirst) .. ")")
    end)
  end

  -- test_settings_take_pad_focus_and_hand_it_back
  onFlavor(false, true, function(env)
    local window = build()
    window.frame:Show()
    env.calls = {}
    window.setOptionsVisible(true)
    assert(regs(env, window) == "FrameHidden:messenger,FrameShown:settings", "got " .. regs(env, window))
    env.calls = {}
    window.setOptionsVisible(false)
    assert(regs(env, window) == "FrameHidden:settings,FrameShown:messenger", "got " .. regs(env, window))
  end)

  -- test_right_stick_scrolls_the_page_on_settings_and_the_chat_on_the_messenger
  onFlavor(false, true, function(env)
    local window = build()
    window.frame:Show()
    window.setOptionsVisible(true)
    local pageScroll = window.settingsPanels[1]:GetParent():GetParent()
    assert(env.scrollFrameFor(window.settingsWindow.frame) == pageScroll, "right stick scrolls the settings page")
    assert(env.scrollFrameFor(window.frame) == window.conversation.transcript.scrollFrame, "and the chat on the messenger")
  end)

  -- test_closing_the_messenger_with_settings_open_registers_nothing
  onFlavor(false, true, function(env)
    local window = build()
    window.frame:Show()
    window.setOptionsVisible(true)
    env.calls = {}
    window.frame:Hide()
    assert(regs(env, window) == "", "settings keep the pad; the paused messenger is not re-registered, got " .. regs(env, window))
    env.calls = {}
    window.setOptionsVisible(false)
    assert(regs(env, window) == "FrameHidden:settings", "closing settings later leaves the hidden messenger off the pad, got " .. regs(env, window))
  end)
end
