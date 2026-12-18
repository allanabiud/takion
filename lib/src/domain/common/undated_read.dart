/// Metron has no reads without a date. Those the user does not remember are
/// sent with the comic's release date at a time of day that nothing else
/// uses, so they are still known as undated when they come back.
DateTime undatedReadTime(DateTime? release) {
  final day = release ?? DateTime.utc(1970);
  return DateTime.utc(day.year, day.month, day.day, 12, 34, 56);
}

bool isUndatedRead(DateTime readAt) {
  final utc = readAt.toUtc();
  return utc.hour == 12 &&
      utc.minute == 34 &&
      utc.second == 56 &&
      utc.millisecond == 0 &&
      utc.microsecond == 0;
}
