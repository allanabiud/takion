/// The publishers that a week's comics are grouped under, busiest first.
///
/// Metron's lists of issues do not say who published them, but can be
/// filtered by publisher. Its name filter matches anywhere in the name, so
/// [query] is a part that names one publisher and no other.
const mainPublishers = [
  (name: "Marvel", query: "Marvel"),
  (name: "DC", query: "DC Comics"),
  (name: "Image", query: "Image"),
  (name: "BOOM! Studios", query: "BOOM"),
  (name: "Dynamite", query: "Dynamite"),
  (name: "IDW", query: "IDW"),
  (name: "Dark Horse", query: "Dark Horse"),
];

/// The group of a publisher whose full name is known, such as "DC Comics".
String publisherGroupName(String name) {
  final lower = name.toLowerCase();
  for (final publisher in mainPublishers) {
    if (lower.contains(publisher.query.toLowerCase())) return publisher.name;
  }
  return name.trim();
}

/// The group of comics whose publisher is not known, always last.
const otherPublishers = "Other publishers";

/// The group of series whose publisher could not be looked up, such as
/// without a connection.
const unknownPublishers = "Publisher not known";

/// The publisher group of each series that was found. [isComplete] when every
/// list that could name the others was read, so that those left are of
/// [otherPublishers].
typedef SeriesPublishers = ({Map<int, String> publishers, bool isComplete});

/// [items] split by the publisher of their series, the largest group first
/// and those not found, named [rest], last. Each group keeps the order of
/// [items].
List<({String name, List<T> items})> groupByPublisher<T>(
  List<T> items, {
  required int? Function(T item) seriesOf,
  required Map<int, String> publishers,
  String rest = otherPublishers,
}) {
  final groups = <String, List<T>>{};
  for (final item in items) {
    final name = publishers[seriesOf(item)] ?? rest;
    groups.putIfAbsent(name, () => []).add(item);
  }
  final named =
      [
        for (final MapEntry(:key, :value) in groups.entries)
          if (key != rest) (name: key, items: value),
      ]..sort((a, b) {
        final bySize = b.items.length.compareTo(a.items.length);
        return bySize != 0 ? bySize : a.name.compareTo(b.name);
      });
  return [
    ...named,
    if (groups[rest] case final items?) (name: rest, items: items),
  ];
}
