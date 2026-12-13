# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- A new look for the whole app, with matching rows, cards, buttons and progress lines on every page. Covers move smoothly into a comic's page and back.
- Home starts with what is trending this week and what to read next, and Library and Releases show your comics by their covers: what you own, what is left to read, your wishlist, and what is out last, this and next week. The covers are fanned out, and a button with no comics in it is small and plain.
- Choose what is on Home. Customize home, at the bottom of the page, turns sections on and off and puts them in the order you like.
- New sections on Home: your reading week, comics you might like based on your pulls, and comics from your wishlist that are out. A reading list to continue can be turned on as well.
- One Stats page with everything on it: your streak and goal, what you read and collected in a week, month, year or all time, your top series and people, and the totals of your whole library. Open it from Library. It takes the place of the Stats tabs in My Comics and Read.
- Progress is drawn as a row of comics: bright for read, dimmer for owned and empty for missing.
- Metron's reading lists show their covers and first comic while you browse, before you open them.
- Swipe between all, custom and followed reading lists.
- Subscriptions have their own button in Releases, and their page can show all of them, only the ongoing ones or only the ended ones.
- A small sync label at the top of the app, in place of the banners that moved the page. After a sync it shrinks to an icon. Tap it to see when you last synced and what is waiting to be sent to Metron.
- Select several comics in the weekly releases, new #1s, FOC calendar and My pulls to collect them or mark them read in one go, with Undo.
- Skip single comics in My pulls. The series stays subscribed.
- Search shows matches from your own library first, and lets you change the words or the type without leaving the results.
- A series' list of comics shows how many you own and have read, and can be shown as covers.
- Pinch or double-tap a cover to zoom in.
- The tabs are in a floating bar, and the open one shows its name. A search button floats beside it on every tab, and the barcode scanner is in search.
- Compact spacing, in Appearance settings. It brings rows, covers and sections closer together in the whole app.
- A comic with more than one cover shows how many there are. Its covers now open with a row of small ones to pick from, and the edges of the next and previous one in view.
- Trending comics on Home move on by themselves and go round without an end. Touching them pauses it.
- A Wallpaper color that follows your phone's wallpaper, on Android 12 and later.
- New stats that follow the week, month, year or all-time choice, with arrows comparing them with the same point in the period before: comics read, reading days, average rating, best streak, series and re-reads, and comics and value added, new series and pulls.
- Collected, Read and Wishlist can now be switched with one tap on a comic's page. Your rating, read date and copy details appear there once they apply.
- Undo for marking a comic read or unread and for removing it, which brings back its price, grade and notes. Metron cannot take back a read, so changes wait a few seconds before they are sent.
- Subscribe to a series from the menu on any of its comics' pages. A bell beside the series name shows that you are subscribed.
- Top series, publishers, characters and creators for the chosen period, the days of the week you read on, and how you rated what you read.

### Changed

- Collected editions have their format in the title, so Absolute Batman TPB #1 is no longer mistaken for Absolute Batman #1.
- The details of a comic, series, character, publisher or creator are now easy-to-scan tiles, and its summary, progress, stories, reprints and genres match them. Tap a barcode, SKU or database ID to copy it.
- The number of comics in a section stands out more, and covers show the issue number and status icons first, with the name below.
- Each status has its own shape and color: a seal with a check for read, a box for owned, a bag for pulled and a bookmark for wishlist. Read no longer looks like wishlist.
- Comics and series in lists have larger covers that fill the side of the row, and issue numbers stand out.
- Tabs, filters, sort choices, page buttons and the bar for selected comics match the new look, and bars at the bottom float above the page.
- Settings use the same rows and buttons as the rest of the app.
- Opening a comic you have just seen shows its whole page at once.
- Moving to another week or page keeps the current comics in view until the new ones are ready.
- Changing many comics of a series at once can now be undone.
- Comics that are waiting to be sent to Metron no longer carry a badge on their cover. The sync label shows them instead.
- Search results no longer have a separate box to filter them. Change the search itself instead.
- Text is never smaller than 12 points, and pages fit larger text sizes better.
- Redrawn colors. Every one now has matching buttons, cards and backgrounds, with readable text in light, dark and pure black. Your choice is kept, and each color has a name in the picker.
- Buttons are fully rounded and change shape when pressed.
- The app opens in your theme instead of starting in green and switching.
- Every details page now shares one layout: the title with what it belongs to under it, the favorite button beside it, then the main actions, and sections in the same order with the same spacing.
- A comic's page lists its series right under the title, then the publisher on the left and the release date on the right. Adding it to a reading list is in the menu at the top.
- On a series page, bulk actions have their own button, and adding the series to a reading list is in the menu at the top.
- The publisher of an imprint or universe, and the imprint of a series, now open when tapped.
- Reading History opens and closes its sections smoothly, also with hundreds of comics in one.
- The button for a series you follow now says Subscribed instead of Unsubscribe.
- The scanner's pull list action now subscribes to the series, because Metron pulls whole series.
- Reading and collection charts now show bars with their numbers on them, and tell you the best day or month. Slide over a chart to read any bar. All-time charts cover your whole history instead of the last six months, by month for up to three years.
- The numbers beside an ordered reading list are on one line that fills in as you read, and its rows match every other list.
- Totals that do not depend on the chosen period, such as your collection's value, have their own section.
- The first sync after updating checks your whole collection once, to collect the dates you read your comics.
- Syncing makes far fewer requests to Metron. Sending a change no longer downloads all your lists again, and automatic syncs skip lists that were fetched in the last 15 minutes. Syncing manually still checks everything.
- Changes you make while a sync is running are now sent right after it, instead of waiting for the next sync.
- Library stats and a series' list of comics open much faster with large collections.
- Series covers load sooner and with far fewer requests. Only series on screen are looked up, and covers already on your device are used first.
- Opening an issue no longer loads the previous and next issues until you swipe to them.
- Favorites load from your device, and only ask Metron for ones it has not stored yet.
- Reduced the download size by removing unused fonts and images.

