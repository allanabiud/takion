import "package:takion/src/core/logging/talker_setup.dart";

/// Removes what must not leave the device from logs: tokens, authorization
/// headers, passwords and email addresses.
class LogSanitizer {
  static final RegExp _bearerRegex = RegExp(
    r"Bearer\s+([A-Za-z0-9_\-\.]+)",
    caseSensitive: false,
  );
  static final RegExp _authHeaderRegex = RegExp(
    // Exclude double quotes so redaction inside JSON-encoded diagnostics
    // reports never consumes the closing quote and corrupts the envelope.
    "Authorization:\\s*([^,\\n\\r\"]+)",
    caseSensitive: false,
  );
  static final RegExp _passwordRegex = RegExp(
    r'"password"\s*:\s*"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _tokenParamRegex = RegExp(
    r"([?&]token=)([^&]+)",
    caseSensitive: false,
  );

  static final RegExp _emailRegex = RegExp(
    r"[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)+",
  );

  static String sanitize(String message) {
    var result = message;
    result = result.replaceAllMapped(_bearerRegex, (m) => "Bearer [REDACTED]");
    result = result.replaceAllMapped(
      _authHeaderRegex,
      (m) => "Authorization: [REDACTED]",
    );
    result = result.replaceAllMapped(
      _passwordRegex,
      (m) => '"password":"[REDACTED]"',
    );
    result = result.replaceAllMapped(
      _tokenParamRegex,
      (m) => "${m.group(1)}[REDACTED]",
    );
    return result.replaceAll(_emailRegex, "[EMAIL]");
  }
}

class AppLogger {
  static void info(String message, {Object? error, StackTrace? stackTrace}) {
    talker.info(LogSanitizer.sanitize(message), error, stackTrace);
  }

  static void warning(String message, {Object? error, StackTrace? stackTrace}) {
    talker.warning(LogSanitizer.sanitize(message), error, stackTrace);
  }

  static void error(String message, {Object? error, StackTrace? stackTrace}) {
    talker.error(LogSanitizer.sanitize(message), error, stackTrace);
  }

  static void debug(String message, {Object? error, StackTrace? stackTrace}) {
    talker.debug(LogSanitizer.sanitize(message), error, stackTrace);
  }

  static void verbose(String message, {Object? error, StackTrace? stackTrace}) {
    talker.verbose(LogSanitizer.sanitize(message), error, stackTrace);
  }
}
