local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Where the modern and Native WoW HUD tab strips hang: below the window with
-- the screen clamp stretched over them, or inside it at a screen edge.
local TabHang = {}

-- Returns applyClamp(shown): stretches the window's clamp over the strip. Only
-- its own bottom inset is restored when they hide; the other edges are not ours,
-- so they are read at each call.
function TabHang.BindClamp(window, hangHeight)
  if not (window.SetClampRectInsets and window.GetClampRectInsets) then
    return function(_shown) end
  end
  local _, _, _, bottom = window:GetClampRectInsets()
  return function(shown)
    local left, right, top = window:GetClampRectInsets()
    window:SetClampRectInsets(left, right, top, shown and bottom - hangHeight or bottom)
  end
end

-- Hangs the strip below the window (left px in, overlap px up), or inside, bottom px up from its bottom edge.
function TabHang.Hang(frame, window, left, overlap, inside, bottom)
  frame:ClearAllPoints()
  if inside then
    frame:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", left, bottom or 0)
    frame:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, bottom or 0)
    return
  end
  frame:SetPoint("TOPLEFT", window, "BOTTOMLEFT", left, overlap)
  frame:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", 0, overlap)
end

-- After TabLayout.BindController: the clamp follows toggle.setShown while the strip hangs;
-- toggle.setInside(true, bottom) (window at a screen edge) moves it inside, with no clamp.
function TabHang.BindHang(toggle, frame, window, left, overlap, hangHeight)
  local applyClamp = TabHang.BindClamp(window, hangHeight)
  local inside = false
  toggle.overlap = overlap
  local setShown = toggle.setShown
  toggle.setShown = function(shown)
    setShown(shown)
    applyClamp(shown and not inside)
  end
  toggle.setInside = function(nextInside, bottom)
    inside = nextInside == true
    TabHang.Hang(frame, window, left, overlap, inside, bottom)
    applyClamp(frame:IsShown() and not inside)
  end
end

ns.ContactsListTabHang = TabHang
return TabHang
