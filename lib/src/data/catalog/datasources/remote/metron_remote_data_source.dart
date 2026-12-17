import "package:dio/dio.dart";
import "package:takion/src/data/catalog/dto/dto.dart";
import "package:takion/src/data/reading_list/dto/dto.dart";

/// Metron's catalog. Lists come in pages, and details as plain responses so
/// that they can be stored as they are.
abstract class MetronRemoteDataSource {
  /// Issues in stores in the week of [date].
  Future<PagedResponseDto<IssueListDto>> getWeeklyReleases(
    DateTime date, {
    int page = 1,
    CancelToken? cancelToken,
  });

  /// Issues with their final order cutoff in the week of [date].
  Future<PagedResponseDto<IssueListDto>> getFocReleases(
    DateTime date, {
    int page = 1,
    CancelToken? cancelToken,
  });

  /// Issues of publishers whose name contains [publisherName] out in the week
  /// of [date], or with their final order cutoff then with [foc].
  Future<PagedResponseDto<IssueListDto>> getPublisherReleases(
    DateTime date, {
    required String publisherName,
    bool foc = false,
    int page = 1,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<IssueListDto>> searchIssues(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<IssueListDto>> searchIssuesByUpc(
    String upc, {
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<IssueListDto>> searchIssuesByUpcPrefix(
    String prefix, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getIssueDetails(int issueId);

  Future<PagedResponseDto<SeriesListDto>> getSeriesList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<SeriesListDto>> searchSeries(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getSeriesDetails(int seriesId);
  Future<PagedResponseDto<IssueListDto>> getSeriesIssueList(
    int seriesId, {
    int page = 1,
    String? ordering,
    DateTime? storeDateGte,
    DateTime? storeDateLte,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<CharacterListDto>> getCharacterList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<CharacterListDto>> searchCharacters(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getCharacterDetails(int characterId);
  Future<PagedResponseDto<IssueListDto>> getCharacterIssueList(
    int characterId, {
    int page = 1,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<CreatorListDto>> getCreatorList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<CreatorListDto>> searchCreators(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getCreatorDetails(int creatorId);

  Future<PagedResponseDto<UniverseListDto>> getUniverseList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<UniverseListDto>> searchUniverses(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getUniverseDetails(int universeId);

  Future<PagedResponseDto<ImprintListDto>> getImprintList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<ImprintListDto>> searchImprints(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getImprintDetails(int imprintId);

  Future<PagedResponseDto<TeamListDto>> getTeamList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<TeamListDto>> searchTeams(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getTeamDetails(int teamId);
  Future<PagedResponseDto<IssueListDto>> getTeamIssueList(
    int teamId, {
    int page = 1,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<ArcListDto>> getArcList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<ArcListDto>> searchArcs(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getArcDetails(int arcId);
  Future<PagedResponseDto<IssueListDto>> getArcIssueList(
    int arcId, {
    int page = 1,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<PublisherListDto>> getPublisherList({
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<PagedResponseDto<PublisherListDto>> searchPublishers(
    String query, {
    int page = 1,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getPublisherDetails(int publisherId);
  Future<PagedResponseDto<SeriesListDto>> getPublisherSeriesList(
    int publisherId, {
    int page = 1,
    CancelToken? cancelToken,
  });

  Future<PagedResponseDto<ReadingListDto>> getReadingLists({
    int page = 1,
    String? name,
    String? listType,
    String? attributionSource,
    String? publisher,
    CancelToken? cancelToken,
  });
  Future<Response<dynamic>> getReadingListDetail(int id);
  Future<PagedResponseDto<ReadingListItemDto>> getReadingListItems(
    int id, {
    int page = 1,
    CancelToken? cancelToken,
  });
}
