local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local PageDim = ns.SettingsSearchPageDim or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")
local PageRows = ns.SettingsSearchPageRows or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageRows")
local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView.ScrollView")
local TabGrey = ns.SettingsSearchTabGrey or require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.TabGrey")

-- Runs one settings search over every page: greys tabs without a match, jumps to
-- the first page with one, dims its other rows and scrolls to the first match.
local SearchRun = {}

local function afterFn()
  local timer = _G.C_Timer
  local hasAfter = type(timer) == "table" and type(timer.After) == "function"

  return hasAfter and timer.After or nil
end

function SearchRun.New(options)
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

  -- jump: a run's target page scrolls to its first match; a relayout instead
  -- re-marks the tab, since rows a page adds on show can give it its first
  -- match or take its last. Rows without a layout yet can't be ordered: dim
  -- again once, a frame later, while the run is live and the page still shown.
  local function dimWithRetry(index, runId, jump, retried)
    local result = dimPage(index)
    if result == nil then
      return
    end
    if not jump then
      tabGrey.mark(index, result.matches)
    elseif result.ordered and result.first then
      scrollTo(result.first, runId)
    end
    local after = afterFn()
    if result.ordered or retried or after == nil then
      return
    end
    local function retry()
      local shown = TabGrey.CurrentIndex(tabs) == index
      if isLive(runId) and shown then
        dimWithRetry(index, runId, jump, true)
      end
    end
    after(0, retry)
  end

  local function onRelayout(index)
    local shown = TabGrey.CurrentIndex(tabs) == index
    if searching and not running and shown then
      dimWithRetry(index, generation, false, false)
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

  local engine = {}

  function engine.run(nextTerms)
    terms = nextTerms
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
    dimWithRetry(target, runId, true, false)
  end

  -- Runs the last query again while searching.
  function engine.refresh()
    if searching then
      engine.run(terms)
    end
  end

  -- Idle again with every page and tab as it was.
  function engine.stop()
    searching = false
    generation = generation + 1
    restoreAll()
  end

  function engine.isSearching()
    return searching
  end

  return engine
end

ns.SettingsSearchSearchRun = SearchRun
return SearchRun
