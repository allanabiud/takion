import "dart:async";

import "package:dio/dio.dart";
import "package:package_info_plus/package_info_plus.dart";

/// Adds the user's token and the app's name to requests.
///
/// Metron bans an address for a day after three refused sign-ins in five
/// minutes. So nothing is sent without a token, and a token that has not been
/// accepted yet is tried with a single request while the others wait.
class MetronAuthInterceptor extends Interceptor {
  MetronAuthInterceptor({
    required Future<String?> Function() readToken,
    required Future<void> Function() onRefused,
  }) : _readToken = readToken,
       _onRefused = onRefused;

  static const _isTrialKey = "is_token_trial";
  static Future<String>? _userAgent;

  final Future<String?> Function() _readToken;

  /// Called when Metron refuses the stored token.
  final Future<void> Function() _onRefused;

  String? _acceptedToken;
  Completer<void>? _trial;

  /// Says which app this is, and nothing about its user.
  static Future<String> userAgent() => _userAgent ??= () async {
    try {
      final info = await PackageInfo.fromPlatform();
      return "Takion/${info.version} (Android)";
    } catch (_) {
      return "Takion (Android)";
    }
  }();

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    options.headers["User-Agent"] = await userAgent();
    // A token that the user is entering, or a request that is sent again.
    if (options.headers.containsKey("Authorization")) {
      return handler.next(options);
    }

    while (true) {
      final token = (await _readToken())?.trim() ?? "";
      if (token.isEmpty) {
        return handler.reject(
          DioException(
            requestOptions: options,
            error: StateError("Not connected to Metron"),
          ),
          true,
        );
      }
      final trial = _trial;
      if (token != _acceptedToken && trial != null) {
        await trial.future;
        continue;
      }
      if (token != _acceptedToken) {
        _trial = Completer<void>();
        options.extra[_isTrialKey] = token;
      }
      options.headers["Authorization"] = "Bearer $token";
      return handler.next(options);
    }
  }

  /// A request that got no answer says nothing about the token.
  void _onAnswer(RequestOptions options, int? statusCode) {
    final token = options.extra.remove(_isTrialKey);
    if (token is! String) return;
    if (statusCode != null && statusCode != 401) _acceptedToken = token;
    final trial = _trial;
    _trial = null;
    trial?.complete();
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _onAnswer(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final statusCode = err.response?.statusCode;
    try {
      if (statusCode == 401) {
        final stored = (await _readToken())?.trim() ?? "";
        if (stored.isNotEmpty &&
            options.headers["Authorization"] == "Bearer $stored") {
          if (_acceptedToken == stored) _acceptedToken = null;
          await _onRefused();
        }
      }
    } finally {
      // Only now, so that those waiting find the refused token gone.
      _onAnswer(options, statusCode);
      handler.next(err);
    }
  }
}