### Fixed

- Covers no longer show a question mark. A missing one is looked up, one that failed to load is tried again, and until then the cover shows the comic's number.
- Covers of a reading list load without opening its comics first.
- Long issue numbers stay readable beside the status icons.
- Fixed Continue reading showing comics without covers after setting up the app. It also makes far fewer requests to Metron.
- Fixed a cover jumping in front of the page when going back with the details pulled up.
- Fixed covers showing twice for a moment while a comic's page opened.
- Back issues and skipped issues of a series you follow no longer show as pulled.
- Your pulls for the week now update as soon as your pull list changes.
- Fixed summaries being cut off in the middle of a line, and card names not fitting, with larger text sizes.
- Fixed a publisher's page showing nothing when its series could not be loaded.
- Fixed series in your library showing as a number, such as "Series 15367", instead of their name.
- Fixed Reading History listing removed comics as "Unknown Series", and placing some comics on the wrong day.
- Fixed the previous and next buttons missing on some comics, such as newly released ones.
- Fixed opening a reading list erasing the saved covers and dates of its comics.
- Fixed the weekly pull reminder repeating an old number until the app was opened, and not coming at all after a week without pulls.
- Fixed a Google Drive backup being replaced when a new phone could not read it.
- Fixed Undo after restoring from Google Drive not bringing back your earlier data.
- Fixed Automatic Backups still running after being turned off, and the weekly backup's timer starting over each time the app opened.
- Fixed failed Google sign-ins showing nothing, and a backup being reported as saved while another one was running.
- Fixed tapping a sync notification opening My Pulls.
- Fixed comics added to the pull list or wishlist from the scanner never reaching Metron. Pulls added this way could disappear.
- Fixed the message for finishing a series never showing.
- Fixed the read count and rating on the stats page staying the same whichever period was chosen.
- Fixed comics read on another device or on the Metron website missing from reading stats, streaks, goals and history, because their read dates were not kept.
- Fixed re-reads not counting towards stats, streaks and goals.
- Fixed comics marked as read, wishlist additions, and series subscriptions and unsubscriptions never reaching Metron. Changes that failed this way are sent again after updating, where they still match your library.
- Fixed the scrobble sheet flickering and briefly undoing your choices when changing several values quickly.
- Fixed clearing a rating not being saved or sent to Metron, and ratings on newly added comics not being sent.
- Fixed the scrobble sheet resetting the quantity, grade, purchase date and notes of a comic.
- Fixed the issue cover not animating back from the cover gallery when using the back gesture or when viewing a variant cover.
- Fixed comics disappearing when removed and added back before a sync.
- Fixed removed comics still showing and being counted until the next sync.
- Fixed removed wishlist items coming back after a sync.
- Fixed comics you only marked as read being changed to owned after a sync.
- Fixed changes getting stuck if the app closed while sending them.
- Fixed comics deleted on the Metron website staying in your library until a full sync. The app now checks for this once a day.
- Fixed a series showing no cover when its first issue has no image.

## [2.2.2] - 2026-11-09

### Fixed

- Fixed scrobble sheet content flickering when collection or reading status changes.
- Fixed delayed background sync status updates rebuilding unrelated issue cards and causing visible screen flicker.
- Removed the redundant Done button from the auto-saving scrobble sheet.

## [2.2.1] - 2026-11-08

### Added

