import "dart:io";

import "package:dio/dio.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/errors/app_failure.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/network/entry_lookup_guard.dart";
import "package:takion/src/presentation/shared/alerts/takion_flash.dart";

class TakionAlerts {
  const TakionAlerts._();

  static void info(BuildContext context, String message) {
    TakionFlash.info(context, message);
  }

  static void success(BuildContext context, String message) {
    TakionFlash.success(context, message);
  }

  static void error(BuildContext context, String message) {
    TakionFlash.error(context, message);
  }

  static void celebration(BuildContext context, String message) {
    TakionFlash.show(
      context: context,
      message: message,
      icon: Icons.emoji_events_rounded,
      color: Theme.of(context).colorScheme.tertiary,
    );
  }

  static void successWithUndo(
    BuildContext context,
    String message, {
    required String actionLabel,
    required VoidCallback onUndo,
    IconData? icon,
  }) {
    TakionFlash.show(
      context: context,
      message: message,
      icon: icon ?? Icons.check_circle,
      color: Theme.of(context).colorScheme.primary,
      actionLabel: actionLabel,
      onAction: onUndo,
    );
  }

  static void infoWithUndo(
    BuildContext context,
    String message, {
    required String actionLabel,
    required VoidCallback onUndo,
    IconData? icon,
  }) {
    TakionFlash.show(
      context: context,
      message: message,
      icon: icon ?? Icons.info_outline,
      color: Theme.of(context).colorScheme.primary,
      actionLabel: actionLabel,
      onAction: onUndo,
    );
  }

  static void comingSoon(
    BuildContext context,
    String feature, {
    String? scope,
  }) {
    final scopeText = scope == null || scope.trim().isEmpty
        ? ""
        : " ${scope.trim()}";
    info(context, "$feature$scopeText coming soon");
  }

  static void noShareUrl(BuildContext context, String resource) {
    info(context, "No share URL for this $resource");
  }

  static void noBrowserUrl(BuildContext context, String resource) {
    info(context, "No browser URL for this $resource");
  }

  static void couldNotOpenInBrowser(BuildContext context, String resource) {
    error(context, "Could not open this $resource");
  }

  static void signupLaunchFailed(BuildContext context) {
    error(context, "Could not open signup page");
  }

  static void authLoginSuccess(BuildContext context) {
    success(context, "Logged in");
  }

  static void authLogoutSuccess(BuildContext context) {
    info(context, "Logged out");
  }

  static void authMissingCredentials(BuildContext context) {
    info(context, "Enter email and password");
  }

  /// What to tell the user about [error]: that there is no connection, a
  /// message that was written for them, or else [fallback].
  static String cleanError(
    Object? error, {
    String fallback = "Something went wrong",
  }) {
    if (error is DioException ||
        error is SocketException ||
        error is EntryLookupLimitException) {
      return switch (ErrorMapper.fromException(error!)) {
        NetworkFailure() => "No connection. Check your internet and try again",
        RateLimitFailure(:final userMessage) => userMessage,
        ServerFailure() => "Metron is not responding. Try again later",
        _ => fallback,
      };
    }
    if (error is AppFailure) return error.userMessage;

    final message = switch (error) {
      null => "",
      StateError(:final message) => message,
      FormatException(:final message) => message,
      _ => error.toString().replaceFirst("Exception: ", ""),
    }.trim();
    final isTechnical =
        (error is Error && error is! StateError) ||
        RegExp(
          r"^\w*(Error|Exception)\b|file:|package:|dart:|\bnull\b|SQL"
          "|[Oo]utbox|upsert|cache",
        ).hasMatch(message);
    return message.isEmpty || message.length > 120 || isTechnical
        ? fallback
        : message;
  }

  static void safeError(
    BuildContext context,
    Object? error, {
    String? userMessage,
  }) {
    TakionAlerts.error(
      context,
      cleanError(error, fallback: userMessage ?? "Something went wrong"),
    );
  }

  static void authError(BuildContext context, Object error) {
    final raw = error.toString().trim();
    final cleaned = raw
        .replaceFirst("Exception: ", "")
        .replaceFirst("AuthFlowException: ", "")
        .trim();

    TakionAlerts.error(
      context,
      cleaned.isEmpty ? "Authentication failed" : cleaned,
    );
  }

  static void libraryAddedToCollection(BuildContext context) {
    success(context, "Added to collection");
  }

  static void libraryMarkedAsRead(BuildContext context) {
    success(context, "Marked as read");
  }

  static void libraryUpdated(BuildContext context) {
    success(context, "Library updated");
  }

  static void noLinkedSeriesForIssue(BuildContext context) {
    info(context, "No linked series");
  }

  static void copiedToClipboard(BuildContext context, [String? label]) {
    info(
      context,
      label != null && label.trim().isNotEmpty
          ? "$label copied to clipboard"
          : "Copied to clipboard",
    );
  }
}
