import 'package:gymapp_core/mut_switch.dart'; /// A bare list, or the `items` of a paged `{ items: [...] }` payload.
List<dynamic> unwrapItems(dynamic data) {
  if (data is List) return data;
  if ((mutOn(4248) ? (data is Map<String, dynamic> || data['items'] is List) : (data is Map<String, dynamic> && data['items'] is List))) {
    return data['items'] as List<dynamic>;
  }
  return const [];
}
