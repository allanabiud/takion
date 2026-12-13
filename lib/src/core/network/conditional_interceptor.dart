import "dart:convert";

import "package:dio/dio.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";
import "package:takion/src/core/performance/performance_metrics.dart";
import "package:takion/src/data/common/drift/database.dart";

/// Asks for the details of an entry only if they changed since last time, and
/// fills in the stored answer when they did not.
///
/// Metron supports this for details alone. Lists and the user's own data always
/// come from Metron: an old answer to a sync would undo newer changes.
class ConditionalRequestInterceptor extends Interceptor {
  ConditionalRequestInterceptor(this._db, {this.accountId = "local-user"});

  static const _storedKey = "stored_answer";
  static const _staleAfter = Duration(hours: 24);

  final AppDatabase _db;
  final String accountId;

  static bool _isDetails(RequestOptions options) =>
      EntryLookupGuard.isEntryLookup(options) &&
      RegExp(r"/\d+/?$").hasMatch(options.uri.path);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isDetails(options)) return handler.next(options);
    try {
      final entry = await _db.remoteCacheDao.getEntry(
        accountId,
        options.uri.path,
      );
      final json = entry?.payloadJson;
      if (entry != null && json != null && json.isNotEmpty) {
        // Without the answer itself, "not modified" would be of no use.
        options.extra = {...options.extra, _storedKey: jsonDecode(json)};
        if (entry.etag case final etag? when etag.isNotEmpty) {
          options.headers["If-None-Match"] = etag;
        }
        if (entry.lastModified case final modified? when modified.isNotEmpty) {
          options.headers["If-Modified-Since"] = modified;
        }
      }
    } catch (error) {
      AppLogger.debug("Stored answer not read", error: error);
    }
    handler.next(options);
  }

  @override
  Future<void> onResponse(
    Response response,
    ResponseInterceptorHandler handler,
  ) async {
    final options = response.requestOptions;
    if (!_isDetails(options)) return handler.next(response);
    final now = DateTime.now().toUtc();
    try {
      if (response.statusCode == 304) {
        response
          ..data = options.extra[_storedKey]
          ..headers.set("x-from-cache", "304-restored");
        AppPerformanceMetrics.instance.recordCacheOutcome(
          CacheOutcome.validation304Restored,
        );
        await _db.remoteCacheDao.touchEntry(
          accountId,
          options.uri.path,
          fetchedAt: now,
          staleAt: now.add(_staleAfter),
        );
      } else if (response.data is Map) {
        AppPerformanceMetrics.instance.recordCacheOutcome(
          CacheOutcome.network200Fresh,
        );
        await _db.remoteCacheDao.upsertEntry(
          accountId: accountId,
          cacheKey: options.uri.path,
          etag: response.headers.value("etag"),
          lastModified: response.headers.value("last-modified"),
          payloadJson: jsonEncode(response.data),
          fetchedAt: now,
          staleAt: now.add(_staleAfter),
          lastAccessedAt: now,
        );
      }
    } catch (error) {
      AppLogger.debug("Answer not stored", error: error);
    }
    handler.next(response);
  }
}
