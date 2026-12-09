-- The coordinator closes the window through its own close (which slides out at
-- a screen edge), counts a window sliding out as closed, and turns it back in
-- when asked to show it during that slide.
local WindowCoordinator = require("WhisperMessenger.Core.Bootstrap.WindowCoordinator")

-- A shown window whose close only starts a slide: it stays shown until
-- window.slideEnds().
local function build()
  local window = { frame = { shown = true }, refreshSelection = function() end, calls = {} }
  local hiding = false
  function window.frame:IsShown()
    return self.shown
  end
  function window.frame:Show()
    self.shown = true
  end
  function window.frame:Hide()
    self.shown = false
  end
  window.hideAnimated = function()
    hiding = true
    window.calls[#window.calls + 1] = "hideAnimated"
  end
  window.cancelHide = function()
    hiding = false
    window.calls[#window.calls + 1] = "cancelHide"
  end
  window.isHiding = function()
    return hiding
  end
  window.slideEnds = function()
    hiding = false
    window.frame:Hide()
  end
  local coord = WindowCoordinator.Create({
    runtime = { availabilityByGUID = {}, availabilityRequestedAt = {}, chatApi = {}, store = { conversations = {} } },
    buildContacts = function()
      return {}
    end,
    getWindow = function()
      return window
    end,
    isMythicRestricted = function()
      return false
    end,
    requestAvailability = function() end,
  })
  return window, coord
end

return function()
  -- test_hide_goes_through_the_windows_own_close
  do
    local window, coord = build()
    coord.setWindowVisible(false)
    assert(window.calls[1] == "hideAnimated", "the window's own close runs")
    assert(window.frame:IsShown(), "the close decides when the frame hides")
  end

  -- test_a_window_sliding_out_counts_as_closed
  do
    local window, coord = build()
    coord.setWindowVisible(false)
    assert(coord.isWindowVisible() == false, "closing counts as closed")
    window.slideEnds()
    assert(coord.isWindowVisible() == false, "and closed after")
  end

  -- test_show_during_the_slide_out_turns_it_back
  do
    local window, coord = build()
    coord.setWindowVisible(false)
    coord.setWindowVisible(true)
    assert(window.calls[2] == "cancelHide", "the slide out is cancelled")
    assert(coord.isWindowVisible() == true, "open again")
  end

  -- test_a_window_without_its_own_close_hides_at_once
  do
    local window, coord = build()
    window.hideAnimated, window.cancelHide, window.isHiding = nil, nil, nil
    coord.setWindowVisible(false)
    assert(not window.frame:IsShown(), "plain Hide")
    coord.setWindowVisible(true)
    assert(window.frame:IsShown(), "plain Show")
  end
end
