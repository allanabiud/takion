import "package:dio/dio.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/core/constants/pagination.dart";

abstract class ImprintRepository {
  Future<CatalogPage<ImprintList>> getImprintList({
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<CatalogPage<ImprintList>> searchImprints(
    String query, {
    int page = 1,
    int limit = metronDefaultPageSize,
    CancelToken? cancelToken,
    bool forceRefresh = false,
  });

  Future<ImprintDetails> getImprintDetails(
    int imprintId, {
    bool forceRefresh = false,
  });
}
