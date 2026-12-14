local FakeUI = require("tests.helpers.fake_ui")
local RowText = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.RowText")
local PageDim = require("WhisperMessenger.UI.MessengerWindow.SettingsSearch.PageDim")

local function isDim(frame)
  return math.abs(frame:GetAlpha() - PageDim.DIM_ALPHA) < 0.01
end

local function placeAt(frame, top, withGeometry)
  if withGeometry then
    rawset(frame, "GetTop", function()
      return top
    end)
  end

  return frame
end

local function shownText(parent, text)
  local fontString = parent:CreateFontString(nil, "OVERLAY")
  fontString:SetText(text)
  fontString:Show()

  return fontString
end

local function shownRow(factory, parent, text)
  local row = factory.CreateFrame("Frame", nil, parent)
  row:Show()
  shownText(row, text)

  return row
end

-- Page top-down: header, Privacy, rowA, rowB, Time Display, rowC, footer.
-- withGeometry false leaves every GetTop unstubbed.
local function build(withGeometry)
  local geometry = withGeometry ~= false
  local factory = FakeUI.NewFactory()
  local page = factory.CreateFrame("Frame", nil, nil)
  page:Show()
  local p = {}
  p.header = placeAt(shownText(page, "Appearance"), 700, geometry)
  p.header._wmSearchKeep = true
  p.privacy = placeAt(shownText(page, "Privacy"), 600, geometry)
  p.privacy._wmSearchSection = true
  p.rowA = placeAt(shownRow(factory, page, "Hide in combat"), 550, geometry)
  p.rowB = placeAt(shownRow(factory, page, "Window Opacity"), 500, geometry)
  p.timeDisplay = placeAt(shownText(page, "Time Display"), 400, geometry)
  p.timeDisplay._wmSearchSection = true
  p.rowC = placeAt(shownRow(factory, page, "Show timestamps"), 350, geometry)
  p.rowC:SetAlpha(0.4)
  p.footer = placeAt(shownRow(factory, page, "Reset to Defaults"), 100, geometry)
  p.footer._wmSearchKeep = true

  return page, p
end

