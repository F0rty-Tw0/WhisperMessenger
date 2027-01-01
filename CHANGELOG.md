# Changelog

Player-friendly release notes for WhisperMessenger. This file covers the current 2.x series; older series live in [archive/changelog/](archive/changelog/).

All releases: **2.2.x (current)** · [2.1.x](archive/changelog/2.1.md) · [2.0.x](archive/changelog/2.0.md) · [1.4.x](archive/changelog/1.4.md) · [1.3.x](archive/changelog/1.3.md) · [1.2.x](archive/changelog/1.2.md) · [1.1.x](archive/changelog/1.1.md) · [1.0.x](archive/changelog/1.0.md) · [0.1.x](archive/changelog/0.1.md)

## [Unreleased]

- The messenger window, the widget and the settings window now remember their spot, the window's size and whether its contact list is collapsed for each Edit Mode layout, so switching layouts or specs brings each one back to its own. A new or renamed layout opens where you last placed them. "Same position on every character" still uses one spot for every layout.
- Choose a sound for unread guild messages in Settings → Notifications. Guild sounds are off by default.
- In Settings → Whispers, turn on “Show guild messages in the preview” to see new guild messages in the widget's preview, next to your whispers. The newest message shows, and a click opens that chat. It is off by default.
- Press Ctrl+G to open or close Guild. You can change the shortcut under Key Bindings → Whisper Messenger.
- Keyword filters, including the ready-made ones, now also hide matching says and yells, in Nearby and in the game's chat.
- The ready-made filter "WTS / WTB / LFW" is now "WTS / LFW": it still hides sellers, but people who want to buy show again. To hide them too, turn on the new "WTB" filter.
- The ready-made filters for profession sellers, portal sellers and lockpicking offers no longer hide people who are looking for one of those services.
- Your own filter rules can now have exceptions: put a minus in front of a word, and lines with that word stay visible.
- Three new ready-made filters: "Portal sellers", "Lockpicking offers" and "WTB" (people who want to buy). All are off by default; turn them on in Settings → Filters.
- Fixed: the ready-made "Guild recruitment" filter now also hides guild ads that never say "recruit", such as "<Guild> needs you for our raid team" or "openings for all roles", ads that recruit without naming a guild, and ads in Spanish, French, German, Italian, Polish, Romanian, Czech and Swedish. If you changed that filter's words yourself, your words stay.
- Fixed: joining a party, raid or instance group now opens its chat in the Groups tab right away, so you can write the first message. Before, the chat only appeared once a first message had been sent. If nobody writes, it goes away when you leave.
- Fixed: Guild chat stays editable during login. Messages, unread counts and drafts follow your guild when its name becomes available.
- Fixed: text you typed in guild chat for your old guild no longer goes to your new guild when you press Enter right after changing guilds. It stays in the message box.
- Fixed: The whisper preview now goes away once you have read or answered that whisper in the game's own chat.
- Fixed: clicking a message preview now always opens the chat it shows, even if another message arrives at that moment.
- Fixed: when someone sends you the same message twice in a row, the message preview now stays up for its full time after the second one.
- The game now loads the addon much faster the first time you log in after installing or updating it.
- Twitch Emotes: emotes in chat bubbles are now about twice as big, so they are easier to see. The chat list, tooltips and message previews keep the small size.
- Fixed: a whisper from a Pandaren, Dracthyr or Earthen no longer marks that player as your own faction when the messenger does not know theirs.
- Fixed: item links from Battle.net friends no longer stay white in the chat list and on the widget's message preview after a login or reload. They get their quality color as soon as the game has loaded the item.
- Fixed: after you turned group chats off on one character, another character last used on the Groups tab opened on that hidden tab, and a whisper you opened there went blank and stayed unread when the next message came in.
- When the person you're whispering is typing, a "…" bubble with their name and picture now appears at the end of the chat, like on a phone, instead of "typing…" at the top. It matches the look you use, and their message takes its place when it arrives. The top of the chat keeps showing whether they're online.
- Fixed: the sign that someone is typing no longer stays on after they stop.

## [2.2.5] - 2026-12-24

