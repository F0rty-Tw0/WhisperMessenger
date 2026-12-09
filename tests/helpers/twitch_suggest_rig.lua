local Composer = require("WhisperMessenger.UI.Composer")
local FakeUI = require("tests.helpers.fake_ui")
local FakeTwitch = require("tests.helpers.fake_twitch_emotes")
local Source = require("WhisperMessenger.UI.TwitchEmotes.Source")
local Wiring = require("WhisperMessenger.UI.Composer.ComposerTwitchSuggestWiring")

local Rig = {}
-- Order for the query "wmsug" (spec: prefix group, alphabetical, colons ignored, inserted as registered).
Rig.ORDER = { "WmSuggestA", "wmSuggestB", ":wmsuggestc:" }

-- Writes the TwitchEmotes globals (spec shapes). Call Source.Invalidate() after.
function Rig.AddEmote(name, id)
  _G.TwitchEmotes_emoticons[name] = id
  _G.TwitchEmotes_defaultpack[id] = "Interface\\AddOns\\TwitchEmotes\\Emotes\\" .. id .. ".tga:28:28"
end

local function setup()
  FakeTwitch.Install()
  Source.SetEnabled(true)
  Rig.AddEmote("WmSuggestA", "wmsa")
  Rig.AddEmote("wmSuggestB", "wmsb")
  Rig.AddEmote(":wmsuggestc:", "wmsc")
  Source.Invalidate()
end

local function addKeys(t)
  local input = t.input
  -- The player typing: the box has focus, text and cursor change, then OnTextChanged.
  function t.type(text, cursor)
    if not input:HasFocus() then
      input:SetFocus()
    end
    input.text = text
    input.cursorPosition = cursor or #text
    input.scripts.OnTextChanged(input, true)
  end
  function t.key(name)
    input.scripts.OnKeyDown(input, name)
  end
  for _, script in ipairs({ "Enter", "Tab", "Escape" }) do
    t[string.lower(script)] = function()
      input.scripts["On" .. script .. "Pressed"](input)
    end
  end
end

-- Whole composer. options: entries (sent history), echo (SetText puts the cursor at the end and
-- fires OnTextChanged, as in game), channel.
function Rig.Build(options)
  options = options or {}
  setup()
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "parent", nil)
  parent:SetSize(600, 50)
  local channel = options.channel or "WOW"
  local contact = { conversationKey = "me::" .. channel .. "::arthas", displayName = "Arthas", channel = channel }
  local t = { sent = {}, saved = {}, escaped = 0 }
  local function onSend(payload)
    table.insert(t.sent, payload)
    return true
  end
  local function onEscape()
    t.escaped = t.escaped + 1
  end
  t.composer = Composer.Create(factory, parent, contact, onSend, onEscape, nil, nil, {
    onDraftChanged = function(_key, text)
      table.insert(t.saved, text)
    end,
    getSentHistory = options.entries and function()
      return options.entries
    end or nil,
  })
  t.composer.setMaxBytes(channel)
  t.input, t.suggest = t.composer.input, t.composer.twitchSuggest
  if options.echo then
    local rawSetText = t.input.SetText
    t.input.SetText = function(self, text)
      rawSetText(self, text)
      self.cursorPosition = #text
      self.scripts.OnTextChanged(self)
    end
  end
  addKeys(t)
  return t
end

-- Attach on a bare EditBox whose key scripts are counting spies (the "previous" handlers).
function Rig.Bare()
  setup()
  local factory = FakeUI.NewFactory()
  local pane = factory.CreateFrame("Frame", nil, nil)
  local input = factory.CreateFrame("EditBox", nil, pane)
  input:SetText("")
  local t = { input = input, calls = { OnKeyDown = 0, OnEnterPressed = 0, OnTabPressed = 0, OnEscapePressed = 0 } }
  for name in pairs(t.calls) do
    input:SetScript(name, function()
      t.calls[name] = t.calls[name] + 1
    end)
  end
  input:SetScript("OnTextChanged", function() end)
  t.suggest = Wiring.Attach(factory, pane, input, {
    anchor = input,
    limit = {
      messageMaxBytes = function()
        return 255
      end,
    },
    history = {
      putting = function()
        return false
      end,
    },
    refresh = function() end,
  })
  addKeys(t)
  return t
end

return Rig
