local FakeUI = require("tests.helpers.fake_ui")
local FakeGamepad = require("tests.helpers.fake_gamepad")
local FindUI = require("tests.helpers.find_ui")
local DropdownSelector = require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")
local GamepadNav = require("WhisperMessenger.UI.MessengerWindow.WindowScripts.Frame.GamepadNav")
local GamepadWiring = require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.GamepadWiring")
local Localization = require("WhisperMessenger.Locale.Localization")

local function fakeNav(active)
  ---@type table<string, any>
  local nav = { seen = {} }
  function nav.isActive()
    return active
  end
  for _, name in ipairs({
    "onShow",
    "onHide",
    "refresh",
    "setCloseHandler",
    "setScrollFrame",
    "ignore",
    "markFocusable",
    "setJumpTarget",
    "setOrder",
    "popupShown",
    "popupHidden",
    "setPopupCloseHandler",
  }) do
    nav[name] = function(...)
      table.insert(nav.seen, { name = name, args = { ... } })
    end
  end
  function nav.count(name)
    local n = 0
    for _, s in ipairs(nav.seen) do
      n = n + (s.name == name and 1 or 0)
    end
    return n
  end
  return nav
end

local function setup(opts)
  opts = opts or {}
  local factory = FakeUI.NewFactory()
  local frame = factory.CreateFrame("Frame", "WhisperMessengerWindow", nil)
  if opts.shown then
    frame:Show()
  end
  local shell = {
    frame = frame,
    chrome = { resizeGrip = factory.CreateFrame("Button", nil, frame) },
    layout = { contactsResizeHandle = factory.CreateFrame("Button", nil, frame) },
  }
  shell.layout.optionsPanel = factory.CreateFrame("Frame", nil, frame)
  local input = factory.CreateFrame("EditBox", nil, frame)
  local box = opts.plainBox and input or factory.CreateFrame("Frame", nil, frame)
  local state = { panel = nil, calls = {} }
  local refs = {
    composer = { box = box, input = input },
    conversation = {
      transcript = { scrollFrame = factory.CreateFrame("ScrollFrame", nil, frame), content = factory.CreateFrame("Frame", nil, frame) },
      headerFrame = factory.CreateFrame("Frame", nil, frame),
    },
    compactMode = {
      onBack = function()
        return false
      end,
    },
    windowVisibility = {
      getVisiblePanel = function()
        return state.panel
      end,
      isConversationPaneShown = function()
        return state.panel == nil
      end,
      setOptionsVisible = function(v)
        table.insert(state.calls, "options:" .. tostring(v))
      end,
      setPanelVisible = function(k)
        table.insert(state.calls, "panel:" .. tostring(k))
      end,
      closeWindow = function()
        table.insert(state.calls, "close")
      end,
    },
  }
  local nav = opts.env and GamepadNav.New(frame, opts.env.deps()) or fakeNav(not opts.inactive)
  local wiring = GamepadWiring.Create(shell, nav)
  wiring.attach(refs)
  local closer
  for _, s in ipairs(nav.seen or {}) do
    if s.name == "setCloseHandler" then
      closer = s.args[1]
    end
  end
  return { frame = frame, shell = shell, refs = refs, nav = nav, state = state, close = closer, wiring = wiring }
end

local function ignoredWith(nav, widget)
  for _, s in ipairs(nav.seen) do
    if s.name == "ignore" and s.args[1] == widget then
      return true, s.args[2]
    end
  end
  return false
end