- New Notifications settings choose where unread numbers show, separately for whispers, guild, party/raid/instance chats and communities: hidden, in the chat list, or everywhere, which adds the widget and the minimap button. Mentions of your name in group chats still show in the list.
- New Behavior setting: Lock window position keeps the messenger from being moved or resized by accident.
- Fixed: opening the messenger on another chat or an addon page no longer marks the whisper you had open last as read, or tells that player you have seen a new message you have not looked at yet.
- New Appearance setting: Unread Badge Colors lets you pick the color of the circle and the number on unread badges.
- Fixed: new guild, officer, party, raid, instance and community messages now stay unread when you close the messenger with that chat selected, or while settings or an addon panel are open.
- Fixed: a message in Trade or another channel chat that mentions your name now stays unread when the messenger is closed with that channel selected.
- Fixed: with the messenger set to hide in combat, messages you got during the fight are now marked as read when it comes back on that chat.
- Fixed: when you switch to a tab with no chat open, new messages in the chat you left now stay unread, also after you close settings or an addon panel there.
- Fixed: turning off group chats, message requests or your last channel while that tab is open no longer marks the whisper you had open last as read.
- New Nearby chat in the Channels tab collects what players around you say and yell, with yells in red. Answer with say, or press the button by the text box to yell. It is on after the update; turn it off in the Chats settings.
- New settings now carry the game's glowing "New" label, on the option, on its settings page and on the gear button, until you have seen them.

## [2.2.4] - 2026-12-16

- Fixed: on WoW: Forever, the game listed Whisper Messenger as incompatible after the last update.
- Settings now open in their own window next to the chat window, so the chat window no longer moves or hides your chats while you change settings. Closing the chat window leaves the settings open (they still close when a Mythic+ key starts).
- The Appearance settings now show a sample chat at the top, drawn in your current theme, bubble colors and font. Point at a theme, bubble color, font, outline or text color to see it on the sample before you pick it.
- Theme, bubble color and text color buttons now show small color dots with a light ring, so even dark colors stand out on red buttons, each outline button is drawn in its outline, and each font in the font list is drawn in that font.
- Moving the "Window Opacity (Inactive)" slider now dims the chat window for a moment, so you can see the new opacity right away.
- The Widget settings page shows two sample widgets at the top, one idle and one with unread messages. They follow your choices, and hovering a shape or a switch previews it before you click.
- Fixed: with the game's "New Whispers" option set to New Tab, the game's chat no longer jumps to an empty whisper tab when you whisper someone (it stays on the chat tab you had open), and those empty tabs no longer pile up: they close by themselves.
- New option in Behavior settings: send a quick reply the moment you pick it, without pressing Enter.
- Fixed: items a Battle.net friend links now show their quality color in the message preview on the widget and in the chat list too, not only in the chat itself.
- Fixed: players of your own faction no longer show as "Wrong Faction" or "X-Faction" when the game or the addon is set to a language other than English, and their faction icon shows again. Chats saved before this update are repaired when you log in.
- The settings window has a search box: type a word and the matching options stand out while the rest fade; pages with no match grey out.

## [2.2.2] - 2026-12-10

- Fixed: items linked by a Battle.net friend now show in their quality color (green, blue, purple…) instead of plain white.
- Fixed: on WoW: Forever with a controller, reporting a player from their contact's right-click menu could fail after you filled in the report with "Report type only valid on chat lines". The report now points at their latest whisper to you, and never at an older message from someone else.
- Fixed: typing /ginvite in the message box no longer triggers a "blocked action" error. Like /use, the command now opens in a copy box for you to paste into the game's chat.
- The "Auto-open on outgoing whisper" setting now says it also opens the messenger when you type /w Name in the game's chat.
- Fixed: shift-clicking a quest in Questie's quest tracker while you're typing in the messenger now links it into the message box, instead of sharing the quest with your group.
- Player levels now show by default, for everyone. If you'd rather not see them, turn off "Show player levels" in Settings → General.
- New "Delete all" button in the messenger's title bar: deletes every chat on the tab you're looking at, after asking first. Pinned chats are kept.
- New Appearance option "Screen edge": with Compact window on, the window sits against the left or right edge of your screen at full height and slides in and out of it. While it is closed, the edge glows softly for unread whispers, in your theme's color. The glow can be turned off with "Edge glow". Screen edge shows only while Compact window is on, and Edge glow only once you pick an edge.
- The Screen edge window now slides in and out the same way as the rest of the messenger, instead of a blank panel followed by a fade.
- Fixed: with Screen edge on, a tab added by another addon (like Craft Alert) no longer covers the tabs at the bottom of the window.
- If you use the Twitch Emotes addon (and packs like GIGA), its emotes now show in your messages, chat list, tooltips and message previews, sized like the messenger's emojis, and wide emotes shrink to fit the bubble. Turn it off with "Show Twitch emotes" in Settings → Appearance.
- Twitch Emotes: the emoji picker now lists your Twitch emotes under a "Twitch Emotes" heading below the emojis, five rows at a time. Scroll the mouse wheel over them to see more, and click one to add it to your message.
- Twitch Emotes: type a colon and a few letters (like :ka) to get emote suggestions above the message box. While the list is open, Enter or Tab picks the highlighted emote instead of sending, the arrow keys move the highlight, and Escape closes the list.
- Twitch Emotes: animated emotes now play in your chat bubbles. They stay still if you turned animation off in Twitch Emotes.

