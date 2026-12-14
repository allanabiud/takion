import "dart:io";

import "package:clock/clock.dart";
import "package:dio/dio.dart";
import "package:takion/src/core/errors/app_failure.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";

abstract final class ErrorMapper {
  static AppFailure fromException(Object error) {
    if (error is AppFailure) return error;
    if (EntryLookupLimitException.of(error) case final limit?) {
      return RateLimitFailure(retryIn: limit.retryAt.difference(clock.now()));
    }
    return switch (error) {
      SocketException() || HttpException() => const NetworkFailure(),
      DioException() => _fromDioException(error),
      _ => const UnknownFailure(),
    };
  }

  static AppFailure _fromDioException(DioException error) =>
      switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.transformTimeout ||
        DioExceptionType.connectionError ||
        DioExceptionType.badCertificate => const NetworkFailure(),
        DioExceptionType.badResponse => switch (error.response?.statusCode) {
          401 || 403 => const AuthFailure(),
          404 => const NotFoundFailure(),
          429 => const RateLimitFailure(),
          null || >= 500 => const ServerFailure(),
          _ => const UnknownFailure(),
        },
        DioExceptionType.cancel => const UnknownFailure(),
        DioExceptionType.unknown => switch (error.error) {
          SocketException() || HttpException() => const NetworkFailure(),
          _ => const UnknownFailure(),
        },
      };
}
