local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Features that carry Blizzard's "New" label in the settings until the player
-- has seen them. To announce one, add a line: its id is the setting's saved
-- key (or a ready-made filter rule's id, or a free name when it has none), its
-- page is the settings page it is on. scripts/new_features.py writes `released` at release time and removes the
-- line at the first release more than 30 days later; it reads one entry per
-- line, so keep that form.
local NewFeatures = {
  { id = "portalSellers", page = "filters" },
  { id = "lockpickingOffers", page = "filters" },
  { id = "buyers", page = "filters" },
  { id = "ruleExceptions", page = "filters" },
  { id = "widgetPreviewGuild", page = "whispers" },
  { id = "playSoundOnGuild", page = "notifications" },
  { id = "guildSound", page = "notifications" },
  { id = "unreadCounts", page = "notifications", released = "2026-12-24" },
  { id = "lockWindowPosition", page = "behavior", released = "2026-12-24" },
  { id = "badgeColor", page = "appearance", released = "2026-12-24" },
  { id = "nearby", page = "chats", released = "2026-12-24" },
}

ns.NewFeatures = NewFeatures

return NewFeatures
