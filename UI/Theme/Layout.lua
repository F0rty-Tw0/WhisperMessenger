local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Layout = {
  WINDOW_WIDTH = 900,
  WINDOW_HEIGHT = 580,
  WINDOW_MIN_WIDTH = 480,
  WINDOW_MIN_HEIGHT = 320,
  CONTACTS_WIDTH = 300,
  CONTACTS_MIN_WIDTH = 180,
  CONTENT_MIN_WIDTH = 340,
  CONTACTS_RESIZE_HANDLE_WIDTH = 8,
  -- Frame levels the divider handle sits above the contacts pane, so rail
  -- rows, badges and the chat pane's edge never cover it.
  CONTACTS_RESIZE_HANDLE_LEVEL_LIFT = 50,
  -- Collapsed contacts "rail": the contact icon plus, on each side, the gap
  -- an expanded row keeps left of its icon (CONTACT_ROW_LEFT_INSET +
  -- CONTACT_PADDING = 8). Under the Native WoW HUD the panel border sits
  -- inside that gap, as it does for expanded rows. While
  -- dragging the divider the pane becomes the rail below the collapse point
  -- and expands again past the expand point; the gap between them stops a
  -- jittery pointer flickering between the two.
  CONTACTS_RAIL_WIDTH = 50,
  CONTACTS_RAIL_COLLAPSE_BELOW = 110,
  CONTACTS_RAIL_EXPAND_ABOVE = 125,
  -- Compact layout: a portrait window the floating button rides on. The ride
  -- level keeps the button and its badge above the raised window (level 2000).
  COMPACT_WINDOW_WIDTH = 360,
  COMPACT_WINDOW_HEIGHT = 640,
  COMPACT_WINDOW_MIN_WIDTH = 352,
  COMPACT_WINDOW_MIN_HEIGHT = 420,
  COMPACT_RIDE_FRAME_LEVEL = 3000,
  COMPACT_RIDE_SECONDS = 0.24,
  -- The icon's spot on a window with no portrait of its own: centred this far
  -- from the top-left corner, like the Retail portrait. The title buttons
  -- start CLEARANCE further right to make room.
  COMPACT_ICON_SLOT_SIZE = 46,
  COMPACT_ICON_SLOT_X = 16,
  COMPACT_ICON_SLOT_Y = -6,
  COMPACT_ICON_SLOT_CLEARANCE = 40,
  COMPACT_SLIDE_SECONDS = 0.2,

  -- Screen edge: the compact window held against the left or right screen edge.
  SCREEN_EDGE_SHADE_WIDTH = 14,
  SCREEN_EDGE_GLOW_DEPTH = 48,
  SCREEN_EDGE_GLOW_CYCLE_SECONDS = 3,
  -- Docked Native HUD title row: buttons centred in it, then a gap and the
  -- inset bevel divider (its atlas is 3 px tall); the content starts below.
  SCREEN_EDGE_TITLE_ROW_HEIGHT = 26,
  SCREEN_EDGE_TITLE_GAP = 3,
  SCREEN_EDGE_DIVIDER_HEIGHT = 3,
  -- Room under the tabs in the docked window's bottom band (the native tab
  -- art reaches below its anchor); their tops hang from the band's divider.
  SCREEN_EDGE_TAB_BAND_PAD_BOTTOM = 10,

  TOP_BAR_HEIGHT = 24,
  CONTENT_PADDING = 16,
  COMPOSER_HEIGHT = 44,
  DIVIDER_THICKNESS = 1,

  -- Contacts search
  CONTACT_SEARCH_HEIGHT = 30,
  -- The search field floats inside the pane with a gap above the first row.
  CONTACT_SEARCH_MARGIN = 6,
  -- Horizontal inset of the search field (vertical gap uses the margin above).
  CONTACT_SEARCH_INSET_X = 4,
  CONTACT_SEARCH_CLEAR_BUTTON_SIZE = 18,

  -- Contact rows
  CONTACT_ROW_HEIGHT = 48,
  -- Rows grow with the font slider above the default size: three text lines
  -- (name, zone, preview) each need 1px per font px.
  CONTACT_ROW_GROWTH_PER_FONT_PX = 3,

  -- Filters page rows (keyword rules, ignored players): name over a smaller
  -- count line, so each grows 2px per font px above the default size.
  FILTER_ROW_HEIGHT = 36,
  FILTER_ROW_GROWTH_PER_FONT_PX = 2,
  CONTACT_ICON_SIZE = 34,
  CONTACT_FACTION_SIZE = 14,
  CONTACT_RELATIONSHIP_SIZE = 14,
  CONTACT_STATUS_SIZE = 10,
  CONTACT_PADDING = 6,
  -- Rows start this far in from the list's left edge.
  CONTACT_ROW_LEFT_INSET = 2,
  CONTACT_ACCENT_BAR_W = 2,
  -- Right column: time (~10) + 2 + pin 14 + 2 + remove 14 fits 48.
  CONTACT_ACTION_SIZE = 14,
  -- Name label top / preview bottom offsets relative to the class icon.
  CONTACT_NAME_OFFSET_Y = 1,
  CONTACT_PREVIEW_OFFSET_Y = -1,
  CONTACT_ACTION_SPACING = 4,

  -- Chat bubbles
  BUBBLE_MAX_WIDTH_PCT = 0.75,
  BUBBLE_PADDING_H = 12,
  BUBBLE_PADDING_V = 8,
  -- Native WoW HUD bubbles and pop-ups draw the tooltip border, whose inner edge sits
  -- this far in; their padding grows by it so content keeps the modern gap.
  NATIVE_BORDER_INSET = 4,
  BUBBLE_SPACING = 4,
  BUBBLE_GROUP_SPACING = 12,
  BUBBLE_ICON_SIZE = 24,
  MESSAGE_EDGE_INSET = 32,
  BUBBLE_ICON_GAP = 8,

  -- Date separators
  DATE_SEPARATOR_HEIGHT = 28,

  -- Scrollbar
  SCROLLBAR_WIDTH = 4,
  SCROLLBAR_WIDTH_HOVER = 6,
  -- Native WoW HUD: fits the classic scroll knob.
  SCROLLBAR_WIDTH_HUD = 12,
  -- Retail HUD: the minimal scrollbar's thumb width, for clients that can't
  -- report the atlas size.
  SCROLLBAR_WIDTH_RETAIL = 8,
  -- How far the Modern HUD bar moves into a caller's right gutter.
  SCROLLBAR_RETAIL_GUTTER = 5,
  SCROLLBAR_THUMB_MIN_H = 20,

  -- Composer
  -- One gutter on every side (input height is the strip
  -- minus both gutters), square buttons centered on the input, equal gaps.
  COMPOSER_GUTTER = 8,
  COMPOSER_BUTTON_SIZE = 26,
  COMPOSER_BUTTON_GAP = 4,

  -- Toggle icon
  ICON_SIZE = 42,
  ICON_BADGE_SIZE = 20,

  -- Header
  HEADER_HEIGHT = 56,
  -- The header grows with the font slider above the default size: three text
  -- rows (name, status, detail) each grow 1px per font px plus line leading.
  HEADER_GROWTH_PER_FONT_PX = 4,
  HEADER_ICON_SIZE = 32,
  HEADER_RELATIONSHIP_SIZE = 16,
  -- Gap between the class icon and the name / status text.
  HEADER_NAME_GAP = 10,
  HEADER_STATUS_DOT_SIZE = 8,

  -- Conversation pane transcript
  TRANSCRIPT_HORIZONTAL_INSET = 32,
  TRANSCRIPT_LEFT_GUTTER = 16,

  -- Title-bar button hit size under the Native WoW HUD; small chrome glyphs
  -- elsewhere (the conversation header) keep CHROME_BUTTON_ICON_SIZE.
  CHROME_BUTTON_SIZE = 22,
  CHROME_BUTTON_ICON_SIZE = 14,
  -- Every title-bar glyph; the Native WoW HUD's thinner title bar uses the
  -- smaller HUD size.
  TITLE_ICON_SIZE = 16,
  HUD_TITLE_ICON_SIZE = 14,
  -- Custom title bar: one hit size and gap for every button; the edge inset
  -- keeps the outer glyphs clear of the window edge on both sides.
  TITLE_BUTTON_SIZE = 24,
  TITLE_BUTTON_GAP = 4,
  TITLE_BAR_INSET_X = 3,

  -- Pane insets from the window edge (shared between initial Build and
  -- Relayout). The 1px window hairline is a BORDER texture on the
  -- window frame, so child panes would paint over it; inset by exactly 1.
  CONTACTS_PANE_LEFT_INSET = 1,
  CONTACTS_PANE_BOTTOM_LEFT_INSET = 1,
  CONTACTS_PANE_BOTTOM_INSET = 1,
  CONTENT_PANE_RIGHT_INSET = 1,
  CONTENT_PANE_BOTTOM_INSET = 1,
  -- Native WoW HUD: edges of the template's inset background (top edge is
  -- TOP_BAR_HEIGHT), plus the inset border width. Content sits inside both.
  HUD_INSET_LEFT = 4,
  HUD_INSET_RIGHT = 6,
  HUD_INSET_BOTTOM = 4,
  -- ponytail: assumed border width, not read from the template; tune in-game.
  HUD_CONTENT_INSET = 3,
  -- Top edge only, below TOP_BAR_HEIGHT (negative = tucks up under the
  -- title bar border). ponytail: tuned in-game from a screenshot.
  HUD_CONTENT_TOP_INSET = -1,
  -- Retail Native WoW HUD (ButtonFrameTemplate): content edges measured from
  -- the window's outer edges. The top clears the round portrait that hangs
  -- below the title bar, the depth Blizzard's own panels start their inset at.
  -- ponytail: read off Blizzard's template offsets, not measured; tune in-game.
  RETAIL_HUD_INSET_LEFT = 4,
  RETAIL_HUD_INSET_RIGHT = 6,
  RETAIL_HUD_INSET_TOP = 60,
  RETAIL_HUD_INSET_BOTTOM = 4,
  -- Native WoW HUD: the game draws a panel's border inside the panel, so
  -- scroll areas keep this far from its edges.
  -- ponytail: estimated from screenshots, not read from the atlas; tune in-game.
  HUD_PANEL_PADDING = 4,

  -- Status dot corner offset over icon (header + contact row)
  STATUS_DOT_CORNER_OFFSET = 2,

  -- Option buttons
  OPTION_BUTTON_HEIGHT = 30,
  OPTION_BUTTON_SPACING = 8,

  -- Settings panels (shared across Appearance/General/Behavior/Notification)
  SETTINGS_CONTROL_WIDTH = 350,
  SETTINGS_SLIDER_HEIGHT = 16,
  SETTINGS_LABEL_SPACING = 6,
  SETTINGS_SLIDER_ROW_SPACING = 32,
  SETTINGS_TOGGLE_ROW_SPACING = 16,
  -- The sample chat card at the top of Appearance. Fixed: hover previews
  -- never move the rows below it.
  PREVIEW_CARD_HEIGHT = 112,
  -- The standalone settings window: fixed size, its nav column, the level it
  -- keeps in either strata, and its gap from the messenger.
  SETTINGS_WINDOW_WIDTH = 720,
  SETTINGS_WINDOW_HEIGHT = 580,
  SETTINGS_NAV_WIDTH = 220,
  SETTINGS_WINDOW_FRAME_LEVEL = 3000,
  SETTINGS_WINDOW_GAP = 12,

  -- Misc
  MESSAGE_TIMESTAMP_GAP = 6,
}

ns.ThemeLayout = Layout
return Layout