return function()
  Localization.Configure({ language = "enUS" })

  -- test_window_show_and_hide_reach_the_nav
  do
    local t = setup()
    t.frame:Show()
    t.frame:Hide()
    assert(t.nav.count("onShow") == 1 and t.nav.count("onHide") == 1, "hooks forward show and hide")
  end

  -- test_attach_does_not_register_a_window_shown_at_create
  do
    local t = setup({ shown = true })
    assert(t.nav.count("onShow") == 0, "the build hides the window next; the real show registers")
  end

  -- test_first_real_show_registers_after_scroll_frame_and_ignores
  do
    local env = FakeGamepad.New()
    local t = setup({ shown = true, env = env })
    assert(env.count("FrameShown") == 0, "attach on a shown frame: no FrameShown")
    t.frame:Hide()
    t.frame:Show()
    local order = {}
    for _, c in ipairs(env.calls) do
      if order[#order] ~= c.name then
        table.insert(order, c.name)
      end
    end
    assert(
      table.concat(order, ",") == "MarkFrameIgnored,FrameShown,SetScrollFrameForFrame",
      "ignores, then register, then scroll frame; nothing for X"
    )
    assert(env.count("FrameShown") == 1, "one registration")
    assert(env.scrollFrameFor(t.frame) == t.refs.conversation.transcript.scrollFrame, "right stick scrolls the chat")
  end

  -- test_b_closes_settings_when_they_are_shown
  do
    local t = setup({ shown = true })
    t.shell.layout.optionsPanel:Show()
    assert(t.close() == true and t.state.calls[1] == "options:false", "isOptionsVisible reads the options pane")
  end

  -- test_b_reads_the_compact_back_hook_at_press_time
  do
    local t = setup({ shown = true })
    t.shell.layout.optionsPanel:Show()
    t.refs.compactMode.onBack = function()
      return true
    end
    assert(t.close() == true and #t.state.calls == 0, "replaced onBack hook is the one called")
  end

  -- test_b_closes_the_window_with_nothing_open
  do
    local t = setup({ shown = true })
    assert(t.close() == true and t.state.calls[1] == "close", "window closes")
  end

  -- test_right_stick_targets_the_chat_transcript
  do
    local t = setup()
    local found
    for _, e in ipairs(t.nav.seen) do
      if e.name == "setScrollFrame" then
        found = e.args[1]
      end
    end
    assert(found == t.refs.conversation.transcript.scrollFrame, "chat transcript is the right-stick target")
  end

  -- test_dead_stops_are_ignored
  do
    local t = setup()
    assert(ignoredWith(t.nav, t.shell.chrome.resizeGrip), "window resize grip")
    assert(ignoredWith(t.nav, t.shell.layout.contactsResizeHandle), "contacts resize handle")
    assert(not ignoredWith(t.nav, t.refs.conversation.transcript.content), "messages stay reachable")
    assert(type(t.refs.conversation.transcript.onNavTargetsChanged) == "function", "new messages are tagged as they render")
    local holder, holderNoProp = ignoredWith(t.nav, t.refs.composer.box)
    assert(holder and holderNoProp == true, "composer holder alone; the scroll frame under it, not the edit box, stays the stop")
  end

  -- test_plain_edit_box_composer_is_not_ignored
  do
    local t = setup({ plainBox = true })
    assert(not ignoredWith(t.nav, t.refs.composer.input), "the message box itself stays reachable")
  end

  -- test_refresh_forwards_to_the_nav
  do
    local t = setup()
    t.wiring.refresh()
    assert(t.nav.count("refresh") == 1, "refresh reaches GamepadNav")
  end

  -- test_attach_leaves_the_chat_header_without_a_button_context
  -- The game's buff refresh reads buttonContext on the focused frame; an
  -- addon value there taints it.
  do
    local t = setup()
    assert(t.refs.conversation.headerFrame.buttonContext == nil, "the chat header carries no buttonContext")
  end

  -- test_inactive_nav_skips_the_transcript_walk
  do
    local t = setup({ inactive = true })
    assert(t.refs.conversation.transcript.onNavTargetsChanged == nil, "no gamepad UI: no walk of the chat on render")
  end

  -- test_b_closes_an_open_settings_dropdown_through_the_wiring
  do
    local t = setup({ shown = true })
    local selector = DropdownSelector.Create(FakeUI.NewFactory(), t.frame, {
      labelText = "Font Family",
      optionsList = { { key = "a", label = "A" } },
      initial = "a",
    })
    local menu = FindUI.dropdownMenu(selector.row)
    selector.button:GetScript("OnClick")(selector.button)
    assert(t.close() == true and not menu:IsShown() and #t.state.calls == 0, "B closes the dropdown, the window stays")
  end
end
