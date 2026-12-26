local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Guards = {}

-- For preview cards and opens the player did not start. The buttons and key
-- bindings that toggle the messenger work everywhere and never ask this.
function Guards.IsContentRestricted(runtime)
  return runtime.isCompetitiveContent() or runtime.isMythicLockdown()
end

-- Same rule as AutoOpenHooks: content restrictions always refuse; combat
-- refuses only a cold open, so a player mid-conversation is not stranded.
function Guards.IsRefused(runtime)
  if Guards.IsContentRestricted(runtime) then
    return true
  end
  local inCombat = type(_G.InCombatLockdown) == "function" and _G.InCombatLockdown() == true
  return inCombat and not runtime.isWindowVisible()
end

-- Public functions return a boolean and never throw: an internal error is false.
function Guards.Wrap(fn)
  return function(...)
    local ok, result = pcall(fn, ...)
    return ok and result == true
  end
end

function Guards.IsNonEmptyString(value)
  return type(value) == "string" and string.find(value, "%S") ~= nil
end

-- Records who made a successful public call. Internal paths run with no
-- apiCaller and own nothing.
function Guards.Claim(runtime, kind, key)
  local registry = runtime.addonIntegrations
  if registry == nil or type(runtime.apiCaller) ~= "string" then
    return
  end
  registry.claim(kind, key, runtime.apiCaller)
end

ns.PublicApiGuards = Guards
return Guards
