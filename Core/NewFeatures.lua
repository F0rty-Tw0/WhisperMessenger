local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Features that carry Blizzard's "New" label in the settings until the player
-- has seen them. To announce one, add a line: its id is the setting's saved
-- key (or a free name when it has none), its page is the settings page it is
-- on. scripts/new_features.py writes `released` at release time and removes the
-- line at the first release more than 30 days later; it reads one entry per
-- line, so keep that form.
local NewFeatures = {
  { id = "unreadCounts", page = "notifications" },
  { id = "lockWindowPosition", page = "behavior" },
  { id = "badgeColor", page = "appearance" },
  { id = "nearby", page = "chats" },
}

ns.NewFeatures = NewFeatures

return NewFeatures
