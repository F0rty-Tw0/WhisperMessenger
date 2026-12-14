-- WidgetPreview is the Widget settings page's preview row: Idle and Unread
-- samples drawn from the saved look, with one hovered option on top.
local AnimatedFactory = require("tests.helpers.animated_factory")
local WidgetPreview = require("WhisperMessenger.UI.MessengerWindow.IconSettings.WidgetPreview")
local Options = require("WhisperMessenger.UI.MessengerWindow.IconSettings.Options")
local SquareLook = require("WhisperMessenger.UI.ToggleIcon.SquareLook")
local IconBorder = require("WhisperMessenger.UI.ToggleIcon.IconBorder")
local UIHelpers = require("WhisperMessenger.UI.Helpers")
local Localization = require("WhisperMessenger.Locale.Localization")

local EPSILON = 1e-6

local function build(config)
  local factory = AnimatedFactory.newAnimatedFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local preview = WidgetPreview.Create(factory, parent, config or {})
  return preview, factory, parent
end

local function idleTexture(preview)
  return preview.samples.idle.face.art.background.texturePath
end

local function fireHooks(frame, event)
  local hooks = assert(frame._hookScripts and frame._hookScripts[event], "hooks for " .. event)
  for _, fn in ipairs(hooks) do
    fn(frame)
  end
end

