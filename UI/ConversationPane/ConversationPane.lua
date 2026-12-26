local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView")

local TranscriptView = ns.ConversationPaneTranscriptView or require("WhisperMessenger.UI.ConversationPane.TranscriptView")
local HeaderView = ns.ConversationPaneHeaderView or require("WhisperMessenger.UI.ConversationPane.HeaderView")
local TranscriptSetup = ns.ConversationPaneTranscriptSetup or require("WhisperMessenger.UI.ConversationPane.TranscriptSetup")
local HeaderMenu = ns.ConversationPaneHeaderMenu or require("WhisperMessenger.UI.ConversationPane.HeaderMenu")
local EdgeFade = ns.ConversationPaneEdgeFade or require("WhisperMessenger.UI.ConversationPane.EdgeFade")
local ChannelContextMerger = ns.ConversationPaneChannelContextMerger or require("WhisperMessenger.UI.ConversationPane.ChannelContextMerger")
local TypingRow = ns.ConversationPaneTypingRow or require("WhisperMessenger.UI.ConversationPane.TypingRow")
local BottomBanner = ns.ConversationPaneBottomBanner or require("WhisperMessenger.UI.ConversationPane.BottomBanner")
local RequestBanner = ns.ConversationPaneRequestBanner or require("WhisperMessenger.UI.ConversationPane.RequestBanner")
local ReplyBanner = ns.ConversationPaneReplyBanner or require("WhisperMessenger.UI.ConversationPane.ReplyBanner")
local InfoStrip = ns.ConversationPaneInfoStrip or require("WhisperMessenger.UI.ConversationPane.InfoStrip")
local ThemeRefresh = ns.ConversationPaneThemeRefresh or require("WhisperMessenger.UI.ConversationPane.ThemeRefresh")
local ItemLinkColor = ns.UIHyperlinksItemLinkColor or require("WhisperMessenger.UI.Hyperlinks.ItemLinkColor")

local sizeValue = TranscriptView._sizeValue
local pointValue = TranscriptView._pointValue

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local applyColor = UIHelpers.applyColor
local ConversationPane = {}

local TRANSCRIPT_SCROLL_STEP = TranscriptView.TRANSCRIPT_SCROLL_STEP

-- Viewport-size and theme changes must re-lay-out the bubbles even though
-- no individual message changed; only a theme change rebuilds them.
local FORCE_RENDER = TranscriptView.FORCE_RENDER
local RELAYOUT_RENDER = TranscriptView.RELAYOUT_RENDER

ConversationPane.RenderTranscript = TranscriptView.RenderTranscript

local transcriptIsAtEnd = TranscriptView.IsAtEnd

ConversationPane.Refresh = function(view, selectedContact, conversation, status, noticeText)
  local selectedConversationKey = selectedContact and selectedContact.conversationKey or nil
  if view._selectedConversationKey ~= selectedConversationKey then
    TranscriptView.Reset(view.transcript)
  end
  view._selectedConversationKey = selectedConversationKey
  view._selectedContact = selectedContact
  view._conversation = conversation
  view._status = status
  view._isRequest = selectedContact ~= nil and selectedContact.isRequest == true
  HeaderView.Refresh(view, selectedContact, conversation, status)
  -- Pass classTag from selected contact so chat bubbles can use it as fallback
  -- when individual messages lack classTag (e.g., older BNet messages)
  view.transcript.fallbackClassTag = selectedContact and selectedContact.classTag or nil
  view.transcript.unreadDividerMessage = selectedContact and selectedContact.unreadDividerMessage or nil
  local isWhisper = selectedContact ~= nil and (selectedContact.channel == "WOW" or selectedContact.channel == "BN")
  view.transcript.seenReceipts = isWhisper
  -- Group/channel contacts carry the last sender's class, so only whispers lend it to names.
  view.transcript.senderFallbackClassTag = isWhisper and selectedContact.classTag or nil
  view.transcript.conversationContact = selectedContact
  -- The pause notice shows exactly while chat is locked: queued bubbles
  -- offer Send now only without it.
  view.transcript.chatLocked = (noticeText or "") ~= ""
  local isContextShown = view.isChannelContextShown == nil or view.isChannelContextShown() == true
  local messages = ChannelContextMerger.ForPane(conversation and conversation.messages or {}, selectedContact, conversation, isContextShown)
  ConversationPane.RenderTranscript(view.transcript, TypingRow.ForPane(view.transcript, messages, selectedContact))
  ConversationPane.SetNotice(view, noticeText)
  ConversationPane.RefreshActiveStatus(view, conversation and conversation.activeStatus or nil)
  if InfoStrip.Apply(view, selectedContact) then
    ConversationPane.Relayout(view, view._layoutWidth, view._layoutHeight)
  end
  return view
end

