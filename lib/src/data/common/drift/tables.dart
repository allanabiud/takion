/// The tables of the local database: what the user keeps, the stored part of
/// Metron's catalog, and what syncing needs.
library;

import "package:drift/drift.dart";

@TableIndex(name: "idx_lib_issue", columns: {#metronIssueId})
@TableIndex(name: "idx_lib_series", columns: {#metronSeriesId})
@TableIndex(name: "idx_lib_read", columns: {#isRead})
@TableIndex(name: "idx_lib_status", columns: {#ownershipStatus})
@TableIndex(name: "idx_lib_status_read", columns: {#ownershipStatus, #isRead})
@TableIndex(
  name: "idx_lib_metron_collection_id",
  columns: {#metronCollectionId},
)
@TableIndex(name: "idx_lib_sync_status", columns: {#syncStatus})
class LibraryItems extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  IntColumn get metronIssueId => integer()();
  IntColumn get metronSeriesId => integer()();
  TextColumn get ownershipStatus => text()();
  BoolColumn get isRead => boolean()();
  IntColumn get metronCollectionId => integer().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant("synced"))();
  IntColumn get rating => integer().nullable()();
  TextColumn get purchaseDate => text().nullable()();
  RealColumn get pricePaid => real().nullable()();
  IntColumn get quantityOwned => integer().withDefault(const Constant(1))();
  TextColumn get format => text()();
  TextColumn get firstReadAt => text().nullable()();
  TextColumn get conditionGrade => text().nullable()();
  TextColumn get acquiredOn => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get remoteModified => text().nullable()();
  TextColumn get lastSeenScanId => text().nullable()();
  TextColumn get deletedAt => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_readlog_item", columns: {#collectionItemId})
class LibraryReadLogs extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get collectionItemId => text()();
  TextColumn get readAt => text()();
  TextColumn get notes => text().nullable()();
  TextColumn get createdAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_pull_issue", columns: {#metronIssueId})
@TableIndex(name: "idx_pull_series", columns: {#metronSeriesId})
@TableIndex(name: "idx_pull_release", columns: {#releaseDate})
@TableIndex(
  name: "idx_pull_release_status",
  columns: {#releaseDate, #entryStatus},
)
@TableIndex(name: "idx_pull_sync_status", columns: {#syncStatus})
class PullListEntries extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  IntColumn get metronIssueId => integer()();
  IntColumn get metronSeriesId => integer()();
  IntColumn get metronPullListId => integer().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant("synced"))();
  TextColumn get entryStatus => text()();
  DateTimeColumn get releaseDate => dateTime().nullable()();
  TextColumn get source => text()();
  TextColumn get generatedAt => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_sub_series", columns: {#metronSeriesId})
@TableIndex(name: "idx_sub_sync_status", columns: {#syncStatus})
class SeriesSubscriptions extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  IntColumn get metronSeriesId => integer()();
  IntColumn get metronPullListId => integer().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant("synced"))();
  BoolColumn get isActive => boolean()();
  BoolColumn get autoAddPull => boolean().withDefault(const Constant(false))();
  TextColumn get subscribedAt => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get remoteModified => text().nullable()();
  TextColumn get lastSeenScanId => text().nullable()();
  TextColumn get deletedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_wishlist_issue", columns: {#issueId})
@TableIndex(name: "idx_wishlist_series", columns: {#seriesId})
@TableIndex(name: "idx_wishlist_sync_status", columns: {#syncStatus})
class WishlistItems extends Table {
  IntColumn get id => integer()();
  IntColumn get issueId => integer()();
  IntColumn get seriesId => integer()();
  TextColumn get seriesName => text()();
  TextColumn get issueNumber => text()();
  IntColumn get seriesVolume => integer().nullable()();
  IntColumn get seriesYearBegan => integer().nullable()();
  DateTimeColumn get coverDate => dateTime().nullable()();
  DateTimeColumn get storeDate => dateTime().nullable()();
  TextColumn get imageUrl => text().nullable()();
  IntColumn get priority => integer().withDefault(const Constant(3))();
  RealColumn get desiredGrade => real().nullable()();
  RealColumn get maxPrice => real().nullable()();
  TextColumn get maxPriceCurrency =>
      text().withDefault(const Constant("USD"))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get addedOn => dateTime().nullable()();
  DateTimeColumn get modified => dateTime().nullable()();
  TextColumn get syncStatus => text().withDefault(const Constant("synced"))();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();
  TextColumn get localId => text().nullable()();
  TextColumn get remoteModified => text().nullable()();
  TextColumn get lastSeenScanId => text().nullable()();
  TextColumn get deletedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_activity_series", columns: {#seriesId})
@TableIndex(name: "idx_activity_issue", columns: {#issueId})
@TableIndex(name: "idx_activity_event_time", columns: {#eventType, #timestamp})
@TableIndex(name: "idx_activity_timestamp", columns: {#timestamp})
@TableIndex(
  name: "idx_activity_series_timestamp",
  columns: {#seriesId, #timestamp},
)
class ActivityEvents extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  IntColumn get seriesId => integer().nullable()();
  IntColumn get issueId => integer().nullable()();
  TextColumn get eventType => text()();
  TextColumn get seriesName => text().nullable()();
  TextColumn get issueNumber => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get metadata => text().nullable()();
  TextColumn get batchId => text().nullable()();
  TextColumn get timestamp => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class ReadingLists extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text()();
  BoolColumn get isOrdered => boolean()();
  TextColumn get contentType => text()();
  TextColumn get itemsJson => text()();
  IntColumn get metronSourceId => integer().nullable()();
  IntColumn get metronArcId => integer().nullable()();
  TextColumn get metronAttributionSource => text().nullable()();
  TextColumn get metronAttributionUrl => text().nullable()();
  TextColumn get metronImageUrl => text().nullable()();
  TextColumn get metronListType => text().nullable()();
  TextColumn get lastSyncedAt => text().nullable()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_rli_list", columns: {#listId})
class ReadingListItems extends Table {
  TextColumn get id => text()();
  TextColumn get listId => text()();
  TextColumn get targetId => text()();
  BoolColumn get isSeries => boolean()();
  TextColumn get role => text()();
  BoolColumn get isRead => boolean()();
  IntColumn get sortOrder => integer()();
  TextColumn get createdAt => text().nullable()();
  TextColumn get updatedAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

class FavoriteSeries extends Table {
  IntColumn get metronSeriesId => integer()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {metronSeriesId};
}

class FavoriteIssues extends Table {
  IntColumn get metronIssueId => integer()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {metronIssueId};
}

class FavoriteCharacters extends Table {
  IntColumn get metronCharacterId => integer()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {metronCharacterId};
}

class FavoriteCreators extends Table {
  IntColumn get metronCreatorId => integer()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {metronCreatorId};
}

class FavoriteReadingLists extends Table {
  TextColumn get readingListId => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {readingListId};
}

@TableIndex(name: "idx_metron_issues_series", columns: {#seriesId})
class MetronIssues extends Table {
  IntColumn get id => integer()();
  TextColumn get number => text()();
  TextColumn get issueName => text().nullable()();
  IntColumn get seriesId => integer().nullable()();
  TextColumn get coverDate => text().nullable()();
  TextColumn get storeDate => text().nullable()();
  TextColumn get focDate => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get pageCount => integer().nullable()();
  TextColumn get price => text().nullable()();
  TextColumn get sku => text().nullable()();
  TextColumn get upc => text().nullable()();
  TextColumn get isbn => text().nullable()();
  TextColumn get coverHash => text().nullable()();
  IntColumn get publisherId => integer().nullable()();
  IntColumn get imprintId => integer().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  TextColumn get variantsJson => text().nullable()();
  TextColumn get reprintsJson => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: "idx_metron_series_name", columns: {#name})
class MetronSeries extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get sortName => text().nullable()();
  IntColumn get volume => integer().nullable()();
  IntColumn get seriesTypeId => integer().nullable()();
  TextColumn get seriesTypeName => text().nullable()();
  TextColumn get status => text().nullable()();
  IntColumn get publisherId => integer().nullable()();
  IntColumn get imprintId => integer().nullable()();
  IntColumn get yearBegan => integer().nullable()();
  IntColumn get yearEnd => integer().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get issueCount => integer().nullable()();
  TextColumn get computedCoverUrl => text().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronCreators extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get birth => text().nullable()();
  TextColumn get death => text().nullable()();
  TextColumn get aliasJson => text().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronCharacters extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get slug => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get aliasJson => text().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronArcs extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronTeams extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronUniverses extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get designation => text().nullable()();
  IntColumn get publisherId => integer().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronPublishers extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get country => text().nullable()();
  IntColumn get founded => integer().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronImprints extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  IntColumn get publisherId => integer().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  IntColumn get founded => integer().nullable()();
  IntColumn get cvId => integer().nullable()();
  IntColumn get gcdId => integer().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class MetronReadingLists extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  TextColumn get slug => text().nullable()();
  IntColumn get userId => integer().nullable()();
  TextColumn get description => text().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get listType => text().nullable()();
  BoolColumn get isPrivate => boolean().nullable()();
  TextColumn get attributionSource => text().nullable()();
  TextColumn get attributionUrl => text().nullable()();
  RealColumn get averageRating => real().nullable()();
  IntColumn get ratingCount => integer().nullable()();
  TextColumn get itemsUrl => text().nullable()();
  TextColumn get resourceUrl => text().nullable()();
  TextColumn get modified => text().nullable()();
  BoolColumn get isFullyHydrated =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Pagination metadata and freshness for one cached query page. Entity
/// payloads live in the normalized `metron_*` catalog tables; each row here
/// pairs with the ordered entity ids in [PagedQueryItems] for the same key.
class PagedQueryCaches extends Table {
  TextColumn get cacheKeyPrefix => text()();
  TextColumn get pageKey => text()();
  IntColumn get count => integer().nullable()();
  TextColumn get next => text().nullable()();
  TextColumn get previous => text().nullable()();
  TextColumn get cachedAt => text()();

  @override
  Set<Column> get primaryKey => {cacheKeyPrefix, pageKey};
}

/// Ordered entity ids for one cached query page (one row per position).
class PagedQueryItems extends Table {
  TextColumn get cacheKeyPrefix => text()();
  TextColumn get pageKey => text()();
  IntColumn get position => integer()();
  IntColumn get entityId => integer()();

  @override
  Set<Column> get primaryKey => {cacheKeyPrefix, pageKey, position};
}

@TableIndex(name: "idx_issue_creators_creator", columns: {#creatorId})
class IssueCreators extends Table {
  IntColumn get issueId => integer()();
  IntColumn get creatorId => integer()();
  TextColumn get role => text().nullable()();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {issueId, creatorId};
}

@TableIndex(name: "idx_issue_characters_character", columns: {#characterId})
class IssueCharacters extends Table {
  IntColumn get issueId => integer()();
  IntColumn get characterId => integer()();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {issueId, characterId};
}

@TableIndex(name: "idx_issue_arcs_arc", columns: {#arcId})
class IssueArcs extends Table {
  IntColumn get issueId => integer()();
  IntColumn get arcId => integer()();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {issueId, arcId};
}

@TableIndex(name: "idx_issue_teams_team", columns: {#teamId})
class IssueTeams extends Table {
  IntColumn get issueId => integer()();
  IntColumn get teamId => integer()();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {issueId, teamId};
}

@TableIndex(name: "idx_issue_universes_universe", columns: {#universeId})
class IssueUniverses extends Table {
  IntColumn get issueId => integer()();
  IntColumn get universeId => integer()();
  IntColumn get sortOrder => integer().nullable()();

  @override
  Set<Column> get primaryKey => {issueId, universeId};
}

class IssueImprints extends Table {
  IntColumn get issueId => integer()();
  IntColumn get imprintId => integer()();

  @override
  Set<Column> get primaryKey => {issueId, imprintId};
}

class SeriesArcs extends Table {
  IntColumn get seriesId => integer()();
  IntColumn get arcId => integer()();

  @override
  Set<Column> get primaryKey => {seriesId, arcId};
}

class SeriesTeams extends Table {
  IntColumn get seriesId => integer()();
  IntColumn get teamId => integer()();

  @override
  Set<Column> get primaryKey => {seriesId, teamId};
}

class SeriesUniverses extends Table {
  IntColumn get seriesId => integer()();
  IntColumn get universeId => integer()();

  @override
  Set<Column> get primaryKey => {seriesId, universeId};
}

class AssociatedSeries extends Table {
  IntColumn get seriesId => integer()();
  IntColumn get associatedSeriesId => integer()();

  @override
  Set<Column> get primaryKey => {seriesId, associatedSeriesId};
}

class CharacterCreators extends Table {
  IntColumn get characterId => integer()();
  IntColumn get creatorId => integer()();

  @override
  Set<Column> get primaryKey => {characterId, creatorId};
}

class CharacterTeams extends Table {
  IntColumn get characterId => integer()();
  IntColumn get teamId => integer()();

  @override
  Set<Column> get primaryKey => {characterId, teamId};
}

class CharacterUniverses extends Table {
  IntColumn get characterId => integer()();
  IntColumn get universeId => integer()();

  @override
  Set<Column> get primaryKey => {characterId, universeId};
}

class CreatorTeams extends Table {
  IntColumn get creatorId => integer()();
  IntColumn get teamId => integer()();

  @override
  Set<Column> get primaryKey => {creatorId, teamId};
}

class TeamUniverses extends Table {
  IntColumn get teamId => integer()();
  IntColumn get universeId => integer()();

  @override
  Set<Column> get primaryKey => {teamId, universeId};
}

@TableIndex(name: "idx_mrli_list", columns: {#listId})
class MetronReadingListItems extends Table {
  IntColumn get listId => integer()();
  IntColumn get targetId => integer()();
  IntColumn get order => integer().nullable()();
  TextColumn get issueType => text().nullable()();

  @override
  Set<Column> get primaryKey => {listId, targetId};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

class SeriesNameIndex extends Table {
  TextColumn get normalizedName => text()();
  TextColumn get originalName => text()();

  @override
  Set<Column> get primaryKey => {normalizedName};
}

/// The queue used before [OutboxOperations]. Nothing reads or writes it any
/// more. It stays so that databases and migrations keep the same shape.
@TableIndex(name: "idx_offline_queue_status", columns: {#status})
@TableIndex(name: "idx_offline_queue_created", columns: {#createdAt})
class OfflineWriteQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get operation =>
      text()(); // 'create', 'update', 'delete', 'scrobble', 'acquire'
  TextColumn get entityType =>
      text()(); // 'collection', 'pull_list', 'wish_list'
  TextColumn get entityId => text().nullable()(); // local or Metron ID
  TextColumn get payload => text()(); // JSON body
  IntColumn get createdAt => integer()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant("pending"))();
  TextColumn get lastError => text().nullable()();
  IntColumn get lastAttemptAt => integer().nullable()();
}

class SyncMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Changes made on the device that Metron has not received yet.
@TableIndex(name: "idx_outbox_ready", columns: {#accountId, #state, #notBefore})
@TableIndex(
  name: "idx_outbox_entity",
  columns: {#accountId, #coalesceKey, #state},
)
class OutboxOperations extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityLocalId => text()();
  IntColumn get entityRemoteId => integer().nullable()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  TextColumn get coalesceKey => text()();
  TextColumn get dependsOnId => text().nullable()();
  TextColumn get state => text().withDefault(const Constant("pending"))();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get notBefore => dateTime().nullable()();
  TextColumn get baseRemoteModified => text().nullable()();
  TextColumn get lastErrorCode => text().nullable()();
  TextColumn get lastErrorMessage => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Checkpoint for one remote resource. [cursorJson] stores the opaque next
/// URL and resource-specific scan/watermark state without turning SyncMeta
/// into another untyped synchronization API.
class SyncCursors extends Table {
  TextColumn get accountId => text()();
  TextColumn get resource => text()();
  TextColumn get cursorJson => text()();
  BoolColumn get isComplete => boolean().withDefault(const Constant(true))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {accountId, resource};
}

@TableIndex(
  name: "idx_sync_jobs_due",
  columns: {#accountId, #state, #notBefore},
)
class SyncJobs extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get resource => text().nullable()();
  TextColumn get reason => text()();
  TextColumn get state => text().withDefault(const Constant("pending"))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  DateTimeColumn get notBefore => dateTime().nullable()();
  DateTimeColumn get startedAt => dateTime().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class SyncLeases extends Table {
  TextColumn get name => text()();
  TextColumn get ownerId => text()();
  DateTimeColumn get expiresAt => dateTime()();
  DateTimeColumn get heartbeatAt => dateTime()();

  @override
  Set<Column> get primaryKey => {name};
}

@TableIndex(name: "idx_remote_cache_expiry", columns: {#accountId, #staleAt})
class RemoteCacheEntries extends Table {
  TextColumn get accountId => text()();
  TextColumn get cacheKey => text()();
  TextColumn get etag => text().nullable()();
  TextColumn get lastModified => text().nullable()();
  TextColumn get payloadJson => text().nullable()();
  DateTimeColumn get fetchedAt => dateTime()();
  DateTimeColumn get staleAt => dateTime()();
  DateTimeColumn get lastAccessedAt => dateTime()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {accountId, cacheKey};
}

@TableIndex(name: "idx_sync_conflicts_open", columns: {#accountId, #state})
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityLocalId => text()();
  IntColumn get entityRemoteId => integer().nullable()();
  TextColumn get localPayloadJson => text()();
  TextColumn get remotePayloadJson => text().nullable()();
  TextColumn get state => text().withDefault(const Constant("open"))();
  TextColumn get resolution => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get resolvedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