- Instant optimistic UI state updates and tactile haptic feedback when toggling series subscriptions, favorites, and selecting sort preferences.
- Debounced rating updates (100ms) with auto-save in the scrobble sheet, providing instant responsive feedback without manual save buttons.

### Fixed

- Fixed rapid multi-flickering across library and detail views caused by non-atomic database writes and redundant stream invalidations.
- Fixed series subscription toggle taking too long to reflect in the UI.
- Fixed scrobble sheet unresponsive or lagging writes.
- Fixed Metron sync triggering on every app resume or focus when switching apps or opening the notification shade.
- Fixed sync overlay ("Changes queued to sync" cloud badge) persisting indefinitely on modified comics after sync.
- Fixed Metron sync in settings showing "No changes to sync" when offline outbox mutations were queued.
- Wrapped batch weekly pull actions, bulk scrobble, and reading list additions in atomic database transactions.

## [2.2.0] - 2026-11-07

### Added

- Tapping any date with read issues on the reading activity calendar heatmap opens a bottom sheet listing all issues read that day, complete with read counts, issue cover art, ratings, and timestamps.
- Interactive issue cover carousel with real-time finger drag tracking, adjacent cover peeking, spring physics, and fast-fling snapping when navigating between series issues.
- Subtle tactile haptic feedback when toggling favorites, switching reading history filters, changing calendar months, and navigating weeks.
- Android 14+ system predictive back gesture support.

### Changed

- Home screen search bar opening transition is now instant and fluid on first launch without frame drops or skipped animation.
- Publisher and imprint detail headers now display in styled rounded cards with background contrast matching universes, teams, and story arcs.
- In-memory image caching now dynamically adapts to your device pixel density (DPR) with a 120 MB maximum allocation limit, reducing RAM usage and preventing out-of-memory spikes during long catalog browsing.
- Soft keyboard now automatically dismisses when dragging through search results and history lists.
- Cold start time improved by deferring non-critical startup sync tasks until after the first frame renders.

## [2.1.1] - 2026-11-02

### Changed

- Detail screen headers now display larger images for universes, teams, story arcs, publishers, imprints, characters, and creators, with tighter spacing above and below so the image occupies more of the header without feeling crowded.
- Issue detail screen cover carousel now has a little more breathing room between the cover and the bottom sheet.
- Entity card and list tile images now load at higher resolution so covers and thumbnails are sharper.
- Reduced the gap after the Creators section in team and character detail screens.

## [2.1.0] - 2026-11-01

### Added

- Added a smooth cover slide transition when navigating between issues in the issue details screen.
- Reading history dates can now expand independently without collapsing others, with new expand all and collapse all controls.
- Added circular backgrounds behind header app bar buttons on detail screens for better contrast over covers and banners.
- The app now remembers Metron rate-limit cooldowns across restarts. If the server rate-limits you, background sync pauses and picks up again automatically once the window passes, instead of retrying into it.
- The Performance & Diagnostics sheet now shows live rate quota (burst and daily remaining), cache hit rate including 304 revalidations, pending changes in the sync queue with their age, and resolved sync conflicts.
- Added a "Copy Diagnostics Report" button for bug reports. The copied summary is stripped of tokens, authorization headers, and passwords before it ever leaves the device.
- Added a background sync schedule setting (Daily, Every 12 Hours, Every 6 Hours, Manual Only), with a random per-install offset so all installs don't contact the server at the same moment.
- Added cover date range filters (before/after a date) and a "not a solicitation" filter when browsing issues.
- Series lists now show publisher, series type, Comic Vine ID, and GCD ID where Metron provides them.
- Cover cards now show a badge while a change is waiting to sync, or when a local change was kept after a conflict.

### Changed

- Reading activity calendar heatmap now stays consistent with your full reading history and scrobbles.
- Refined entity card dimensions and image proportions across universes, creators, characters, teams, and story arcs.
- "Clear All Cache" in Settings is now "Rebuild Cache": it clears network metadata and cover images while keeping your library, reading lists, downloaded/pinned content, and offline changes waiting to sync. It also no longer fails midway if cover images can't be cleared.
- Background sync now runs at most 3 requests at a time with a slot kept free for foreground use, and full pagination scans run one at a time - browsing stays responsive while a sync is working.
- Screens open instantly from local data and validate against Metron in the background; browsing, reading, and edits keep working offline and sync later.
- Sync no longer restarts an interrupted scan from the first page, and a failed or partial sync never deletes local data.
- Foreground and background sync now take turns through a single scheduler instead of running over each other.
- Quick sequences like add-then-edit are combined into a single request to Metron instead of one per change.
- Retries after server errors and rate limits now wait as long as the server asks, with randomized jitter, instead of retrying in synchronized bursts.
- Background sync now uploads your offline changes before downloading new data.
- Updating from an older version carries over any changes still waiting to sync - nothing queued is lost.

