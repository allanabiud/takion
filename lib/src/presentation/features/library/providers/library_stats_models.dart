import "package:takion/src/domain/entities.dart";

enum LibraryFilter {
  week("Week"),
  month("Month"),
  year("Year"),
  allTime("All time");

  const LibraryFilter(this.label);

  final String label;

  StatsPeriod periodAt(DateTime now) => switch (this) {
    week => StatsPeriod.week(now),
    month => StatsPeriod.month(now),
    year => StatsPeriod.year(now),
    allTime => const StatsPeriod.allTime(),
  };
}

class EntityStat {
  const EntityStat({required this.id, required this.name, required this.count});

  final int id;
  final String name;
  final int count;
}
