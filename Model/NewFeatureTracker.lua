local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local NewFeatures = ns.NewFeatures or require("WhisperMessenger.Core.NewFeatures")

-- Which of the listed new features this account has seen. Saved in the account
-- settings as seenNewFeatures = { [id] = true }. Until Configure runs, nothing
-- counts as unseen.
local NewFeatureTracker = {}

local listed = {}
local features = {}
local seen = nil

local function readSeen(settings, freshInstall)
  local saved = type(settings.seenNewFeatures) == "table" and settings.seenNewFeatures or {}
  local kept = {}
  for _, feature in ipairs(features) do
    -- A new player gets no labels: everything is new to them.
    if freshInstall or saved[feature.id] == true then
      kept[feature.id] = true
    end
  end
  return kept
end

-- settings: the account's saved settings, nil to forget them. featureList is
-- for tests; the shipped list is the default.
function NewFeatureTracker.Configure(settings, freshInstall, featureList)
  features = featureList or NewFeatures
  listed = {}
  for _, feature in ipairs(features) do
    listed[feature.id] = true
  end
  if settings == nil then
    seen = nil
    return
  end
  -- A fresh table: ids that left the list are dropped from the save.
  seen = readSeen(settings, freshInstall == true)
  settings.seenNewFeatures = seen
end

function NewFeatureTracker.IsListed(id)
  return id ~= nil and listed[id] == true
end

function NewFeatureTracker.IsUnseen(id)
  return seen ~= nil and NewFeatureTracker.IsListed(id) and not seen[id]
end

function NewFeatureTracker.UnseenOnPage(page)
  local ids = {}
  for _, feature in ipairs(features) do
    if feature.page == page and NewFeatureTracker.IsUnseen(feature.id) then
      ids[#ids + 1] = feature.id
    end
  end
  return ids
end

function NewFeatureTracker.PageHasUnseen(page)
  return #NewFeatureTracker.UnseenOnPage(page) > 0
end

function NewFeatureTracker.HasUnseen()
  for _, feature in ipairs(features) do
    if NewFeatureTracker.IsUnseen(feature.id) then
      return true
    end
  end
  return false
end

function NewFeatureTracker.MarkPageSeen(page)
  for _, id in ipairs(NewFeatureTracker.UnseenOnPage(page)) do
    seen[id] = true
  end
end

ns.NewFeatureTracker = NewFeatureTracker

return NewFeatureTracker
