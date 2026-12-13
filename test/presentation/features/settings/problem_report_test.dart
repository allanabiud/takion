import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/sync/sync_diagnostics.dart";
import "package:takion/src/presentation/features/settings/problem_report.dart";

void main() {
  test("a report says what happened, without tokens or addresses", () {
    final report = buildProblemReport(
      version: "1.2.3+4",
      system: "android 16",
      now: DateTime(2026, 12, 13, 9, 5),
      log:
          "GET issue/ Authorization: Bearer abc.def\n"
          "DioException: Bearer abc.def was refused\n"
          "Signed in as peter.parker@example.co.uk",
      backup: SyncDiagnostics(
        recentAttempts: [
          SyncLogEntry(
            time: DateTime(2026, 12, 12, 20),
            phase: "upload",
            success: false,
            error: "403 for peter.parker@example.co.uk",
          ),
        ],
      ),
      sync: {"waiting": 2},
    );

    expect(report, startsWith("Takion 1.2.3+4\nandroid 16\n"));
    expect(report, contains("2026-12-12 20:00:00  upload  failed: 403 for"));
    expect(report, contains('"waiting": 2'));
    expect(report, contains("DioException"));
    expect(report, isNot(contains("abc.def")));
    expect(report, isNot(contains("peter")));
  });
}
