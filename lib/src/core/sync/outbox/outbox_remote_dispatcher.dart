import "dart:convert";

import "package:dio/dio.dart";
import "package:takion/src/core/commands/outbox_constants.dart";
import "package:takion/src/core/sync/outbox/outbox_action_result.dart";
import "package:takion/src/data/collection/datasources/remote/metron_collection_remote_data_source.dart";
import "package:takion/src/data/collection/dto/scrobble_dto.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/pull_list/datasources/remote/metron_pull_list_remote_data_source.dart";
import "package:takion/src/data/wishlist/datasources/remote/metron_wishlist_remote_data_source.dart";
import "package:takion/src/data/wishlist/dto/wishlist_dto.dart";

class OutboxRemoteDispatcher {
  const OutboxRemoteDispatcher({
    required MetronCollectionRemoteDataSource collectionRemote,
    required MetronPullListRemoteDataSource pullListRemote,
    required MetronWishlistRemoteDataSource wishlistRemote,
  }) : _collectionRemote = collectionRemote,
       _pullListRemote = pullListRemote,
       _wishlistRemote = wishlistRemote;

  final MetronCollectionRemoteDataSource _collectionRemote;
  final MetronPullListRemoteDataSource _pullListRemote;
  final MetronWishlistRemoteDataSource _wishlistRemote;

  Future<OutboxActionResult> execute(OutboxOperation op) async {
    final payload = op.payloadJson.isNotEmpty
        ? (jsonDecode(op.payloadJson) as Map<String, dynamic>)
        : const <String, dynamic>{};

    switch (op.entityType) {
      case OutboxEntityType.collection:
      case OutboxEntityType.scrobble:
        return _executeCollection(op, payload);
      case OutboxEntityType.pullSeries:
        return _executePullSeries(op, payload);
      case OutboxEntityType.wishlist:
        return _executeWishlist(op, payload);
      default:
        throw UnsupportedError("Unsupported entityType: ${op.entityType}");
    }
  }

  /// Commands queue the ID under [name]; the offline queue used `<name>_id`.
  int _requireId(
    OutboxOperation op,
    Map<String, dynamic> payload,
    String name,
  ) {
    final id =
        (payload["${name}_id"] as num?)?.toInt() ??
        (payload[name] as num?)?.toInt() ??
        metronIdFromLocalId(op.entityLocalId);
    if (id == null || id <= 0) {
      throw StateError("Outbox op ${op.id} has no $name ID");
    }
    return id;
  }

  Future<OutboxActionResult> _createCollectionItem(
    OutboxOperation op,
    Map<String, dynamic> payload,
  ) async {
    final res = await _collectionRemote.addToCollection(
      issueId: _requireId(op, payload, "issue"),
      quantity: (payload["quantity"] as num?)?.toInt() ?? 1,
      bookFormat: payload["book_format"] as String? ?? "PRINT",
      grade: (payload["grade"] as num?)?.toDouble(),
      gradingCompany: payload["grading_company"] as String?,
      purchaseDate: payload["purchase_date"] != null
          ? DateTime.tryParse(payload["purchase_date"] as String)
          : null,
      purchasePrice: (payload["purchase_price"] as num?)?.toDouble(),
      purchasePriceCurrency:
          payload["purchase_price_currency"] as String? ?? "USD",
      purchaseStore: payload["purchase_store"] as String?,
      storageLocation: payload["storage_location"] as String?,
      notes: payload["notes"] as String?,
    );
    final rating = (payload["rating"] as num?)?.toInt();
    return OutboxActionResult(
      remoteId: res.id,
      remoteModified: res.modified,
      // The add endpoint does not accept a rating.
      followUpPatch: rating != null && rating > 0 ? {"rating": rating} : null,
    );
  }

