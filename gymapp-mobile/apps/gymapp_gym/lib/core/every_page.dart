import 'package:gymapp_core/gymapp_core.dart';

/// Lists the desk needs whole although the server sends them in pages.
extension EveryPage on ApiClient {
  /// Every row of the list at [path], in the server's order, a hundred at a time. A row the
  /// app cannot read fails the list: leaving it out quietly would read as "not there".
  Future<List<T>> everyPage<T>(
    String path, {
    required T Function(Map<String, dynamic> json) row,
    Map<String, dynamic>? filters,
  }) async {
    final rows = <T>[];
    for (var page = 1;; page++) {
      final answer = await get<({List<T> rows, int pages})>(
        path,
        queryParameters: {'page': page, 'pageSize': 100, ...?filters},
        parser: (data) => (
          rows: [for (final item in _items(data)) row(item as Map<String, dynamic>)],
          pages: data is Map ? (data['totalPages'] as num?)?.toInt() ?? 1 : 1,
        ),
      );
      rows.addAll(answer.rows);
      if (page >= answer.pages) return rows;
    }
  }
}

/// A page is `{items, totalPages, …}`; an older server sends the bare list.
List<dynamic> _items(Object? data) => switch (data) {
      final List<dynamic> all => all,
      {'items': final List<dynamic> items} => items,
      _ => const [],
    };
