local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView.ScrollView")
local NewFeatureLabels = ns.NewFeatureLabels or require("WhisperMessenger.UI.Shared.NewFeatureLabels")

local SettingsTabs = {}

-- Returns the visible tab's content extent (distance from the panel's top
-- to the last laid-out widget's bottom) so the shared options scrollview
-- can size its content frame per-tab. Each settings panel exposes a bottom
-- marker via `frame._wmBottomMarker` — a 1×PADDING spacer anchored under
-- the last control. The marker's bottom IS the panel's content bottom.
-- Returns 0 when the frame chain hasn't been laid out yet (GetTop nil) so
-- the caller can defer to the next frame and leave the previous size in
-- place rather than collapsing to a clipped state.
local function measurePanelContentHeight(panel)
  if type(panel) ~= "table" then
    return 0
  end
  local marker = panel._wmBottomMarker
  if not marker or type(panel.GetTop) ~= "function" or type(marker.GetBottom) ~= "function" then
    return 0
  end
  local panelTop = panel:GetTop()
  local markerBottom = marker:GetBottom()
  if type(panelTop) ~= "number" or type(markerBottom) ~= "number" then
    return 0
  end
  local height = panelTop - markerBottom
  if height <= 0 then
    return 0
  end
  return height
end

function SettingsTabs.Wire(options)
  options = options or {}

  local optionsPanel = options.optionsPanel
  local optionsScrollView = options.optionsScrollView
  local settingsTabs = options.settingsTabs or {}
  local settingsPanels = options.settingsPanels or {}
  local theme = options.theme or Theme
  local scrollView = options.scrollView or ScrollView
  local measureContentHeight = options.measurePanelContentHeight or measurePanelContentHeight
  local function getPanel(index)
    local panel = settingsPanels[index]
    if not panel and type(settingsPanels.getPanel) == "function" then
      panel = settingsPanels.getPanel(index)
    end
    return panel
  end

  if #settingsTabs == 0 or #settingsPanels == 0 then
    return
  end

  local function activeHighlightColor()
    return theme.COLORS.option_button_active or theme.COLORS.bg_contact_selected or { 0.16, 0.18, 0.28, 0.80 }
  end
  local function activeHoverColor()
    return theme.COLORS.option_button_active_hover or activeHighlightColor()
  end
  local function inactiveBackgroundColor()
    return theme.COLORS.option_button_bg or { 0.14, 0.15, 0.20, 0.80 }
  end
  local function inactiveHoverColor()
    return theme.COLORS.option_button_hover or inactiveBackgroundColor()
  end
  local function inactiveTextColor()
    return theme.COLORS.option_button_text or theme.COLORS.text_secondary
  end
  local function inactiveTextHoverColor()
    return theme.COLORS.option_button_text_hover or theme.COLORS.text_primary
  end
  local function activeTextColor()
    return theme.COLORS.option_button_text_active or theme.COLORS.text_primary
  end

  -- Apply the visible tab's measured content height to the shared
  -- scrollview. Touches HEIGHT only so the responsive width (driven by
  -- RefreshMetrics on every window resize) stays intact. Returns true if
  -- the measurement landed; false means layout wasn't resolved yet and
  -- the caller should retry on the next frame.
  local function applyVisibleTabContentHeight(visiblePanel)
    if not visiblePanel or not optionsScrollView or not optionsScrollView.content then
      return false
    end
    if type(optionsScrollView.content.SetHeight) ~= "function" then
      return false
    end
    local contentHeight = measureContentHeight(visiblePanel)
    if contentHeight <= 0 then
      return false
    end
    optionsScrollView.content:SetHeight(contentHeight)
    if scrollView and type(scrollView.Sync) == "function" then
      scrollView.Sync(optionsScrollView)
    end
    return true
  end

  -- Panels with a remeasure waiting: one timer per panel and frame.
  local remeasureScheduled = {}

  local function scheduleVisibleTabRemeasure(visiblePanel)
    if not visiblePanel or remeasureScheduled[visiblePanel] then
      return
    end
    -- WoW resolves frame geometry on the next render frame, so a
    -- measurement taken right after Show() can read nil GetTop. Schedule
    -- a follow-up tick that lands after layout settles. C_Timer is
    -- absent in fake_ui — the synchronous attempt above is the only
    -- path the tests exercise.
    if _G.C_Timer and type(_G.C_Timer.After) == "function" then
      remeasureScheduled[visiblePanel] = true
      _G.C_Timer.After(0, function()
        remeasureScheduled[visiblePanel] = nil
        applyVisibleTabContentHeight(visiblePanel)
      end)
    end
  end

  -- The gamepad nav (set later, read at call time) re-scans the page.
  local function notifyNavTargets()
    if type(settingsPanels.onNavTargetsChanged) == "function" then
      settingsPanels.onNavTargetsChanged()
    end
  end

  local wiredPanels = {}

  local function wirePanel(panel)
    if not panel or wiredPanels[panel] then
      return
    end
    wiredPanels[panel] = true
    -- Pages whose content grows or shrinks in place (the quick replies list)
    -- call this; the frame size itself does not change, so no OnSizeChanged.
    panel._wmRemeasure = function()
      scheduleVisibleTabRemeasure(panel)
      notifyNavTargets()
    end
    if type(panel.HookScript) ~= "function" then
      return
    end
    panel:HookScript("OnSizeChanged", function(self)
      if type(self.IsShown) == "function" and not self:IsShown() then
        return
      end
      if not applyVisibleTabContentHeight(self) then
        scheduleVisibleTabRemeasure(self)
      end
    end)
  end

  local function selectTab(index)
    local visiblePanel = getPanel(index)
    wirePanel(visiblePanel)
    for i, panel in ipairs(settingsPanels) do
      if panel and panel.Hide and panel.Show then
        if i == index then
          panel:Show()
        else
          panel:Hide()
        end
      end
    end
    if not applyVisibleTabContentHeight(visiblePanel) then
      scheduleVisibleTabRemeasure(visiblePanel)
    end
    -- Reset the shared options scroll position when switching tabs.
    -- Otherwise, scrolling within a long settings panel (e.g. Appearance)
    -- and then switching to a shorter panel leaves the new panel's content
    -- visually offset upward, so it "looks scrolled" even though there is
    -- nothing to scroll. SetVerticalScroll also re-Syncs the scrollbar
    -- range so the new content height takes effect immediately.
    if optionsScrollView and scrollView and scrollView.SetVerticalScroll then
      scrollView.SetVerticalScroll(optionsScrollView, 0)
    end
    for i, tab in ipairs(settingsTabs) do
      if tab and tab.bg and tab.SetScript then
        local bg = tab.bg
        local function applyTabVisual(hovered)
          local isActive = tab._wmIsActiveTab == true
          local color
          local textColor
          local hoverBg
          local hoverText
          if isActive then
            color = activeHighlightColor()
            hoverBg = activeHoverColor()
            textColor = activeTextColor()
            hoverText = activeTextColor()
          else
            color = inactiveBackgroundColor()
            hoverBg = inactiveHoverColor()
            textColor = inactiveTextColor()
            hoverText = inactiveTextHoverColor()
          end
          if tab.applyThemeColors then
            tab.applyThemeColors({
              bg = color,
              bgHover = hoverBg,
              text = textColor,
              textHover = hoverText,
            })
          end
          -- Nav-style tabs paint themselves (list look) from the state set
          -- here.
          if tab.setNavActive then
            tab._wmHovered = hovered
            tab.setNavActive(isActive)
            return
          end
          local paintColor = hovered and hoverBg or color
          if bg and bg.SetColorTexture then
            bg:SetColorTexture(paintColor[1], paintColor[2], paintColor[3], paintColor[4] or 1)
          end
          if tab.label and tab.label.SetTextColor then
            local paintText = hovered and hoverText or textColor
            tab.label:SetTextColor(paintText[1], paintText[2], paintText[3], paintText[4] or 1)
          end
        end
        tab._wmIsActiveTab = i == index
        tab._wmIsHoveredTab = tab.IsMouseOver and tab:IsMouseOver() or false
        applyTabVisual(tab._wmIsHoveredTab)
        tab:SetScript("OnEnter", function()
          tab._wmIsHoveredTab = true
          -- Keep the shared hover flag in sync: theme repaints key off
          -- _wmHovered, and these handlers replace the ones that set it.
          tab._wmHovered = true
          applyTabVisual(true)
        end)
        tab:SetScript("OnLeave", function()
          tab._wmIsHoveredTab = false
          tab._wmHovered = false
          applyTabVisual(false)
        end)
      end
    end
    if visiblePanel and visiblePanel._wmAfterRelayout then
      visiblePanel._wmAfterRelayout()
    end
    notifyNavTargets()
    if optionsPanel and optionsPanel:IsShown() then
      NewFeatureLabels.SelectPage(settingsTabs[index]._wmSettingsPage)
    end
  end

  for i, tab in ipairs(settingsTabs) do
    if tab and tab.SetScript then
      local tabIndex = i
      tab:SetScript("OnClick", function()
        selectTab(tabIndex)
      end)
    end
  end

  -- Default: show first tab (General)
  selectTab(1)

  -- The first selectTab(1) call happens while the options panel is still
  -- hidden, so GetTop/GetHeight return nil and the measurement falls back
  -- to the previous size. Re-run it on every OnShow so the first time the
  -- user opens options the scroll content already matches the active tab.
  if optionsPanel and type(optionsPanel.HookScript) == "function" then
    optionsPanel:HookScript("OnShow", function()
      for i, panel in ipairs(settingsPanels) do
        if panel and type(panel.IsShown) == "function" and panel:IsShown() then
          selectTab(i)
          return
        end
      end
    end)
    optionsPanel:HookScript("OnHide", NewFeatureLabels.ClosePage)
  end

  -- Window resizes re-run refreshLayout via the existing OnSizeChanged the
  -- settings panel sets in SettingsPanels.createSettingsPanel — that can
  -- re-wrap labels and shift the bottom of content. HookScript stacks on
  -- top of that handler so we re-measure the visible panel afterwards.
  for _, panel in ipairs(settingsPanels) do
    wirePanel(panel)
  end

  return { selectTab = selectTab }
end

ns.MessengerWindowWindowScriptsButtonsSettingsTabs = SettingsTabs

return SettingsTabs