## [2.2.1] - 2026-12-03

- Updated for the latest World of Warcraft patch (interface 120105 → 120107).
- Fixed: when the game says a player you whispered is not playing, they now show as offline right away, instead of staying online for a few minutes after your last conversation.
- Fixed: with "Deselect chat input after sending" on, Enter now opens the game's chat out of combat unless your mouse is over the messenger.
- Pressing Enter in an empty message box now takes the cursor out of it, like the game's own chat.
- Fixed: on WoW: Forever with a controller, a contact's right-click menu was missing Invite, Suggest Invite and Request Invite. The menu now shows the same one the game would.

## [2.2.0] - 2026-11-27

- On WoW: Forever, you can now use the messenger with a controller: move through your chats and buttons, scroll the chat, and press B to close.
- On WoW: Forever, the settings pages now work with a controller, including picking a choice from a drop-down list with the D-pad, however long the list is.
- On WoW: Forever, pop-up pickers and dialogs now work with a controller.
- On WoW: Forever with a controller, press A on the message box to start typing and A again to send; B leaves the message box. A small hint shows both buttons. Typing itself still needs an on-screen keyboard or a real one.
- On WoW: Forever with a controller, sliders now have − and + buttons (the D-pad stops on those, so pressing A can no longer make a slider jump) and the blocked players list has up and down buttons; they show only while the game's controller mode is on. The D-pad moves across the title bar, the settings list and the Whispers / Groups tabs in the order you see them, and on a settings page up and down go through its controls row by row, left and right stay in the row, and left from the first control goes back to the page's name in the list.
- On WoW: Forever with a controller, press X on a contact, a message or the chat header to open its menu.
- Fixed: on WoW: Forever with the game's controller mode on, right-clicking a contact, a message or a player name in a chat no longer causes "Interface action failed" in combat or blocks the Group Finder afterwards. Whisper Messenger shows its own menu there while controller mode is on; with the mouse, the game's usual menus are back.
- Fixed: on WoW: Forever with the game's controller mode on, settings drop-down lists open WhisperMessenger's own list (in the game's style under the Native look), so they no longer interfere with other game menus or the controller's back button. Under the Native look, the game's usual drop-down lists come back when you play with the mouse.
- Fixed: on WoW: Forever with the game's controller mode on, the New Whisper button no longer stops the controller from working or causes "Interface action failed" until a reload. It asks for the name in Whisper Messenger's own pop-up there.
- Fixed: the What's New title no longer runs under the scrollbar when the window is narrow; it drops the date, and if it still doesn't fit it ends in "...".
- Fixed: on WoW: Forever under the Native look, the settings drop-down lists are no longer see-through, and the chosen option is marked with a check in gold text.
- Fixed: on WoW: Forever, some settings drop-down lists no longer open as an empty box.
- Fixed: a drop-down list near the bottom of a settings page is no longer cut off: the page scrolls to show it, and where it can't, the list opens upward.
- Fixed: scrolling through the Filters or Behavior settings page could make the game slow down more and more until the page was closed.
- Receiving whispers costs less performance when you have many saved conversations.
- The chat window feels smoother while you type long messages or resize it.
- Fixed: with group chats turned off, guild, party and raid chat is no longer saved in the background and no longer pushes out older whisper conversations. Mention alerts from those chats also stay quiet while group chats are off.
- Fixed: starting a Battle.net whisper in the game's chat no longer adds an empty conversation to the messenger or pushes out an older one.
