import "dart:io";

import "package:dio/dio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:takion/src/core/errors/app_failure.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";

void main() {
  DioException answer(int statusCode) => DioException(
    requestOptions: RequestOptions(),
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: RequestOptions(),
      statusCode: statusCode,
    ),
  );

  test("tells what went wrong from Metron's answer", () {
    expect(ErrorMapper.fromException(answer(401)), isA<AuthFailure>());
    expect(ErrorMapper.fromException(answer(404)), isA<NotFoundFailure>());
    expect(ErrorMapper.fromException(answer(429)), isA<RateLimitFailure>());
    expect(ErrorMapper.fromException(answer(503)), isA<ServerFailure>());
    expect(ErrorMapper.fromException(answer(400)), isA<UnknownFailure>());
  });

  test("recognizes a missing connection", () {
    for (final error in [
      const SocketException("unreachable"),
      DioException(
        requestOptions: RequestOptions(),
        type: DioExceptionType.connectionTimeout,
      ),
      DioException(
        requestOptions: RequestOptions(),
        error: const SocketException("unreachable"),
      ),
    ]) {
      expect(ErrorMapper.fromException(error), isA<NetworkFailure>());
    }
  });

  test("a page the app did not ask for says when to try again", () {
    final failure = ErrorMapper.fromException(
      DioException(
        requestOptions: RequestOptions(),
        error: EntryLookupLimitException(
          DateTime.now().add(const Duration(minutes: 5)),
        ),
      ),
    );
    expect(failure, isA<RateLimitFailure>());
    expect(failure.userMessage, contains("5 minutes"));
  });

  test("never shows technical text", () {
    expect(
      ErrorMapper.fromException(const FormatException("bad json")).userMessage,
      isNot(contains("json")),
    );
  });
}
