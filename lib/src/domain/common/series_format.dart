/// The short word for a series type on Metron that belongs in the title, such
/// as "TPB" for "Trade Paperback". Null for single issues.
String? seriesFormat(String? type) {
  final lower = type?.trim().toLowerCase() ?? "";
  if (lower.isEmpty) return null;
  for (final format in _formats) {
    if (format.pattern.hasMatch(lower)) return format.label;
  }
  return null;
}

/// [name] with the format of its [type], so that the collected edition of a
/// series is not mistaken for the series. "Absolute Batman (2024)" becomes
/// "Absolute Batman TPB (2024)". A name that has the format stays as it is.
String titleWithFormat(String name, String? type) {
  final label = seriesFormat(type);
  if (label == null) return name;
  final trimmed = name.trim();
  if (trimmed.isEmpty) return name;
  final format = _formats.firstWhere((format) => format.label == label);
  if (format.pattern.hasMatch(trimmed)) return name;
  final year = _yearAtEnd.firstMatch(trimmed);
  return year == null
      ? "$trimmed $label"
      : "${trimmed.substring(0, year.start)} $label${year[0]}";
}

/// The format in what Metron calls an issue in lists, such as
/// "Absolute Batman TPB (2024) #1", which has the plain [seriesName] beside it.
String? formatInIssueName(String? issueName, String seriesName) {
  final name = seriesName.trim();
  if (issueName == null || name.isEmpty || !issueName.startsWith(name)) {
    return null;
  }
  return _issueFormat.firstMatch(issueName.substring(name.length))?.group(1) ??
      (_digitalIssue.hasMatch(issueName.substring(name.length))
          ? "Digital"
          : null);
}

/// The name of a series without the year Metron adds to it in lists.
String withoutYear(String name, int? year) => year == null
    ? name
    : name.replaceFirst(RegExp(" \\($year\\)(?=\$| Digital\$)"), "").trim();

/// "Saga (2012)" as its name and year.
({String name, int? year}) splitYear(String title) {
  final match = _yearAtEnd.firstMatch(title.trim());
  if (match == null) return (name: title.trim(), year: null);
  return (
    name: title.trim().substring(0, match.start),
    year: int.parse(match[1]!),
  );
}

/// [name] as Metron stores it, which is what its search looks through.
String withoutFormat(String name) {
  final plain = name.trim().replaceFirst(_formatAtEnd, "");
  return plain.isEmpty ? name : plain;
}

final _yearAtEnd = RegExp(r"\s*\((\d{4})\)$");
final _issueFormat = RegExp(r"^ (TPB|HC|GN) \(");
final _digitalIssue = RegExp(r"^ \(\d{4}\) Digital\b");
final _formatAtEnd = RegExp(
  r"\s+(TPB|HC|GN|Digital)(?=\s*(\(\d{4}\))?$)",
  caseSensitive: false,
);

final List<({String label, RegExp pattern})> _formats = [
  for (final (label, words) in [
    ("TPB", r"tpbs?|trade paperbacks?"),
    ("HC", r"hc|hard ?covers?"),
    ("GN", r"gn|ogn|graphic novels?"),
    ("Omnibus", "omnibus"),
    ("Digital", r"digital( chapters?)?"),
  ])
    (label: label, pattern: RegExp("\\b($words)\\b", caseSensitive: false)),
];