### Fixed

- Fixed rating 0 being rejected by Metron with an error; setting a rating back to 0 now saves and syncs correctly.
- Fixed pull list sync deactivating series that are listed on other pages during a full sync - all pages are now collected before anything is removed.
- Fixed "Unknown Series" appearing instead of the real series title for some pull list entries.
- Fixed series and pull lists stopping after a single page when there is more data to load.
- The image cache size shown in Settings now reports the actual on-disk image cache instead of the database size.

## [2.0.0] - 2026-09-25

### Added

- Syncs your collection, wishlist, and pull lists directly with Metron.
- Collected, read, wishlist, and rating changes now save instantly and sync in the background - even when you're offline.
- Sync now transfers only what changed since the last sync instead of re-downloading everything, and handles items deleted on the server without errors.
- Existing data is migrated automatically on first launch after updating, with progress shown and safe pacing against Metron's rate limits.
- Library and series details are now one unified screen with multi-select, filter chips, and a gap finder for missing issues.
- Local reading lists, importing story arcs as reading lists, and favorites tracking.
- Collection statistics with monthly and yearly spending trends, plus search that works offline.
- Backups now verify their integrity, show a preview before restoring, and roll back automatically if a restore fails.
- Pull-to-refresh on Weekly Releases, FOC Calendar, New #1s, and My Pulls.
- Flash confirmation alerts when copying a SKU or UPC/ISBN and when updating your library.

### Changed

- Redesigned the week navigation bar with a compact layout and grouped controls.
- Hero animations on issue covers are now off by default to prevent covers disappearing during navigation.
- Reduced UI flicker during large background syncs and backup restores.
- Collection and wishlist status changes now apply together atomically, so an issue can never end up both collected and wishlisted.
- Updated the markdown renderer used in-app after the previous one was discontinued.

### Removed

- Removed the legacy SuperHero API integration and its obsolete endpoints.

## [1.3.5] - 2026-08-17

### Added

- Animated app bar title that slides continuously between Home, Releases and Library tabs.

### Changed

- Made series issue list pull-to-refresh robust so a failed refresh no longer clears the list.
- Improved scroll-to-top FAB with smooth fade/scale in and out.
- Increased favorite indicator contrast on covers.

### Fixed

- Fixed type cast crash when the Metron API returns a 304 Not Modified for series issue lists.
- Unexpected type errors now show a friendly message instead of crashing.

## [1.3.0] - 2026-08-16

### Added

- Scroll-to-top FAB on long lists.
- Unified series and category bulk action sheets with All / Issue range selection.
- Search history chips with live bulk-action counter.
- In-app changelog sheet.

### Changed

- Refined transitions, series tile skeletons and tactile haptics.
- Overhauled content layouts with grid/list density toggles and collapsing pinned section headers.
- Google Drive auto-sync now runs less often and waits for a quiet moment before uploading full snapshots.
- Favorite indicators on cards and list tiles now match the style used on the detail screen.

### Fixed

- Fixed imprint and publisher names not showing on series.
- Fixed series pagination, cover fallbacks, and subscription cards not loading their data.

## [1.2.0] - 2026-08-15

### Added

- Local caching for the catalog so screens load instantly, with smarter Google Drive sync.
- Requests to Metron are now prioritized, so the screen you're looking at loads first.

### Changed

- Performance improvements across library catalog screens.
- Adjusted Metron API usage to stay within supporter-tier rate limits.

### Fixed

- Fixed cache cleanup, arc issue lists not refreshing, and missing covers on subscription cards.

## [1.1.0] - 2026-08-06

### Changed

- Maintenance release with no notable user-facing changes.

## [1.0.0] - 2026-08-05

### Added

- Character power stats from the SuperHero API.
- Import arcs as reading lists.

### Changed

- Google Drive sync is more reliable, now sends only what changed, and the sync screen was polished.

## [0.9.5] - 2026-08-03

### Added

- Barcode scanner with bulk actions.
- Scrobble sheet for logging reads.
- Google Drive sync, local backup/restore and weekly pull-list notifications.

### Changed

- Switched to a new database and API backend for reliability and speed.
- Redesigned stats screen, with the activity log now grouped by series.

### Fixed

- Fixed scrobbling, subscribing, and sync issues, including subscription cards failing to load their data.

## [0.9.0] - 2026-03-06

### Added

- Metron-powered search and issue/series details.
- Local library database.
- Onboarding, home, settings and notifications.

### Fixed

- Various bug fixes including notification navigation and library performance issues.
