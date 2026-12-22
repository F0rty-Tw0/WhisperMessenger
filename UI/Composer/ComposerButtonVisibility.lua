local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Shows and hides the composer's optional buttons. A real change lays the row
-- out again and tells the gamepad navigation.
local ComposerButtonVisibility = {}

-- onNavTargetsChanged: optional.
function ComposerButtonVisibility.Create(launchers, relayout, onNavTargetsChanged)
  local function afterChange(changed)
    if not changed then
      return
    end
    relayout.refresh()
    if onNavTargetsChanged then
      onNavTargetsChanged()
    end
  end

  return {
    setEmojiButtonShown = function(shown)
      afterChange(launchers.setEmojiShown(shown == true))
    end,
    setSpeechShown = function(shown)
      afterChange(launchers.setSpeechShown(shown == true))
    end,
  }
end

ns.ComposerButtonVisibility = ComposerButtonVisibility
return ComposerButtonVisibility
