local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Runs a callback once its caller has gone quiet for a delay: each schedule
-- drops the one before. Without C_Timer.NewTimer it runs at once.
local Debounce = {}

function Debounce.New(seconds)
  local pending = nil
  local debounce = {}

  function debounce.cancel()
    if pending ~= nil then
      pending:Cancel()
      pending = nil
    end
  end

  function debounce.isPending()
    return pending ~= nil
  end

  function debounce.schedule(callback)
    debounce.cancel()
    local timer = _G.C_Timer
    if type(timer) ~= "table" or type(timer.NewTimer) ~= "function" then
      callback()

      return
    end
    local scheduled
    -- Only the newest timer may run the callback.
    local function fire()
      if pending ~= scheduled then
        return
      end
      pending = nil
      callback()
    end
    scheduled = timer.NewTimer(seconds, fire)
    pending = scheduled
  end

  return debounce
end

ns.Debounce = Debounce
return Debounce
