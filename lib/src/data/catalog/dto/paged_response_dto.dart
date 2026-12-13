/// One page of a list, as Metron sends it.
class PagedResponseDto<T> {
  const PagedResponseDto({
    required this.count,
    required this.results,
    this.next,
    this.previous,
  });

  factory PagedResponseDto.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) parse,
  ) {
    final rows = json["results"];
    final results = [
      if (rows is List)
        for (final row in rows)
          if (row is Map) parse(Map<String, dynamic>.from(row)),
    ];
    return PagedResponseDto(
      count: (json["count"] as num?)?.toInt() ?? results.length,
      next: json["next"]?.toString(),
      previous: json["previous"]?.toString(),
      results: results,
    );
  }

  static const empty = PagedResponseDto<Never>(count: 0, results: []);

  final int count;
  final String? next;
  final String? previous;
  final List<T> results;
}
