import "package:takion/src/data/catalog/datasources/local/paged_local_cache.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/reading_list/dto/reading_list_dto.dart";

/// What the device keeps of Metron's answers. The names are stored with the
/// entries, so changing one empties that cache.
class MetronLocalDataSource {
  MetronLocalDataSource(this._db);

  final AppDatabase _db;

  late final weeklyReleases = _pages<IssueListDto>("weekly_releases");
  late final focReleases = _pages<IssueListDto>("foc_releases");
  late final publisherReleases = _pages<IssueListDto>("publisher_releases");

  late final issueSearch = _pages<IssueListDto>("issue_search");
  late final seriesSearch = _pages<SeriesListDto>("series_search");
  late final characterSearch = _pages<CharacterListDto>("character_search");
  late final creatorSearch = _pages<CreatorListDto>("creator_search");
  late final universeSearch = _pages<UniverseListDto>("universe_search");
  late final imprintSearch = _pages<ImprintListDto>("imprint_search");
  late final teamSearch = _pages<TeamListDto>("team_search");
  late final publisherSearch = _pages<PublisherListDto>("publisher_search");
  late final arcSearch = _pages<ArcListDto>("arc_search");

  late final seriesList = _pages<SeriesListDto>("series_list");
  late final characterList = _pages<CharacterListDto>("character_list");
  late final creatorList = _pages<CreatorListDto>("creator_list");
  late final universeList = _pages<UniverseListDto>("universe_list");
  late final imprintList = _pages<ImprintListDto>("imprint_list");
  late final teamList = _pages<TeamListDto>("team_list");
  late final publisherList = _pages<PublisherListDto>("publisher_list");
  late final arcList = _pages<ArcListDto>("arc_list");
  late final readingList = _pages<ReadingListDto>("reading_list");

  late final seriesIssueList = _pages<IssueListDto>("series_issue_list");
  late final characterIssueList = _pages<IssueListDto>("character_issue_list");
  late final teamIssueList = _pages<IssueListDto>("team_issue_list");
  late final arcIssueList = _pages<IssueListDto>("arc_issue_list");
  late final publisherSeriesList = _pages<SeriesListDto>(
    "publisher_series_list",
  );

  late final issueDetails = DetailsLocalCache(_db, "issue_details");
  late final seriesDetails = DetailsLocalCache(_db, "series_details");
  late final characterDetails = DetailsLocalCache(_db, "character_details");
  late final creatorDetails = DetailsLocalCache(_db, "creator_details");
  late final teamDetails = DetailsLocalCache(_db, "team_details");
  late final universeDetails = DetailsLocalCache(_db, "universe_details");
  late final imprintDetails = DetailsLocalCache(_db, "imprint_details");
  late final publisherDetails = DetailsLocalCache(_db, "publisher_details");
  late final arcDetails = DetailsLocalCache(_db, "arc_details");

  PagedLocalCache<T> _pages<T>(String name) => PagedLocalCache<T>(_db, name);
}