  Future<OutboxActionResult> _executeCollection(
    OutboxOperation op,
    Map<String, dynamic> payload,
  ) async {
    switch (op.operation) {
      case OutboxOperationType.create:
        return _createCollectionItem(op, payload);

      case OutboxOperationType.patch:
        final remoteId = op.entityRemoteId ?? (payload["id"] as num?)?.toInt();
        if (remoteId == null) return _createCollectionItem(op, payload);

        // Metron only lets clients change the rating of an existing item.
        if (!payload.containsKey("rating")) {
          return OutboxActionResult(remoteId: remoteId);
        }
        final rating = (payload["rating"] as num?)?.toInt();
        try {
          final res = await _collectionRemote.updateCollectionItem(remoteId, {
            "rating": rating != null && rating > 0 ? rating : null,
          });
          return OutboxActionResult(
            remoteId: res.id,
            remoteModified: res.modified,
          );
        } on DioException catch (e) {
          // Deleted on Metron since the last sync, but still wanted here.
          if (e.response?.statusCode != 404) rethrow;
          return _createCollectionItem(op, payload);
        }

      case OutboxOperationType.delete:
        final remoteId = op.entityRemoteId ?? (payload["id"] as num?)?.toInt();
        if (remoteId != null) {
          await _collectionRemote.removeFromCollection(remoteId);
        }
        return OutboxActionResult(remoteId: remoteId);

      case OutboxOperationType.scrobble:
        final rawRating = (payload["rating"] as num?)?.toInt();
        final sanitizedRating = (rawRating != null && rawRating > 0)
            ? rawRating
            : null;
        final res = await _collectionRemote.scrobble(
          ScrobbleRequestDto(
            issueId: _requireId(op, payload, "issue"),
            dateRead: payload["date_read"] as String?,
            rating: sanitizedRating,
          ),
        );
        return OutboxActionResult(
          remoteId: res.id,
          remoteModified: res.modified,
        );

      default:
        throw UnsupportedError(
          "Unsupported collection operation: ${op.operation}",
        );
    }
  }

  Future<OutboxActionResult> _executePullSeries(
    OutboxOperation op,
    Map<String, dynamic> payload,
  ) async {
    final seriesId = _requireId(op, payload, "series");

    switch (op.operation) {
      case OutboxOperationType.create:
        final res = await _pullListRemote.addSeriesToPullList(seriesId);
        return OutboxActionResult(remoteId: res.id);

      case OutboxOperationType.delete:
        await _pullListRemote.removeSeriesFromPullList(seriesId);
        return const OutboxActionResult();

      default:
        throw UnsupportedError(
          "Unsupported pullSeries operation: ${op.operation}",
        );
    }
  }

  Future<OutboxActionResult> _executeWishlist(
    OutboxOperation op,
    Map<String, dynamic> payload,
  ) async {
    switch (op.operation) {
      case OutboxOperationType.create:
        final item = WishListAddItemDto(
          issueId: _requireId(op, payload, "issue"),
          priority: (payload["priority"] as num?)?.toInt() ?? 3,
          desiredGrade: (payload["desired_grade"] as num?)?.toDouble(),
          maxPrice: (payload["max_price"] as num?)?.toDouble(),
          maxPriceCurrency: payload["max_price_currency"] as String? ?? "USD",
          notes: payload["notes"] as String?,
        );
        final res = await _wishlistRemote.addToWishList(item);
        return OutboxActionResult(remoteId: res.id);

      case OutboxOperationType.delete:
        final remoteId = op.entityRemoteId ?? (payload["id"] as num?)?.toInt();
        if (remoteId != null) {
          await _wishlistRemote.removeFromWishList(remoteId);
        }
        return OutboxActionResult(remoteId: remoteId);

      case OutboxOperationType.acquire:
        final remoteId = op.entityRemoteId ?? (payload["id"] as num?)?.toInt();
        if (remoteId == null) {
          throw StateError(
            "Cannot acquire wishlist item without remoteId (op: ${op.id})",
          );
        }
        final request = AcquireWishListItemDto(
          purchaseDate: payload["purchase_date"] as String?,
          purchasePrice: (payload["purchase_price"] as num?)?.toDouble(),
          purchasePriceCurrency:
              payload["purchase_price_currency"] as String? ?? "USD",
          purchaseStore: payload["purchase_store"] as String?,
          notes: payload["notes"] as String?,
        );
        await _wishlistRemote.acquireWishListItem(remoteId, request);
        return OutboxActionResult(remoteId: remoteId);

      default:
        throw UnsupportedError(
          "Unsupported wishlist operation: ${op.operation}",
        );
    }
  }
}
