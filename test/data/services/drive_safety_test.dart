import "dart:convert";
import "dart:typed_data";

import "package:dio/dio.dart";
import "package:drift/native.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mocktail/mocktail.dart";
import "package:takion/src/data/common/drift/database.dart";
import "package:takion/src/data/common/services/drive_backup_service.dart";
import "package:takion/src/data/common/services/drive_rest_client.dart";

class _Transport extends Mock implements SyncTransport {}

class _Adapter extends Mock implements HttpClientAdapter {}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(RequestOptions());
  });

  group("a new phone never replaces a backup it could not read", () {
    late AppDatabase db;
    late _Transport transport;
    late DriveSyncService service;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      transport = _Transport();
      service = DriveSyncService(db, transport: transport);
      when(() => transport.findFileId(any())).thenAnswer((_) async => "file");
    });
    tearDown(() => db.close());

    Future<void> expectKept(Object? backup) async {
      when(() => transport.downloadFile(any())).thenAnswer(
        (_) async => backup == null
            ? null
            : Uint8List.fromList(utf8.encode(jsonEncode(backup))),
      );
      await expectLater(
        service.triggerSync(ignoreThrottle: true),
        throwsStateError,
      );
      verifyNever(() => transport.uploadFile(any(), any()));
    }

    test("when the download fails", () => expectKept(null));

    test(
      "when a newer app made it",
      () => expectKept({"version": 3, "deviceId": "other", "tables": {}}),
    );

    test(
      "when it is damaged",
      () => expectKept({
        "version": 2,
        "deviceId": "other",
        "tables": {},
        "checksum": "wrong",
      }),
    );
  });

  test("undoing a restore brings back what was there before", () async {
    final phone = AppDatabase.forTesting(NativeDatabase.memory());
    final other = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(phone.close);
    addTearDown(other.close);
    await phone.favoriteDao.toggleCreator(1);
    await other.favoriteDao.toggleCreator(2);
    final backup = await DriveSyncService(
      other,
      transport: _Transport(),
    ).extractDelta(null);

    final transport = _Transport();
    when(() => transport.findFileId(any())).thenAnswer((_) async => "file");
    when(() => transport.downloadFile(any())).thenAnswer(
      (_) async => Uint8List.fromList(utf8.encode(jsonEncode(backup))),
    );
    final service = DriveSyncService(phone, transport: transport);
    Future<Set<int>> creators() async => {
      for (final c in await phone.favoriteDao.getAllCreators())
        c.metronCreatorId,
    };

    await service.restoreFromDrive();
    expect(await creators(), {1, 2});
    await service.rollback();
    expect(await creators(), {1});
  });

  test("a refusal from Drive says why, without trying again", () async {
    final adapter = _Adapter();
    when(() => adapter.fetch(any(), any(), any())).thenAnswer(
      (_) async => ResponseBody.fromString(
        '{"error": {"errors": [{"reason": "accessNotConfigured"}]}}',
        403,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      ),
    );
    final client = DriveRestClient(
      dio: Dio()..httpClientAdapter = adapter,
      accessTokenProvider: () async => "token",
    );

    await expectLater(
      client.findFileId("file"),
      throwsA(
        isA<DriveAccessException>().having(
          (e) => e.message,
          "message",
          "accessNotConfigured",
        ),
      ),
    );
    verify(() => adapter.fetch(any(), any(), any())).called(1);
  });
}
