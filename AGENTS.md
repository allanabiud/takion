# AGENTS.md

Guidance for coding agents working on Takion, an Android-only Flutter app for tracking comic pulls, collections and reading, backed by the [Metron](https://metron.cloud) API. The app is offline-first: the UI reads from a local Drift database, and changes sync to Metron in the background. Users can also back up to Google Drive.

`CONTRIBUTING.md` covers human setup. This file covers what is easy to get wrong.

## Commands

```bash
flutter pub get
dart run build_runner build                          # after changing annotated code
dart format .
flutter analyze --fatal-infos --fatal-warnings       # CI fails on infos too
flutter test
flutter test test/core/sync/sync_journal_test.dart   # single file
flutter build apk --debug                            # after dependency or android/ changes
```

### Memory

Builds and tests can use all the memory on a small machine and freeze it, which has happened on this project's 8 GB laptop. On Linux, run app builds under a hard cap, so the build is killed instead of the system:

```bash
systemd-run --user --scope -q -p MemoryMax=5G -p MemorySwapMax=1G \
  env GRADLE_OPTS="-Dorg.gradle.workers.max=2 -Dkotlin.compiler.execution.strategy=in-process" \
  nice -n 15 flutter build apk --release --target-platform android-arm64 --split-per-abi
```

- Check `free -m` first, and run one heavy task at a time: never a build alongside tests, analysis or `build_runner`.
- Run the full test suite with `flutter test -j 1`.
- The Gradle daemon keeps over 1 GB after a build. Stop it with `./gradlew --stop` from `android/`, then check with `pgrep -af GradleDaemon`: it can report success and stay running. If so, `kill` the daemon your build started.
- Do not raise `org.gradle.jvmargs` in `android/gradle.properties` above 3 GB.

CI (`.github/workflows/ci.yaml`) runs formatting, analysis, tests, then `build_runner`, and fails if generated files differ from what is committed. It uses the latest stable Flutter and does not build an APK, so check Android changes locally.

## Layout

```
lib/main.dart, lib/bootstrap.dart   Entry point; startup services and provider overrides
lib/src/app.dart                    MaterialApp, theme, launch sync, lifecycle hooks
lib/src/core/                       Cross-cutting: network, sync, commands, router, storage, logging
lib/src/domain/<area>/              Entities and repository interfaces
lib/src/data/<area>/                DTOs, data sources, repository implementations
lib/src/data/common/drift/          Database and migrations, tables.dart, DAOs
lib/src/presentation/features/      Screens at the top of each feature, with their providers/ and widgets/
lib/src/presentation/providers/     App-wide providers, including all repository wiring
lib/src/presentation/shared/        widgets/, alerts/, and pages/ for layouts of whole pages
test/                               Mirrors lib/src
```

Areas are `catalog`, `collection`, `pull_list`, `wishlist`, `reading_list`, `subscription`, `favorites` and `activity`. Catalog is Metron's reference data (issues, series, characters); the others hold user state.

Barrel files: `domain/entities.dart`, `domain/repositories.dart`, `presentation/providers/providers.dart`, `presentation/shared/widgets/components.dart`. Add new public types to the matching barrel.

## Code style

- Double quotes, `const` constructors, `final` locals and explicit return types, as set in `analysis_options.yaml`.
- Comment only what the code cannot say: a reason, a limit of Metron or Android, a pitfall. No comments that narrate the next line, number steps, mark sections or refer to plans.
- Import app code as `package:takion/...`, not with relative paths.
- Import Material from `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated, and its `ThemeData` and widgets are different types.
- Log with `AppLogger`, never `print`. It redacts tokens and email addresses before they reach the logs. Users share the log with "Send a report", so never log names or addresses.
- Show user messages with `TakionAlerts`. For caught errors use `TakionAlerts.safeError` with a `userMessage`, and on a page `AsyncStatePanel.fromFailure(failure: ErrorMapper.fromException(error))`. Never show the text of an exception.
- Format dates with `DateFormatter`. Use `SettingsKeys` for settings keys rather than new string literals.
- Take colors from `Theme.of(context).colorScheme`. Accents are `AccentColors` entries in `core/theme/app_accent.dart`, and one recipe (`AccentColors.scheme`) turns each of them, and the wallpaper's colors, into light, dark and pure black. `app_accent_test.dart` checks that text stays readable in all of them.
- Wallpaper colors ("Dynamic" in the app) come from a channel in `MainActivity`. Do not add the `dynamic_color` package: it applies the old Kotlin Gradle plugin.
- Check `presentation/shared/widgets/` before building a card, list tile, skeleton, bottom sheet or cover image.
- Write labels in sentence case ("Reading lists"), never in capitals. Nothing is smaller than 12 points. Check new layouts at text scale 2.

### Shared look

- Corner sizes come from `AppRadius` and animation timings from `AppMotion`. Wrap durations in `AppMotion.of(context, ...)`, which respects the system's reduced motion setting.
- Spacing has two settings, comfortable and compact (`AppSpacing`). Write the comfortable sizes and use `VGap`, `HGap`, `SpacedPadding` and `SliverSpacedPadding`, which shrink them. `CoverCard.widthOf` is the width of a card in a sideways list. Where a widget takes a padding, use `context.spaced(...)`, and `AppSpacing.of(context).size` or `.cover` for other sizes. A plain `SizedBox(height: 16)` or `Padding` stays wide in compact and no longer lines up. Check new pages in both.
- Rows in a list are a `GroupedSurface` with `isFirst` and `isLast`. `IssueListTile`, `SeriesListTile`, `SubscriptionListTile` and `ReadingListCard` already are one, so pass them both. Subscribed series with their next comic are always a `SubscriptionListTile`.
- Use `ConnectedButtonGroup` for a choice of two to four options, `ConnectedScrollGroup` for more short ones in a line, `ChoiceRows` for longer ones in a sheet, and `ConnectedTabBar` for tabs. `ConnectedToggle` is on or off.
- Choices at the top of a page stay pinned while it scrolls. Ones that split it into kinds (Subscriptions, a series' issues, Search) are `ConnectedTabBar` tabs over a `TabBarView`, so they can be swiped. Periods and weeks (Releases, Reading history) stay buttons and do not swipe. A tab that asks Metron loads only once the user settles on it, never while being swiped past. Do not use `TabBar`, `ChoiceChip`, `DropdownButton`, `ListTile` or their checkbox, radio and switch versions.
- Use `WavyProgress` for work that is running, and `StarLoader` while waiting. Pull to refresh is an `ExpressiveRefreshIndicator`, never a plain `RefreshIndicator`.
- Show how much of a series or list is read with `ComicSpines`, one spine for each comic, not with words such as "9 of 28 read". `SpinesWithCount` adds a short "9/28". A series of one comic shows a `SingleComicStatus` instead, as a lone spine looks broken.
- The Read, Unread and Unrated pages count only the user's own comics, owned or read, with a `SeriesTally`. Only My comics compares with the whole series. What counts as unread (owned and not read) and unrated (read and not rated) is the same in `getSeriesSummaries`, `ShelfDao`, the library totals and the filters of a series' comics. A comic can be read without being owned, so never subtract read from owned: `seriesProgressProvider` has `unread`. Totals come from the device, not from Metron's `collection/stats/`, which counts differently.
- Each status has its own shape and color in `StatusIndicatorIcons`: a seal for read, a box for owned, a bag for pulled and a bookmark for wishlist. `SubscribedMark` is the bell. Do not use these icons for anything else.
- A list of comics or series has a `ListHeader` with its count, the sort button and the covers/list button (`layoutKey`), in that order, and shows `SliverIssueGrid` or `SliverSeriesGrid` when `listAsCoversProvider` says so, else rows. A page with a sort keeps its layout under `ListLayoutKeys.of` its `SortPreferenceContext`. Ways to group a list go in its sort sheet (`showSortBottomSheet`'s `extra`), never as more buttons in the header. Subscriptions stay rows of `SubscriptionListTile`.
- Paged and weekly lists keep the last results in view while loading: `AppBarLoadingLine`, `SliverStale`, `PageBar`, and `RowsSkeleton` for the first load only. Do not replace a visible list with a spinner.
- A skeleton is the loading form of the widget it stands in for, built from the same layout: `CoverRowSkeleton`, `RowsSkeleton` (with the `RowSkeletonImage` of its rows), `IssueCardSkeleton`, `CoverCaption.skeleton` and `DetailSheetHeader.loading`. Text that is not known yet is a `SkeletonLine` in the style of that text, or a `FillInText`, and a value that arrives later fades in with `FillIn`, so nothing moves. Labels, icons and buttons that need no data show at once. Do not draw new skeletons from loose `SkeletonBox`es.
- Covers are flush with their card: `CoverRow` with `coverWidth` fills the side of a row, and `CoverCard` the top of a card. Give the cover their `corners`.
- Covers that open a page go in a `CoverHero`. Put nothing on top of a cover except the favorite, role and failed sync badges, and other covers in a `CoverFan`.
- A page that covers fly to wraps its layouts in `RouteArrival` and gives the cover in both the loading and the loaded layout its `coverKey`. Replacing the `Hero` during the transition shows the cover twice. `SheetCoverScope` and `SheetCoverHero` keep the cover from flying while the sheet is over it.
- Search opens from the `DockButton` beside the tabs, not from a field on a page.
- Bars at the bottom float in a `FloatingDock`: the tabs, `PageBar` and `SelectionToolbar`. Their `Scaffold` needs `extendBody: true`, and the page ends with `SliverDockSpace` or `FloatingDock.bottomSpace`, read from a context inside the body.
- Facts on details screens are `DetailPropertyItem` tiles in a `DetailsPropertyCard`. A list of names is a `DetailRows`, and words that open nothing are `TagPills`. Put a heading on them with `TitledSection`, which keeps the gaps between sections equal.
- A cover without a picture shows `coverLabel` or `initials`, never a question mark.
- Steps and events down the side of rows are a `TimelineRail`.
- Text under covers is a `CoverCaption`: the number and status icons first, then the name, so the icons of a row stay level. The number gets the width it needs, and `StatusIndicatorIcons.shrinkToFit` fits the icons in the rest. Sideways lists take their height from the card's `heightFor`, never from a fixed number.
- Releases and Library are made of `ShelfTile`s in a `TileGroup`: a place to go, shown by its number and a `CoverLean` of what is in it: covers leaning in from the edge, fully in view and never faded, in the half of the tile its text leaves. Text keeps to the other half. Favorites and Lists show only their number. Fewer than three covers stand in front of plain cards, so a tile never shows a comic it does not have. Build rows with `ShelfTile.arrange`, which puts entries without covers last, as low tiles, so no tile keeps room for covers it does not have. The covers come from `shelfCoversProvider`, and null means they are not known yet.
- Reading list cards and the header of a list show a `ReadingListWall` of its covers from `readingListWallCovers`. Only the first three may be looked up; the rest must already be stored. The wall paints covers as decorations, as it has dozens; keep it that way, and keep blur off these pages.
- Home is made of `HomeSection`s, which people reorder and turn off in `showHomeCustomizeSheet`. Add a section to the enum and to `HomeScreen._buildSection`, and return null when it has nothing to show. The enum names are saved, so do not rename them.
- The welcome pages are `OnboardingPageScaffold`s with either a `hero` in a panel or a `CoverWall`. Connecting to Metron again uses the same `MetronInfoPage`. Covers that come with the app are in `assets/images/onboarding/`, at least 390 pixels wide, and listed in `BundledCover.all`.
- The actions of the tabs' app bar leave little room for the title. Do not add more to it.
- Metron's reading lists come without covers or contents. While browsing, nothing is fetched for a row: it shows a blank wall until the list has been opened, which stores its comics and the first three covers (`metronListPreviewProvider`, `ReadingListCover.fetches`).
- Lists of catalog entries are a `CatalogListScreen`, and the field to search in a list is a `ListSearchField`.
- All stats are on `StatsScreen`, in a Reading tab and a Library tab, each with its own period sections and tops (`RankingSections`, rows of `TopEntityTile`). Do not add stats to other pages. `ShareStatsScreen` turns them into pictures: each is a `StatsShareCard` of fixed size with its colors from `_Ink`, and is left out when there is nothing to show on it. They are stepped through one at a time, but all stay built, as pictures are taken of those off screen too.
- Rows in sheets are `SettingsRow` and `SettingsSwitchRow`, in a `buildSettingsGroup` in settings and in `SheetRows` elsewhere. Use `buildSettingsPanel` for plain text and numbers.
- Sync state belongs in `SyncPill`, not in banners, which move the page. Its label goes away `SyncPill.labelTime` after a change, unless something needs attention.
- Change several issues at once with `editIssuesWithUndo` or `applyToIssues` (`features/issues/issue_bulk_edit.dart`), in one transaction and without asking Metron for details.

## Home screen widgets

- `HomeWidgetsWriter` writes what they show to `widgets/` in the app's files, and the Kotlin side reads it (`HomeWidgets.kt` for what they share, then `PullsWidgets.kt`, `NextWidget.kt` and `StreakWidget.kt`). Change both together, and keep a default for everything on the Kotlin side, as the file can be from an older version.
- The writer only uses what is stored and never asks Metron. It also runs in the background isolate, where the widgets pick up the change within half an hour. While the app runs, `homeWidgetsProvider` updates them right away.
- Data that depends on the day (the week's pulls, the streak) is stored with its dates, so a widget moves on by itself at midnight.
- `RemoteViews` supports few views and no custom fonts. Set colors with `paint`, which follows light and dark. A tap opens `takion://shortcut/<page>`, handled in `ShortcutHandler`, which waits until the app has started. Flutter's own deep links are off in the manifest, or every page would open twice.
- Each widget picks its layout from `WidgetSize`. Draw covers in the size they are shown in, as views cannot be resized before Android 12. `layout_gravity` center with margins cuts them off.
- "Mark as read" runs `markReadFromWidget` in the app while it is open, else in the Workmanager isolate (`widgetReadTaskName`), which then draws the widgets again. The change waits `widgetReadHoldTime` before it is sent, as Metron cannot take back a read.
- Keep `work-runtime` in `android/app/build.gradle.kts` at the version of `workmanager_android`.
- To see the widgets without a phone, add Robolectric for a moment, apply the `RemoteViews` from `build` at several sizes and draw them to a picture.
- The pictures in the widget picker are `widget_*_preview.png`, in a light and a night version.

## Generated code

Never edit `*.g.dart`, `*.freezed.dart` or `*.gr.dart`. Change the source, run `build_runner`, and commit both together. It is needed after changing Drift tables, `@riverpod` providers, `@freezed` or JSON models, or `@RoutePage()` screens.

## State and navigation

- State uses Riverpod. Both `@riverpod` and hand-written providers exist, so match the file or feature you are in.
- Wire repositories and data sources in `presentation/providers/repository_providers.dart`.
- Providers that fetch should cancel their `CancelToken` in `ref.onDispose`. See `weekly_releases_provider.dart`.
- Keep rebuilds narrow: watch or `select` only what a widget needs. Broad invalidation has caused visible flicker before.
- Metron has no series images, so covers come from a series' issues. Use `SeriesList.coverImage` where the list query already provides it, and `seriesCoverImageProvider` otherwise. Do not request covers per tile directly; `SeriesCoverFetcher` limits and cancels them. A first sync and reading lists store comics without covers, so use `watchIssueCover` where one may be missing. `IssueCard` and `IssueListTile` already do.
- Details screens share one layout. Use `DetailSheetHeader` for the title, meta lines, `FavoriteToggleButton` and actions, `DetailSection` for each section below it, and `DetailLayout` for sizes. `DetailScreenShell` does this for catalog screens. Section order: summary, issues or series, people and groups, details, database IDs. Do not repeat the title or meta lines in the details card.
- Compute totals and filters in SQL, not by loading whole tables into Dart. `test/benchmark/library_performance_benchmark_test.dart` guards this with a 5,000-comic library.
- `SubscribedSeries` decides from Metron's status and the known release dates whether a series has ended. Stored details are kept for good, so `SubscriptionCardsHydrater` asks again about quiet series, at most three on each visit and once in 30 days each.
- Stats for a chosen period come from `PeriodStatsEngine`. Anything that counts reading must use `readsCte` (`reads_sql.dart`), which merges sessions with first-read dates, counts a comic once a day and uses local days. Keep fixed totals out of the period sections.
- Routes live in `core/router/app_router.dart` (AutoRoute). Screens that need a Metron account take `guards: [authGuard]`.

## Database

The tables are in `data/common/drift/tables.dart` and the migrations in `database.dart`, with one DAO per concern in `daos/`. User data exists only on the device until it syncs, so a bad migration loses it. For any schema change:

1. Increase `schemaVersion`.
2. Add a new `if (from < N)` step to `onUpgrade`, with `_addColumn` and `_createIndex`, which can run twice. Never edit a released step, unless it always fails. Use SQL for data, as the tables of today have columns that older steps do not know yet.
3. Run `build_runner`.
4. Add a migration test like `test/data/common/drift/migration_v19_v20_test.dart`, and keep `upgrade_from_release_test.dart` passing. It opens databases with the tables that released versions had, from `test/fixtures/old_databases.dart`. Add those of a release whose tables differ.
5. If it holds user data, check that backup and Drive sync include it (`data/common/services/`).

Group related writes in one `transaction`. Partial writes trigger several stream updates and make the UI flicker.

## Never walk Metron's IDs

The maintainer's account was banned because Metron took the app for a bot: too many requests for one numbered entry after another (`/issue/101/`, `/issue/102/`, ...). Every user of the app can be banned the same way, so treat this as the most important rule here.

**As an agent:** never send requests to metron.cloud, neither the API nor the website, with curl, scripts, tests or a browser. Use the docs in `assets/docs/Metron/`, the fixtures in `test/`, or Metron's source on GitHub (`Metron-Project/metron`, where `fail2ban/jail.d/metron.conf` lists what gets an address banned). If only the live API can answer something, ask the user.

**In the app:**

- Never loop over series, comics, lists or favorites and ask about each. Not on launch, after a sync, for a visible list, nor "a few at a time".
- Look for another way first: what is stored already, what a sync sends anyway (the pull list comes with covers), or one filtered list (`issue/?series_id=`, `modified_gt`, date ranges).
- Details are fetched when the user opens that page, and are then kept.
- If a list really lacks something, let the rows on screen ask through `SeriesCoverFetcher`, in the background zone. Show something sensible until it arrives, which can take a while.
- Automatic syncs run in the background zone. Background work may send 12 of Metron's 20 requests a minute (`foregroundBurstShare`), so a page the user opens never waits behind it. Pull list and wishlist scans run again after 3 hours (`_snapshotMaxAge`), as they are read whole.
- `EntryLookupGuard` refuses numbered requests beyond 8 automatic ones in ten minutes (150 a day) and 40 in all. It is a safety net, not a budget to use up. Do not raise the limits or go around it. Requests outside the background zone count as opened by the user, so wrap everything automatic in it.
- To name something in the activity log or after a bulk edit, use `storedIssueNames`, never a request.
- Metron's lists of issues do not say who published them. To group a week's comics, `getSeriesPublishers` uses the publishers stored with series details, then asks for that week's releases of each of `mainPublishers` by name, one list at a time, and stops once every series is found. Comics of other publishers show under "Other publishers". Never ask for each series' details instead.
- Metron also bans for 3 refused sign-ins in 5 minutes, 20 closed connections in a minute, 20 missing pages in 2 minutes, and requests without a `User-Agent`. `MetronAuthInterceptor` sends nothing without a token and tries an unknown one once. A request that was sent is finished even if its page closes.
- Add a test that counts the requests for any new feature that fetches.

## Network and sync

- Create Metron clients only with `buildMetronDio` (`core/network/metron_dio_factory.dart`). It adds auth, rate limiting, ETags and retries. A plain `Dio` would ignore Metron's rate limits.
- User changes to the collection, pull list and wishlist go through `core/commands/*_command_service.dart`. Each command updates the local tables and queues an outbox operation in the same transaction; do not call Metron directly from the UI.
- Metron pulls whole series, never single issues, and has no way to remove a read. Edits to an issue's status go through `IssueStatusEditor`, which holds them in the outbox for `IssueUndoService.holdTime` so Undo can withdraw them. Undo restores a snapshot; do not rebuild the old state with new edits.
- A read always goes to Metron with a date, as Metron makes one up otherwise. One on an unknown date has no `first_read_at` and no session here, and is sent with `undatedReadTime` (`domain/common/undated_read.dart`): the release date at a time nothing else uses, which `CollectionDeltaAdapter` recognizes. Never change that time, and never fall back to `updated_at` for the day of a read.
- Dates of reads are changed with `changeReadDate`. Metron cannot change or remove one it was sent, so the old one is remembered with `hideMetronRead` and left out of later syncs. New reads wait `IssueUndoService.readHoldTime`, so that a date corrected right away is sent only once. A reread is another operation in the outbox (`isAnother`), not a change to the first.
- Tapping Read always means now. Other dates are chosen afterwards, in `showReadDates`.
- Edits to several issues go through `editIssue` for each, never straight to the tables: a row that is not queued is removed by the next full scan.
- An issue cannot be both owned and on the wishlist. The command services enforce this.
- Sync adapters store the series and issue names Metron sends with `addMissingSeries` and `addMissingIssues`. Without them, library lists can only show "Series <id>".
- Series names are stored with the format of collected editions ("Absolute Batman TPB") and without the year. Metron only says the format in `series_type` or in the `issue` text of its lists, so name series with `titleWithFormat` (`domain/common/series_format.dart`) where they are parsed, not in widgets. Names from responses without either, such as the collection and reading lists, are only stored with `addMissingSeries`. Use `withoutFormat` for names sent to Metron's search.
- A partial response must not overwrite stored catalog data with null. Use `Value.absentIfNull`.
- `SyncEngine` drains the outbox, then pulls remote changes through the adapters in `core/sync/adapters/`. A database lease stops foreground and background syncs from overlapping.
- A sync the user starts sends held changes at once (`releaseWaitingEntries`). Changes made while a long list is loading are sent after that list, never during it, as a scan removes synced items it did not see.
- Sending a change must not trigger a full download. `SyncPull` sets what a run fetches: `none` after a local edit, `ifStale` for automatic syncs, `always` for manual ones.
- A delta sync never reveals items deleted on Metron. `CollectionDeltaAdapter` compares item counts once a day and runs a full scan if they differ.
- Metron's read dates are stored in `library_read_logs` as `metron-<id>` (`ReadLogDao.reconcileMetronReads`). A session recorded on the device stands in for a Metron one on the same day.
- Queued operations need the real Metron issue or series ID in the payload; local IDs such as `lib-12` are only a fallback. `test/core/sync/outbox_delivery_test.dart` checks the actual requests.
- Metron only accepts rating edits on a collection item. Reads go through the scrobble endpoint. Other fields are sent once, when the item is added.
- `LibraryItemDao.getByIssueId` hides items with `deleted_at` set (removed, but not yet sent). Sync code must use `getByIssueIds`, or a pull brings them back.
- The outbox stops at the first change that cannot be sent because there is no connection or the token was refused. `SessionCoordinator.onReconnected` sends the rest later. Only changes that Metron itself rejects are marked as failed.
- Metron's lists leave out some fields, such as the notes of a wishlist item. Store those with `Value.absentIfNull`, and let the device's value win for fields that Metron does not let the app change after adding an item.
- Catalog lists and details are loaded with `_page` and `_details` in `metron_repository_impl.dart`, which take care of storage, age, sharing and offline use. `ConditionalRequestInterceptor` is for details only, so a sync never gets an old answer.
- `StorageCleanup` removes old answers once a day. Keep it in step with new tables that only hold copies of Metron's data.
- Background sync runs in a separate Workmanager isolate (`periodic_sync_manager.dart`). Riverpod providers and app state are not available there, so it builds its own database and clients. A change to foreground sync wiring usually needs the same change there.
- Pull reminders are one notification per week, up to four weeks ahead (`weekly_pull_reminders.dart`), rescheduled after foreground and background syncs. Do not use a repeating notification: its text is fixed when it is scheduled.
- A Drive backup that cannot be downloaded or read must stop the sync, never count as "no backup", or the next upload replaces it.
- A library that Metron has never seen, such as one from an old backup, or from version 1 of the app, is sent with `queueUnsentLibrary`, reads included. Without it the first sync removes the library as deleted on Metron.
- Register the Drive backup task with `keep` on launch. Registering it again restarts its timer.
- Metron sync and Drive backup are independent. Do not share their timestamps or keys.

## Tests

- Use `AppDatabase.forTesting(NativeDatabase.memory())` for database tests and close it afterwards.
- Use `FakeMetronHttpAdapter` (`test/helpers/`) to script Metron responses. Tests must not reach the network.
- Mock with `mocktail`. Inject `Clock` and `Random` where code accepts them instead of waiting on real time.
- Cancel timers on dispose, or widget tests fail with pending timers.
- Add a regression test with each bug fix where practical.

## Dependencies

- `google_sign_in` is held at 6.x on purpose. Version 7 needs a web OAuth client ID (`serverClientId`) that the project does not have, and it changes silent sign-in, which background Drive backup relies on.
- `MaterialUiCompatibilityBridge` in `app.dart` passes the theme to packages that still use the old Material library (`flash`, `talker_flutter`, `flutter_markdown_plus`). Remove it once they have all migrated.
- `sqlite3` bundles SQLite itself. Do not add `sqlite3_flutter_libs` back.
- Upgrading Flutter can raise the minimum Gradle, Android Gradle Plugin and Kotlin versions in `android/`.

## Git and releases

- Use Conventional Commit messages: `fix: ...`, `feat(sync): ...`, `chore: ...`. The history also uses `polish:` for UI refinements. Do not add `Co-Authored-By` or other attribution lines.
- `CHANGELOG.md` follows Keep a Changelog and is shown inside the app, so write entries for users, not developers: one short line each, under Added, Changed or Fixed, and one entry for related changes.
- A release updates `version` in `pubspec.yaml` and adds a dated changelog section. The number after the `+` must go up each time: 3.0.0 is 30000, 3.1.2 is 30102. Tags look like `v2.2.2`. Only release when asked.
- Never commit `android/key.properties`, keystores, `google-services.json` or `.env`.
- `.plans/` and `.opencode/` hold local planning notes and are ignored by Git.
