local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ContactsSearchController = ns.MessengerWindowContactsSearchController
  or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.ContactsSearchController")
local Debounce = ns.Debounce or require("WhisperMessenger.Util.Debounce")
local GlyphCoverage = ns.ThemeGlyphCoverage or require("WhisperMessenger.UI.Theme.GlyphCoverage")
local RowText = ns.SettingsSearchRowText or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")

-- Wires the settings search box: placeholder, clear button, Esc and the typing debounce.
local SearchBox = {}

local function boxText(input)
  if input == nil or input.GetText == nil then
    return ""
  end
  local text = input:GetText()
  if type(text) ~= "string" then
    return ""
  end

  return text
end

-- options: input, clearButton, placeholder, hideWindow, and the handlers
-- onQuery(text) (once typing pauses), onBlank() (the typed query went blank)
-- and onClear() (clear button, or Esc while the box has text).
function SearchBox.New(options)
  local input = options.input
  local clearButton = options.clearButton
  local placeholder = options.placeholder
  local debounce = Debounce.New(ContactsSearchController.DEBOUNCE_SECONDS)
  local box = { cancel = debounce.cancel }

  function box.sync()
    local hasText = boxText(input) ~= ""
    if placeholder and placeholder.SetShown then
      placeholder:SetShown(not hasText)
    end
    if clearButton and clearButton.SetShown then
      clearButton:SetShown(hasText)
    end
  end

  function box.clear()
    local hasText = boxText(input) ~= ""
    if hasText and input.SetText then
      input:SetText("")
    end
    box.sync()
  end

  local function runQuery()
    options.onQuery(boxText(input))
  end

  local function onTextChanged()
    GlyphCoverage.UpdateInput(input)
    box.sync()
    local terms = RowText.Terms(boxText(input))
    if terms == nil then
      options.onBlank()

      return
    end
    debounce.schedule(runQuery)
  end

  local function onEscapePressed()
    local hasText = boxText(input) ~= ""
    if hasText then
      options.onClear()

      return
    end
    if input.ClearFocus then
      input:ClearFocus()
    end
    if options.hideWindow then
      options.hideWindow()
    end
  end

  function box.bind()
    if input and input.SetScript then
      input:SetScript("OnTextChanged", onTextChanged)
      input:SetScript("OnEscapePressed", onEscapePressed)
    end
    if clearButton and clearButton.SetScript then
      clearButton:SetScript("OnClick", options.onClear)
    end
    box.sync()
  end

  return box
end

ns.SettingsSearchSearchBox = SearchBox
return SearchBox
