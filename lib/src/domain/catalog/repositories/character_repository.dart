import "package:dio/dio.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/core/constants/pagination.dart";

abstract class CharacterRepository {
  Future<CatalogPage<CharacterList>> searchCharacters(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<CatalogPage<CharacterList>> getCharacterList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<CharacterDetails> getCharacterDetails(
    int characterId, {
    bool forceRefresh = false,
  });

  Future<CatalogPage<IssueList>> getCharacterIssueList(
    int characterId, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });
}
