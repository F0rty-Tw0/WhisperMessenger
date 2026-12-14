local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PageDim = ns.SettingsSearchPageDim or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")
local PageRows = ns.SettingsSearchPageRows or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageRows")
local RowText = ns.SettingsSearchRowText or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView.ScrollView")
local SearchBox = ns.SettingsSearchSearchBox or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.SearchBox")
local SettingsPanels = ns.MessengerWindowSettingsPanels or require("WhisperMessenger.UI.MessengerWindow.MessengerWindow.SettingsPanels")
local TabGrey = ns.SettingsSearchTabGrey or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.TabGrey")

-- Runs the settings search box over every page: greys tabs without a match, jumps to
-- the first page with one, dims its other rows and scrolls to the first match.
local SettingsSearchController = {}

local function afterFn()
  local timer = _G.C_Timer
  local hasAfter = type(timer) == "table" and type(timer.After) == "function"

  return hasAfter and timer.After or nil
end

function SettingsSearchController.Create(options)
  local tabs = options.tabs or {}
  local pageCount = options.pageCount or #tabs
  local skipIndex = options.skipIndex
  local scrollView = options.scrollView
  local scrollApi = options.scrollApi or ScrollView
  local selectTab = options.selectTab or function(_index) end
  local tabGrey = TabGrey.New(tabs)

  local searching = false
  -- True while a query runs, so the relayout hooks it triggers stay quiet.
  local running = false
  local terms = nil
  -- Bumped by every run and by every stop, so a stale retry or scroll drops out.
  local generation = 0
  local dims = {}

  -- nil for What's New and for pages without a settings frame.
  local function pageFrame(index)
    if index == skipIndex or options.getSettings == nil then
      return nil
    end
    local settings = options.getSettings(index)

    return settings and settings.frame or nil
  end

  local function isLive(runId)
    return runId == generation and searching
  end

  local function dimPage(index)
    local frame = pageFrame(index)
    if frame == nil then
      return nil
    end
    dims[index] = dims[index] or PageDim.New()

    return dims[index].apply(frame, terms)
  end

  local function restoreAll()
    for _, dim in pairs(dims) do
      dim.restore()
    end
    tabGrey.restore()
  end

  -- Next frame (at once without C_Timer), so the page has laid out after selectTab.
  local function scrollTo(first, runId)
    local function scroll()
      local contentTop = PageRows.TopOf(scrollView and scrollView.content)
      local firstTop = PageRows.TopOf(first)
      if isLive(runId) and contentTop and firstTop then
        scrollApi.SetVerticalScroll(scrollView, contentTop - firstTop)
      end
    end
    local after = afterFn()
    if after then
      after(0, scroll)
    else
      scroll()
    end
  end

  local function scrollToFirst(_index, result, runId)
    if result.ordered and result.first then
      scrollTo(result.first, runId)
    end
  end

  -- Rows a page adds on show can give it its first match or take its last.
  local function markTab(index, result)
    tabGrey.mark(index, result.matches)
  end

  -- Rows without a layout yet can't be ordered: dim again once, a frame later,
  -- while the run is live and the page still shown. onDimmed(index, result, runId) sees each pass.
  local function dimWithRetry(index, runId, onDimmed, retried)
    local result = dimPage(index)
    if result == nil then
      return
    end
    onDimmed(index, result, runId)
    local after = afterFn()
    if result.ordered or retried or after == nil then
      return
    end
    local function retry()
      local shown = TabGrey.CurrentIndex(tabs) == index
      if isLive(runId) and shown then
        dimWithRetry(index, runId, onDimmed, true)
      end
    end
    after(0, retry)
  end

  local function onRelayout(index)
    local shown = TabGrey.CurrentIndex(tabs) == index
    if searching and not running and shown then
      dimWithRetry(index, generation, markTab, false)
    end
  end

  local function hookPage(index)
    if index == skipIndex or options.getPanel == nil then
      return
    end
    local wrapper = options.getPanel(index)
    if wrapper == nil then
      return
    end
    local function afterRelayout()
      onRelayout(index)
    end
    wrapper._wmAfterRelayout = afterRelayout
  end

  -- Builds every page so all can be counted, then re-selects the current one so the others hide again.
  local function startSearch()
    for index = 1, pageCount do
      hookPage(index)
    end
    selectTab(TabGrey.CurrentIndex(tabs))
  end

  local function countMatches()
    local counts = {}
    for index = 1, pageCount do
      local frame = pageFrame(index)
      counts[index] = 0
      if frame then
        counts[index] = PageDim.CountMatches(frame, terms)
      end
    end

    return counts
  end

  local function run()
    generation = generation + 1
    local runId = generation
    running = true
    if not searching then
      searching = true
      startSearch()
    end
    restoreAll()
    local counts = countMatches()
    tabGrey.apply(counts)
    local current = TabGrey.CurrentIndex(tabs)
    local target = TabGrey.PickTarget(counts, current, skipIndex)
    if target ~= current then
      selectTab(target)
    end
    running = false
    dimWithRetry(target, runId, scrollToFirst, false)
  end

  local controller = {}

  local function onQuery(text)
    controller.setQuery(text)
  end

  local function onBlank()
    controller.setQuery("")
  end

  local function onClear()
    controller.endSearch()
  end

  local box = SearchBox.New({
    input = options.input,
    clearButton = options.clearButton,
    placeholder = options.placeholder,
    hideWindow = options.hideWindow,
    onQuery = onQuery,
    onBlank = onBlank,
    onClear = onClear,
  })

  -- Idle again with every page and tab as it was; the box keeps its text.
  local function stop()
    searching = false
    generation = generation + 1
    box.cancel()
    restoreAll()
  end

  -- Runs now, no debounce; a blank query ends the search.
  function controller.setQuery(text)
    terms = RowText.Terms(text)
    if terms == nil then
      stop()

      return
    end
    run()
  end

  function controller.refresh()
    if searching then
      run()
    end
  end

  -- Stops first, so the OnTextChanged the game fires for SetText("") finds the search idle.
  function controller.endSearch()
    stop()
    box.clear()
  end

  function controller.isSearching()
    return searching
  end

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
