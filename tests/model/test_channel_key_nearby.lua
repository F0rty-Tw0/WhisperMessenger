local ChannelKey = require("WhisperMessenger.Model.Identity.ChannelKey")

-- The Nearby chat has the fixed slug "nearby"; a player-made channel of the
-- same name keys as "c:nearby" and must never be taken for it.
return function()
  -- test_the_nearby_slug_is_nearby
  assert(ChannelKey.IsNearby("channel::arthas-area52::nearby") == true, "own slug is Nearby")

  -- test_custom_channels_are_not_nearby
  assert(ChannelKey.IsNearby("channel::arthas-area52::c:nearby") == false, "custom channel named nearby")
  assert(ChannelKey.IsNearby("channel::arthas-area52::c:x::nearby") == false, "custom channel name ending in ::nearby")

  -- test_other_channels_are_not_nearby
  assert(ChannelKey.IsNearby("channel::arthas-area52::trade") == false, "Trade")

  -- test_no_key_is_not_nearby
  assert(ChannelKey.IsNearby(nil) == false, "nil key")
end
