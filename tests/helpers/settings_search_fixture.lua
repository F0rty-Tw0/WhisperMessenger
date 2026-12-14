-- Nine lazy fake settings pages, their sidebar tabs and the search box, for
-- the settings search controller tests.
local FakeUI = require("tests.helpers.fake_ui")

local Fixture = {}

local PAGE_COUNT = 9

local PAGE_ROWS = {
  [1] = { general = "General", timestamps = "Show timestamps" },
  [2] = { opacity = "Window Opacity (Inactive)", scale = "Window Scale" },
  [9] = { notes = "Patch notes" },
}

local function shownText(parent, text)
  local fontString = parent:CreateFontString(nil, "OVERLAY")
  fontString:SetText(text)
  fontString:Show()

  return fontString
end

local savedTimer = { held = false, timer = nil }

-- Puts back the _G.C_Timer the first Build replaced.
function Fixture.RestoreTimer()
  if savedTimer.held then
    rawset(_G, "C_Timer", savedTimer.timer)
    savedTimer.held = false
  end
end

-- options.timer: the _G.C_Timer to install (nil leaves none, so work runs at once).
-- Call Fixture.RestoreTimer when the file's tests are done.
function Fixture.Build(options)
  options = options or {}
  if not savedTimer.held then
    savedTimer.timer = rawget(_G, "C_Timer")
    savedTimer.held = true
  end
  rawset(_G, "C_Timer", options.timer)
  local factory = FakeUI.NewFactory()
  local fx = { factory = factory, built = {}, selected = {}, wrappers = {}, settings = {}, rows = {}, hidden = 0 }
  for i = 1, PAGE_COUNT do
    fx.built[i] = 0
  end

  function fx.getPanel(index)
    if fx.wrappers[index] then
      return fx.wrappers[index]
    end
    fx.built[index] = fx.built[index] + 1
    local wrapper = factory.CreateFrame("Frame", nil, nil)
    local inner = factory.CreateFrame("Frame", nil, wrapper)
    inner:Show()
    for key, text in pairs(PAGE_ROWS[index] or { other = "Page option " .. index }) do
      fx.rows[key] = shownText(inner, text)
    end
    fx.wrappers[index] = wrapper
    fx.settings[index] = { frame = inner }

    return wrapper
  end

  function fx.getSettings(index)
    return fx.settings[index]
  end

  fx.tabs = {}
  for i = 1, PAGE_COUNT do
    local tab = factory.CreateFrame("Button", nil, nil)
    tab._wmIsActiveTab = i == 1
    fx.tabs[i] = tab
  end

  -- Mirrors SettingsTabs.selectTab: flip the active flag, show one page, then its relayout hook.
  function fx.selectTab(index)
    fx.selected[#fx.selected + 1] = index
    for i, tab in ipairs(fx.tabs) do
      tab._wmIsActiveTab = i == index
    end
    for i, wrapper in pairs(fx.wrappers) do
      wrapper:SetShown(i == index)
    end
    local wrapper = fx.wrappers[index]
    if wrapper and wrapper._wmAfterRelayout then
      wrapper._wmAfterRelayout()
    end
  end

  fx.input = factory.CreateFrame("EditBox", nil, nil)
  fx.clearButton = factory.CreateFrame("Button", nil, nil)
  fx.placeholder = fx.input:CreateFontString(nil, "OVERLAY")
  fx.placeholder:Show()
  fx.scrollView = { content = factory.CreateFrame("Frame", nil, nil) }
  fx.scrollApi = {
    SetVerticalScroll = function(view, offset)
      fx.scrolledView = view
      fx.scrolledTo = offset
    end,
  }
  function fx.hideWindow()
    fx.hidden = fx.hidden + 1
  end

  fx.options = {
    input = fx.input,
    clearButton = fx.clearButton,
    placeholder = fx.placeholder,
    tabs = fx.tabs,
    getPanel = fx.getPanel,
    getSettings = fx.getSettings,
    pageCount = PAGE_COUNT,
    skipIndex = PAGE_COUNT,
    selectTab = fx.selectTab,
    scrollView = fx.scrollView,
    scrollApi = fx.scrollApi,
    hideWindow = fx.hideWindow,
  }

  return fx
end

-- Types text into the box: the fake SetText fires no OnTextChanged, so fire it here.
function Fixture.Type(fx, text)
  fx.input:SetText(text)
  fx.input.scripts.OnTextChanged(fx.input)
end

-- A C_Timer whose After and NewTimer queue callbacks until flushed.
function Fixture.QueuedTimer()
  local timer = { queue = {}, delays = {} }
  function timer.After(_seconds, callback)
    timer.queue[#timer.queue + 1] = callback
  end
  function timer.NewTimer(seconds, callback)
    local handle = { cancelled = false }
    function handle.Cancel()
      handle.cancelled = true
    end
    timer.delays[#timer.delays + 1] = seconds
    timer.queue[#timer.queue + 1] = function()
      if not handle.cancelled then
        callback(handle)
      end
    end

    return handle
  end
  function timer.Flush()
    while #timer.queue > 0 do
      table.remove(timer.queue, 1)()
    end
  end

  return timer
end

function Fixture.StubTop(frame, top)
  rawset(frame, "GetTop", function()
    return top
  end)
end

return Fixture
