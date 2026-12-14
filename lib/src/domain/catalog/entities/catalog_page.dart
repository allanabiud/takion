/// One page of a list on Metron.
class CatalogPage<T> {
  const CatalogPage({
    required this.count,
    required this.results,
    this.currentPage = 1,
    this.next,
    this.previous,
    this.realPageSize,
  });

  /// How many results there are on all pages together.
  final int count;
  final List<T> results;
  final int currentPage;

  /// The addresses of the pages around this one.
  final String? next;
  final String? previous;

  /// How many results a full page has, when known.
  final int? realPageSize;

  int? get nextPage => _pageOf(next, ifMissing: null);

  /// The address of the first page has no page number.
  int? get previousPage => _pageOf(previous, ifMissing: 1);
  bool get hasNext => nextPage != null;
  bool get hasPrevious => previousPage != null;

  static int? _pageOf(String? url, {required int? ifMissing}) {
    if (url == null || url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    return int.tryParse(uri.queryParameters["page"] ?? "") ?? ifMissing;
  }
}
