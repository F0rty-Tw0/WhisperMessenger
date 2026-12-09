local CompactSlideClock = require("tests.helpers.compact_slide_clock")

-- Drives the screen-edge window's slide in a CompactWindow case: the slide
-- ticks on a child of the window, which has an OnUpdate only while it runs.
local EdgeSlideRig = {}

-- The window's slide clock while it is running, else nil.
function EdgeSlideRig.clock(case)
  for _, created in ipairs(case.created) do
    if created:GetParent() == case.frame and created.scripts and created.scripts.OnUpdate then
      return created
    end
  end
  return nil
end

function EdgeSlideRig.running(case)
  return EdgeSlideRig.clock(case) ~= nil
end

function EdgeSlideRig.tick(case, frames)
  local clock = EdgeSlideRig.clock(case)
  assert(clock, "the edge slide is running")
  for _ = 1, frames do
    clock.scripts.OnUpdate(clock, 1 / 60)
  end
end

-- Plays a running slide to its end; nothing running is fine.
function EdgeSlideRig.finish(case)
  local clock = EdgeSlideRig.clock(case)
  if clock then
    CompactSlideClock.Finish(clock)
  end
end

-- The x of the window's top point.
function EdgeSlideRig.x(case)
  return case.frame.points[1][4]
end

return EdgeSlideRig
