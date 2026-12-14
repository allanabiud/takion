import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/presentation/providers/providers.dart";

final onboardingOwnedCountProvider = StreamProvider.autoDispose<int>((ref) {
  final db = ref.watch(driftDatabaseProvider);
  return db.libraryItemDao.watchOwnedCount();
});

final onboardingWishlistCountProvider = StreamProvider.autoDispose<int>((ref) {
  final db = ref.watch(driftDatabaseProvider);
  return db.wishlistDao.watchAll().map((list) => list.length);
});
