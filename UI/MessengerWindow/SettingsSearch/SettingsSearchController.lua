local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local RowText = ns.SettingsSearchRowText or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local SearchBox = ns.SettingsSearchSearchBox or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SearchBox")
local SearchRun = ns.SettingsSearchSearchRun or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SearchRun")
local SettingsPanels = ns.MessengerWindowSettingsPanels or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsPanels")

-- Ties the settings search box to a search run over every page.
local SettingsSearchController = {}

function SettingsSearchController.Create(options)
  local engine = SearchRun.New(options)
  local controller = {}
  local box

  -- Idle again with every page and tab as it was; the box keeps its text.
  local function stop()
    engine.stop()
    box.cancel()
  end

  -- Runs now, no debounce; a blank query ends the search.
  function controller.setQuery(text)
    local terms = RowText.Terms(text)
    if terms == nil then
      stop()

      return
    end
    engine.run(terms)
  end

  controller.refresh = engine.refresh

  -- Stops first, so the OnTextChanged the game fires for SetText("") finds the search idle.
  function controller.endSearch()
    stop()
    box.clear()
  end

  controller.isSearching = engine.isSearching

  box = SearchBox.New({
    input = options.input,
    clearButton = options.clearButton,
    placeholder = options.placeholder,
    hideWindow = options.hideWindow,
    onQuery = controller.setQuery,
    onBlank = stop,
    onClear = controller.endSearch,
  })
  controller.bindInputScripts = box.bind

  return controller
end

-- nil when the layout has no settings search box.
function SettingsSearchController.Attach(options)
  local layout = options.layout or {}
  local searchBox = layout.settingsSearch
  if searchBox == nil then
    return nil
  end
  local runtime = options.settingsRuntime or {}
  local scriptResult = options.scriptResult or {}
  local settingsWindow = layout.settingsWindow or {}
  local controller = SettingsSearchController.Create({
    input = searchBox.input,
    clearButton = searchBox.clearButton,
    placeholder = searchBox.placeholder,
    tabs = layout.settingsTabs,
    getPanel = runtime.getPanel,
    getSettings = runtime.getSettings,
    skipIndex = SettingsPanels.PATCH_NOTES_INDEX,
    selectTab = scriptResult.selectSettingsTab,
    scrollView = layout.optionsScrollView,
    hideWindow = settingsWindow.hide,
  })
  controller.bindInputScripts()

  local function onVisibilityChanged(shown)
    if not shown then
      controller.endSearch()
    end
  end
  if settingsWindow.onVisibilityChanged then
    settingsWindow.onVisibilityChanged(onVisibilityChanged)
  end

  return controller
end

ns.SettingsSearchController = SettingsSearchController
return SettingsSearchController
