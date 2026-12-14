import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/data/common/drift/daos/shelf_dao.dart";
import "package:takion/src/presentation/providers/providers.dart";

export "package:takion/src/data/common/drift/daos/shelf_dao.dart" show Shelf;

/// A few covers of one part of the library, newest first.
final shelfCoversProvider = StreamProvider.autoDispose
    .family<List<String>, Shelf>(
      (ref, shelf) =>
          ref.watch(driftDatabaseProvider).shelfDao.watchCovers(shelf),
    );
