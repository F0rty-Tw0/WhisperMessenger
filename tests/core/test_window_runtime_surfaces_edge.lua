-- Surfaces' screen-edge surface: built only with a side and compact layout,
-- seeded with the unread counts, and lit only once the window is fully closed.

local AnimatedFactory = require("tests.helpers.animated_factory")
local SurfacesRig = require("tests.helpers.surfaces_rig")

local build = SurfacesRig.build

return function()
  local function edgeBuild(settings, unread)
    return build(settings, {
      factory = AnimatedFactory.newAnimatedFactory(),
      buildContacts = function()
        return unread and { { channel = "WOW", unreadCount = unread } } or {}
      end,
    })
  end

  local function test_built_surface_is_seeded_with_current_counts()
    local surfaces = edgeBuild({ compactLayout = true, screenEdge = "left" }, 1)
    local edge = surfaces.ensureEdgeSurface()
    assert(edge ~= nil, "a side builds the edge surface")
    assert(edge.glow.pulse.animation.playing == true, "an unread whisper lights the glow at once")
    assert(surfaces.getEdgeSurface() == edge, "getEdgeSurface hands out the built one")
  end

  local function test_no_surface_without_a_side()
    local surfaces = edgeBuild({ compactLayout = true, screenEdge = "off" })
    assert(surfaces.ensureEdgeSurface() == nil, "screenEdge off builds nothing")
    assert(surfaces.getEdgeSurface() == nil, "and none is handed out")
  end

  local function test_no_surface_without_compact_layout()
    local surfaces = edgeBuild({ compactLayout = false, screenEdge = "left" })
    assert(surfaces.ensureEdgeSurface() == nil, "no compact window, no edge surface")
  end

  local function test_built_once()
    local surfaces = edgeBuild({ compactLayout = true, screenEdge = "left" })
    assert(surfaces.ensureEdgeSurface() == surfaces.ensureEdgeSurface(), "the second call returns the same table")
  end

  local function test_theme_refresh_reaches_the_edge_surface()
    local surfaces = edgeBuild({ compactLayout = true, screenEdge = "left" })
    local edge = surfaces.ensureEdgeSurface()
    local repaints = 0
    local original = edge.refreshTheme
    edge.refreshTheme = function(...)
      repaints = repaints + 1
      return original(...)
    end
    surfaces.refreshTheme()
    assert(repaints == 1, "the edge surface repaints once, got " .. repaints)
  end

  -- A window sliding shut still counts as open; the glow lights once the slide ends.
  local function test_the_glow_waits_for_the_close_slide()
    local surfaces, _, _, _, runtime = edgeBuild({ compactLayout = true, screenEdge = "left" }, 1)
    local sliding = true
    runtime.window = {
      frame = {
        IsShown = function()
          return false
        end,
      },
      isSliding = function()
        return sliding
      end,
    }
    local edge = surfaces.ensureEdgeSurface()
    assert(edge.glow.pulse.animation.playing ~= true, "no glow while the window slides shut")
    sliding = false
    edge.refresh()
    assert(edge.glow.pulse.animation.playing == true, "the glow lights after the slide")
  end

  test_built_surface_is_seeded_with_current_counts()
  test_no_surface_without_a_side()
  test_no_surface_without_compact_layout()
  test_built_once()
  test_theme_refresh_reaches_the_edge_surface()
  test_the_glow_waits_for_the_close_slide()
end
