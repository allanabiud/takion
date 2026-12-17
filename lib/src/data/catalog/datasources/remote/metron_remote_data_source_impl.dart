import "package:dio/dio.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/core/utils/json_utils.dart";
import "package:takion/src/data/catalog/datasources/remote/metron_remote_data_source.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/reading_list/dto/dto.dart";
import "package:takion/src/domain/common/series_format.dart";

class MetronRemoteDataSourceImpl implements MetronRemoteDataSource {
  MetronRemoteDataSourceImpl(this._dio);

  final Dio _dio;

  Future<PagedResponseDto<T>> _list<T>(
    String path,
    T Function(Map<String, dynamic> json) parse, {
    Map<String, dynamic> filters = const {},
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<dynamic>(
      path,
      queryParameters: {...filters, "page": page},
      cancelToken: cancelToken,
    );
    return PagedResponseDto.fromJson(jsonToMap(response.data), parse);
  }

  Future<PagedResponseDto<T>> _search<T>(
    String path,
    T Function(Map<String, dynamic> json) parse,
    String query, {
    String field = "name",
    required int page,
    CancelToken? cancelToken,
  }) async {
    final text = _normalizeQuery(query);
    if (text.isEmpty) return PagedResponseDto(count: 0, results: <T>[]);
    return _list(
      path,
      parse,
      filters: {field: text},
      page: page,
      cancelToken: cancelToken,
    );
  }

  static String _normalizeQuery(String query) => query
      .replaceAll(RegExp(r"[^\w\s#-]"), " ")
      .replaceAll(RegExp(r"\s+"), " ")
      .trim();

  /// Metron's weeks start on Sunday.
  static Map<String, dynamic> _weekOf(DateTime date, String field) {
    final start = DateTime(date.year, date.month, date.day - date.weekday % 7);
    final end = DateTime(start.year, start.month, start.day + 6);
    return {
      "${field}_range_after": DateFormatter.isoDate(start),
      "${field}_range_before": DateFormatter.isoDate(end),
    };
  }

  static Map<String, dynamic> _filled(Map<String, String?> filters) => {
    for (final MapEntry(:key, :value) in filters.entries)
      if (value?.trim() case final text? when text.isNotEmpty) key: text,
  };

  @override
  Future<PagedResponseDto<IssueListDto>> getWeeklyReleases(
    DateTime date, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "issue/",
    IssueListDto.fromJson,
    filters: _weekOf(date, "store_date"),
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getFocReleases(
    DateTime date, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "issue/",
    IssueListDto.fromJson,
    filters: _weekOf(date, "foc_date"),
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getPublisherReleases(
    DateTime date, {
    required String publisherName,
    bool foc = false,
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "issue/",
    IssueListDto.fromJson,
    filters: {
      ..._weekOf(date, foc ? "foc_date" : "store_date"),
      "publisher_name": publisherName,
    },
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> searchIssues(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "issue/",
    IssueListDto.fromJson,
    withoutFormat(query),
    field: "series_name",
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> searchIssuesByUpc(
    String upc, {
    CancelToken? cancelToken,
  }) => _list(
    "issue/",
    IssueListDto.fromJson,
    filters: {"upc": upc},
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> searchIssuesByUpcPrefix(
    String prefix, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "issue/",
    IssueListDto.fromJson,
    filters: {"upc_starts_with": prefix},
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getSeriesIssueList(
    int seriesId, {
    int page = 1,
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
    CancelToken? cancelToken,
  }) {
    // Only the list of all issues can be filtered by date.
    final hasDates = storeDateGte != null || storeDateLte != null;
    return _list(
      hasDates ? "issue/" : "series/$seriesId/issue_list/",
      IssueListDto.fromJson,
      filters: {
        if (hasDates) "series_id": seriesId,
        ..._filled({"ordering": ordering}),
        if (storeDateGte != null)
          "store_date_range_after": DateFormatter.isoDate(storeDateGte),
        if (storeDateLte != null)
          "store_date_range_before": DateFormatter.isoDate(storeDateLte),
      },
      page: page,
      cancelToken: cancelToken,
    );
  }

  @override
  Future<PagedResponseDto<SeriesListDto>> getSeriesList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "series/",
    SeriesListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<SeriesListDto>> searchSeries(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "series/",
    SeriesListDto.fromJson,
    withoutFormat(query),
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<CharacterListDto>> getCharacterList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "character/",
    CharacterListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<CharacterListDto>> searchCharacters(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "character/",
    CharacterListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<CreatorListDto>> getCreatorList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "creator/",
    CreatorListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<CreatorListDto>> searchCreators(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "creator/",
    CreatorListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<UniverseListDto>> getUniverseList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "universe/",
    UniverseListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<UniverseListDto>> searchUniverses(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "universe/",
    UniverseListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<ImprintListDto>> getImprintList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "imprint/",
    ImprintListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<ImprintListDto>> searchImprints(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "imprint/",
    ImprintListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<TeamListDto>> getTeamList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "team/",
    TeamListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<TeamListDto>> searchTeams(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "team/",
    TeamListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<ArcListDto>> getArcList({
    int page = 1,
    CancelToken? cancelToken,
  }) =>
      _list("arc/", ArcListDto.fromJson, page: page, cancelToken: cancelToken);

  @override
  Future<PagedResponseDto<ArcListDto>> searchArcs(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "arc/",
    ArcListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<PublisherListDto>> getPublisherList({
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "publisher/",
    PublisherListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<PublisherListDto>> searchPublishers(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _search(
    "publisher/",
    PublisherListDto.fromJson,
    query,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getCharacterIssueList(
    int characterId, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "character/$characterId/issue_list/",
    IssueListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getTeamIssueList(
    int teamId, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "team/$teamId/issue_list/",
    IssueListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<IssueListDto>> getArcIssueList(
    int arcId, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "arc/$arcId/issue_list/",
    IssueListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<SeriesListDto>> getPublisherSeriesList(
    int publisherId, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "publisher/$publisherId/series_list/",
    SeriesListDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<ReadingListDto>> getReadingLists({
    int page = 1,
    String? name,
    String? listType,
    String? attributionSource,
    String? publisher,
    CancelToken? cancelToken,
  }) => _list(
    "reading_list/",
    ReadingListDto.fromJson,
    filters: _filled({
      "name": name,
      "list_type": listType,
      "attribution_source": attributionSource,
      "publisher": publisher,
    }),
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<PagedResponseDto<ReadingListItemDto>> getReadingListItems(
    int id, {
    int page = 1,
    CancelToken? cancelToken,
  }) => _list(
    "reading_list/$id/items/",
    ReadingListItemDto.fromJson,
    page: page,
    cancelToken: cancelToken,
  );

  @override
  Future<Response<dynamic>> getIssueDetails(int issueId) =>
      _dio.get("issue/$issueId/");

  @override
  Future<Response<dynamic>> getSeriesDetails(int seriesId) =>
      _dio.get("series/$seriesId/");

  @override
  Future<Response<dynamic>> getCharacterDetails(int characterId) =>
      _dio.get("character/$characterId/");

  @override
  Future<Response<dynamic>> getCreatorDetails(int creatorId) =>
      _dio.get("creator/$creatorId/");

  @override
  Future<Response<dynamic>> getUniverseDetails(int universeId) =>
      _dio.get("universe/$universeId/");

  @override
  Future<Response<dynamic>> getImprintDetails(int imprintId) =>
      _dio.get("imprint/$imprintId/");

  @override
  Future<Response<dynamic>> getTeamDetails(int teamId) =>
      _dio.get("team/$teamId/");

  @override
  Future<Response<dynamic>> getArcDetails(int arcId) => _dio.get("arc/$arcId/");

  @override
  Future<Response<dynamic>> getPublisherDetails(int publisherId) =>
      _dio.get("publisher/$publisherId/");

  @override
  Future<Response<dynamic>> getReadingListDetail(int id) =>
      _dio.get("reading_list/$id/");
}
