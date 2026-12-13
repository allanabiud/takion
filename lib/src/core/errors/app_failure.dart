/// Why something could not be loaded, in words for the user.
sealed class AppFailure {
  const AppFailure();

  String get title;
  String get userMessage;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure();

  @override
  String get title => "No connection";

  @override
  String get userMessage => "Check your internet connection and try again.";
}

class AuthFailure extends AppFailure {
  const AuthFailure();

  @override
  String get title => "Not connected to Metron";

  @override
  String get userMessage => "Connect your Metron account in settings.";
}

/// Metron, or the app on its behalf, wants fewer requests.
class RateLimitFailure extends AppFailure {
  const RateLimitFailure({this.retryIn});

  final Duration? retryIn;

  @override
  String get title => "Too many requests";

  @override
  String get userMessage {
    final minutes = ((retryIn?.inSeconds ?? 0) / 60).ceil();
    return "Metron limits how much can be opened in a short time. "
        "Try again in ${minutes <= 1 ? "a minute" : "$minutes minutes"}.";
  }
}

class NotFoundFailure extends AppFailure {
  const NotFoundFailure();

  @override
  String get title => "Not found";

  @override
  String get userMessage => "Metron does not have this any more.";
}

class ServerFailure extends AppFailure {
  const ServerFailure();

  @override
  String get title => "Metron is not responding";

  @override
  String get userMessage => "Try again later.";
}

class UnknownFailure extends AppFailure {
  const UnknownFailure();

  @override
  String get title => "Something went wrong";

  @override
  String get userMessage => "This could not be loaded.";
}