return function()
  -- test_dims_rows_that_do_not_match
  local page, p = build()
  local r = PageDim.New().apply(page, RowText.Terms("opacity"))
  assert(p.rowB:GetAlpha() == 1)
  assert(isDim(p.rowA) and isDim(p.rowC))

  -- test_keep_entries_never_dim
  assert(p.header:GetAlpha() == 1 and p.footer:GetAlpha() == 1)

  -- test_a_matching_row_lights_its_section_label
  assert(p.privacy:GetAlpha() == 1 and isDim(p.timeDisplay))

  -- test_first_is_the_topmost_bright_non_keep_entry
  assert(r.first == p.privacy)
  assert(r.ordered == true and r.matches == 2)

  -- test_a_matching_section_label_lights_its_whole_section
  do
    local page2, q = build()
    local r2 = PageDim.New().apply(page2, RowText.Terms("privacy"))
    assert(q.rowA:GetAlpha() == 1 and q.rowB:GetAlpha() == 1)
    assert(isDim(q.rowC))
    assert(r2.matches == 3)
  end

  -- test_retail_section_dims_its_label_too
  do
    local factory = FakeUI.NewFactory()
    local retailPage = factory.CreateFrame("Frame", nil, nil)
    retailPage:Show()
    local texture = placeAt(retailPage:CreateTexture(nil, "ARTWORK"), 600, true)
    texture:Show()
    texture._wmSearchSection = true
    local label = placeAt(shownText(retailPage, "Privacy"), 600, true)
    label._wmSearchIgnore = true
    texture._wmSearchLabel = label
    placeAt(shownRow(factory, retailPage, "Hide in combat"), 550, true)
    local dim = PageDim.New()
    dim.apply(retailPage, RowText.Terms("opacity"))
    assert(isDim(texture) and isDim(label))
    dim.apply(retailPage, RowText.Terms("privacy"))
    assert(texture:GetAlpha() == 1 and label:GetAlpha() == 1)
  end

  -- test_restore_puts_back_the_alpha_from_before
  do
    local page3, q = build()
    local dim = PageDim.New()
    dim.apply(page3, RowText.Terms("opacity"))
    dim.restore()
    assert(q.rowC:GetAlpha() == 0.4 and q.rowA:GetAlpha() == 1)
    assert(q.timeDisplay:GetAlpha() == 1)
  end

  -- test_restore_keeps_an_alpha_the_page_changed_during_the_search
  do
    local page4, q = build()
    local dim = PageDim.New()
    local terms = RowText.Terms("opacity")
    dim.apply(page4, terms)
    q.rowC:SetAlpha(0.8)
    dim.restore()
    assert(q.rowC:GetAlpha() == 0.8)
  end

  -- test_re_dim_refreshes_the_saved_alpha
  do
    local page5, q = build()
    local dim = PageDim.New()
    local terms = RowText.Terms("opacity")
    dim.apply(page5, terms)
    q.rowC:SetAlpha(0.5)
    dim.apply(page5, terms)
    assert(isDim(q.rowC))
    dim.restore()
    assert(q.rowC:GetAlpha() == 0.5)
  end

  -- test_float32_dim_alpha_still_counts_as_dimmed
  do
    local page6, q = build()
    local dim = PageDim.New()
    local terms = RowText.Terms("opacity")
    dim.apply(page6, terms)
    local realGetAlpha = rawget(q.rowC, "GetAlpha")
    rawset(q.rowC, "GetAlpha", function()
      return 0.3499
    end)
    dim.apply(page6, terms)
    dim.restore()
    rawset(q.rowC, "GetAlpha", realGetAlpha)
    assert(q.rowC:GetAlpha() == 0.4)
  end

  -- test_a_row_that_matches_again_gets_its_alpha_back
  do
    local page7, q = build()
    local dim = PageDim.New()
    dim.apply(page7, RowText.Terms("opacity"))
    dim.apply(page7, RowText.Terms("timestamps"))
    assert(q.rowC:GetAlpha() == 0.4 and isDim(q.rowB))
  end

  -- test_unordered_page_judges_each_row_alone
  do
    local page8, q = build(false)
    local r8 = PageDim.New().apply(page8, RowText.Terms("privacy"))
    assert(q.privacy:GetAlpha() == 1 and isDim(q.rowA))
    assert(r8.first == nil and r8.ordered == false and r8.matches == 1)
  end

  -- test_count_matches_ignores_keep_text
  do
    local page9 = build()
    assert(PageDim.CountMatches(page9, RowText.Terms("privacy")) > 0)
    assert(PageDim.CountMatches(page9, RowText.Terms("zzz")) == 0)
    assert(PageDim.CountMatches(page9, RowText.Terms("appearance")) == 0)
  end

  -- test_count_matches_reads_no_top
  do
    local page10, q = build()
    rawset(q.rowB, "GetTop", function()
      error("GetTop read")
    end)
    assert(PageDim.CountMatches(page10, RowText.Terms("opacity")) == 1)
  end

  -- test_apply_with_the_count_scan_reads_no_row_text_again
  do
    local page11, q = build()
    local terms = RowText.Terms("opacity")
    local count, scan = PageDim.CountMatches(page11, terms)
    local collect = RowText.Collect
    local calls = 0
    RowText.Collect = function(row)
      calls = calls + 1
      return collect(row)
    end
    local r11 = PageDim.New().apply(page11, terms, scan)
    RowText.Collect = collect
    assert(calls == 0, "row text read again " .. calls .. " times")
    assert(count == 1 and r11.matches == 2 and r11.first == q.privacy)
    assert(isDim(q.rowA) and q.rowB:GetAlpha() == 1)
  end
end