return function()
  -- test_resolves_nil_config_like_the_real_widget
  do
    local preview = build({})
    local look = preview.resolvedLook()
    local expected = {
      iconSize = Options.DEFAULTS.iconSize,
      showUnreadBadge = true,
      badgePulse = true,
      iconDesaturated = true,
      iconBackground = true,
      iconBorder = true,
      iconBorderThemed = true,
      widgetShape = "circle",
      widgetTransparency = 0,
    }
    for key, value in pairs(expected) do
      assert(look[key] == value, "test_resolves_nil_config_like_the_real_widget: " .. key .. " got " .. tostring(look[key]))
    end
  end

  -- test_false_and_square_config_resolve
  do
    local preview = build({ iconBackground = false, widgetShape = "square", widgetTransparency = 0.5 })
    local look = preview.resolvedLook()
    assert(look.iconBackground == false, "test_false_and_square_config_resolve: iconBackground")
    assert(look.widgetShape == "square", "test_false_and_square_config_resolve: widgetShape")
    assert(look.widgetTransparency == 0.5, "test_false_and_square_config_resolve: widgetTransparency")
  end

  -- test_on_change_look_key_updates_samples
  do
    local preview = build({})
    preview.onChange("widgetTransparency", 0.3)
    local alpha = preview.samples.idle.frame:GetAlpha()
    assert(math.abs(alpha - 0.7) < EPSILON, "test_on_change_look_key_updates_samples: got " .. tostring(alpha))
  end

  -- test_on_change_other_key_ignored
  do
    local preview = build({})
    preview.hoverOption("widgetShape", "square")
    preview.onChange("widgetStrata", "LOW")
    assert(preview.resolvedLook().widgetShape == "square", "test_on_change_other_key_ignored: override kept")
  end

  -- test_hover_option_previews_without_saving
  do
    local preview = build({})
    local circle = idleTexture(preview)
    preview.hoverOption("widgetShape", "square")
    assert(idleTexture(preview) == SquareLook.SQUARE_TEXTURE, "test_hover_option_previews_without_saving: square on hover")
    preview.clearHover()
    assert(idleTexture(preview) == circle, "test_hover_option_previews_without_saving: circle after clear")
    assert(circle ~= SquareLook.SQUARE_TEXTURE, "test_hover_option_previews_without_saving: circle is not square")
  end

  -- test_hover_nil_clears
  do
    local preview = build({})
    local circle = idleTexture(preview)
    preview.hoverOption("widgetShape", "square")
    preview.hoverOption("widgetShape", nil)
    assert(idleTexture(preview) == circle, "test_hover_nil_clears")
  end

  -- test_change_clears_override_without_jump
  do
    local preview = build({})
    preview.hoverFlip("iconBackground")
    assert(preview.resolvedLook().iconBackground == false, "test_change_clears_override_without_jump: flipped on hover")
    preview.onChange("iconBackground", false)
    assert(preview.resolvedLook().iconBackground == false, "test_change_clears_override_without_jump: saved after click")
    preview.clearHover()
    assert(preview.resolvedLook().iconBackground == false, "test_change_clears_override_without_jump: kept after leave")
  end

  -- test_on_change_look_key_clears_override
  do
    local preview = build({})
    preview.hoverOption("widgetShape", "square")
    preview.onChange("widgetTransparency", 0.3)
    assert(preview.resolvedLook().widgetShape == "circle", "test_on_change_look_key_clears_override")
  end

  -- test_hover_flip_previews_opposite
  do
    local preview = build({})
    local badge = preview.samples.unread.face.badgeResult.frame
    assert(badge:IsShown() == true, "test_hover_flip_previews_opposite: badge shown before hover")
    preview.hoverFlip("showUnreadBadge")
    assert(badge:IsShown() ~= true, "test_hover_flip_previews_opposite: badge hidden on hover")
  end

  -- test_row_hide_clears_hover
  do
    local preview = build({})
    local circle = idleTexture(preview)
    preview.hoverOption("widgetShape", "square")
    preview.row:Hide()
    assert(idleTexture(preview) == circle, "test_row_hide_clears_hover")
  end

  -- test_row_show_restarts_pulse
  do
    local preview = build({})
    local animation = assert(preview.samples.unread.face.pulseGlow.animation, "pulse animation")
    assert(animation.playing == true, "test_row_show_restarts_pulse: playing after Create")
    preview.row:Hide()
    animation.playing = false
    preview.row:Show()
    assert(animation.playing == true, "test_row_show_restarts_pulse: playing again after Show")
  end

  -- test_hover_toggle_hooks_row_and_dot
  do
    local preview, factory, parent = build({})
    local toggle = UIHelpers.createToggleRow(factory, parent, "Show border", true, {}, { width = 350 }, nil, { "Show border", "tip" })
    WidgetPreview.HoverToggle(toggle, "iconBorder", preview)
    fireHooks(toggle.row, "OnEnter")
    assert(preview.resolvedLook().iconBorder == false, "test_hover_toggle_hooks_row_and_dot: row enter flips")
    fireHooks(toggle.row, "OnLeave")
    assert(preview.resolvedLook().iconBorder == true, "test_hover_toggle_hooks_row_and_dot: row leave clears")
    fireHooks(toggle.dot, "OnEnter")
    assert(preview.resolvedLook().iconBorder == false, "test_hover_toggle_hooks_row_and_dot: dot enter flips")
  end

  -- test_hover_toggle_keeps_tooltip_script
  do
    local preview, factory, parent = build({})
    local toggle = UIHelpers.createToggleRow(factory, parent, "Show border", true, {}, { width = 350 }, nil, { "Show border", "tip" })
    local tooltipScript = assert(toggle.row.scripts.OnEnter, "tooltip OnEnter script")
    WidgetPreview.HoverToggle(toggle, "iconBorder", preview)
    assert(toggle.row.scripts.OnEnter == tooltipScript, "test_hover_toggle_keeps_tooltip_script")
  end

  -- test_set_language_relabels
  do
    local preview = build({})
    Localization.Configure({ language = "ruRU" })
    preview.setLanguage()
    local caption = preview.caption.text
    local idle = preview.idleLabel.text
    local unread = preview.unreadLabel.text
    Localization.Configure({ language = "enUS" })
    assert(
      caption == "Наведите курсор на вариант, чтобы посмотреть его.",
      "test_set_language_relabels: caption " .. tostring(caption)
    )
    assert(idle == "Ожидание", "test_set_language_relabels: idle " .. tostring(idle))
    assert(unread == "Непрочитанные", "test_set_language_relabels: unread " .. tostring(unread))
  end

  -- test_height_sums_caption_box_and_label
  do
    local preview = build({})
    -- Unequal line heights, so dropping either text term changes the sum.
    preview.caption.lineHeight = 30
    preview.idleLabel.lineHeight = 12
    preview.setLanguage()
    local expected = preview.caption:GetStringHeight()
      + WidgetPreview.CAPTION_GAP
      + WidgetPreview.SAMPLE_BOX
      + WidgetPreview.LABEL_GAP
      + preview.idleLabel:GetStringHeight()
    assert(preview.height == expected, "test_height_sums_caption_box_and_label: got " .. tostring(preview.height) .. ", want " .. expected)
  end

  -- test_row_takes_the_preview_height
  do
    local preview = build({})
    local _, height = preview.row:GetSize()
    assert(height == preview.height, "test_row_takes_the_preview_height: got " .. tostring(height))
  end

  -- test_row_is_ignored_by_search
  do
    local preview = build({})
    assert(preview.row._wmSearchIgnore == true, "test_row_is_ignored_by_search: samples are not searchable rows")
  end

  -- test_sample_box_fits_the_largest_icon_with_its_rim
  do
    local rimSide = Options.ICON_SIZE_MAX * IconBorder.RIM_SCALE
    assert(
      WidgetPreview.SAMPLE_BOX >= rimSide,
      "test_sample_box_fits_the_largest_icon_with_its_rim: box " .. WidgetPreview.SAMPLE_BOX .. ", rim " .. rimSide
    )
  end
end
