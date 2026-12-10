local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Draws a game-menu row's label in its own font. The game's menu pools its
-- row font strings behind a Compositor that throws on any read of SetFont
-- (Blizzard_Menu/Compositor.lua), so the row gets a Font object through
-- SetFontObject instead, one per face, size and outline. The pool resets each
-- string with SetFontObject on release, so other rows keep the menu font.
local MenuRowFont = {}

local fontObjects = {}
local fontCount = 0

local function fontFor(path, size, flags, base)
  local key = path .. "|" .. tostring(size) .. "|" .. tostring(flags)
  local font = fontObjects[key]
  if font then
    return font
  end
  local createFont = _G.CreateFont
  if type(createFont) ~= "function" then
    return nil
  end
  fontCount = fontCount + 1
  font = createFont("WhisperMessengerMenuRowFont" .. fontCount)
  -- Keep the menu font's colour and shadow; only the face changes.
  if base ~= nil and type(font.CopyFontObject) == "function" then
    font:CopyFontObject(base)
  end
  font:SetFont(path, size, flags)
  fontObjects[key] = font
  return font
end

-- Adds the initializer to a menu radio; runs after the radio's own one.
function MenuRowFont.Apply(radio, fontPath, label)
  if type(fontPath) ~= "string" or type(radio) ~= "table" or type(radio.AddInitializer) ~= "function" then
    return
  end
  radio:AddInitializer(function(frame)
    local fs = frame.fontString
    if not fs or type(fs.GetFont) ~= "function" or type(fs.SetFontObject) ~= "function" then
      return
    end
    local _, size, flags = fs:GetFont()
    if size == nil then
      return
    end
    local base = type(fs.GetFontObject) == "function" and fs:GetFontObject() or nil
    local font = fontFor(fontPath, size, flags, base)
    if not font then
      return
    end
    fs:SetFontObject(font)
    if type(fs.SetTextToFit) == "function" then
      fs:SetTextToFit(label)
    end
  end)
end

ns.MessengerWindowMenuRowFont = MenuRowFont
return MenuRowFont