local refreshBottomBanner = BottomBanner.Refresh

function ConversationPane.SetNotice(view, noticeText)
  view._noticeText = noticeText or ""
  refreshBottomBanner(view)
end

-- replyTo: the open conversation's reply target, or nil.
function ConversationPane.SetReply(view, replyTo, onCancel)
  view._replyTo = replyTo
  view.replyBanner.setReply(replyTo, onCancel)
  refreshBottomBanner(view)
end

function ConversationPane.RefreshActiveStatus(view, activeStatus)
  view._activeStatusText = activeStatus and activeStatus.text or ""
  refreshBottomBanner(view)
end

function ConversationPane.SetLanguage(view)
  if view == nil then
    return
  end
  HeaderView.SetLanguage(view)
  view.requestBanner.setLanguage()
  view.replyBanner.setLanguage()
  -- Re-running Refresh re-resolves the localized status line (StatusLine.Build
  -- routes availability/class/faction labels through Localization on each call)
  -- so the header reflects the new language without waiting for the next
  -- selection change.
  if view._selectedContact ~= nil or view._conversation ~= nil then
    HeaderView.Refresh(view, view._selectedContact, view._conversation, view._status)
  end
  -- Bubble labels ("You", "Seen", "New messages") are localized when a
  -- bubble is built, so rebuild the visible ones in the new language.
  local transcript = view.transcript
  if transcript and transcript._allMessages then
    TranscriptView.RenderTranscript(transcript, transcript._allMessages, FORCE_RENDER)
  end
end

function ConversationPane.Create(factory, parent, selectedContact, conversation, options)
  options = options or {}
  local pane = factory.CreateFrame("Frame", nil, parent)
  local parentWidth = sizeValue(parent, "GetWidth", "width", 600)
  local parentHeight = sizeValue(parent, "GetHeight", "height", 420)
  pane:SetAllPoints(parent)

  -- Header

  local header = HeaderView.Create(factory, pane, selectedContact, {
    HEADER_HEIGHT = Theme.HeaderHeight(),
    nativeChrome = options.nativeChrome == true,
    onStartNewWhisper = options.onStartNewWhisper,
  })
  local headerFrame = header.headerFrame

  -- Transcript ScrollView (anchored below header)

  -- Flush with the header divider and the composer line; the transcript
  -- pads its own content.
  local transcriptHeight = parentHeight - Theme.HeaderHeight()
  local transcript = ScrollView.Create(factory, pane, {
    width = parentWidth - Theme.LAYOUT.TRANSCRIPT_HORIZONTAL_INSET,
    height = transcriptHeight,
    point = { "TOPLEFT", headerFrame, "BOTTOMLEFT", Theme.LAYOUT.TRANSCRIPT_LEFT_GUTTER, 0 },
    rightGutter = Theme.LAYOUT.TRANSCRIPT_HORIZONTAL_INSET - Theme.LAYOUT.TRANSCRIPT_LEFT_GUTTER,
    step = TRANSCRIPT_SCROLL_STEP,
  })
  transcript.factory = factory
  transcript.point = pointValue(transcript.scrollFrame, nil)
  transcript.width = sizeValue(transcript.scrollFrame, "GetWidth", "width", parentWidth - Theme.LAYOUT.TRANSCRIPT_HORIZONTAL_INSET)
  transcript.height = sizeValue(transcript.scrollFrame, "GetHeight", "height", transcriptHeight)
  TranscriptSetup.ConfigureTranscript(factory, transcript, parentWidth)

  -- Active status banner (above composer, shown for AFK/DND)

  local activeStatusBanner = pane:CreateFontString(nil, "OVERLAY", Theme.FONTS.system_text)
  activeStatusBanner:SetPoint("BOTTOMLEFT", pane, "BOTTOMLEFT", Theme.LAYOUT.TRANSCRIPT_LEFT_GUTTER, 4)
  activeStatusBanner:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -Theme.LAYOUT.TRANSCRIPT_LEFT_GUTTER, 4)
  activeStatusBanner:SetText("")
  applyColor(activeStatusBanner, Theme.COLORS.text_system)
  activeStatusBanner:Hide()

  -- Message-request banner (same slot; Accept / Delete the open contact)
  local view
  local requestBanner = RequestBanner.Create(factory, pane, {
    nativeChrome = options.nativeChrome == true,
    onAccept = function()
      if options.onAcceptRequest then
        options.onAcceptRequest(view._selectedContact)
      end
    end,
    onDelete = function()
      if options.onDeleteRequest then
        options.onDeleteRequest(view._selectedContact)
      end
    end,
  })

  view = {
    frame = pane,
    headerFrame = header.headerFrame,
    headerClassIcon = header.headerClassIcon,
    headerName = header.headerName,
    headerFactionIcon = header.headerFactionIcon,
    headerRelationship = header.headerRelationship,
    headerRelationshipIcon = header.headerRelationshipIcon,
    headerRelationshipHover = header.headerRelationshipHover,
    headerStatus = header.headerStatus,
    headerStatusDetail = header.headerStatusDetail,
    headerAddonBadge = header.headerAddonBadge,
    headerAddonBadgeButton = header.headerAddonBadgeButton,
    headerStatusDot = header.headerStatusDot,
    headerDivider = header.headerDivider,
    headerEmpty = header.headerEmpty,
    headerChannelChip = header.headerChannelChip,
    headerNote = header.headerNote,
    headerNoteHitArea = header.headerNoteHitArea,
    activeStatusBanner = activeStatusBanner,
    requestBanner = requestBanner,
    replyBanner = ReplyBanner.Create(factory, pane, { nativeChrome = options.nativeChrome == true }),
    transcript = transcript,
    infoStrip = InfoStrip.Create(factory, pane, headerFrame),
    _getContactInfoLines = options.getContactInfoLines,
    -- Native WoW HUD sits on Blizzard art a flat-colour fade would not match.
    edgeFade = EdgeFade.Attach(factory, pane, transcript),
    refreshTheme = function()
      ThemeRefresh.Apply(view)
      -- A font-size change resizes the header, so re-lay-out (which also
      -- re-renders) instead of only re-rendering. New colors and fonts
      -- need every bubble rebuilt.
      ConversationPane.Relayout(view, view._layoutWidth, view._layoutHeight, FORCE_RENDER)
    end,
  }

  view._layoutWidth = parentWidth
  view._layoutHeight = parentHeight
  HeaderView.Relayout(view, parentWidth)

  if type(options.onReact) == "function" then
    transcript.onReact = function(message, reactionKey)
      return options.onReact(view._selectedContact, message, reactionKey)
    end
  end

  TranscriptSetup.BindMessageActions(transcript, view, options.onMessageAction)
  -- The window's row actions: one table for the transcript, header and badge.
  local rowActions = options.rowActions or {}
  TranscriptSetup.BindPlayerMenu(transcript, view, rowActions)
  HeaderMenu.Bind(view.headerFrame, view, options)

  if type(options.canReact) == "function" then
    transcript.canReact = function(message)
      return options.canReact(view._selectedContact, message)
    end
  end

  -- Read by the header's addon badge button when the invite hint is clicked.
  if type(rowActions.onInviteContact) == "function" then
    view.onInviteContact = rowActions.onInviteContact
  end
  view.canInviteContact = rowActions.canInviteContact

  -- Item data that loads after a bubble drew (right after /reload) brings the
  -- link's quality colour; only a rebuild redraws unchanged bubbles.
  ItemLinkColor.Watch(view, function()
    if transcript._allMessages ~= nil then
      ConversationPane.RenderTranscript(transcript, transcript._allMessages, FORCE_RENDER)
    end
  end)

  view.hideEmptyHeader = options.hideEmptyHeader == true
  view.isChannelContextShown = options.isChannelContextShown
  ConversationPane.Refresh(view, selectedContact, conversation)
  return view
