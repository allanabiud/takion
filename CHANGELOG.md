# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [3.1.1] - 2026-12-18

### Added

- Tap the date of a read to change it to today, another day or "I don't remember". Reads without a date count as read, but not in streaks, goals or stats by period, and Reading history lists them under "Date unknown".
- Choose when you read them as you mark a series' comics as read together.
- Log another read of a comic without changing the first one.

### Changed

- The date of a read no longer asks for a time, and cannot be in the future.
- The rating stars in a comic's quick actions show once it is marked as read, as on its page.
- When a comic last changed on Metron is on its own line at the bottom of its page.

### Fixed

- Comics changed together from a series' page are now sent to Metron. Before, a later sync could undo the change. Changes that are still on your device are sent after this update.
- Removing comics from your collection together keeps that you read them, and your ratings.
- "Collect when read" no longer puts a read comic back when you remove it from your collection.
- Comics read on an unknown date no longer push their series to the top of Continue reading.

## [3.1.0] - 2026-12-17

### Added

- Group My pulls, weekly releases, New #1s and final order cutoffs by publisher from their sort button, and fold away the publishers you skip.
- Show any list of comics or series as covers or as a list, with the button beside its sort. Each page remembers your choice, and reading lists have it too.
- Tap a database ID on a details page to open that page on Metron, Comic Vine or the GCD. Hold it to copy the number.

### Changed

- The issues of a series show the series name again, with more room below the filters.
- Library and Releases tiles show their covers leaning in beside their numbers, spreading out each time you open the page, Favorites shows how many favorites you have, and reading lists show a wall of their covers.
- Pages show their own layout while they load, and names, numbers and covers fill in where they belong without moving anything.
- Tabs and buttons change shape more smoothly, also while swiping between tabs.
- Stats are split into Reading and Library tabs. Top series and publishers show their covers and logos, and open their pages.
- The comics read on a day are listed from morning to evening, under the time you read them.
- The rating stars on a comic's page are larger and centred.
- Subscriptions, a series' issues and Search have tabs you can swipe between, which stay at the top as you scroll. The weeks on Releases and the choices in Reading history stay at the top too.
- When comics are grouped by publisher, the heading of the publisher you are in stays at the top until the next one takes its place.
- A series' progress keeps its place while it loads, so the page does not move when it appears.
- Pull to refresh shows the app's star everywhere.
- A series' Missing filter is worked out on your phone: it opens at once after the first time, also offline, and matches the count above it.
- The welcome page shows the app's icon and says that Takion is for your comics.
- Pages you open load sooner while a sync runs, as automatic syncs leave room in Metron's limit of requests and check your pull list and wishlist less often. The sync label says when Metron's limit makes a page wait.

### Fixed

- The streak on the Stats page fits at the largest text size.
- A series' Missing filter shows all missing issues, not only the first page of them.
- The welcome pages no longer show a sliver of covers below the fade when pulled past the end.

## [3.0.0] - 2026-12-14

### Added

- A new look for the whole app, with 12 color schemes, a dynamic one from your wallpaper among them, and a compact layout.
- Home screen widgets: this week's pulls as covers or as a list, what to read next with a button to mark it as read, and your reading streak with a calendar.
- A Home you can customize, with new sections for your reading week, suggestions and wishlist releases.
- One Stats page with periods, comparisons, streaks, goals, top lists and collection value.
- Share your stats as pictures. Choose which ones from the Stats page.
- New welcome pages. You can use the app while your library is still being fetched.
- Undo when you mark a comic read or unread, remove it, or change several at once.
- Select several comics in releases and My pulls to collect them or mark them read.
- Skip single comics in My pulls.
- Subscriptions are a list with each series' next comic and how long until it is out, sorted by next release, and a filter for ongoing and ended ones.
- Reading lists: add comics by range, import and export them, and follow a story arc as a list.
- A sync label that shows what is waiting to be sent. It replaces the banners.
- Search shows your own library first.
- Progress shown as a row of comics, or in words for a series with just one.
- Zoom in on covers, and browse a comic's other covers.
- Send a report from Settings when something goes wrong. It holds no tokens or email addresses.

### Changed

- Far fewer requests to Metron. Covers of a large new library fill in gradually.
- Pages you have opened work offline, and large libraries open faster.
- All details pages share one layout.
- Collected editions have their format in the title, such as Absolute Batman TPB #1.
- The scanner's pull list action subscribes to the series, because Metron only pulls whole series.
- Better support for large text.

### Fixed

- Too many requests for single comics, series and lists, which could get you banned by Metron.
- The app not opening after an update from version 1. Your library is kept and sent to Metron.
- Reads, ratings, wishlist changes and subscriptions that never reached Metron, or were lost when made offline.
- Syncs undoing changes, bringing back removed comics or clearing wishlist notes.
- Reads and removals from other devices missing from your library and stats.
- Pulled comics and the weekly reminder being out of date.
- Google Drive backups being replaced or running when turned off.
- Reads missing on Metron after restoring an old backup.
- Wrong numbers on the Library, Read, Unread and Unrated pages. They now count only your own comics.
- Missing covers, series shown as a number, and flickering.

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
