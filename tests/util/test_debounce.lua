local Debounce = require("WhisperMessenger.Util.Debounce")

-- A C_Timer whose NewTimer queues callbacks until flushed; Cancel drops them.
local function queuedTimer()
  local timer = { queue = {}, delays = {} }
  function timer.NewTimer(seconds, callback)
    local handle = { cancelled = false }
    function handle.Cancel()
      handle.cancelled = true
    end
    timer.delays[#timer.delays + 1] = seconds
    timer.queue[#timer.queue + 1] = function()
      if not handle.cancelled then
        callback(handle)
      end
    end

    return handle
  end
  function timer.Flush()
    while #timer.queue > 0 do
      table.remove(timer.queue, 1)()
    end
  end

  return timer
end

local function counter()
  local calls = { n = 0 }
  function calls.fn()
    calls.n = calls.n + 1
  end

  return calls
end

local function test_only_the_last_schedule_runs_after_the_delay()
  local timer = queuedTimer()
  rawset(_G, "C_Timer", timer)
  local debounce = Debounce.New(0.15)
  local first, last = counter(), counter()
  debounce.schedule(first.fn)
  debounce.schedule(last.fn)
  assert(last.n == 0 and debounce.isPending(), "waits for the timer")
  timer.Flush()
  assert(first.n == 0 and last.n == 1)
  assert(timer.delays[1] == 0.15)
  assert(not debounce.isPending())
end

local function test_cancel_drops_the_pending_call()
  local timer = queuedTimer()
  rawset(_G, "C_Timer", timer)
  local debounce = Debounce.New(0.15)
  local calls = counter()
  debounce.schedule(calls.fn)
  debounce.cancel()
  assert(not debounce.isPending())
  timer.Flush()
  assert(calls.n == 0)
end

local function test_runs_at_once_without_a_timer()
  rawset(_G, "C_Timer", nil)
  local debounce = Debounce.New(0.15)
  local calls = counter()
  debounce.schedule(calls.fn)
  assert(calls.n == 1 and not debounce.isPending())
end

return function()
  local previousTimer = rawget(_G, "C_Timer")
  test_only_the_last_schedule_runs_after_the_delay()
  test_cancel_drops_the_pending_call()
  test_runs_at_once_without_a_timer()
  rawset(_G, "C_Timer", previousTimer)
end
