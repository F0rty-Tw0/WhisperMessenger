local NewFeatures = require("WhisperMessenger.Core.NewFeatures")

-- Finds Blizzard's "New" labels in a fake frame tree, on a list that stays the
-- same when a release retires the shipped entries.
local NewFeatureRig = {}

local TEMPLATE = "NewFeatureLabelTemplate"
local FEATURES = {
  { id = "unreadCounts", page = "notifications" },
  { id = "lockWindowPosition", page = "behavior" },
  { id = "badgeColor", page = "appearance" },
  { id = "nearby", page = "chats" },
}

-- Refills the shipped list in place: the tracker holds that very table.
function NewFeatureRig.UseFirstFeatures()
  for index = #NewFeatures, 1, -1 do
    NewFeatures[index] = nil
  end
  for index, feature in ipairs(FEATURES) do
    NewFeatures[index] = { id = feature.id, page = feature.page }
  end
end

function NewFeatureRig.IsLabel(node)
  return node.template == TEMPLATE
end

-- Every "New" label below root, in build order.
function NewFeatureRig.LabelsBelow(root)
  local labels = {}
  local function walk(node)
    for _, child in ipairs(node.children or {}) do
      if NewFeatureRig.IsLabel(child) then
        labels[#labels + 1] = child
      end
      walk(child)
    end
  end
  walk(root)
  return labels
end

-- The label's anchor: the region it hangs on, that region's point, x and y.
function NewFeatureRig.Anchor(label)
  local _, region, point, x, y = label:GetPoint(1)
  return region, point, x, y
end

return NewFeatureRig
