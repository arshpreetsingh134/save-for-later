# App design spec

For whoever builds the Android app. This file replaces the design artifact: colours, type, components, words and every screen are here. Its partner is [server-changes.md](server-changes.md), and "server #4" means change 4 in that file.

Written on 25 December 2026 against `mobile/lib` as it was at 02:50, Flutter 3.50.1 and `material_ui` 1.14.0.

**How to read it**

- Sizes are logical pixels. Colours, text styles and icons are given by their Flutter names.
- Screens have codes: A1 to A5, B1 to B8 and so on. The codes match the artifact.
- "(not drawn)" marks something the artifact has no picture of. The rule is given here instead.
- Where this file differs from the original build spec, or from the artifact, this file wins.
- "With an older server" and "until then" only matter if a server change is skipped. To tell at run time, look for the new field's key in the answer. It's there even when its value is null.
- The Dart in appendices A to D was compiled with this project's packages and tested in a separate copy of the app. The notification code in J1 and the Android files in E were only compiled. Everything else is a description.

**Contents**

1. [The rules](#1-the-rules)
2. [Setting up](#2-setting-up)
3. [Colour](#3-colour)
4. [Type](#4-type)
5. [Space, corners, shadows](#5-space-corners-shadows)
6. [The tally](#6-the-tally)
7. [Icons](#7-icons)
8. [Components and their states](#8-components-and-their-states)
9. [Motion, touch and haptics](#9-motion-touch-and-haptics)
10. [Words](#10-words)
11. [The life of a card](#11-the-life-of-a-card)
12. [What the phone stores](#12-what-the-phone-stores)
13. Screens: [A Saving](#a-saving-something), [B Today](#b-today), [C A card](#c-a-card), [D Library](#d-library), [E Search](#e-search-and-ask), [F Unfinished cards](#f-unfinished-cards), [G First run](#g-first-run), [H Settings](#h-settings), [I Without the server](#i-without-the-server), [J The notification](#j-the-daily-notification)
14. [Collections, clean-up and export](#14-collections-clean-up-and-export)
15. [Accessibility](#15-accessibility)
16. [Change list, in order](#16-change-list-in-order)
17. [What still needs checking on a phone](#17-what-still-needs-checking-on-a-phone)
18. Code to paste: [A theme.dart](#appendix-a-themedart), [B tally.dart](#appendix-b-tallydart), [C words.dart](#appendix-c-wordsdart), [D parts.dart](#appendix-d-partsdart), [E Android files](#appendix-e-android-files)

---

## 1. The rules

Saving was never the problem. Coming back is. So the app opens on five cards a day, ends when they're done, and never shows how much is left unread overall.

These replace what the original plan or the current build does:

| # | Rule | Instead of | Why |
|---|---|---|---|
| 1 | **Only Done marks a card read.** Opening it never does | Opening marks it read | Otherwise a quick look-up takes a card out of future days, and Done has nothing left to do |
| 2 | **Old and new cards take turns on Today.** The server sends the order | Three newest, then two older | At the end of the list, the older two are the first to be skipped. They're the reason the app exists |
| 3 | **On Today only the next card has buttons.** The others are swiped, or opened | Buttons on every card | Five cards with three buttons each is fifteen buttons on one screen |
| 4 | **Later means 7 days, and always says the date** | "A few days" | A date is a plan. "Later" on its own is a pile |
| 5 | **Later and Archive count as dealt with**, the same as Done | Only read cards count | Otherwise the day can't be finished |
| 6 | **Done, Later and Archive on an open card go straight to the next one** | Back to the list | Six taps for all five instead of ten |
| 7 | **The notification names one card in at most 30 characters, and opens that card** | "Today: long title and 4 more" | Android cuts a longer title and never shows the rest |
| 8 | **"Needs screenshots" and "May be incomplete"** are the only names for those states | Needs capture, low confidence | They say what to do and what to expect |
| 9 | **One search box, no Ask switch.** A question gets an answer. Any other search offers one | Ask as a mode | Nobody should choose a mode before typing |
| 10 | **Each card has one topic, chosen for it.** Collections exist for those who want them, out of the way (section 14) | Collections as the main way to organise | People strongly prefer one place per thing, and no upkeep |
| 11 | **The server's own error text is never the first thing shown** | Raw errors on cards | "RuntimeError: Could not extract…" says nothing about what to do |
| 12 | **Saving asks nothing.** Undo takes the place of a confirm step | | Nothing is sent to another person, so there's nothing to confirm |

**Left out on purpose:** a count of everything unread, streaks, anything to load after the five are done, a second notification, sounds, wallpaper colours.

---

## 2. Setting up

### Packages to add

| Package | For | Note |
|---|---|---|
| `image_picker` ^1.2.2 | "Add screenshots", with Android's own photo picker. No permission needed on Android 13 and up | In this machine's package cache |
| `share_plus` ^13.3.1 | Share the original, share an exported file | In the cache |
| `timezone` ^0.11.2 | `zonedSchedule` takes its `TZDateTime`. Already pulled in by the notification plugin, but it has to be listed to be imported | In the cache |
| A file opener, such as `open_filex` | Opening a PDF that was shared from the phone, so it has no link | Not in the cache. Check it on pub.dev first |

### Fonts

Two families, one variable file each. They're free to bundle under the Open Font License. The app must work offline, so they ship inside it and nothing is fetched at run time.

1. Get these from `github.com/google/fonts`. This hasn't been done yet.
   - `ofl/schibstedgrotesk/SchibstedGrotesk[wght].ttf` (176 KB) and its `OFL.txt`
   - `ofl/atkinsonhyperlegiblenext/AtkinsonHyperlegibleNext[wght].ttf` (115 KB) and its `OFL.txt`
2. Put them in `mobile/assets/fonts/`, without the brackets in the names:

```text
assets/fonts/SchibstedGrotesk.ttf
assets/fonts/SchibstedGrotesk-OFL.txt
assets/fonts/AtkinsonHyperlegibleNext.ttf
assets/fonts/AtkinsonHyperlegibleNext-OFL.txt
```

3. In `pubspec.yaml`:

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/fonts/SchibstedGrotesk-OFL.txt
    - assets/fonts/AtkinsonHyperlegibleNext-OFL.txt
  fonts:
    - family: Schibsted Grotesk
      fonts:
        - asset: assets/fonts/SchibstedGrotesk.ttf
    - family: Atkinson Hyperlegible Next
      fonts:
        - asset: assets/fonts/AtkinsonHyperlegibleNext.ttf
```

4. Show the licences on Flutter's licence page:

```dart
LicenseRegistry.addLicense(() async* {
  for (final f in ['SchibstedGrotesk', 'AtkinsonHyperlegibleNext']) {
    yield LicenseEntryWithLineBreaks(
        [f], await rootBundle.loadString('assets/fonts/$f-OFL.txt'));
  }
});
```

One file per family is enough. In this Flutter version `FontWeight` sets a variable font's weight by itself. A test with another variable font gave three different widths for 400, 600 and 700. The design uses no italics. Until the files are there, the app falls back to Roboto and still works.

### Files

| File | | What it holds |
|---|---|---|
| `theme.dart` | Replace | Appendix A |
| `tally.dart` | New | Appendix B: the tally, the Today and Library icons |
| `words.dart` | New | Appendix C: counts, dates, short titles, plain errors, "Built from" |
| `parts.dart` | New | Appendix D: messages, the switch, source tags, the dot, the ring |
| `cache.dart` | New | Today's five, the last 100 cards, waiting items, pictures (section 12) |
| `queue.dart` | Extend | Done, Later and Archive as well as saves |
| `api.dart` | Extend | New parameters and endpoints. `describeError` goes, `plainError` replaces it |
| `models.dart` | Extend | `src`, `stepSrc`, `shortTitle`, `question`, `why`, `returnsOn`, `retryAt`, `job`, `topic`, `collections`, `durationS`, asset `bytes`, citation `n`, `quote`, `passage` |
| `widgets.dart` | Rewrite | The next card, rows, notices, the action bar. One grey for every kind instead of eight colours |
| `screens/digest_screen.dart` | Rework | B1 to B8, I1 |
| `screens/card_screen.dart` | Rework | C1 to C8, C11, C12 |
| `screens/viewer_screen.dart` | New | C9, out of `_ImageViewer` |
| `screens/text_screen.dart` | New | C10 |
| `screens/feed_screen.dart` | Rework | D1, D4, D5 |
| `screens/topics_screen.dart` | New | D2, D3, and collections |
| `screens/cleanup_screen.dart` | New | D6 |
| `screens/search_screen.dart` | Rework | E1 to E6, I3 |
| `screens/waiting_screen.dart` | New | F1 to F5, and the list behind "3 posts need screenshots" |
| `screens/setup_screens.dart` | New | G1 to G4 |
| `screens/settings_screen.dart` | Rework | H1, H2, I2 |
| `share.dart` | Rework | A1 to A5 |
| `background.dart` | Rework | J1 |
| `video.dart` | Extend | Start at a time, and the look in section C |
| `main.dart` | Extend | Tab icons, the dot, first run, opening one card from outside |

### Android

Appendix E has the manifest lines, the launcher icon and the notification icon.

---

## 3. Colour

Ballpoint blue on cool paper, the colours of a hand-kept tally.

- **Blue** is for what you can press and strokes you've earned.
- **Yellow** only ever means "look at this".
- **Red** is for something that can't go on or can't be undone.
- Wallpaper colours stay off. If blue and yellow change with the wallpaper, they stop meaning anything.

The `ColorScheme` values are ready to paste in [Appendix A](#appendix-a-themedart). Read the extra ones with `context.sfl`.

| Role | Light | Dark | Used for | Contrast, light / dark |
|---|---|---|---|---|
| `surface` | #F5F6FA | #10131C | Page background |  |
| `onSurface` | #161A26 | #E6E9F3 | Titles and everything you read. The number circles on steps | 16.1 / 15.3 on `surface` |
| `onSurfaceVariant` | #4D5468 | #B3B9CC | Kind, time, helper text, icons in lists | 7.0 / 9.5 on `surface` |
| `card` | #FFFFFF | #181C28 | The next card, an answer, text fields, unchosen options. In `SflColors` |  |
| `surfaceContainer` | #ECEEF6 | #1C212E | Tab bar, action bar, the Source area. Sheets and dialogs in dark |  |
| `surfaceContainerHigh` | #E5E8F2 | #252B3A | Search box, quiet notices, picture tiles. The menu in dark |  |
| `surfaceContainerHighest` | #DDE1ED | #2F3647 | Loading shapes, a disabled button |  |
| `outline` | #747B91 | #868DA3 | Field, checkbox and radio borders, the sheet handle | 3.9 / 5.6 on `surface` |
| `outlineVariant` | #D3D8E5 | #333A4D | Hairlines, the card border, chip borders |  |
| `primary` | #2540C4 | #BAC4FF | The one main button, tally strokes, links, the unread dot | 7.5 / 11.0 on `surface` |
| `onPrimary` | #FFFFFF | #0C1C78 | Text on the main button | 8.0 / 8.6 on `primary` |
| `primaryContainer` | #DEE3FF | #2A3D9E | Source tags, chosen chips and options, the marked quote |  |
| `onPrimaryContainer` | #0B1B6B | #E1E5FF | Text on those | 12.0 / 7.5 on `primaryContainer` |
| `secondary` | #4A5268 | #C1C7DB | Behind a row swiped left |  |
| `secondaryContainer` | #E1E5F3 | #343B51 | Tab indicator, second-choice buttons, a card’s own topic |  |
| `onSecondaryContainer` | #1B2236 | #E0E4F3 | Text on those | 12.6 / 8.8 on `secondaryContainer` |
| `tertiaryContainer` | #FFE27A | #4B3E08 | May be incomplete, Needs screenshots. Nothing else is yellow |  |
| `onTertiaryContainer` | #2B2200 | #FFE79A | Text on yellow | 12.3 / 8.6 on `tertiaryContainer` |
| `tertiary` | #6A5400 | #F0CE52 | The warning icon on a plain background | 6.7 / 12.1 on `surface` |
| `error` | #B3261E | #FFB4AB | Delete, a token that doesn’t work | 6.1 / 10.9 on `surface` |
| `errorContainer` | #FBE2DF | #5C1813 | The tile of a card that failed |  |
| `onErrorContainer` | #5B120D | #FFDAD5 | The icon on it | 11.1 / 10.2 on `errorContainer` |
| `inverseSurface` | #242938 | #E6E9F3 | Messages |  |
| `onInverseSurface` | #F1F3FA | #242938 | Text on a message | 13.1 / 11.9 on `inverseSurface` |
| `inversePrimary` | #BAC4FF | #2540C4 | Undo and Change on a message | 8.6 / 6.6 on `inverseSurface` |
| `tallyIdle` | #C5CBDC | #434B62 | Strokes not drawn yet. In `SflColors` |  |
| `needsDot` | #D99E00 | #F0CE52 | The dot on the Library tab. In `SflColors` |  |

Text needs 4.5 to 1, and borders that carry meaning need 3 to 1. Undrawn strokes are paler than that on purpose, because the words beside the tally always say the same thing.

**Two places ignore the theme.** The Saved confirmation floats over other apps, so it's always dark: background `#242938`, title `#F1F3FA`, line `#C9CFE0`, icon `#BAC4FF` on a `#343B51` circle, action `#BAC4FF`. The picture viewer is always `#0B0D14` with `#F1F3FA` text, `#BAC4FF` for its small label, and round buttons in `#1C212E`.

Never dim or invert saved pictures in the dark theme.

---

## 4. Type

Headings are in Schibsted Grotesk, made for the screens of a Norwegian news group. Most titles here are somebody else's headline. Everything you read is in Atkinson Hyperlegible Next, made by the Braille Institute to keep similar letters and numbers apart. That matters when a step says ½ tsp or 10 minutes.

| Style | Font | Size / line | Weight | Tracking | Used for |
|---|---|---|---|---|---|
| `displaySmall` | Schibsted | 34 / 40 | 700 | -0.6 | The end screen, first-run headings |
| `headlineMedium` | Schibsted | 28 / 34 | 700 | -0.4 | Page titles, the heading on Today |
| `headlineSmall` | Schibsted | 25 / 31 | 700 | -0.3 | An open card’s title |
| `titleLarge` | Schibsted | 21 / 27 | 700 | -0.2 | The next card’s title, section headings, sheet titles |
| `titleMedium` | Schibsted | 17 / 22 | 600 | -0.1 | Row titles, notices, options |
| `titleSmall` | Schibsted | 15 / 20 | 700 | 0 | Small headings in lists |
| `SflText.gist` | Atkinson | 19 / 28 | 400 | 0 | The gist, a note’s own words |
| `bodyLarge` | Atkinson | 17 / 25 | 400 | 0 | Points, steps, ordinary reading |
| `bodyMedium` | Atkinson | 15 / 22 | 400 | 0 | Supporting lines, messages |
| `bodySmall` | Atkinson | 13 / 18 | 400 | 0 | Kind, time, helper text |
| `labelLarge` | Atkinson | 15 / 20 | 600 | 0 | Buttons |
| `labelMedium` | Atkinson | 13 / 16 | 600 | 0 | Tab labels, source tags |
| `labelSmall` | Atkinson | 12 / 16 | 600 | 0 | Tags on lists and pictures. The smallest size used |
| `SflText.answer` | Atkinson | 18 / 29 | 400 | 0 | A written answer in Search |
| `SflText.chip` | Atkinson | 14 / 20 | 600 | 0 | Labels on chips |

- Nothing is smaller than 12.
- Line height is `line / size` with `TextLeadingDistribution.even`, so text sits in the middle of its line like in the artifact.
- Everything follows the phone's text size. Never fix a height around text; use a minimum height.
- Hindi and Punjabi text uses the phone's own fonts. Flutter falls back to them without any setup.

---

## 5. Space, corners, shadows

**One left edge.** All text starts 20 from the side. The next card sits 8 from the side with 12 inside (1 of it is the border), so its text lands on the same edge as the rows below.

| Space | Where |
|---|---|
| 4 | An icon to its word in tags |
| 6 | The kind icon to its word |
| 8 | Between buttons, chips and options |
| 12 | A point to its source tag |
| 14 | A picture to the text in a row |
| 20 | The text edge |
| 28 | Before the Source area |

Rows are at least 76 tall, buttons 48, a page's main button 56, the action bar 76 plus the system inset. On wide screens the column is at most 600 wide, centred.

| Corner | Where |
|---|---|
| 6 | "May be incomplete" |
| 8 | Source tags, small slide pictures |
| 10 | Chips |
| 12 | Row pictures and tiles, strips |
| 14 | Pictures on cards, text fields, messages |
| 16 | Notices, the menu, "Answer this from my cards" |
| 18 | The yellow row, options |
| 20 | How-to boxes |
| 22 | The next card, an answer |
| 24 | The Saved confirmation, the top of the Source area |
| 28 | Sheets and dialogs |
| Full | Buttons, the search box, the switch |

**Shadows** only under things that float: sheets, menus, messages and the Saved confirmation (`context.sfl.shadow`). Cards have a hairline border instead.

---

## 6. The tally

Five cards, five strokes. A hand tally is always five, and the fifth stroke closes it, so finishing the day draws its own finish line. It's the progress display, the Today tab, the app icon and the notification icon.

### Geometry

A box 82 wide and 64 high. Every stroke is 7 wide with round ends. Scale the whole drawing, never the stroke alone.

| Stroke | From | To |
|---|---|---|
| 1 | (13.5, 8) | (10.5, 56) |
| 2 | (31.5, 6) | (30.5, 58) |
| 3 | (49.5, 8) | (50.5, 56) |
| 4 | (69.5, 6) | (70, 58) |
| 5, the cross | (4, 47) | (78, 17) |

- Drawn strokes are `primary`, the others `tallyIdle`.
- Strokes fill from the left. The cross comes last.
- An undrawn cross lies **under** the uprights. Once drawn, it lies **on top**.
- With fewer than five cards, draw only that many uprights and no cross. The box is then 24 + 19 × (cards − 1) wide.
- Done, Later and Archive all count. Strokes don't say which.
- While a stroke is being drawn, its idle version stays visible underneath.
- TalkBack says "2 of 5 done".

| Where | Height |
|---|---|
| Today, top left. Shifted 5 to the left, so the ink lines up with the text edge | 56 |
| An open card's top bar | 26 |
| The end screen, centred | 160 |
| First run | 64 |

`Tally` in [Appendix B](#appendix-b-tallydart) does all of this, animation and haptic included.

### As an icon

On a 24 grid the strokes are simplified: (5.5, 4.5) to (5, 19.5), (10, 4) to (10, 20), (14.5, 4.5) to (14.5, 19.5), (19, 4) to (19, 20), and the cross from (2, 16.5) to (22, 7.5). Stroke 1.9, round ends.

- **Today tab:** `TallyIcon`, coloured by the tab bar like any icon. The same for on and off.
- **Launcher:** white strokes on `#2540C4`. An adaptive icon whose foreground is the 82 × 64 drawing scaled by 0.634 and centred in the 108 box. The furthest ink is 27.5 from the centre, inside the 33 that every launcher keeps. The same drawing is the monochrome layer for themed icons.
- **Notification:** the 24-grid version in white, as `ic_stat_tally`.

The Android files are in [Appendix E](#appendix-e-android-files).

---

## 7. Icons

Material icons at 24, except the two that have no good match. All names exist in `material_ui` 1.14.0.

| Use | Icon |
|---|---|
| Today, Library | `TallyIcon`, `LibraryIcon` (Appendix B) |
| Search, Settings, More | `search`, `settings_outlined`, `more_vert` |
| Back, Close, Next, Previous, Open, Shut | `arrow_back`, `close`, `chevron_right`, `chevron_left`, `expand_more`, `expand_less` |
| Done, Later, Archive, Unarchive, Read | `check`, `schedule`, `archive_outlined`, `unarchive_outlined`, `menu_book_outlined` |
| Original | `open_in_new` |
| Play, Quote | `play_arrow`, `format_quote` |
| Add screenshots, Add, Reverse, Try again, Undo | `image_outlined`, `add`, `swap_vert`, `refresh`, `undo` |
| Warning, Information, Offline, Waiting to send | `warning_amber_rounded`, `info_outline`, `cloud_off_outlined`, `outbox_outlined` |
| Edit topics, Share, Delete, Export, Collection | `sell_outlined`, `share_outlined`, `delete_outline`, `download_outlined`, `folder_outlined` |
| Reminder, Server, This phone, Show token, Pin, All filters | `notifications_outlined`, `dns_outlined`, `smartphone`, `visibility_outlined`, `push_pin_outlined`, `tune` |

| Kind of thing | `source_type` | Icon | Name in lists |
|---|---|---|---|
| Article | `article` | `article_outlined` | Article |
| YouTube video | `youtube` | `smart_display_outlined` | YouTube |
| Carousel or post | `instagram_post` | `photo_library_outlined` | Instagram |
| Reel | `instagram_reel` | `movie_outlined` | Reel |
| Uploaded recording (not drawn) | `video` | `videocam_outlined` | Video |
| X | `tweet` | `chat_bubble_outline` | X post |
| PDF | `pdf` | `picture_as_pdf_outlined` | PDF |
| Screenshots | `image` | `screenshot_outlined` | Screenshots |
| Note | `note` | `sticky_note_2_outlined` | Note |

The artifact says "X thread". A list can't tell a thread from a single post, so the app says "X post" everywhere. "Built from 9 posts" shows which it is.

---

## 8. Components and their states

### Buttons

| Button | Looks | Use |
|---|---|---|
| `FilledButton` | 48 high, fully round, 20 at the sides, icon 20 with 8 to the label. 56 for a page's main button, 52 for Read | One on a screen at most |
| `FilledButton.tonal` | Same shape, `secondaryContainer` | The second choice |
| `OutlinedButton` | Same shape, 1 px `outline`, text `onSurface` | "Open on Instagram", "Test and save" |
| `TextButton` | 12 at the sides, `primary` | "Clear", "Try again" |
| Icon over label | 60 wide, 56 high, corner 14, icon 22, 3 to a `labelMedium` label, `onSurfaceVariant` | Archive, Later, Done, Original |

Pressed is Material's own overlay. Disabled is `surfaceContainerHighest` with `#565D71` text in light and `onSurfaceVariant` in dark. The theme sets all of this. A screen reader hears the label, never the icon.

### The next card (Today)

| Part | Values |
|---|---|
| Box | 8 from the sides, `card`, 1 px `outlineVariant`, corner 22, padding 14 top, 11 sides, 10 bottom |
| Left column | Kind line, then "May be incomplete" if it applies, then the title in `titleLarge`. 6 between them |
| Picture | On the right, 14 away, corner 14. Size by kind, see below. None if the card has no picture |
| Gist | 10 below, `bodyLarge`, at most 4 lines |
| Buttons | 10 below, 2 apart: Archive (64 wide), Later (60), Done (60) as icon over label, then Read, filled, 52 high, taking the rest with 10 before it |

The kind line is the kind's icon at 16, then `bodySmall`: "Instagram · 40 sec · saved yesterday". One line, cut at the end if it has to be.

Tapping anywhere on the card outside the buttons is the same as Read.

**Picture sizes**

| Kind | On the next card | On an open card |
|---|---|---|
| Instagram post | 84 × 105 | 76 × 95 |
| Article | 84 × 84 | 84 × 84 |
| YouTube, a wide video | 112 × 63 | 112 × 63 |
| Reel, an upright video | 64 × 112 | 64 × 112 |
| PDF | 74 × 98 | 74 × 98 |
| Screenshots | 76 × 112 | 58 × 112 |
| X post, note | None | None |

Fill the frame (`BoxFit.cover`), aligned to the top for slides, pages and screenshots, because that's where the words are.

### Rows

| Row | Values |
|---|---|
| **Card** | At least 76 high, padding 11 and 20. Picture 54 × 54, corner 12, then 14, then the title (`titleMedium`, at most 2 lines) and 3 below it the kind line. "May be incomplete" sits after the kind line, 8 away, and the date is dropped to make room |
| No picture | A `surfaceContainerHigh` tile of the same size with the kind's icon, so all titles line up. The same tile when a picture fails to load |
| Right side, in Library | Unread: a 10 px `primary` dot, spoken as "Unread". Done: `check` at 20. Resting: `schedule` at 20 (not drawn). Both in `onSurfaceVariant`. Nothing on Today, where everything is unread |
| **Not a card yet** | Same size. A tile with the ring, or an icon at 24. Title on one line, then a line of `bodySmall` |
| **Dealt with** | 48 high. An icon at 22 in `primary`, centred over the picture column, the title in `bodyMedium` and `onSurfaceVariant` on one line, and at the right in `labelMedium`: "Done", "Back 1 January" or "Archived" |
| **Needs you** | 12 from the sides, corner 18, yellow, padding 12, 12, 12, 14. Icon 24, then 14, then `titleMedium` and `bodySmall`, then `chevron_right` at 20 |

What a row says when it isn't a card yet:

| State | Tile | Line under the title |
|---|---|---|
| Being made, under a minute | Ring | Making your card |
| 1 to 3 minutes | Ring | Making your card, 1 min so far |
| Longer | Ring | Taking longer than usual |
| Trying again | Ring | Trying again, 2 of 3 |
| The AI is down | Ring | Waiting for the AI on your server |
| Waiting for Instagram | `schedule` | Waiting until 8:30 am tomorrow |
| Couldn't read it | `warning_amber_rounded` on `errorContainer` | The plain reason, then "Tap to fix it" |
| Not sent yet | `outbox_outlined` | Waiting to send |

Count the minutes from `saved_at`, and only if that's less than 15 minutes ago. A card being made again has an old `saved_at`, so it just says "Making your card".

### The action bar (an open card)

`surfaceContainer`, a 1 px `outlineVariant` line on top, 76 high plus the inset, padding 10, 16, 10, 12, with 4 between the buttons. Original (62 wide), Archive (60), Later (60), then Done: filled, 56 high, with `check`, taking the rest after a gap of 8.

| The card is | Original | Archive | Later | Main button |
|---|---|---|---|---|
| Unread | Plain | Archive | Later | **Done** |
| Unread, may be incomplete | Yellow (`tertiaryContainer`), 66 wide | Archive | Later | **Done** |
| Done | Plain | Archive | Later | Mark unread, tonal, no icon |
| Archived (not drawn) | Plain | Unarchive | Later | Done, or Mark unread |
| Resting (not drawn) | Plain | Archive | Later | Done. A notice under the title says until when |
| A note | Left out | Archive | Later | **Done** |

At large text it becomes two rows of two: Original and Archive, then Later and Done. Each cell is at least 56 high, icon beside label, 10 apart.

### Source tags

One tag, always in the right margin of a point or step. 28 high, corner 8, `primaryContainer`, `labelMedium`, inside a target of at least 48 × 48. `SourceTag` and `PointRow` in Appendix D have the exact layout.

| `src.kind` | On a point | On a step | Tapping it |
|---|---|---|---|
| `time` | ▶ 4:40 | ▶ 4:40 | YouTube: opens the link at that time. Stored video: scrolls to the player and plays from there |
| `slide` | Slide 4 | The slide, 48 × 60, corner 8 | Opens the viewer at that slide |
| `shot` | Shot 2 | The screenshot, 48 × 60 | Opens the viewer |
| `picture` | Picture 2 | The picture | Opens the viewer |
| `page` | p. 14 | p. 14 | Opens the text of that page |
| `post` | Post 4 | Post 4 | Opens the thread at that post |
| `caption`, `description` | Caption, Description | The same | Opens that text with the quote marked |
| `quote` | A quote mark, 16 | A quote mark | Opens the sentence in place, under the point |
| null | Nothing | Nothing | Never show a guess |

From an older server there's no `src`. Then show `▶ 4:40` where `t_ms` is set, and nothing else.

### Points and steps

| Part | Values |
|---|---|
| Section heading | `titleLarge`, padding 24 top, 20 sides, 4 bottom. A hint on the right in `bodySmall`, on the same baseline |
| Point | 13 above and below, `bodyLarge`, a hairline above all but the first, 12 to the tag |
| Step | 11 above and below. A 28 px `onSurface` circle with the number in `labelLarge` and `surface`, 12, the text in `bodyLarge`, 12, then the picture or tag |
| Opened quote | 10 below the point, corner 12, `surfaceContainerHigh`, padding 12, 14, 2. The sentence in `bodyMedium` and curly quotes, then a "Read it in the article text" text button |

Hints ("Tap a slide to check it", "Tap a time to play from there", "Tap a page to see it", "Tap a shot to see it") go away for good once the person has tapped one of that kind.

### Notices

Corner 16, padding 14 and 16, icon 22, 12 to the text. Title in `titleSmall`, body in `bodyMedium`, 3 apart. Actions are underlined `labelLarge` text, 48 high.

Quiet: `surfaceContainerHigh`. Yellow: `tertiaryContainer`. The offline line on Today is the quiet kind with corner 14, one line and a Retry button.

"May be incomplete" and "Needs screenshots" as tags: 22 high, corner 6, yellow, `warning_amber_rounded` at 14, 4 to the word in `labelSmall`.

### Messages

A floating `SnackBar`, 12 from the sides and 12 above the tab bar or action bar, corner 14. The text names the card, because the next one is already on screen. One action at most. It stays 6 seconds, and until dismissed with TalkBack.

Use `showMessage` in Appendix D. In this Material version a `SnackBar` with an action never goes away unless `persist` is false. A new message replaces the old one at once.

### The Saved confirmation

12 from the sides, 32 above the bottom inset, corner 24, padding 14, 6, 14, 16. An icon at 24 in a 44 px circle, 14, then the title in `titleMedium` and the line in `bodyMedium`, 1 apart, then one text action. Always dark, see section 3. Shadow: 0 10 36, `rgba(12, 16, 32, .38)`.

### Sheets, menu, dialog

| | Values |
|---|---|
| Sheet | Corner 28 at the top, a 32 × 4 handle, 24 at the sides, 8 plus the inset at the bottom. Title in `titleLarge`, line in `bodyMedium`. At most 85% of the screen, then it scrolls |
| Menu | 250 wide, corner 16, 8 above and below. Rows 52 high, 16 at the sides, icon 22, 14 to a `bodyLarge` label. A hairline before Delete, which is in `error` |
| Dialog | Corner 28, padding 24. Title in `titleLarge`, text in `bodyLarge` and `onSurfaceVariant`, text buttons at the right. Buttons name the outcome: "Keep it", "Delete" |

### Choosing and typing

| | Values |
|---|---|
| Filter chip | 36 high inside a 48 target, corner 10, 13 at the sides, `SflText.chip`. Off: 1 px `outlineVariant`. On: `primaryContainer`, no border, no tick. 8 apart |
| Switch of two or three | `Segmented` in Appendix D. 48 high, the chosen half lighter than its track in both themes |
| Text field | The label is `labelLarge` above the box, 6 away, never inside its border. Box 56 high, corner 14. Border 1 `outline`, 2 `primary` when typing, 2 `error` when wrong. Help or error in `bodySmall`, 6 below. Paste and the eye sit inside the box |
| Search box | 56 high, corner 28, `surfaceContainerHigh`, 16 from the sides, icon 22, `bodyLarge`, a clear button when there's text. A 2 px `primary` ring while typing |
| Radio, checkbox | 22 round and 24 with corner 7. 2 px `outline`, filled `primary` when chosen. The row is the target, at least 48 high |
| Option row | At least 68 high, corner 18. Off: `card`, 1 px `outlineVariant`. On: `primaryContainer`, 2 px `primary` |

### Tab bar

`NavigationBar`, 80 plus the inset, `surfaceContainer`. Three tabs: Today, Library, Search. Tapping the current tab scrolls to the top.

The dot on Library (`NeedsDot`) shows when at least one item needs you. It has no number, but TalkBack reads it out: "1 item needs you, Library, tab 2 of 3".

### Loading

Rounded bars in `surfaceContainerHighest` where the text will be, and only after 300 ms. Never a spinner on an empty page. The ring is for one thing being made: a quarter circle in `primary` on an `outlineVariant` track, 24 in rows, 28 on a page.

---

## 9. Motion, touch and haptics

Motion does two jobs: it shows where the next card came from, and it makes the fifth stroke feel earned. Nothing moves by itself.

| When | What moves | How long, which curve | With animations off |
|---|---|---|---|
| Done, Later or Archive on an open card | The next card slides in 32 from the right and fades up | `Durations.medium2` (300 ms), `Easing.emphasizedDecelerate` | Fades, 150 ms |
| The same moment | The new stroke draws along its length | `Durations.long1` (450 ms), `emphasizedDecelerate`, 80 ms late | Appears |
| The fifth stroke | The big tally crosses itself, one medium haptic at the end | `Durations.long4` (600 ms), `emphasizedDecelerate` | Appears, haptic stays |
| Dealing with a card on Today | It leaves, and the next row grows into its place | `Durations.medium2`, `Easing.standard` | Swaps |
| Opening a card | Android's own page transition, with predictive back | `PredictiveBackPageTransitionsBuilder` | System setting |
| A message | Rises 12, stays 6 seconds | `Durations.short4` (200 ms), `Easing.standardDecelerate` | Appears |
| Saved, over another app | Rises 12, stays 1.2 seconds, goes | In `Durations.short3` (150 ms), out `Durations.short2` (100 ms) | Appears |
| A quote opening under a point | The space opens and the quote fades in | `Durations.short4`, `Easing.standard` | Appears |
| Making a card | The ring turns, only while on screen | 1.4 seconds a turn, linear | A still ring and the words |

Read the setting with `MediaQuery.disableAnimationsOf(context)`.

| Gesture | Does | Also possible by |
|---|---|---|
| Swipe a row on Today right | Done | Open the card, tap Done |
| Swipe a row on Today left | Later, back in a week | Open the card, tap Later |
| Swipe in the viewer | Next or previous picture | The two round buttons |
| Pinch in the viewer | Zoom, up to 5 times | Double tap, 2.5 times |
| Pull down on Today or Library | Look for changes | It also happens whenever the app opens |
| Back | From a card to where it was opened, at the same place in the list | The arrow at the top |

**Swiping a row** is a `Dismissible` at its default threshold of 0.4. Right shows `primary` with a tick and "Done" at the left. Left shows `secondary` with "Later" and a clock at the right. Text and icons are `onPrimary` and `onSecondary`. Only rows on Today swipe. The next card and Library rows don't.

**Haptics:** `HapticFeedback.lightImpact()` when a swipe passes the threshold (`onUpdate`, when `reached` turns true) and when a card is done. `mediumImpact()` when the fifth stroke lands. No sounds.

---

## 10. Words

Short, plain, and about what happens next. The person's server does the work, so it's "your server", never "we". No exclamation marks, no "Oops", and nothing that makes a missed day feel like a failure. Use curly quotes and apostrophes.

### One word for each thing

| Say | Instead of | Because |
|---|---|---|
| Unread, Done | New, read, finished, completed | Two states need two words |
| Later | Snooze | The other word is about alarms |
| Needs screenshots | Needs capture | Says what to do |
| May be incomplete | Low confidence | Says what to expect |
| Kind | Source type | What people would say |
| Original | Source URL | It might be a video, a file or a picture |
| Your server | Backend, worker, API | It's a machine in the house |
| Topic | Tag, category | One word for one thing |

### Key lines

| Where | Words | Notes |
|---|---|---|
| Today, start | 5 cards, about 3 minutes | Rounded up. One card: "1 card, about a minute" |
| Today, part way | 3 left, about 2 minutes | Last one: "1 left, about a minute" |
| Today, end | That's today's five. / The next five are here at 8:30 tomorrow. | Fewer than five: "That's all for today." No reminder set: "The next five are here tomorrow." |
| Nothing to read | Nothing to read today / You're up to date. | Then how to save something |
| Done | Season a cast-iron tawa: done · **Undo** | Always the short title |
| Later | Boring backups: back Fri 1 January · **Change** | Always a real date |
| Archive | Rajmachi trek in the rains: archived · **Undo** | |
| Mark unread | Season a cast-iron tawa: unread again · **Undo** | |
| Unarchive | Season a cast-iron tawa: back in Library · **Undo** | |
| Change didn't reach the server | Nothing special. It's kept and sent later | The offline line on Today says so |
| Saved | Saved / Ready to read in a minute or two · **Undo** | |
| Saved, no server | Saved on this phone / Sends when your server is back · **Undo** | Not an error |
| Saved, not set up | Saved on this phone / Connect your server to turn it into a card · **Connect** | |
| Saved before | You already have this / It'll be in tomorrow's five · **Open** | More cases in A4 |
| Notification | Season a cast-iron tawa / First of today's five. About 3 minutes. | Title up to 30 characters, line up to 40 |
| Offline | Reading from this phone. 1 change will sync when your server is back. | No changes: "Reading from this phone." |
| Nothing found in Ask | Nothing you saved covers this. / Answers only come from your own cards, never from general knowledge. | |
| Delete | Delete this card? / The card, its 7 slides and its text are removed from your server. This can't be undone. / Keep it, **Delete** | Name what goes: "its 4 screenshots", "its video", "its PDF", or only "The card and its text" |

A slash separates lines, and bold marks the action. All other strings are in quotes in section 13.

### Counting and dates

| What | Rule | Examples |
|---|---|---|
| Time to read one card | Under 60 seconds in seconds, under 90 is one minute, then rounded | 40 sec, 1 min, 2 min |
| Time for the day | Add up what's left, round **up** | about 3 minutes |
| When it was saved, on Today | Today, yesterday, a weekday up to 6 days ago, then "from" and the date. Returning cards say "back today" | saved yesterday, saved on Tuesday, from 5 November, back today |
| In lists | today, yesterday, a weekday, then the date | Tuesday, 5 November |
| Another year | Add the year, unless it's within six months | 2 March 2025 |
| Clock | Follows the phone's 12 or 24-hour setting | 8:30 am, 08:30 |
| Author | Without the handle | "Tawa Notes (@tawanotes)" becomes Tawa Notes |
| Topic | First letter in capitals | Cast iron |

`words.dart` in Appendix C has a tested function for each.

### When something goes wrong

The server's own message never comes first. Match on a few words of it, show the plain version, and keep the original under "What went wrong". `plainError` does the matching. It was tested against the exact strings in `backend/app`.

| The server says | The app says | And offers |
|---|---|---|
| LLM call failed… | The AI that writes your cards isn't answering. It may not be running on your server. | Try again |
| Instagram downloads are paused until… | Waiting until 8:30 am tomorrow. Instagram asked your server to slow down. | Add screenshots or a recording |
| Daily Instagram limit of 30 downloads reached | Waiting until tomorrow. Your server has done its 30 Instagram downloads for today. | Add screenshots |
| No Instagram cookies file is configured… | Your server isn't signed in to Instagram, so posts need screenshots. | Add screenshots |
| Instagram download failed… | Instagram blocked the download. | Add screenshots, try again |
| X download failed… | X blocked the download. | Add screenshots, try again |
| Could not extract readable text from this page…, 401, 403 | Your server couldn't read this page. It may need a login. | Open it, add screenshots, try again |
| This video has no captions or description… | This video has no captions and no clear speech. | Open it |
| Nothing readable could be extracted… | There was no text to make a card from. | Open it, delete |
| 404 Not Found, 410 Gone | This page is gone. | Open it anyway, delete |
| Timed out, timeout | The site didn't answer. | Try again |
| Anything else | Something went wrong on your server. | Try again |

The first row isn't in the artifact. The AI bridge doesn't come back by itself after a restart, so it will be common (server #17).

| The app can't do something | It says | And offers |
|---|---|---|
| Server not reachable, something stored | Reading from this phone. | Retry |
| Server not reachable, nothing stored (not drawn) | Can't reach your server / Check that Tailscale is on, and that your server is awake. | Try again, Settings |
| 401 from the server | Your server doesn't recognise this phone's token. | Settings, which opens H2 |
| A link won't open | Couldn't open the link. | |
| A video won't play | This video couldn't be played. | Try again |

### Why a card may be incomplete

The server only says yes or no. `whyIncomplete` reads the reason from what's missing in `contents`:

| What's missing | What the yellow panel says |
|---|---|
| A reel or video with no SPEECH part | There is no speech in this reel, and only 4 words on screen. Most of this comes from the caption. |
| YouTube with no TRANSCRIPT part | The video has no captions and no clear speech. This comes from its description. |
| An article under 1,000 characters | Only the first part of the page could be read. The rest may need a login. |
| Page numbers missing from a PDF | 2 of 4 pages had no text that could be read. |
| Anything else | Little of this one could be read, so points may be missing. |

The artifact says "the reel had music but no speech". The server can't know about the music, so the app doesn't say it.

---

## 11. The life of a card

```text
                     Couldn't read it
                            ⇅
Waiting to send   →      Making      →   Unread   ⇄   In today's five   →   Done
                            ⇅                                ⇅          ↘   Archived
                     Needs screenshots                    Resting
```

| From | To | When |
|---|---|---|
| Waiting to send (on this phone) | Making | The server answers |
| Making | Unread | The card is ready, usually after one to two minutes |
| Making | Couldn't read it | Three tries failed |
| Couldn't read it | Making | Try again, or screenshots added |
| Making | Needs screenshots | The download was blocked, or the page needs a login |
| Needs screenshots | Making | Pictures added, or by itself when an Instagram pause ends |
| Unread | In today's five | The server picks it |
| In today's five | Unread | The day ends and nobody got to it |
| In today's five, or anywhere | Done, Archived | Done, Archive |
| In today's five, or anywhere | Resting | Later |
| Resting | In today's five | On its date |
| Anywhere | In tomorrow's five | The same link is saved again |

A missed day leaves nothing behind. Undo reverses Done, Later and Archive from any screen.

**Undo puts back exactly what was there before.** Remember the item before the change and send all three fields: `{"read": <was read>, "archived": <was archived>, "snooze_days": 0}`, or `"snooze_until": <the old date>` if it was resting. With a server from before server #1, `snooze_days: 0` also clears "read". So for a card that was Done, send a second request with `{"read": true}`.

### How to tell, and what to show

| State | How to tell | What it looks like | Where |
|---|---|---|---|
| Waiting to send | An entry in `queue.dart` | Kind, time and size, with Remove | I2, and a line in Library |
| Making | `status` is `queued` or `processing` | Ring, "Making your card" | D1, F3 |
| Making it again | The same, but `card` is there | The old card stays readable, with the line "Making this card again" | C (not drawn) |
| Trying again | `queued`, and `error` isn't empty | "Trying again, 2 of 3". Without `job` (server #15), "Trying again" | D1 |
| Needs screenshots | `needs_capture`, and `retry_at` is empty or past | Yellow row, dot on the Library tab, row on the end screen | D1, B4, F1 |
| Waiting for Instagram | `needs_capture`, and `retry_at` is ahead or `error` says paused | When it will try again. No dot, because there's nothing to do | F4 |
| Couldn't read it | `status` is `failed` | Plain reason first, the server's words one level down | D1, F5 |
| Unread | `ready`, no `read_at`, no `archived_at`, not resting | Blue dot in Library, nothing on Today | D1 |
| May be incomplete | `card.low_confidence` | Yellow tag in lists, yellow panel on the card, Original turns yellow | B1, C4 |
| Resting | `returns_on` is set, or `snoozed_until` is ahead | Clock and "back 1 January" in lists | D1 (not drawn) |
| In today's five | It's in `/digest/today` | The next card, or a row below it | B1 |
| Dealt with today | In today's five, and read, archived or resting | One stroke, and a line under Earlier today | B2, B4 |
| Offline | No answer from the server | Everything stored still opens. Changes are kept and sent later | I1, I3 |
| Loading | First open, nothing stored yet | Grey shapes after 300 ms | B8 |

"Needs you" means Needs screenshots plus Couldn't read it. With server #5 that's `state=needs_you`. Until then, ask for `filter=needs_capture`, leave out paused ones, and add `failed` items from the first page of `filter=all`.

---

## 12. What the phone stores

The notification makes a promise, so a tap has to open something even with the server asleep. Library and Search get the same store.

Files in `getApplicationSupportDirectory()/cache/`, written like the queue does it: to a temporary name first, then renamed. Not in the system's cache folder, because Android empties that. The share screen and the background task run separately from the app, so files are the only thing all three can read.

| File | Holds | Written |
|---|---|---|
| `today.json` | The date, all five items **with** `contents` and `assets`, and `next_return` | When the batch is fetched, and after every change |
| `cards.json` | The last 100 ready cards, as the list sends them | After each Library refresh |
| `waiting.json` | Everything that needs you: id, kind, `source_url`, `saved_at`, `error`, `retry_at` | After each refresh. The share screen reads it (A2) |
| `topics.json` | Names and counts | After each refresh |
| `media/<asset id>_<width>` | Pictures: 320 and 1080 for today's five, 160 for the 100 | As they're shown or fetched ahead. Remove those that no file above mentions, once a day |

- **Show first, then refresh.** Every screen opens from the store and updates in place when the server answers. If a refresh fails, keep what's there and show the offline line.
- **Today's five are fetched ahead**, pictures included, before the notification is set (J1).
- An open card from the 100 has its gist, points and steps. Its Source area says "The full text is on your server. It opens when you're back online."
- "Keep recent cards offline" in Settings turns off the 100 and their pictures. Today's five are always kept.
- Never write the token into these files, and never put it in a link that leaves the app.

### Changes made offline

`queue.dart` gets a third kind of entry beside text and files:

```json
{"kind": "patch", "item_id": "1f6f0b7e-2f43-4a0b-8a55-4a1f0f0f7a10", "body": {"snooze_until": "2027-01-01"}, "at": "2026-12-25T08:36:41+05:30"}
```

- Every Done, Later, Archive and Undo goes through the queue, online or not: write it, change the screen at once, then send.
- One entry per card. A newer change is merged into it, field by field. An Undo that brings everything back removes it.
- Lay waiting entries over whatever the server sends, so a refresh can't bring a finished card back.
- Later is stored as a date, never as "7 days". It may be sent tomorrow. With an older server, work out `snooze_days` at the moment of sending.
- Send changes before saves, oldest first. A 404 drops the entry. A 401 keeps everything and shows the token message.

---

## 13. Screens

Every page has the same frame: the system bars are see-through, the page scrolls as a whole, and the tab bar or action bar stays put. Example texts are from the artifact's made-up library.

## A. Saving something

`share.dart`, running in the see-through `ShareActivity`. The app the person was in stays visible behind it.

### A1. Saved

**Layout.** Only the Saved confirmation (section 8), 32 above the bottom.

| Situation | Icon | Title | Line | Action |
|---|---|---|---|---|
| Saved | `check` | Saved | Ready to read in a minute or two | Undo |
| Server can't be reached (A5) | `smartphone` | Saved on this phone | Sends when your server is back | Undo |
| Not set up yet | `smartphone` | Saved on this phone | Connect your server to turn it into a card | Connect |
| Screenshots added (A3) | `check` | Added to the post | Making the card now | Undo |
| Something the app can't save | `close` | This kind of file can't be saved | Links, text, pictures, videos and PDFs can | |

**What happens, in order**

1. Write the share to the queue. Nothing else may come first.
2. Show the confirmation. Aim for under a second from choosing the app.
3. For a link or text, try to send that one entry from here straight away, with a limit of 1.2 seconds. Claim it the way `flush` does (rename to `.sending`), so the background task can't send it too. Pictures, videos and PDFs are never sent from here.
4. If the answer arrives while the confirmation is showing, and it says `duplicate: true`, change the text once, to the matching row in A4. If the attempt fails, change the line to "Sends when your server is back". Never change it twice.
5. After 1.2 seconds, or 2.5 when there's a strip of screenshots to look at, fade out and close. A touch outside closes it at once. With TalkBack on, it stays until dismissed.
6. Schedule the background send with a 3 second delay (`initialDelay`), so that Undo always gets there first.

**Undo** closes the confirmation and removes the entry with its copied files. If it was already sent, delete the card (`DELETE /items/{id}`), but **never when the answer said `duplicate: true`**, because that card was there before. If the send is still running, leave a small `<entry id>.undo` file next to the entry. Whoever finishes the send checks for it and then deletes.

**Connect and Open** start the main app at G1, or at that card. A custom link such as `sfl://card/<id>` with an intent filter on `MainActivity` is one way: `url_launcher` can open it, and Flutter hands it to `didPushRouteInformation`. This hasn't been tried.

### A2. Which post are these from?

A bottom sheet over a dimmed background. Shown only when the share is pictures or a recording, nothing else, and something in `waiting.json` could use them: items that need screenshots, paused ones too, and failed ones.

**Layout**

1. "Which post are these 7 from?" One picture: "Which post is this from?" A recording: "Which post is this recording from?"
2. "In the order you took them:" and a strip of the pictures, 48 × 84, corner 8, 5 apart, each with its number in a dark 18 px circle at the bottom left. Scrolls sideways past seven. Left out for a single picture.
3. One row per waiting item, 8 apart, newest first. At least 72 high, corner 18, a 44 px tile with the kind's icon, then `titleMedium` and `bodyMedium`, then a chevron. The first is filled with `primaryContainer`, the others have a border.
   - "Instagram post" / "Saved 20 minutes ago, 8:42 pm"
   - "Instagram reel" / "Saved on Saturday, 10:05 am"
   - For a page, its site: "plainops.example" / "Saved yesterday, 11:02 am"
4. Last: a plus, "None of these" / "Make a new card".

**Rules**

- Show the stored list at once. Never wait for the server here; the current build can wait 2.5 seconds with nothing on screen. Refresh in the background, and only add rows below the ones already there.
- A post that never downloaded has no title, so its kind and the time it was saved are its label. Never show a web address for a post.
- Put screenshots in the order they were taken before showing them: `inOrderTaken` in Appendix C. It reads the time from the file name, then a rising number, and otherwise keeps the order they came in. A shuffled how-to is the costliest mistake a card can make.
- One tap on a row does it. Back or a tap outside cancels, and nothing is saved.

### A3. Screenshots added

The confirmation from the table, with the numbered strip under it: 46 × 76, 12 below the text. Undo works until the pictures are sent, which starts after the confirmation has gone.

### A4. Saved it before

Saving something twice means the person wants it, so it comes back tomorrow, even if it was archived. Needs server #4.

| The answer | Title | Line | Action |
|---|---|---|---|
| `returns_on` is set | You already have this | It'll be in tomorrow's five | Open |
| `in_today` | You already have this | It's in today's five | Open |
| `status` is `queued` or `processing`, and it hadn't failed | Already on its way | Your card is still being made | |
| `needs_capture` | You already have this | It needs screenshots | Open |
| It had failed and is queued again | Trying this one again | Ready to read in a minute or two | |
| None of these, or an older server | You already have this | "Saved 5 November", or no line if the date isn't known | Open |

The icon is `refresh`. The app can tell "it had failed" from `waiting.json`.

### A5. Saved with no server

As in the table. It's just as quick as with a server, because every save is written to the phone first. Never style it as an error.

---

## B. Today

`digest_screen.dart`. The home tab. Data: `today.json`, then `GET /digest/today`.

### B1. Start of the day

**Layout**

1. Top row: the tally at 56 on the left, Settings on the right. 8 above, 20 on the left, 8 on the right.
2. 10 below: "5 cards, about 3 minutes" in `headlineMedium`, then "Friday 25 December" in `bodyMedium`, `onSurfaceVariant`, 2 below. 14 to the next part.
3. The next card (section 8).
4. 6 below: a row for each of the others, in the server's order. Kind line: "Article · 20 sec · from 5 November".

The whole day fits on one phone screen at normal text size. Keep it that way.

**Order.** Use the server's order as it is. With a server from before #1, sort it here: newest first in one pile, older than 14 days in another, then take from them in turns, new first.

**Actions**

| On | Does |
|---|---|
| Read, or the card itself | Opens it (C) |
| Archive, Later, Done on the next card | Deals with it, no page opened |
| A row | Opens that card |
| Swipe a row right or left | Done, or Later |
| Pull down | Refresh |

### B2. Part way

- The dealt-with card leaves, and the next one grows into its place as the next card. A stroke is drawn on the tally.
- Heading: "3 left, about 2 minutes".
- Under the remaining rows: "Earlier today" in `titleSmall` (14 above, 20 at the sides), then one 48 px row for each card dealt with, latest first: "Done", "Back 1 January", "Archived". Tapping one opens it.
- The message names the card: "Boring backups: back Fri 1 January" with **Change**, "Season a cast-iron tawa: done" with **Undo**.
- A card dealt with somewhere else (Library, Search, another phone) counts here too.

### B3. Later, on another day

One tap on Later means a week. **Change** opens this sheet:

1. "When should it come back?" and the card's title on one line.
2. Rows, 56 high, label left, date right, always in date order:

| Label | Date |
|---|---|
| Tomorrow | Sat 26 Dec |
| In a week, chosen, with a tick on `primaryContainer` | Fri 1 Jan |
| Next weekend | Sat 2 Jan |
| In a month | Mon 25 Jan |
| Pick a date | Android's date picker, from tomorrow to a year ahead |

3. A hairline, then "Keep it in today's five" with the undo icon.

`laterOptions` in Appendix C works out the rows. From Monday to Thursday the weekend row says "This weekend". It's left out when it would show the same date as another row.

Choosing a row closes the sheet, sends `{"snooze_until": "2026-12-26"}` and shows the message again with the new date. With a server from before #1, don't offer Change, and say "Boring backups: back in a week or so" with Undo.

### B4. All five

Shown as soon as nothing is left. Stays like this until the next batch.

1. Settings at the top right, alone.
2. 20 below: the tally at 160, centred. If the last card was just dealt with, the fifth stroke draws itself here.
3. 30 below: "That's today's five." in `displaySmall`. 8 below: "The next five are here at 8:30 tomorrow." in `bodyLarge`, `onSurfaceVariant`.
4. 30 below: the cards of the day as 48 px rows, in the order they were shown.
5. If something needs you: 14 below, the yellow row "1 post needs screenshots" / "About a minute's work, whenever you like". More than one, or something other than a post: "2 things need you". Never earlier in the day than this. It opens what the same row in Library opens (D1).

No score, no streak, nothing to load. With fewer than five cards the heading is "That's all for today." and the tally has that many strokes.

### B5. Fewer than five

The same as B1, with one stroke per card. After the rows, 22 below, in `bodyMedium`: "You've read everything else you saved. Anything you save now is ready to read in a minute or two, and shows up here tomorrow." A short day isn't an error.

### B6. First day

When there has never been a batch.

1. Five undrawn strokes. "Your first card is on its way" and the date.
2. A row for what's being made: "YouTube video" / "Making your card. Usually one to two minutes."
3. "It appears here as soon as it's ready. From tomorrow, five cards wait for you each morning: three you just saved and two you may have forgotten."
4. A box (`card`, border, corner 20, padding 18): "Save something else while you wait", then three lines with icons, each 52 high: "In any app, tap Share." "Choose Save for Later." "You're back where you were."

Check again every 5 seconds while the page is open. When the card is ready, it becomes the next card (B1).

Nothing saved yet (not drawn): the heading is "Save your first thing", there's no row, and the box says "How to save something".

### B7. Nothing to read

When the server sends no cards but the library isn't empty. Good news, so it reads like good news.

1. Centred, 96 below the top row: "Nothing to read today" in `displaySmall`. 12 below: "You're up to date. One card is resting until Friday 1 January." From `next_return`. Several: "3 cards are resting. The next one is back Friday 1 January." None: only "You're up to date."
2. 44 below: the box from B6, with the title "To have something here tomorrow".
3. "Look through the library", a text button that switches tabs.

### B8. First load

Only on a phone with nothing stored, and only after 300 ms: the undrawn tally, then grey shapes where the heading, the next card and four rows will be. TalkBack says "Getting today's cards".

**Can't reach the server and nothing stored** (not drawn): the undrawn tally, "Can't reach your server", "Check that Tailscale is on, and that your server is awake.", then **Try again** (tonal) and **Settings** (text).

---

## C. A card

`card_screen.dart`. Data: the item from the list or store at once, then `GET /items/{id}` for `contents` and `assets`.

### The page, top to bottom

1. **Top bar**, 56. Back. If the card is in today's five: the tally at 26 and "1 of 5" in `labelLarge`, `onSurfaceVariant`. The number is the cards dealt with plus one. For a card that's already dealt with, only the tally. More at the right.
2. **Title area**, 20 at the sides. On the left: "Tawa Notes · 40 sec" with the kind's icon, then the title in `headlineSmall`, 6 apart, never cut. On the right: the picture, sizes in section 8. Use the author. For a PDF, the number of pages ("28 pages · 25 sec"). For screenshots, how many ("4 screenshots · 20 sec"). Otherwise the kind.
3. **"Built from the caption and 7 slides"**, underlined, with a small down arrow. `bodySmall`, a 48 px target. Tapping scrolls to Source. `builtFrom` writes it.
4. **A notice**, if there's something to say:

| When | Notice |
|---|---|
| May be incomplete | Yellow: "This card may be incomplete", the reason from `whyIncomplete`, and **Open original** |
| Resting (not drawn) | Quiet, `schedule`: "Resting until Friday 1 January", with **Change** and **Bring it back now** |
| Being made again (not drawn) | Quiet, with the ring: "Making this card again. This is the earlier one." |
| Making it again failed (not drawn) | Quiet, `warning_amber_rounded`: "Couldn't make this again. This is the earlier card.", with **Try again** |

5. **The gist** in `SflText.gist`, 14 above.
6. **Steps** first, if there are any, with the points after them under "Good to know". Otherwise the points under "Key points".
7. **Source**, 28 below. The grey area starts where the card ends and the original begins: `surfaceContainer`, corner 24 at the top, padding 22, 20, 18, to the bottom of the page.
   - "Source" in `titleLarge`, then "Tawa Notes · saved 24 December, 9:12 pm" in `bodyMedium`.
   - The pictures or the player, see the table below.
   - One row per text, 52 high, a hairline between: name in `titleMedium`, length in `bodySmall`, an arrow. Up to 150 words open in place. Longer ones open C10.
   - An outlined button across the full width: "Open on Instagram", with `open_in_new`.
   - "Topics" in `titleSmall`, then a chip for each. The card's own topic is filled with `secondaryContainer`. A chip opens that topic (D3).
   - The collections it's in, if any (section 14).
8. **The action bar** (section 8).

### What differs by kind

| Board | Kind | Hint beside the heading | Pictures or player | Text rows | Button |
|---|---|---|---|---|---|
| C1 | Instagram post | Steps: "Tap a slide to check it" | A strip of slides, 104 × 130, corner 12, 10 apart, running off the right edge | Caption "74 words", Text on the slides "7 slides" | Open on Instagram |
| C2 | YouTube | "Tap a time to play from there" | The picture across the width, 16:9, corner 16, a white 60 px play button, the length at the bottom right in a dark 24 px tag. Tapping opens YouTube | Transcript "18 min", Description "120 words" | Open in YouTube |
| C3 | Article | | None | Article text "640 words" | Open the article |
| C4 | Reel | | The stored reel at 108 × 192, corner 14, a 48 px play button. Beside it: "The reel is stored on your server, so it still plays if the post is taken down." | Caption "58 words", Text on screen "4 words", Speech | Open on Instagram |
| C5 | PDF | "Tap a page to see it" | None. The line says "Saved 18 October, 4:05 pm · 2.1 MB" | Text of all 28 pages | Open the PDF |
| C6 | Screenshots | "Tap a shot to see it" | A strip, 96 × 192. The line says "Shared from this phone · 12 December, 7:48 pm" | Text in the screenshots "4 shots" | None |
| C7 | X post | | Its pictures, if any, in a strip | Full thread "9 posts", or "Post" for a single one | Open on X |
| C8 | Note | See below | | | |
| (not drawn) | Uploaded video | "Tap a time to play from there" | The player across the width at its own shape, at most 460 high | Speech, Text on screen | None |

**Playing a stored video:** the current `StoredVideo` with this look, `primary` for progress, and a new `startAt`. Playing replaces the picture in place. A reel grows to the full width.

**Original** opens `source_url` outside the app. Without a link: screenshots open in the viewer, a video scrolls to the player, and a PDF is downloaded to the app's own cache and opened from there.

**What the buttons at the bottom do**

- Opened from Today or the notification: Done, Later and Archive show the next card of the five that's still open, in the same page, scrolled to the top. After the last one, go to Today, where the fifth stroke draws (B4).
- Opened from Library or Search: they go back to where the card was opened from, with the message there. If the card is one of today's five, it counts on the tally all the same.
- Mark unread stays on the page.

**Archived card** (not drawn): "Archived" after the time in the kind line, and Unarchive in the bar.

**States**

- *Loading:* everything the list already sent is there at once. Under Source, two grey bars until the details arrive.
- *Offline:* the text rows are replaced by "The full text is on your server. It opens when you're back online." Today's five always have theirs.
- *Not on this phone, and no server* (not drawn): "This card isn't on this phone" / "It opens when your server is back." with **Try again**.
- *Not ready yet:* show the matching page from section F instead.
- *Gone* (404): "This card was deleted", and **Back**.

### C8. A note

Your words, as you wrote them. No summary, no points, even if the server sends them.

1. "Note · 20 December, 6:30 pm", then the title in `headlineSmall`.
2. The note's text from `contents` in `SflText.gist`, line breaks kept.
3. A hairline, "Topics" and the chips.
4. "Close to this" (`titleSmall`) and up to three rows: `GET /search` with the note's first 200 characters, without the note itself. Left out when there's nothing, or offline.

The bar has no Original.

### C9. Checking a slide

`viewer_screen.dart`. Always dark, in both themes. Opens from a step, a tag, or the strip.

1. Close, "Slide 4 of 7" in `titleMedium`, Open original. For screenshots, "Screenshot 2 of 4".
2. The picture, 20 from the sides, corner 18. Pinch to 5 times, double tap to 2.5. A video slide plays, from `t_ms` if there is one.
3. What it backs up: "Step 3 on your card" in `labelLarge`, `#BAC4FF`, and the step in `SflText.gist`. For a point: "On your card". Several: list them all. None: leave it out.
4. Round 56 px buttons for previous and next, and dots between them, 8 wide, 22 for the current one. More than ten pictures: no dots.

The step stays in sight, so checking takes one look. Load `?w=1080`.

### C10. The full text

`text_screen.dart`.

1. Back, the name of the text ("Article text", "Transcript", "Page 14"), and Open original.
2. "As read from Plain Ops on 5 November. 640 words." in `bodySmall`.
3. The text in `bodyLarge`, 14 between paragraphs, selectable. Build it paragraph by paragraph (`ListView.builder`), because a transcript can be long. For PDFs and threads, a small heading before each part: "Page 14", "Post 4".
4. If it was opened from a point: scroll to the quote and mark it with `primaryContainer` and `onPrimaryContainer`. Find it with a plain text search for `src.quote`. If the quote isn't found, just open the text at that part.
5. Then also a bar at the bottom: a quote mark, "Point 3 on your card comes from this sentence.", and **Back**.

### C11. More actions

A menu at the top right: **Edit topics** (C12), **Add to a collection** (section 14), **Share the original** (only with a link), **Export as Markdown** (section 14), **Make this card again** (`POST /items/{id}/reprocess`, message "Making this card again"), a hairline, **Delete**.

Delete asks first, because the server can't undo it. The dialog is in section 10. Afterwards go back, with the message "Season a cast-iron tawa: deleted" and no Undo. Archive and Done never ask, because Undo can.

### C12. Changing the topics

A sheet: "Topics for this card", "In Library it's filed under the one you use most." Then a 48 px chip for each topic with a 48 px remove button in it. Then a field, "Add a topic", with suggestions below as you type. They come from topics that already exist, and a new one is offered only when nothing matches. **Save** across the width sends the full list in `tags`.

---

## D. Library

`feed_screen.dart` and `topics_screen.dart`.

### D1. Recent

1. "Library" in `headlineMedium`, 64 high, with Settings.
2. A switch: **Recent**, **Topics**.
3. Filter chips in one row that scrolls sideways: a chip with only the `tune` icon ("All filters", D4), then Unread, Videos, Instagram, Articles, PDFs, Notes. Chosen ones move to the front.
4. At most two notices, 12 from the sides, in this order:
   - Needs you, yellow: "Instagram post needs screenshots" / "Saved today, 8:42 pm. Instagram blocked the download." An article: "Article needs screenshots". One that failed: "YouTube video couldn't be read". Several (not drawn): "3 things need you" / "The newest was saved today, 8:42 pm".
   - Waiting to send (not drawn): quiet, "2 saves are waiting on this phone", opens I2.
   - The weekly clean-up (section 14), only when neither of the others shows.
5. The cards, newest first, under headings in `titleSmall` (14 above, 20 at the sides): Today, Yesterday, Earlier this week, Last week, Earlier in December, November, and so on, with the year once it isn't this year. Kind line: "Reel · 35 sec". The heading gives the date.

**Starts with everything**, not with Unread. People come here to find something. "Everything" leaves out archived cards.

Tapping a needs-you row opens F1, F4 or F5 for that item. With several, it opens a plain list of them first, titled "Needs you", with the rows from "Not a card yet" in section 8.

**Data:** `cards.json`, then `GET /items?state=all`, 30 at a time. Load more 600 px before the end, with three grey rows. Check every 4 seconds while something is being made and the page is open. With an older server, `filter=all`.

**Filters:** the chips send `state` and `type` (server #5). With an older server, show the Unread chip only.

**States**

- *Nothing saved yet* (not drawn): "Nothing saved yet" and the box from B6, titled "How to save something".
- *Offline:* the stored 100, with the line "Reading from this phone." on top. The filters work on what's stored.

### D2. Topics

1. The same head, with Topics chosen and no chips.
2. "Your server files each card under one topic. Nothing for you to sort."
3. The Collections row, only if there are any (section 14).
4. A row for each topic, at least 72 high, biggest first: the name at `titleMedium` in size 18, "23 cards, last saved today" in `bodySmall`, and on the right the last three pictures, 38 × 38, corner 9, each overlapping the one before by 14, with a 2 px `surface` edge.
5. Last: "No topic", if any card has no tags (not drawn).

Data: `GET /topics` (server #13). Until then `/tags`, without dates and pictures.

### D3. One topic

1. Back and More. "Cooking" in `headlineMedium`, "23 cards".
2. "Search or ask in Cooking", a 52 px search box that opens Search limited to this topic. Needs `topic` on `/search` and `/ask` (server #3, #10). Until then, leave the box out.
3. The cards, newest first. Kind line with the date: "Reel · 35 sec · today".

More holds "Rename or merge topic". There's no endpoint for it yet, so leave the button out until there is.

### D4. All filters

A sheet:

1. "Show": Everything, Unread, Done, Archived. One of them, in two columns.
2. "Kind": Videos, Instagram, Articles, PDFs, Screenshots, X posts, Notes. Any number, each with its icon.
3. "Saved": Any time, This month, Over 3 months ago. One of them.
4. **Clear** (text) and **Show 19 cards** (filled). The number follows each choice: `GET /items?...&limit=1` and read `total`, waiting 200 ms after the last tap. Zero: "Nothing to show", disabled. Without `total`: "Show cards".

### D5. No matches

Centred, 84 below the chips. Say what was looked for, then offer the nearest useful thing: "No unread PDFs" / "All 4 PDFs you saved are done." / **Show all PDFs** (tonal), **Clear filters** (text). The second line needs a second request with `limit=1` without the Unread filter. Leave it out if that isn't available.

### D6. Weekly clean-up

See section 14.

---

## E. Search and ask

`search_screen.dart`. One box for both.

**A question or a search?** It's a question when it ends with "?", or has three words or more and starts with one of: what, why, how, when, where, which, who, is, are, can, do, does, did, should. A question gets its answer straight away. Anything else is a search, with an answer on offer. If the guess is wrong, one tap fixes it either way.

### E1. Before typing

1. "Search", with Settings. The box: "Search or ask a question".
2. "Recent": the last five, each with a search or quote-mark icon. Kept on the phone. A small **Clear** at the right of the heading (not drawn).
3. "Questions your cards can answer": three boxes, corner 16, 52 high. From `card.question` of recent cards in three different topics (server #12). Until then, leave this out.
4. "Browse topics": the six biggest as chips, then **All topics** with an arrow, which opens D2.

### E2. Results

1. The box with the words and a clear button.
2. **Answer this from my cards**: a full-width button, `primaryContainer`, corner 16, 52 high, with an arrow. An answer takes longer and costs a model call, so a plain search only offers one.
3. "3 cards", then a row for each: picture, title, kind line with the date, and the passage that matched in `bodyMedium`, with the matching words in bold and `onSurface`. From `match.parts` (server #10). Without it, the gist, two lines.
4. "Search matches words and meaning, across titles, cards and the full text of everything you saved."

Search 300 ms after the last key, and on Enter. Only the newest request may change the page.

A result found by meaning has no bold words. The artifact shows "sticky" in bold for "roti sticking"; the real server finds that card by meaning, so nothing is bold there.

**Nothing found** (not drawn): "No cards match “tamarind rice”" / "Try fewer words, or ask it as a question." and **Answer this from my cards**.

### E3. An answer

1. The question, wrapped and always readable in full. Tapping it goes back to typing.
2. The answer: 8 from the sides, `card`, border, corner 22. "From 2 of your cards" in `titleSmall`, then the text in `SflText.answer`. Each `[1]` becomes a small button: 24 high, corner 7, `primaryContainer`, `labelMedium`.
3. In the same box, a full-width row for each source: its number, title, "Article · 5 November" (with "at 22:10" for a video), and the quote in curly quotes. Tapping the row or its number opens E4.
4. "Other matches": search results that aren't among the sources.

Without `quote` (server #3): title and kind only, and tapping opens the card.

### E4. Checking a source

A sheet, without leaving the answer: picture, title, "Article · 5 November". Then the passage in `bodyLarge`, `onSurfaceVariant`, with the quote marked. Then **Article text** (outlined, opens C10 at the quote) and **Open card** (filled).

### E5. While it reads

The answer box with the ring and "Reading your cards", then three grey bars. The matching cards are already below it, under "3 matching cards", and can be opened. TalkBack announces the answer when it arrives.

The artifact says "Reading 8 passages from your cards". The app can't know the number, so it leaves it out.

**It failed** (not drawn): in the box, "Couldn't write an answer. The cards below still match." and **Try again**.

### E6. Nothing covers it

In the answer box: "Nothing you saved covers this." in `titleLarge`, "Answers only come from your own cards, never from general knowledge.", and **Search the web instead** with `open_in_new`, which opens the browser with the question. Then "Closest cards" with the search results.

Show it when `covered` is false. With an older server, when `citations` is empty.

---

## F. Unfinished cards

`waiting_screen.dart`. One page per item, with the part that fits its state. Every page has Back at the top left, and quiet rows (52 high, icon 22) at the very bottom under a hairline.

| The item | Page |
|---|---|
| `queued` or `processing` | F3 |
| `needs_capture`, and it will retry by itself | F4 |
| `needs_capture`, and it's an Instagram or X post or a reel | F1 |
| `needs_capture`, and it's an article or anything else | F5, first row of its table |
| `failed` | F5 |

### F1. Needs screenshots

1. The yellow tag "Needs screenshots".
2. "Instagram post, saved today at 8:42 pm" with its icon, "Finish this one with screenshots" in `headlineMedium`, then "Instagram blocked the download. Your screenshots work just as well: the card is made from the text on them." The first sentence comes from `plainError`.
3. Two numbered steps, in the order you do them. Number in a 32 px circle, title in `titleMedium`, text in `bodyLarge`:
   - **1. Open the post and screenshot every slide.** "For a reel, record the screen with sound on." Button: **Open on Instagram**, filled.
   - **2. Come back and add them.** "Or share them here from your gallery." Button: **Add screenshots**, tonal.
4. At the bottom: **Try the download again**, **What went wrong**, **Delete**.

For a reel, step 1 is "Open the reel and record your screen" / "Keep the sound on, so the speech is in it too.", and the button in step 2 is **Add the recording**.

After Open has been tapped, step 1 gets a tick on `primaryContainer`, and Add becomes the filled button. Keep that for this item until it's done.

**Add screenshots** is `ImagePicker().pickMultipleMedia()`, then F2. A single video skips F2 and is sent at once.

"What went wrong" opens a quiet box in place: the server's own text, and "Tried 3 times, last at 11:06 am." when `job` is there (server #15).

### F2. Checking the order

`waiting_screen.dart` too. Order is the one thing worth checking, so it's the one thing shown large.

1. Close, and "7 screenshots" in `titleLarge`.
2. "Sorted by the time you took them. The steps on your card follow this order." If `inOrderTaken` had nothing to go by, "Check the order. The steps on your card follow it."
3. Three columns, 12 apart: each picture 168 high, corner 14, its number in a dark 28 px circle, and a remove button at the top right (28 in a 48 target). Hold and drag to move one (not drawn), with "Move earlier" and "Move later" as TalkBack actions.
4. **Reverse the order** and **Add more**, as text buttons.
5. A bar at the bottom with **Make the card**, filled, 56 high.

Make the card puts the files in the queue with the item's id, in this order, and opens F3.

### F3. Making the card

1. "Instagram post, 7 screenshots added", the ring at 28, "Making your card" in `headlineSmall`, "Usually one to two minutes. You don't need to wait here, it will be in your library."
2. Grey shapes where the card will be.
3. At the bottom: **Open the original**, **Delete**.

Check every 3 seconds while it's open. When it's ready, the card appears in the same page.

### F4. Waiting for Instagram

A day's pause isn't yours to fix, so the page says when it sorts itself out.

1. "Instagram reel, saved today at 9:15 pm", "Waiting until 8:30 am tomorrow" in `headlineMedium`, "Instagram asked your server to slow down, so downloads are paused for a day to keep the account safe."
2. A quiet notice: "You don't have to do anything" / "Your server will try this reel again when the pause ends."
3. "Want the card now?" / "Record the reel with sound on, then add the recording here." with **Add a recording** (tonal) and **Open on Instagram** (text). For a post: "Screenshot every slide, then add them here." and **Add screenshots**.
4. At the bottom: **What went wrong**, **Delete**.

For the daily limit: "Waiting until tomorrow" / "Your server has done its 30 Instagram downloads for today, to keep the account safe."

The notice is only true with server #7. Without it, leave the notice out, say "Instagram downloads are paused until 8:30 am tomorrow. Try again after that.", and offer **Try the download again** once that time has passed.

### F5. Couldn't read it

1. "Article, saved yesterday at 11:02 am", "Your server couldn't read this page" in `headlineMedium`, "The page needs a login, or only loads in a full browser. You can still turn it into a card."
2. Buttons across the width, 10 apart, in the order `plainError` offers them: **Open the article** (filled), **Add screenshots of it** (tonal), **Try again** (text).
3. "What went wrong", open, with the server's own text.
4. At the bottom: **Delete**.

| Reason | Title | Text | Buttons |
|---|---|---|---|
| Can't be read, needs a login | Your server couldn't read this page | As above | Open, Add screenshots, Try again |
| The page is gone | This page is gone | It may have moved, or been taken down. | Open it anyway, Delete |
| The site didn't answer | The site didn't answer | It may be busy. Trying again often works. | Try again, Open |
| No words in the video | This video has no words to work with | It has no captions and no clear speech, so there's nothing to make a card from. | Open in YouTube, Delete |
| The AI is down | The AI on your server isn't answering | Your save is safe. The card gets made once the AI is running again. | Try again |
| Anything else | Something went wrong on your server | Trying again often works. | Try again, Open |

Only the first row is drawn. The others follow the same layout.

---

## G. First run

`setup_screens.dart`. Shown while `Settings.isConfigured` is false. No tab bar, no way to skip G1: without a server there's nothing to show.

### G1. Connect

1. The tally at 64, all drawn, 28 from the top.
2. "Connect your server" in `displaySmall`, "Your cards are made and kept on your own machine. This phone needs its address and token."
3. "Server address", with **Paste** inside and "The Tailscale or home Wi-Fi address, with the port" below.
4. "Token", hidden, with the eye and **Paste**, and "API_TOKEN from the .env file on your server".
5. **Connect** at the bottom, filled, 56 high. While it checks: the ring and "Checking", at most 8 seconds.

Pasting a text that has both an address and a token fills both fields: the first `http://` or `https://` address is the address, and the longest other run of 16 or more characters without a space is the token.

**The check:** `GET /health`, timed, then `GET /items?limit=1` for the token. Store the address and token **only when both work**.

| Result | What happens |
|---|---|
| Everything's fine | Straight to G3 |
| Something worth knowing | G2 |
| No answer | Under the address: "Nothing answered at this address. Check that Tailscale is on, and that your server is awake." |
| An answer that isn't this server | "Something answered, but it isn't your Save for Later server." |
| 401 | Under the token: "The server doesn't recognise this token. Copy API_TOKEN from its .env file again." |

### G2. Connected, with a warning

Only when there's something to say. "You're connected", then a list with icons:

- `check`, `primary`: "Server found" / "home-server answered in 42 ms". Without a name (server #14), the address.
- `check`: "Token accepted" / "This phone can save and read"
- `warning_amber_rounded`, `tertiary`: "Instagram posts will need screenshots" / "Your server isn't signed in to Instagram. Reels may still work. You can sign it in later."
- When `ai_ok` is false (not drawn): "New cards will have to wait" / "The AI on your server isn't running. Saves are kept until it is."

**Next** (filled, 56), **Change address or token** (text). Without server #14 the app can't know either, so it skips G2.

### G3. Pick your moment

1. "When do you have five quiet minutes?" in `displaySmall`, "Pick something you already do every day. Your five cards arrive then, in one notification. The app sends no others."
2. One of five, 68 high, 10 apart: "With morning tea" 8:30 am (chosen), "On the way to work" 9:45 am, "After lunch" 1:30 pm, "Before bed" 10:00 pm, "Another time", which opens Android's time picker and then shows the time.
3. **Remind me at 8:30 am** (filled, 56, follows the choice), **No reminder, I'll open it myself** (text).

Android's permission question comes after the first button, once the reason is clear. If the answer is no, go on anyway. Settings then says "Notifications are off for this app", with a way to the system page.

### G4. Save one thing

1. "Now save one thing", "Any post or video you want to come back to."
2. Three lines with 48 px round icons:
   - "Tap Share in any app" / "Instagram, YouTube, a browser, your gallery"
   - "Choose Save for Later" / "Tap More if you don't see it in the first row"
   - "Pin it, so it's always there" / "Touch and hold Save for Later in the share list, then tap Pin"
3. **Got it** opens Today (B6).

---

## H. Settings

`settings_screen.dart`.

### H1. Settings

Changes apply as they're made. There's no Save button to forget. Back, "Settings" in `titleLarge`, then:

| Group | Row | Line | At the right |
|---|---|---|---|
| Today's five | Arrives at 8:30 am | With morning tea. Any other time: nothing | Arrow, opens G3's list as a sheet |
| | Daily notification | One a day, nothing else. If Android blocks it: "Notifications are off for this app" | Switch |
| Your server | Connected | home-server, checked just now | Arrow, opens H2 |
| | Nothing waiting to send, or "2 saves waiting to send" | | Opens I2 |
| | Instagram downloads on | 6 of 30 used today. Paused: "Paused until 8:30 am tomorrow". Not signed in: "Your server isn't signed in, so posts need screenshots" | |
| | Export all cards (not drawn) | A zip of Markdown files | Opens section 14 |
| This phone | Keep recent cards offline | Today's five and the last 100, 84 MB | Switch |
| | Theme | | `Segmented`: Same as phone, Light, Dark |

Rows are 68 high, or 56 without a line. Icon at 24, 16 to the text. A hairline and a `titleSmall` heading between groups. `Connected` becomes "Can't reach your server", "Wrong token", or "Connected, but its AI isn't answering" when that's so.

Changing the time schedules the notification again. The theme choice is a new setting that `MaterialApp.themeMode` follows.

### H2. Your server

The two fields from G1 with **Test and save** (outlined, full width). Same check, same rule: nothing is stored until it works. The result shows below as in G2:

- "Server found" / "home-server answered in 38 ms"
- "Token not accepted" in `error` / "Cards on this phone still open. New ones can't load until this is fixed."

If saves are waiting, a quiet notice: "2 saves are waiting on this phone" / "They send as soon as the token works."

---

## I. Without the server

### I1. Today, offline

B1 with a quiet line between the heading and the next card: `cloud_off_outlined`, "Reading from this phone. 1 change will sync when your server is back.", and **Retry**. Nothing else changes. Done, Later and Archive work as always.

Show the line only after a request has failed, never while one is still running.

### I2. Waiting to send

From Settings, or from the line in Library.

1. "Waiting to send", "These are safe on this phone. They send on their own when your server is reachable."
2. A row for each save: what it is and when, with size for files, and a remove button of its own at the right (never inside the row's own tap area).
   - "Instagram reel" / "Today, 7:02 pm"
   - "smallscreens.example/container-queries" / "Today, 6:40 pm"
   - "4 screenshots" / "Today, 1:15 pm · 6.2 MB"
   - "society-minutes-december.pdf" / "Today, 9:30 am · 1.1 MB"
3. Waiting changes, in one line (not drawn): "2 changes to cards will be sent too."
4. "Last tried 4 minutes ago" / "Check that Tailscale is on, and that your server is awake." For a wrong token: "Your server doesn't recognise this phone's token.", with **Fix it**, which opens H2.
5. **Try now**, filled, 56, at the bottom.

Remove asks nothing and offers Undo. Empty: "Nothing is waiting" / "Everything you saved has reached your server."

### I3. Search, offline

The search page with the line "Offline. Searching titles and cards on this phone only." Then "1 card on this phone" and the results, from titles, gists, points, steps and topics in `cards.json`. Then "Full-text search and answers need your server." A question works like a search here.

---

## J. The daily notification

`background.dart`.

### J1. One a day

| Part | Text |
|---|---|
| Title | The short title of the first card that's still open: "Season a cast-iron tawa" |
| Line | "First of today's five. About 3 minutes." Some already done: "3 left of today's five. About 2 minutes." |
| Opened out | The gist, an empty line, then "Then: Boring backups, How Postgres picks an index, Rooftop solar for homes, Rajmachi trek in the rains." |
| Button | **Show tonight** |

`digestNote` in Appendix C writes all three texts and is tested against Android's limits: 30 characters for the title, 40 for the line.

**Rules**

1. **Fetch early.** From 5 am, the 15-minute background task fetches today's five with their pictures and stores them. If the chosen time is before 5:30, start at 00:05. If the server doesn't answer, the next run tries again.
2. **Then put it on the phone's own clock** with `zonedSchedule` for the chosen minute. It arrives on time even if the server is asleep by then. Now the timing is 15 to 30 minutes off, because the background task itself shows it.
3. If the first successful fetch is after the chosen time but before 9 pm, show it straight away. After 9 pm, not at all.
4. No batch, no notification. It must never open to nothing.
5. **Tapping opens that card**, with Today behind it. The payload is `card:<id>`.
6. **Show tonight** moves it to 9 pm, once. Leave the button out if the chosen time is 6 pm or later.
7. Whenever a card is dealt with, schedule it again with what's left. When nothing is left, cancel it, and take it away if it's already showing.
8. Changing the time, or turning it off, takes effect at once.
9. After a restart of the phone, the plugin's boot receiver puts it back (Appendix E).

This compiles against `flutter_local_notifications` 23.2.0. It hasn't been run on a phone:

```dart
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'words.dart';

final _plugin = FlutterLocalNotificationsPlugin();

/// Puts today's notification on the phone's own clock, so it arrives on the
/// minute even if the server is asleep by then. Calling it again replaces it.
Future<void> scheduleDigest(DigestNote note, String cardId, DateTime at,
    {required bool offerTonight}) async {
  final android = _plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  final exact = await android?.canScheduleExactNotifications() ?? false;
  await _plugin.zonedSchedule(
    id: 1,
    title: note.title,
    body: note.body,
    payload: 'card:$cardId',
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'digest',
        'Today’s five',
        channelDescription: 'One notification a day, at the time you chose',
        icon: 'ic_stat_tally',
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(note.big, contentTitle: note.title),
        actions: [
          if (offerTonight)
            const AndroidNotificationAction('tonight', 'Show tonight'),
        ],
      ),
    ),
  );
}
```

The button's handler runs without the app open. It has to be a top-level function with `@pragma('vm:entry-point')`, passed as `onDidReceiveBackgroundNotificationResponse`. Ask for notification permission once, at G3.

If exact alarms aren't allowed, it falls back to an inexact one, which Android may delay by up to an hour.

### J2. A home-screen widget, after version 1

Not part of this build. For later: 4 × 2, the next card always in view. The tally at 26 with "5 left today", the title, the picture. Tapping opens the card. When the five are done: the closed tally, "That's today's five.", "Next at 8:30 tomorrow". Keeping saved things in sight is the best-supported way to get them used, and a widget does that without another notification.

---

## 14. Collections, clean-up and export

### Collections

The artifact left these out, because every card already gets one topic by itself. The build spec asks for them, so here is the quietest way to have them. None of it is drawn. It uses parts that are.

A collection is for a handful of cards someone wants to keep together by hand: "Kitchen ideas", "Goa in March". **It shows up only where a person goes looking for it, and nothing ever asks them to use it.**

| Where | What's there |
|---|---|
| A card's More menu | "Add to a collection" |
| The card itself, under Topics | "Collections" in `titleSmall` and a chip with a folder icon for each. Only if the card is in one |
| Library, Topics | One row above the topics: a folder tile, "Collections", "3 collections". Only if there's at least one |

**Nowhere else:** not when saving, not on Today, not in the notification, not among the filter chips. No covers, no manual order, no badges.

**Adding a card.** A sheet:

1. "Add to a collection" in `titleLarge`, "It stays in Library too." in `bodyMedium`.
2. A row for each collection, 56 high: folder, name, "12 cards", and a tick if the card is in it.
3. Last: a plus and "New collection". Tapping it turns the row into a field, "Name", with **Create and add**. If there are no collections yet, the sheet opens with the field.

One tap does it and closes the sheet: "Season a cast-iron tawa: added to Kitchen ideas" with **Undo**. Tapping a ticked row takes the card out: "Season a cast-iron tawa: removed from Kitchen ideas" with **Undo**.

**The list of collections.** Back, "Collections", a plus at the right for a new one. Rows 72 high: a folder tile, the name, "12 cards". By name, as the server sends them. After the last one is deleted: "No collections yet" / "Open a card, tap More, then Add to a collection."

**One collection.** Like a topic (D3): Back, More, the name in `headlineMedium`, "12 cards", then the cards, newest first. Archived cards are listed too, with "Archived" in the kind line, because they were put here by hand (server #18). More has:

- **Rename**: a dialog with a field. If the name is taken: "You already have a collection with that name."
- **Delete collection**: "Delete this collection?" / "The 12 cards in it stay in your library." / Keep it, **Delete**

| Action | Request |
|---|---|
| List | `GET /collections` |
| Create | `POST /collections` with `{"name": "Kitchen ideas"}`. An existing name returns that collection |
| Rename | `PATCH /collections/{id}` with `{"name": "…"}`. 409 when it's empty or taken |
| Delete | `DELETE /collections/{id}` |
| Add, take out | `PUT` and `DELETE /collections/{id}/items/{item_id}`. Both return the item |
| Cards in it | `GET /items?collection=<id>&state=any`. Until server #18: `filter=all` and `filter=archived`, merged by `saved_at` |
| Is this card in one? | `collections` on the item |

Offline, the sheet says "Collections need your server. Try again when it's back." They aren't queued.

### D6. Weekly clean-up

`cleanup_screen.dart`. In Library only, once a week at most. The server decides when: `GET /cleanup` returns `due: true`. Ask at most once a day, when Library opens.

**The way in** (not drawn): a quiet notice in D1 with the archive icon: "12 cards have waited over 60 days", with **Take a look** and **Not now**.

**The page**

1. Close. "12 cards have waited over 60 days" in `headlineMedium`, "Archived cards stay searchable. They just stop coming up in Today."
2. The cards as rows, in the server's order (oldest first), kind line "Article · saved 11 October", with a checkbox at the right. **All ticked at the start**, because letting go is the hard part.
3. A bar at the bottom: **Not now** (text), **Archive 11** (filled, with the archive icon). The number follows the ticks. With none ticked it says "Keep them all".

- Archive sends `POST /cleanup` with `{"archive_ids": [...]}`, goes back to Library, and says "11 cards archived" with **Undo**. Undo sends `{"archived": false}` for each.
- Not now, Close, and "Keep them all" send an empty list. It then stays quiet for a week.
- Exactly 100 cards: "100 cards or more have waited over 60 days".

### Export

None of this is drawn.

**Everything.** Settings, "Export all cards". A sheet: "Export all cards" / "A zip with one Markdown file per card, archived ones too.", then two rows: "Cards only", "Cards and the full text". While it's fetched: the ring and "Packing your cards". Then Android's share sheet opens with the file, so it can go to Files, Drive or anywhere else.

`GET /export.zip`, or `GET /export.zip?full_text=true`. Download it to a file in the app's cache, not into memory. Delete it before the next export.

**One card.** More, "Export as Markdown": `GET /items/{id}/export.md`, then the share sheet with the file.

---

## 15. Accessibility

Designed to WCAG 2.2 AA. Contrast and touch sizes were measured on the artifact's screens, and the parts in Appendix D pass Flutter's `androidTapTargetGuideline` and `labeledTapTargetGuideline`. TalkBack, large text and real phones still need testing.

| Topic | Requirement | How to test |
|---|---|---|
| Contrast, 1.4.3 and 1.4.11 | Every text pair is at least 6 to 1 in both themes. Field borders, checkboxes and the unread dot pass 3 to 1 | Accessibility Scanner on Today, a card and Library, both themes |
| Touch size, 2.5.8 | Everything is at least 48 × 48, even where the drawing is smaller. The one exception is the numbers inside an answer, at 24, because they sit in a sentence. The same sources are full-size rows right below | "Show layout bounds" |
| No gesture is the only way, 2.5.7 | Each swipe, pinch and drag has a button or menu item that does the same | Do a whole day without swiping |
| Large text, 1.4.4 | Follows the phone's setting up to 200%. Never clamp it, and never fix a height around text. From about 150% (`largeText` in Appendix D): pictures leave the title area and the next card, source tags drop below their point, the action bar becomes two rows of two. Titles are never cut on a card. Material keeps tab labels at 130% by itself | Font size and display size at maximum |
| Not by colour alone, 1.4.1 | Done has a tick and a word. Yellow always comes with an icon and words. The unread dot has a spoken label | Greyscale mode |
| Motion, 2.3.3 | With `disableAnimations`, strokes and cards appear in place | Remove animations, finish a day |
| Time, 2.2.1 | Messages and the Saved confirmation stay until dismissed when TalkBack is on. Everything Undo does can also be done later from the card | TalkBack, tap Later |
| Other languages, 3.1.2 | Cards are in English. The full text may be in Hindi or Punjabi: if it's mostly Devanagari or Gurmukhi letters, give that `Text` the locale `hi` or `pa`, so TalkBack uses the right voice | Open the full text of a Hindi reel |
| Headings | Page titles, "Steps", "Key points", "Source" and list headings are marked `header: true` | Jump by headings |

### What TalkBack says

| On | It says | Actions in the menu |
|---|---|---|
| The tally | "2 of 5 done" | |
| The next card | "Next card. Season a cast-iron tawa so rotis stop sticking. Instagram, 40 seconds, saved yesterday." Then the gist, then the four buttons | |
| A row on Today | "Rajmachi trek in the rains. Reel, 15 seconds. May be incomplete." | Done, Later, Archive |
| A row in Library | The same, with "Unread", "Done" or "Back 1 January" at the end | |
| A step | "Step 3 of 6. Wipe it off until the tawa looks dry…" Then "Slide 4, button" | |
| A source tag | "Play from 4 minutes 40", "Show page 14", "Show screenshot 2", "Show the sentence this comes from" | |
| After Done | "Season a cast-iron tawa, done. 3 left." Focus moves to the next card's title | Undo |
| The Library tab | "1 item needs you, Library, tab 2 of 3" | |
| Saved | "Saved to Save for Later", as a live region | Undo |
| An answer arriving | "Answer ready, from 2 of your cards" | |

**Buttons with only an icon** need a spoken label, as `tooltip` or `semanticLabel`:

| Button | Label |
|---|---|
| Back | "Back to Today", "Back to topics", "Back to the card", otherwise "Back" |
| Close on F2, D6 | "Cancel", "Close" |
| More on a card | "More actions" |
| "Built from the caption and 7 slides" | The words, then "Jump to the source" |
| Pictures in steps and strips | "Open slide 4", "Open screenshot 2" |
| Play | "Play on YouTube", "Play the saved reel", "Play the saved video" |
| Viewer | "Previous slide", "Next slide" |
| Search box | "Search or ask a question", "Clear", and "Edit your question" once it's asked |
| A number in an answer | "Source 1" |
| F2 | "Remove screenshot 3" |
| I2 | "Remove Instagram reel" |
| Token | "Show token", "Hide token" |
| D1 | "All filters" |
| G1, G2 | The tally says "Save for Later" |

Row actions are `customSemanticsActions` on the row. Announce with `SemanticsService.sendAnnouncement(View.of(context), …)`, because `announce` is deprecated in this version. Icons beside words are left out for screen readers.

---

## 16. Change list, in order

"First" fixes something that misleads or loses work. "Next" is the design. "Then" is finish. The order also keeps the app working after every step.

| # | When | What | Files | Server |
|---|---|---|---|---|
| 1 | First | Count a card as dealt with when it's read, archived or resting. Move it to Earlier today and say so, with Undo | `digest_screen.dart` | |
| 2 | First | Stop marking cards read when they're opened. Done does it, then shows the next card of the five | `card_screen.dart`: `_load`, `_patch` | |
| 3 | First | Later is 7 days, with the date in the message and Change beside it. Undo restores all three fields | `widgets.dart`: `triageBody`. `words.dart` | #1 |
| 4 | First | Never show the server's raw error. Use `plainError` | `widgets.dart`, `card_screen.dart`, `api.dart`: `describeError` | #17 |
| 5 | First | Messages with an action must go away: `persist: false` | `parts.dart`: `showMessage` | |
| 6 | First | Store today's five with their pictures, the last 100 cards, and what's waiting. Queue Done, Later and Archive | New `cache.dart`. `queue.dart` | #9 |
| 7 | First | Notification: short title, the gist when opened out, opens that card. Fetched from 5 am, shown to the minute | `background.dart`, `main.dart`, the manifest | #8 |
| 8 | Next | Colours, type and parts: Appendix A to D, and the fonts. Do this before reworking screens | `theme.dart`, `tally.dart`, `words.dart`, `parts.dart`, `pubspec.yaml`, `widgets.dart` | |
| 9 | Next | Today: one next card with buttons, quiet rows below, the tally instead of the bar, a real end screen | `digest_screen.dart`, `main.dart` | #1 |
| 10 | Next | Card: sources in the right margin, steps before points, "Built from" under the title, Source on its own ground, one bar of four | `card_screen.dart`, `viewer_screen.dart`, `text_screen.dart`, `video.dart`, `models.dart` | #2 |
| 11 | Next | Share: Undo, the stored list at once, labels by kind and time, screenshots sorted and numbered, failed items offered too | `share.dart`, `queue.dart` | #4, #6 |
| 12 | Next | Library: Recent and Topics instead of two rows of chips, starts with everything, date headings, kind filters, one row for what needs you | `feed_screen.dart`, `topics_screen.dart` | #5, #13 |
| 13 | Next | Search: no Ask switch. Offer an answer, give one to a question. Numbers open the passage | `search_screen.dart` | #3, #10 |
| 14 | Next | Needs screenshots and its sister pages, with the system photo picker | `waiting_screen.dart` | #6, #7, #15 |
| 15 | Then | Settings apply as they're made. Test and save for the server. Theme choice. Waiting to send as its own page | `settings_screen.dart`, `settings.dart` | #14 |
| 16 | Then | First run: connect, pick a moment, save one thing | `setup_screens.dart`, `main.dart` | #14 |
| 17 | Then | Weekly clean-up | `cleanup_screen.dart`, `feed_screen.dart` | Done |
| 18 | Then | Collections | `topics_screen.dart`, `card_screen.dart` | Done, #18 |
| 19 | Then | Export | `settings_screen.dart`, `card_screen.dart` | Done |
| 20 | Then | Launcher and notification icons | `android/app/src/main/res`, the manifest | |
| 21 | Then | The event log | New `events.dart` | #11 |
| 22 | Then | Example questions in Search | `search_screen.dart` | #12 |

### Already right in the build. Keep it

- Today is home, and there's no lifetime count.
- The share screen is see-through and asks nothing.
- Saves are written to the phone before they're sent, and claimed by renaming, so nothing is sent twice.
- The day's cards stay fixed once chosen. Finish early, and no reminder comes.
- Stored reels play inside the card, and nothing loads until play is tapped.
- An older answer in Search can't overwrite a newer one.

---

## 17. What still needs checking on a phone

The design was built and measured in a browser, and the code in the appendices was tested without a phone. These need the real thing.

| Check | Why it's open |
|---|---|
| **Screenshot order.** Share seven screenshots from the gallery, then pick the same seven with Add screenshots | Shared files keep their names, so the time in the name should work. Which names, and which order, the photo picker gives isn't confirmed. F2 with "Reverse the order" is the safety net |
| **The notification arrives on the minute** after a night in a drawer, and again after a restart | Samsung puts unused apps to sleep. If it's late, take the app off the "Sleeping apps" list, or say so in Settings |
| **The title isn't cut** on this phone, with its font size | 30 characters is Android's own advice, not a promise |
| **"Saved" within a second**, first share of the day included | The share screen starts its own Flutter engine. If it's slow, write that one screen natively |
| **Open and Connect** from the confirmation | The way they start the main app is a suggestion, not tried |
| **A PDF without a link** opens in another app | Needs a package that isn't chosen yet |
| **TalkBack through a whole day**, and everything at 200% text | Only the small parts in Appendix D were tested, and only by Flutter's own checks |
| **Source tags land on the right words** | Depends on how exactly the model copies quotes (server #2). Check ten cards by hand |

**Not specified, on purpose:** the widget (J2) is for after version 1, and "Rename or merge topic" (D3) waits for an endpoint.

---

## Appendix A: theme.dart

Replaces `lib/theme.dart`. `appTheme(Brightness)` keeps its name, so `main.dart` and `share.dart` work as they are. The colour values were written by a script from the design's own source.

```dart
import 'package:material_ui/material_ui.dart';

// Colours: ballpoint blue on cool paper. Blue is for things you can press and
// strokes you have earned. Yellow (tertiaryContainer) only ever means "look at
// this": May be incomplete, Needs screenshots. Red is for something that can't
// go on or can't be undone.

const lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2540C4),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFDEE3FF),
  onPrimaryContainer: Color(0xFF0B1B6B),
  secondary: Color(0xFF4A5268),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE1E5F3),
  onSecondaryContainer: Color(0xFF1B2236),
  tertiary: Color(0xFF6A5400),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFE27A),
  onTertiaryContainer: Color(0xFF2B2200),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFBE2DF),
  onErrorContainer: Color(0xFF5B120D),
  surface: Color(0xFFF5F6FA),
  onSurface: Color(0xFF161A26),
  onSurfaceVariant: Color(0xFF4D5468),
  outline: Color(0xFF747B91),
  outlineVariant: Color(0xFFD3D8E5),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFAFBFE),
  surfaceContainer: Color(0xFFECEEF6),
  surfaceContainerHigh: Color(0xFFE5E8F2),
  surfaceContainerHighest: Color(0xFFDDE1ED),
  inverseSurface: Color(0xFF242938),
  onInverseSurface: Color(0xFFF1F3FA),
  inversePrimary: Color(0xFFBAC4FF),
  surfaceTint: Color(0x00000000),
);

const darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFBAC4FF),
  onPrimary: Color(0xFF0C1C78),
  primaryContainer: Color(0xFF2A3D9E),
  onPrimaryContainer: Color(0xFFE1E5FF),
  secondary: Color(0xFFC1C7DB),
  onSecondary: Color(0xFF2A3042),
  secondaryContainer: Color(0xFF343B51),
  onSecondaryContainer: Color(0xFFE0E4F3),
  tertiary: Color(0xFFF0CE52),
  onTertiary: Color(0xFF382D00),
  tertiaryContainer: Color(0xFF4B3E08),
  onTertiaryContainer: Color(0xFFFFE79A),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF5C1813),
  onErrorContainer: Color(0xFFFFDAD5),
  surface: Color(0xFF10131C),
  onSurface: Color(0xFFE6E9F3),
  onSurfaceVariant: Color(0xFFB3B9CC),
  outline: Color(0xFF868DA3),
  outlineVariant: Color(0xFF333A4D),
  surfaceContainerLowest: Color(0xFF0B0E15),
  surfaceContainerLow: Color(0xFF181C28),
  surfaceContainer: Color(0xFF1C212E),
  surfaceContainerHigh: Color(0xFF252B3A),
  surfaceContainerHighest: Color(0xFF2F3647),
  inverseSurface: Color(0xFFE6E9F3),
  onInverseSurface: Color(0xFF242938),
  inversePrimary: Color(0xFF2540C4),
  surfaceTint: Color(0x00000000),
);

/// Colours and shadows that Material has no role for: `context.sfl.card`.
@immutable
class SflColors extends ThemeExtension<SflColors> {
  /// The next card on Today, an answer, text fields, unchosen options.
  final Color card;

  /// Bottom sheets and dialogs.
  final Color sheet;

  /// The overflow menu.
  final Color menu;

  /// Tally strokes that aren't drawn yet.
  final Color tallyIdle;

  /// The dot on the Library tab.
  final Color needsDot;

  /// The two halves of a segmented switch: its track, and the chosen pill.
  final Color track;
  final Color trackChosen;

  /// Under sheets, menus and messages. Cards never have a shadow.
  final List<BoxShadow> shadow;

  const SflColors({
    required this.card,
    required this.sheet,
    required this.menu,
    required this.tallyIdle,
    required this.needsDot,
    required this.track,
    required this.trackChosen,
    required this.shadow,
  });

  static const light = SflColors(
    card: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    menu: Color(0xFFFFFFFF),
    tallyIdle: Color(0xFFC5CBDC),
    needsDot: Color(0xFFD99E00),
    track: Color(0xFFE5E8F2),
    trackChosen: Color(0xFFFFFFFF),
    shadow: [
      BoxShadow(offset: Offset(0, 6), blurRadius: 24, color: Color(0x2E141A32)),
    ],
  );

  static const dark = SflColors(
    card: Color(0xFF181C28),
    sheet: Color(0xFF1C212E),
    menu: Color(0xFF252B3A),
    tallyIdle: Color(0xFF434B62),
    needsDot: Color(0xFFF0CE52),
    track: Color(0xFF1C212E),
    trackChosen: Color(0xFF343B51),
    shadow: [
      BoxShadow(offset: Offset(0, 6), blurRadius: 24, color: Color(0x80000000)),
    ],
  );

  @override
  SflColors copyWith({
    Color? card,
    Color? sheet,
    Color? menu,
    Color? tallyIdle,
    Color? needsDot,
    Color? track,
    Color? trackChosen,
    List<BoxShadow>? shadow,
  }) =>
      SflColors(
        card: card ?? this.card,
        sheet: sheet ?? this.sheet,
        menu: menu ?? this.menu,
        tallyIdle: tallyIdle ?? this.tallyIdle,
        needsDot: needsDot ?? this.needsDot,
        track: track ?? this.track,
        trackChosen: trackChosen ?? this.trackChosen,
        shadow: shadow ?? this.shadow,
      );

  @override
  SflColors lerp(SflColors? other, double t) => other == null
      ? this
      : SflColors(
          card: Color.lerp(card, other.card, t)!,
          sheet: Color.lerp(sheet, other.sheet, t)!,
          menu: Color.lerp(menu, other.menu, t)!,
          tallyIdle: Color.lerp(tallyIdle, other.tallyIdle, t)!,
          needsDot: Color.lerp(needsDot, other.needsDot, t)!,
          track: Color.lerp(track, other.track, t)!,
          trackChosen: Color.lerp(trackChosen, other.trackChosen, t)!,
          shadow: BoxShadow.lerpList(shadow, other.shadow, t)!,
        );
}

extension SflTheme on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  SflColors get sfl => Theme.of(this).extension<SflColors>()!;
}

// Type. Both files are variable fonts bundled with the app; Flutter sets their
// weight from FontWeight. Sizes follow the phone's text size setting.
const _heading = 'Schibsted Grotesk';
const _body = 'Atkinson Hyperlegible Next';

TextStyle _style(String family, double size, double line, FontWeight weight,
        [double tracking = 0]) =>
    TextStyle(
      fontFamily: family,
      fontSize: size,
      height: line / size,
      fontWeight: weight,
      letterSpacing: tracking,
      leadingDistribution: TextLeadingDistribution.even,
    );

/// Three styles that TextTheme has no slot for.
abstract final class SflText {
  /// The gist on an open card, and a note's own words.
  static final gist = _style(_body, 19, 28, FontWeight.w400);

  /// A written answer in Search.
  static final answer = _style(_body, 18, 29, FontWeight.w400);

  /// Labels on chips.
  static final chip = _style(_body, 14, 20, FontWeight.w600);
}

final _text = TextTheme(
  displaySmall: _style(_heading, 34, 40, FontWeight.w700, -0.6),
  headlineMedium: _style(_heading, 28, 34, FontWeight.w700, -0.4),
  headlineSmall: _style(_heading, 25, 31, FontWeight.w700, -0.3),
  titleLarge: _style(_heading, 21, 27, FontWeight.w700, -0.2),
  titleMedium: _style(_heading, 17, 22, FontWeight.w600, -0.1),
  titleSmall: _style(_heading, 15, 20, FontWeight.w700),
  bodyLarge: _style(_body, 17, 25, FontWeight.w400),
  bodyMedium: _style(_body, 15, 22, FontWeight.w400),
  bodySmall: _style(_body, 13, 18, FontWeight.w400),
  labelLarge: _style(_body, 15, 20, FontWeight.w600),
  labelMedium: _style(_body, 13, 16, FontWeight.w600),
  labelSmall: _style(_body, 12, 16, FontWeight.w600),
);

/// The app's light and dark themes, shared by the main app and the share
/// overlay. Wallpaper colours are deliberately not used.
ThemeData appTheme(Brightness b) {
  final light = b == Brightness.light;
  final c = light ? lightScheme : darkScheme;
  final x = light ? SflColors.light : SflColors.dark;
  final text = _text.apply(bodyColor: c.onSurface, displayColor: c.onSurface);
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width));

  return ThemeData(
    useMaterial3: true,
    colorScheme: c,
    scaffoldBackgroundColor: c.surface,
    fontFamily: _body,
    textTheme: text,
    extensions: [x],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      toolbarHeight: 56,
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 80,
      elevation: 0,
      backgroundColor: c.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.secondaryContainer,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected)
              ? c.onSecondaryContainer
              : c.onSurfaceVariant)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) =>
          text.labelMedium!.copyWith(
              color: s.contains(WidgetState.selected)
                  ? c.onSurface
                  : c.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
        iconSize: 20,
        disabledBackgroundColor: c.surfaceContainerHighest,
        disabledForegroundColor: light ? const Color(0xFF565D71) : c.onSurfaceVariant,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        foregroundColor: c.onSurface,
        side: BorderSide(color: c.outline),
        textStyle: text.labelLarge,
        iconSize: 20,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        foregroundColor: c.primary,
        textStyle: text.labelLarge,
        iconSize: 20,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.onSurfaceVariant,
      ),
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: c.primaryContainer,
      side: WidgetStateBorderSide.resolveWith((s) => BorderSide(
          color: s.contains(WidgetState.selected)
              ? Colors.transparent
              : c.outlineVariant)),
      shape: round(10),
      labelStyle: SflText.chip.copyWith(
          color: WidgetStateColor.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? c.onPrimaryContainer
                  : c.onSurface)),
      iconTheme: IconThemeData(size: 18, color: c.onSurface),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: x.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15.5),
      border: field(c.outline, 1),
      enabledBorder: field(c.outline, 1),
      focusedBorder: field(c.primary, 2),
      errorBorder: field(c.error, 2),
      focusedErrorBorder: field(c.error, 2),
      helperStyle: text.bodySmall!.copyWith(color: c.onSurfaceVariant),
      errorStyle: text.bodySmall!.copyWith(color: c.error),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.inverseSurface,
      contentTextStyle: text.bodyMedium!.copyWith(color: c.onInverseSurface),
      actionTextColor: c.inversePrimary,
      insetPadding: const EdgeInsets.all(12),
      shape: round(14),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: x.sheet,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: light ? const Color(0x730A0D18) : const Color(0x99000000),
      showDragHandle: true,
      dragHandleColor: c.outline,
      dragHandleSize: const Size(32, 4),
      constraints: const BoxConstraints(maxWidth: 600),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: x.sheet,
      surfaceTintColor: Colors.transparent,
      shape: round(28),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge!.copyWith(color: c.onSurfaceVariant),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: x.menu,
      surfaceTintColor: Colors.transparent,
      shape: round(16),
      textStyle: text.bodyLarge,
    ),
    dividerTheme:
        DividerThemeData(color: c.outlineVariant, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      circularTrackColor: c.outlineVariant,
      strokeWidth: 3,
      strokeCap: StrokeCap.round,
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? Icon(Icons.check, size: 16, color: c.primary)
              : null),
    ),
  );
}
```

## Appendix B: tally.dart

```dart
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Today's progress as a hand tally: one stroke per card, and the fifth
/// closes it. Draws the newest stroke along its length when [done] goes up.
class Tally extends StatefulWidget {
  /// Cards in today's batch, 1 to 5.
  final int total;

  /// How many of them have been dealt with: Done, Later or Archive.
  final int done;

  /// 56 on Today, 26 in a card's top bar, 160 on the end screen, 64 in first run.
  final double height;

  /// Spoken instead of "2 of 5 done", for example "All five done".
  final String? label;

  const Tally({
    super.key,
    required this.total,
    required this.done,
    this.height = 56,
    this.label,
  });

  @override
  State<Tally> createState() => _TallyState();
}

class _TallyState extends State<Tally> with SingleTickerProviderStateMixin {
  // The stroke waits 80 ms, so the next card is already moving in.
  static const _wait = Duration(milliseconds: 80);
  late final _c = AnimationController(vsync: this, value: 1);
  late Animation<double> _progress = _c;

  @override
  void didUpdateWidget(Tally old) {
    super.didUpdateWidget(old);
    if (widget.done <= old.done || widget.total != old.total) {
      _c.value = 1; // Undo, or a new day: no animation
      return;
    }
    final closes = widget.total == 5 && widget.done == 5;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
      if (closes) HapticFeedback.mediumImpact();
      return;
    }
    final draw = closes ? Durations.long4 : Durations.long1;
    final whole = _wait + draw;
    _progress = CurvedAnimation(
      parent: _c,
      curve: Interval(_wait.inMilliseconds / whole.inMilliseconds, 1,
          curve: Easing.emphasizedDecelerate),
    );
    _c.duration = whole;
    _c.forward(from: 0).whenComplete(() {
      if (closes && mounted) HapticFeedback.mediumImpact();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.total.clamp(1, 5);
    return Semantics(
      image: true,
      label: widget.label ?? '${widget.done} of ${widget.total} done',
      child: SizedBox(
        height: widget.height,
        width: widget.height * TallyPainter.boxWidth(total) / TallyPainter.boxHeight,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: TallyPainter(
              total: total,
              done: widget.done.clamp(0, total),
              progress: _progress.value,
              ink: context.colors.primary,
              idle: context.sfl.tallyIdle,
            ),
          ),
        ),
      ),
    );
  }
}

/// The strokes, in a box 64 high and 82 wide (narrower below five cards).
/// Everything is scaled together, so the stroke keeps its proportion.
class TallyPainter extends CustomPainter {
  final int total;
  final int done;

  /// How much of the newest stroke is drawn, 0 to 1.
  final double progress;
  final Color ink;
  final Color idle;

  const TallyPainter({
    required this.total,
    required this.done,
    this.progress = 1,
    required this.ink,
    required this.idle,
  });

  static const boxHeight = 64.0;
  static const strokeWidth = 7.0;

  static double boxWidth(int total) => total >= 5 ? 82 : 24 + 19.0 * (total - 1);

  /// Top and bottom of each upright.
  static const uprights = [
    (Offset(13.5, 8), Offset(10.5, 56)),
    (Offset(31.5, 6), Offset(30.5, 58)),
    (Offset(49.5, 8), Offset(50.5, 56)),
    (Offset(69.5, 6), Offset(70, 58)),
  ];

  /// The fifth stroke, from lower left to upper right.
  static const cross = (Offset(4, 47), Offset(78, 17));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / boxHeight);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    void line((Offset, Offset) s, Color color, [double part = 1]) {
      if (part <= 0) return;
      canvas.drawLine(s.$1, Offset.lerp(s.$1, s.$2, part)!, pen..color = color);
    }

    // An undrawn fifth stroke lies under the uprights, a drawn one on top.
    if (total == 5 && (done < 5 || progress < 1)) line(cross, idle);
    for (var i = 0; i < total && i < 4; i++) {
      final newest = i == done - 1;
      if (i >= done || (newest && progress < 1)) line(uprights[i], idle);
      if (i < done) line(uprights[i], ink, newest ? progress : 1);
    }
    if (total == 5 && done == 5) line(cross, ink, progress);
  }

  @override
  bool shouldRepaint(TallyPainter old) =>
      old.total != total ||
      old.done != done ||
      old.progress != progress ||
      old.ink != ink ||
      old.idle != idle;
}

/// The Today tab's icon: the same five strokes on a 24 grid. Takes its colour
/// and size from IconTheme, like any Icon.
class TallyIcon extends StatelessWidget {
  final double? size;
  const TallyIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => _GridIcon(size, const [
        (Offset(5.5, 4.5), Offset(5, 19.5)),
        (Offset(10, 4), Offset(10, 20)),
        (Offset(14.5, 4.5), Offset(14.5, 19.5)),
        (Offset(19, 4), Offset(19, 20)),
        (Offset(2, 16.5), Offset(22, 7.5)),
      ]);
}

/// The Library tab's icon: a card with two more behind it.
class LibraryIcon extends StatelessWidget {
  final double? size;
  const LibraryIcon({super.key, this.size});

  @override
  Widget build(BuildContext context) => _GridIcon(size, const [
        (Offset(7, 3), Offset(17, 3)),
        (Offset(5, 7), Offset(19, 7)),
      ], box: RRect.fromLTRBR(3, 11, 21, 22, const Radius.circular(2.5)));
}

class _GridIcon extends StatelessWidget {
  final double? size;
  final List<(Offset, Offset)> lines;
  final RRect? box;
  const _GridIcon(this.size, this.lines, {this.box});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    return CustomPaint(
      size: Size.square(size ?? theme.size ?? 24),
      painter: _GridIconPainter(lines, box, theme.color ?? context.colors.onSurface),
    );
  }
}

class _GridIconPainter extends CustomPainter {
  final List<(Offset, Offset)> lines;
  final RRect? box;
  final Color color;
  const _GridIconPainter(this.lines, this.box, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..color = color;
    for (final (a, b) in lines) {
      canvas.drawLine(a, b, pen);
    }
    if (box != null) canvas.drawRRect(box!, pen);
  }

  @override
  bool shouldRepaint(_GridIconPainter old) => old.color != color;
}
```

## Appendix C: words.dart

No Flutter in here, so the background task can use it and it's quick to test.

```dart
/// Everything the app says that depends on data: counts, dates, short titles
/// and what went wrong. No Flutter imports, so it's easy to test and the
/// background task can use it too.
library;

const _days = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday' //
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December'
];

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Whole days from [a] to [b], safe across clock changes.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

/// "1 January", with the year only when it isn't this year or the next month.
String longDate(DateTime d, DateTime now) {
  final near = daysBetween(now, d).abs() < 180;
  final base = '${d.day} ${_months[d.month - 1]}';
  return d.year == now.year || near ? base : '$base ${d.year}';
}

/// "Fri 1 January", used in messages.
String dayAndDate(DateTime d, DateTime now) =>
    '${_days[d.weekday - 1].substring(0, 3)} ${longDate(d, now)}';

/// "Fri 1 Jan", used in the Later sheet.
String shortDate(DateTime d) =>
    '${_days[d.weekday - 1].substring(0, 3)} ${d.day} ${_months[d.month - 1].substring(0, 3)}';

/// "Friday 25 December", under the heading on Today.
String todayLine(DateTime now) =>
    '${_days[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}';

/// "8:30 am", or "08:30" when the phone uses the 24-hour clock.
String clock(DateTime t, {bool h24 = false}) {
  final m = t.minute.toString().padLeft(2, '0');
  if (h24) return '${t.hour.toString().padLeft(2, '0')}:$m';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
}

/// "today", "yesterday", "Tuesday", "5 November". For lists and topics.
String when(DateTime t, DateTime now) {
  final n = daysBetween(t, now);
  if (n <= 0) return 'today';
  if (n == 1) return 'yesterday';
  if (n < 7) return _days[t.weekday - 1];
  return longDate(t, now);
}

/// "saved yesterday", "saved on Tuesday", "from 5 November". For Today.
String savedPhrase(DateTime t, DateTime now) {
  final n = daysBetween(t, now);
  if (n >= 7) return 'from ${longDate(t, now)}';
  return n >= 2 ? 'saved on ${when(t, now)}' : 'saved ${when(t, now)}';
}

/// "today, 8:42 pm", "24 December, 9:12 pm".
String savedAt(DateTime t, DateTime now, {bool h24 = false}) =>
    '${daysBetween(t, now) < 2 ? when(t, now) : longDate(t, now)}, ${clock(t, h24: h24)}';

/// The time a card takes to read: "40 sec", "1 min", "2 min".
String readTime(int seconds) => seconds < 60
    ? '$seconds sec'
    : seconds < 90
        ? '1 min'
        : '${(seconds / 60).round()} min';

int _minutes(int seconds) => seconds <= 0 ? 1 : (seconds / 60).ceil();

/// "about 3 minutes", always rounded up.
String aboutMinutes(int seconds) {
  final m = _minutes(seconds);
  return m == 1 ? 'about 1 minute' : 'about $m minutes';
}

/// The heading on Today.
String todayHeading({required int total, required int done, required int secondsLeft}) {
  final left = total - done;
  if (left <= 0) return total == 5 ? 'That’s today’s five.' : 'That’s all for today.';
  if (total == 1) return '1 card, about a minute';
  if (done == 0) return '$total cards, ${aboutMinutes(secondsLeft)}';
  return left == 1 ? '1 left, about a minute' : '$left left, ${aboutMinutes(secondsLeft)}';
}

/// A title that fits in a notification or a message. The server's
/// `short_title` wins; otherwise cut at the last space.
String shortTitle(String title, {String? fromServer, int max = 28}) {
  final given = fromServer?.trim() ?? '';
  if (given.isNotEmpty && given.length <= max) return given;
  var t = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  // A subtitle after a colon or dash is the first thing to go.
  final head = t.split(RegExp(r'\s[-–—|]\s|:\s')).first.trim();
  if (head.length >= 10) t = head;
  if (t.length <= max) return t;
  t = t.substring(0, max + 1);
  final cut = t.lastIndexOf(' ');
  t = t.substring(0, cut > max ~/ 2 ? cut : max);
  const weak = {'a', 'an', 'and', 'as', 'at', 'by', 'for', 'from', 'in', 'is', //
      'of', 'on', 'or', 'so', 'the', 'to', 'with'};
  var words = t.split(' ');
  while (words.length > 2 && weak.contains(words.last.toLowerCase())) {
    words = words.sublist(0, words.length - 1);
  }
  return words.join(' ').replaceAll(RegExp(r'[\s,;:.\-–—]+$'), '');
}

/// "Name (@handle)" → "Name".
String? plainAuthor(String? author) {
  final a = author?.replaceFirst(RegExp(r'\s*\(@[^)]*\)\s*$'), '').trim();
  return a == null || a.isEmpty ? null : a;
}

class LaterOption {
  final String label;
  final DateTime date;
  const LaterOption(this.label, this.date);
}

/// The rows of the Later sheet, in date order, each with a real date.
List<LaterOption> laterOptions(DateTime now) {
  final today = dayOf(now);
  DateTime plus(int n) => DateTime(today.year, today.month, today.day + n);
  final lastDay = DateTime(today.year, today.month + 2, 0).day;
  final month = DateTime(
      today.year, today.month + 1, today.day > lastDay ? lastDay : today.day);
  // The first Saturday that isn't today or tomorrow.
  var toSaturday = (DateTime.saturday - today.weekday) % 7;
  if (toSaturday < 2) toSaturday += 7;
  final list = [
    LaterOption('Tomorrow', plus(1)),
    LaterOption('In a week', plus(7)),
    if (toSaturday != 7)
      LaterOption(today.weekday < DateTime.friday ? 'This weekend' : 'Next weekend',
          plus(toSaturday)),
    LaterOption('In a month', month),
  ]..sort((a, b) => a.date.compareTo(b.date));
  return list;
}

enum Fix { addScreenshots, tryAgain, openOriginal, delete, settings }

class PlainError {
  final String text;
  final List<Fix> offers;
  const PlainError(this.text, this.offers);
}

/// The server's own words, turned into something a person can act on. Keep the
/// original for "What went wrong".
PlainError plainError(String? raw,
    {String sourceType = '', DateTime? now, DateTime? retryAt, bool h24 = false}) {
  final e = (raw ?? '').toLowerCase();
  final n = now ?? DateTime.now();
  if (e.contains('llm call failed')) {
    return const PlainError(
        'The AI that writes your cards isn’t answering. It may not be running on your server.',
        [Fix.tryAgain]);
  }
  if (e.contains('paused until')) {
    final at = retryAt ?? _pausedUntil(raw!);
    final wait = at == null
        ? 'Waiting until tomorrow.'
        : 'Waiting until ${clock(at, h24: h24)}${_dayWord(at, n)}.';
    return PlainError('$wait Instagram asked your server to slow down.',
        const [Fix.addScreenshots]);
  }
  if (e.contains('daily instagram limit')) {
    final cap = RegExp(r'limit of (\d+)').firstMatch(e)?.group(1);
    return PlainError(
        'Waiting until tomorrow. Your server has done its ${cap ?? ''} '
                'Instagram downloads for today.'
            .replaceAll('  ', ' '),
        const [Fix.addScreenshots]);
  }
  if (e.contains('no instagram cookies')) {
    return const PlainError(
        'Your server isn’t signed in to Instagram, so posts need screenshots.',
        [Fix.addScreenshots]);
  }
  if (e.contains('instagram download failed')) {
    return const PlainError('Instagram blocked the download.',
        [Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('x download failed')) {
    return const PlainError(
        'X blocked the download.', [Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('could not extract readable text') ||
      e.contains('401 unauthorized') ||
      e.contains('403 forbidden')) {
    return const PlainError(
        'Your server couldn’t read this page. It may need a login.',
        [Fix.openOriginal, Fix.addScreenshots, Fix.tryAgain]);
  }
  if (e.contains('no captions or description')) {
    return const PlainError(
        'This video has no captions and no clear speech.', [Fix.openOriginal]);
  }
  if (e.contains('nothing readable could be extracted')) {
    return const PlainError('There was no text to make a card from.',
        [Fix.openOriginal, Fix.delete]);
  }
  if (e.contains('404 not found') || e.contains('410 gone')) {
    return const PlainError(
        'This page is gone.', [Fix.openOriginal, Fix.delete]);
  }
  if (e.contains('timeout') || e.contains('timed out')) {
    return const PlainError('The site didn’t answer.', [Fix.tryAgain]);
  }
  return const PlainError(
      'Something went wrong on your server.', [Fix.tryAgain]);
}

/// Older servers only put the time in the text: "paused until 2026-12-26T03:00 UTC".
DateTime? _pausedUntil(String raw) {
  final m = RegExp(r'until (\d{4}-\d\d-\d\dT\d\d:\d\d)').firstMatch(raw);
  return m == null ? null : DateTime.tryParse('${m.group(1)}Z')?.toLocal();
}

String _dayWord(DateTime t, DateTime now) => switch (daysBetween(now, t)) {
      0 => ' today',
      1 => ' tomorrow',
      _ => ' on ${dayAndDate(t, now)}',
    };

/// What a saved thing is called in lists: "Article · 40 sec".
String kindLabel(String sourceType) => switch (sourceType) {
      'youtube' => 'YouTube',
      'video' => 'Video',
      'instagram_post' => 'Instagram',
      'instagram_reel' => 'Reel',
      'tweet' => 'X post',
      'pdf' => 'PDF',
      'image' => 'Screenshots',
      'note' => 'Note',
      _ => 'Article',
    };

/// The same, when it has no title yet: "Instagram post needs screenshots".
String kindBeforeCard(String sourceType) => switch (sourceType) {
      'youtube' => 'YouTube video',
      'instagram_post' => 'Instagram post',
      'instagram_reel' => 'Instagram reel',
      _ => kindLabel(sourceType),
    };

/// One row of `contents`: where the text came from, and the text.
typedef Part = ({String label, String text});

int _numbered(List<Part> parts, String noun) => parts
    .map((p) => RegExp('^$noun (\\d+)').firstMatch(p.label)?.group(1))
    .whereType<String>()
    .toSet()
    .length;

int wordCount(String text) => RegExp(r'\S+').allMatches(text).length;

int _wordsOnScreen(List<Part> parts) => parts
    .where((p) => p.label.contains('ON-SCREEN TEXT'))
    .fold(0, (n, p) => n + wordCount(p.text));

/// "the caption and 7 slides", for the line under a card's title. Null for
/// notes, and when there's nothing to name.
String? builtFrom(List<Part> parts, String sourceType) {
  if (sourceType == 'note') return null;
  bool has(String s) => parts.any((p) => p.label.contains(s));
  String many(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';
  final slides = _numbered(parts, 'SLIDE');
  final shots = _numbered(parts, 'SCREENSHOT');
  final pages = _numbered(parts, 'PAGE');
  final posts = _numbered(parts, 'POST');
  final pictures = _numbered(parts, 'ATTACHMENT') + _numbered(parts, 'IMAGE');
  final single = parts.any((p) => p.label == 'IMAGE');
  final onScreen = _wordsOnScreen(parts);
  final list = [
    if (parts.any((p) => p.label == 'CAPTION')) 'the caption',
    if (has('TRANSCRIPT')) 'the transcript',
    if (has('VIDEO DESCRIPTION')) 'the description',
    if (has('ARTICLE TEXT')) 'the article text',
    if (posts > 0) many(posts, 'post') else if (has('POST TEXT')) 'the post',
    if (slides > 0) many(slides, 'slide'),
    if (shots > 0) many(shots, 'screenshot'),
    if (pages > 0) many(pages, 'page'),
    if (pictures > 0) many(pictures, 'picture'),
    if (single) sourceType == 'image' ? '1 screenshot' : 'the picture',
    if (has('SPEECH')) 'the speech',
    if (onScreen > 0) onScreen < 10 ? 'a little on-screen text' : 'on-screen text',
  ];
  if (list.isEmpty) return null;
  // "the transcript and the description" → "the transcript and description"
  for (var i = list.length - 1; i > 0; i--) {
    if (list[i].startsWith('the ') && list[i - 1].startsWith('the ')) {
      list[i] = list[i].substring(4);
    }
  }
  return list.length == 1
      ? list.first
      : '${list.sublist(0, list.length - 1).join(', ')} and ${list.last}';
}

/// What to say in the yellow panel. The server only sends yes or no, so the
/// reason is read from what is missing.
String whyIncomplete(List<Part> parts, String sourceType) {
  bool has(String s) => parts.any((p) => p.label.contains(s));
  final caption = parts.any((p) => p.label == 'CAPTION');
  if ((sourceType == 'instagram_reel' || sourceType == 'video') &&
      !has('SPEECH') &&
      !has('SCREENSHOT')) {
    final n = _wordsOnScreen(parts);
    final what = sourceType == 'video' ? 'video' : 'reel';
    final screen = switch (n) {
      0 => 'and no words on screen',
      1 => 'and only one word on screen',
      < 30 => 'and only $n words on screen',
      _ => 'only words on screen',
    };
    return 'There is no speech in this $what, $screen.'
        '${caption && n < 30 ? ' Most of this comes from the caption.' : ''}';
  }
  if (sourceType == 'youtube' && !has('TRANSCRIPT')) {
    return 'The video has no captions and no clear speech. This comes from its description.';
  }
  if (has('ARTICLE TEXT') &&
      parts.firstWhere((p) => p.label == 'ARTICLE TEXT').text.length < 1000) {
    return 'Only the first part of the page could be read. The rest may need a login.';
  }
  if (sourceType == 'pdf') {
    final read = parts
        .map((p) => int.tryParse(RegExp(r'^PAGE (\d+)').firstMatch(p.label)?.group(1) ?? ''))
        .whereType<int>()
        .toSet();
    final last = read.isEmpty ? 0 : read.reduce((a, b) => a > b ? a : b);
    final missing = last - read.length;
    if (missing > 0) {
      return '$missing of $last pages had no text that could be read.';
    }
  }
  return 'Little of this one could be read, so points may be missing.';
}

/// Screenshots in the order they were taken. Names usually carry the time
/// (Screenshot_20261225_204210.jpg), or a number that goes up. If neither, the
/// order they arrived in is kept.
List<String> inOrderTaken(List<String> paths) {
  final time = RegExp(
      r'(20\d\d)[-_.]?(\d\d)[-_.]?(\d\d)[-_. ]?(\d\d)[-_.]?(\d\d)[-_.]?(\d\d)(?:[-_.]?(\d{3})(?!\d))?');
  String base(String p) =>
      p.split('/').last.replaceFirst(RegExp(r'\.[^.]*$'), '');
  List<String>? by(String? Function(String name) key) {
    final keyed = [
      for (final (i, p) in paths.indexed) (key(base(p)), i, p),
    ];
    if (keyed.any((k) => k.$1 == null)) return null;
    keyed.sort((a, b) {
      final c = a.$1!.compareTo(b.$1!);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    return [for (final k in keyed) k.$3];
  }

  return by((n) {
        final m = time.firstMatch(n);
        return m == null
            ? null
            : [for (var g = 1; g <= 6; g++) m[g]!, m[7] ?? '000'].join();
      }) ??
      by((n) => RegExp(r'^\d+$').hasMatch(n) ? n.padLeft(20, '0') : null) ??
      paths;
}

typedef DigestNote = ({String title, String body, String big});

/// The one notification. [left] is what's still to deal with, in order.
DigestNote digestNote(
    {required List<({String title, String gist, int seconds})> left,
    required int total}) {
  const words = ['', 'one', 'two', 'three', 'four', 'five'];
  final first = left.first;
  final seconds = left.fold(0, (n, c) => n + c.seconds);
  final about = aboutMinutes(seconds);
  final time = '${about[0].toUpperCase()}${about.substring(1)}.';
  final body = total == 1
      ? 'Today’s only card. About a minute.'
      : left.length == total
          ? 'First of today’s ${words[total]}. $time'
          : '${left.length} left of today’s ${words[total]}. $time';
  final then = left.skip(1).map((c) => c.title).join(', ');
  return (
    title: first.title,
    body: body,
    big: then.isEmpty ? first.gist : '${first.gist}\n\nThen: $then.',
  );
}
```

## Appendix D: parts.dart

The small parts that Material's theme can't produce, and the message.

```dart
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The message at the bottom: names the card, offers one action, goes after
/// six seconds. A SnackBar with an action stays for ever unless `persist` is
/// false, and with TalkBack on that is exactly what's wanted.
void showMessage(BuildContext context, String text,
    {String? action, VoidCallback? onAction}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      persist: MediaQuery.accessibleNavigationOf(context),
      action: action == null
          ? null
          : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}

/// Two or three choices in one pill-shaped track: Recent and Topics, Theme.
/// Material's SegmentedButton can't be themed into this shape.
class Segmented extends StatelessWidget {
  final String label;
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelected;
  const Segmented({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
            color: context.sfl.track, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [
          for (final (i, o) in options.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelected(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(4),
                    alignment: Alignment.center,
                    decoration: i != selected
                        ? null
                        : BoxDecoration(
                            color: context.sfl.trackChosen,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                  color: Color(0x29141A32)),
                            ],
                          ),
                    child: Text(o,
                        textAlign: TextAlign.center,
                        style: context.text.labelLarge!.copyWith(
                            color: i == selected
                                ? c.onSurface
                                : c.onSurfaceVariant)),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Where a point came from: "4:40", "p. 14", "Shot 2", or a quote mark. The
/// tag is 28 high; the area that takes the tap is at least 48 by 48, and it
/// overlaps the row's own padding, so the row doesn't grow.
class SourceTag extends StatelessWidget {
  final String? text;
  final IconData? icon;

  /// What TalkBack says: "Play from 4 minutes 40", "Show page 14".
  final String semanticLabel;
  final VoidCallback onTap;
  final Alignment alignment;
  const SourceTag({
    super.key,
    this.text,
    this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.alignment = Alignment.centerRight,
  }) : assert(text != null || icon != null);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true, // its own stop for TalkBack, apart from the point's text
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Align(
            alignment: alignment,
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: EdgeInsets.fromLTRB(icon != null && text != null ? 6 : 8, 0, 8, 0),
              decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: BorderRadius.circular(8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null)
                  Icon(icon, size: text == null ? 16 : 14, color: c.onPrimaryContainer),
                if (icon != null && text != null) const SizedBox(width: 3),
                if (text != null)
                  Text(text!,
                      style: context.text.labelMedium!
                          .copyWith(color: c.onPrimaryContainer)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// From about 150% text size, pictures leave the title area, tags drop below
/// their point, and the action bar becomes two rows of two.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) >= 24;

/// A key point with its tag. 13 above and below the text, and the tag's 48 px
/// target reaches into that space.
class PointRow extends StatelessWidget {
  final String text;

  /// Builds the tag for the side it ends up on, or null when nothing backs
  /// the point up.
  final SourceTag Function(Alignment alignment)? tag;
  final bool first;
  const PointRow({super.key, required this.text, this.tag, this.first = false});

  @override
  Widget build(BuildContext context) {
    final below = tag != null && largeText(context);
    final words = Padding(
      padding: EdgeInsets.only(top: 13, bottom: below ? 0 : 13),
      child: Text(text, style: context.text.bodyLarge),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: context.colors.outlineVariant)),
      ),
      child: below
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: double.infinity, child: words),
              tag!(Alignment.centerLeft),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: words),
              if (tag != null) ...[
                const SizedBox(width: 12),
                tag!(Alignment.centerRight),
              ],
            ]),
    );
  }
}

/// The dot on the Library tab, around its icon. TalkBack then reads "1 item
/// needs you, Library, Tab 2 of 3". A tooltip on the tab wouldn't be read.
class NeedsDot extends StatelessWidget {
  final int count;
  final Widget child;
  const NeedsDot({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Semantics(
          label: switch (count) {
            0 => null,
            1 => '1 item needs you',
            _ => '$count items need you',
          },
          child: child,
        ),
        if (count > 0)
          Positioned(
            left: 18,
            top: -3,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: context.sfl.needsDot,
                shape: BoxShape.circle,
                border: Border.all(
                    color: context.colors.surfaceContainer, width: 2),
              ),
            ),
          ),
      ]);
}

/// The turning ring beside "Making your card": a quarter circle on a track,
/// 1.4 seconds a turn. Still when animations are off.
class Ring extends StatefulWidget {
  final double size;
  const Ring({super.key, this.size = 24});

  @override
  State<Ring> createState() => _RingState();
}

class _RingState extends State<Ring> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RotationTransition(
          turns: _c,
          child: SizedBox.square(
            dimension: widget.size,
            child: const CircularProgressIndicator(value: .25),
          ),
        ),
      );
}
```

In the tab bar:

```dart
NavigationDestination(
  icon: NeedsDot(count: needsYou, child: const LibraryIcon()),
  label: 'Library',
)
```

## Appendix E: Android files

All of these were compiled and linked with this project's own manifest and resources (`aapt2`, API 37). They haven't been installed.

**`res/drawable/ic_launcher_foreground.xml`**

```xml
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path
        android:pathData="M36.56,38.77 L34.66,69.2 M47.97,37.5 L47.34,70.47 M59.38,38.77 L60.02,69.2 M72.06,37.5 L72.38,70.47 M30.54,63.5 L77.45,44.48"
        android:strokeColor="#FFFFFFFF"
        android:strokeWidth="4.44"
        android:strokeLineCap="round" />
</vector>
```

**`res/values/ic_launcher_colors.xml`**

```xml
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#2540C4</color>
</resources>
```

**`res/mipmap-anydpi-v26/ic_launcher.xml`**

```xml
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
    <monochrome android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
```

The PNG icons in the other `mipmap` folders are then only used on Android 7. Leave them.

**`res/drawable/ic_stat_tally.xml`**, the notification icon. Use it in `AndroidInitializationSettings('ic_stat_tally')` as well.

```xml
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp" android:height="24dp"
    android:viewportWidth="24" android:viewportHeight="24">
    <path
        android:pathData="M5.5,4.5 L5,19.5 M10,4 V20 M14.5,4.5 V19.5 M19,4 V20 M2,16.5 L22,7.5"
        android:strokeColor="#FFFFFFFF"
        android:strokeWidth="2"
        android:strokeLineCap="round" />
</vector>
```

**`AndroidManifest.xml`**, additions:

```xml
<!-- With the other permissions. USE_EXACT_ALARM is granted at install. -->
<uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>

<!-- On <application>: android:enableOnBackInvokedCallback="true" for predictive back. -->

<!-- Inside <application>: scheduled notifications, after a restart too, and the action button. -->
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
        <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
    </intent-filter>
</receiver>
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"/>
```

`USE_EXACT_ALARM` is granted at install and can't be taken away. Google Play limits which apps may use it, so this would have to change before a release there.

**The start screen**, so the app doesn't flash white when it opens in the dark. Add a colour called `page`: `#F5F6FA` in `res/values/`, `#10131C` in `res/values-night/`. Use `@color/page` as the only item in both `launch_background.xml` files, and as `android:windowBackground` in `NormalTheme` in both `styles.xml` files. This links too. Leave `ShareTheme` see-through.
