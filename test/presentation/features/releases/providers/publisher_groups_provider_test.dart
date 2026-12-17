import "package:fake_async/fake_async.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/domain/common/publisher_groups.dart";
import "package:takion/src/domain/repositories.dart";
import "package:takion/src/presentation/features/releases/providers/publisher_groups_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";

class _MockRepository extends Mock implements CatalogRepository {}

void main() {
  final week = DateTime(2026, 12, 16);

  test("a lookup that Metron was too busy for is tried again", () {
    fakeAsync((async) {
      final repository = _MockRepository();
      final answers = <SeriesPublishers>[
        (publishers: {1: "DC"}, isComplete: false),
        (publishers: {1: "DC", 2: "DC"}, isComplete: true),
      ];
      when(
        () => repository.getSeriesPublishers(
          any(),
          week: any(named: "week"),
          foc: any(named: "foc"),
          cancelToken: any(named: "cancelToken"),
        ),
      ).thenAnswer((_) async => answers.removeAt(0));
      final container = ProviderContainer(
        overrides: [catalogRepositoryProvider.overrideWithValue(repository)],
      );
      final query = seriesPublishersQuery(week, [1, 2], foc: false);
      final subscription = container.listen(
        seriesPublishersProvider(query),
        (_, _) {},
      );

      async.flushMicrotasks();
      // The incomplete answer is not shown: the list stays as it is.
      expect(subscription.read().isLoading, isTrue);

      async.elapse(const Duration(seconds: 10));
      final value = subscription.read().value!;
      expect(value.publishers, {1: "DC", 2: "DC"});
      expect(value.isComplete, isTrue);

      // It is kept for a while after the page closes.
      subscription.close();
      async.elapse(const Duration(minutes: 5));
      expect(container.read(seriesPublishersProvider(query).exists), isTrue);
      async.elapse(const Duration(minutes: 6));
      expect(container.read(seriesPublishersProvider(query).exists), isFalse);
      container.dispose();
    });
  });
}
