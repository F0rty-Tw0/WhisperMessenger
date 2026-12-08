-- A settable _G.GetTime plus a WoW-like OnUpdate tick for driver frames.
local FakeClock = {}

local now = 0
local saved
local installed = false

function FakeClock.Install(t)
  saved = rawget(_G, "GetTime")
  installed = true
  now = t or 0
  rawset(_G, "GetTime", function()
    return now
  end)
end

function FakeClock.Set(t)
  now = t
end

-- WoW runs OnUpdate only for visible frames.
function FakeClock.Tick(frame, elapsed)
  if not frame:IsVisible() then
    return
  end
  local onUpdate = frame:GetScript("OnUpdate")
  if onUpdate then
    onUpdate(frame, elapsed)
  end
end

function FakeClock.Uninstall()
  if not installed then
    return
  end
  rawset(_G, "GetTime", saved)
  saved = nil
  installed = false
end

return FakeClock
