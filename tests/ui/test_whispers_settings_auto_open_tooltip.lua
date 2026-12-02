local ToggleSpecs = require("WhisperMessenger.UI.MessengerWindow.WhispersSettings.ToggleSpecs")

-- A player asked for a way to open the messenger from a typed /w Name; the
-- setting already does it but its tooltip only spoke of sending a whisper.

local function findSpec(key)
  for _, spec in ipairs(ToggleSpecs.Build({}, function() end)) do
    if spec.key == key then
      return spec
    end
  end
  return nil
end

return function()
  -- test_outgoing_auto_open_tooltip_names_typing_slash_w
  local spec = findSpec("autoOpenOutgoing")
  assert(spec ~= nil, "the outgoing auto-open toggle exists")
  local description = spec.tooltipLines[2]
  assert(
    type(description) == "string" and string.find(description, "/w Name", 1, true) ~= nil,
    "the tooltip names /w Name, got " .. tostring(description)
  )
end
