import "package:drift/native.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/presentation/providers/providers.dart";

void main() {
  test("compact spacing is kept", () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    ProviderContainer open() => ProviderContainer(
      overrides: [driftDatabaseProvider.overrideWithValue(db)],
    )..listen(themeProvider, (_, _) {});
    final first = open();
    expect((await first.read(themeProvider.future)).compactSpacing, isFalse);
    await first.read(themeProvider.notifier).setCompactSpacing(true);
    expect(first.read(themeProvider).value?.compactSpacing, isTrue);
    first.dispose();

    final second = open();
    expect((await second.read(themeProvider.future)).compactSpacing, isTrue);
    second.dispose();
    await db.close();
  });
}