end

-- Resize the transcript scroll view to match new thread pane dimensions.
-- width, height: new threadPane dimensions
-- renderOptions: TranscriptView.FORCE_RENDER to rebuild every bubble;
-- defaults to a relayout that keeps bubbles whose width did not change.
function ConversationPane.Relayout(view, width, height, renderOptions)
  if view == nil then
    return
  end

  view._layoutWidth = width
  view._layoutHeight = height
  HeaderView.Relayout(view, width)
  if view.transcript == nil then
    return
  end
  -- Re-measured here: a width or font change can re-wrap the notice.
  local bannerOffset = BottomBanner.ReservedHeight(view)
  BottomBanner.StoreReserved(view, bannerOffset)
  -- The pane is dual-anchored in the live client, so its real height can
  -- differ from the window-derived metric; size the transcript to what the
  -- pane actually is so bubbles reach the composer instead of stopping short.
  local paneHeight = sizeValue(view.frame, "GetHeight", "height", height)
  local transcriptW = width - Theme.LAYOUT.TRANSCRIPT_HORIZONTAL_INSET
  local transcriptH = paneHeight - Theme.HeaderHeight() - bannerOffset - InfoStrip.HeightOf(view)
  local t = view.transcript
  local wasAtEnd = transcriptIsAtEnd(t)
  ScrollView.Resize(t, transcriptW, transcriptH)
  -- Re-render bubbles at the new size
  if t._allMessages then
    t._virtualForceEnd = wasAtEnd
    TranscriptView.RenderTranscript(t, t._allMessages, renderOptions or RELAYOUT_RENDER)
  end
end

ns.ConversationPane = ConversationPane

return ConversationPane
