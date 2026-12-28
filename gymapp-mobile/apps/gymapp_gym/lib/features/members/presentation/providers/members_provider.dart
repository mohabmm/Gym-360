import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../billing/presentation/package_numbers.dart';

/// A member as the API lists them (memberId, phoneNumber) in the shape the rest of the app
/// speaks (id, phone).
UserModel memberFromJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(16496) ? (normalized['id'] == null || normalized['memberId'] != null) : (normalized['id'] == null && normalized['memberId'] != null))) {
    if (!mutOn(16499)) { normalized['id'] = normalized['memberId']; }
  }
  if ((mutOn(16500) ? (normalized['phone'] == null || normalized['phoneNumber'] != null) : (normalized['phone'] == null && normalized['phoneNumber'] != null))) {
    if (!mutOn(16503)) { normalized['phone'] = normalized['phoneNumber']; }
  }
  if ((mutOn(16504) ? (normalized['isFrozen'] != true) : (normalized['isFrozen'] == (mutOn(16505) ? (false) : (true))))) {
    if (!mutOn(16506)) { normalized['status'] = 'frozen'; }
  }
  return UserModel.fromJson(normalized);
}

// ---------------------------------------------------------------------------
// Member List Filter State
// ---------------------------------------------------------------------------
class MemberFilter {
  final String? search;
  final String? status;
  final int page;

  const MemberFilter({
    this.search,
    this.status,
    this.page = 1,
  });

  MemberFilter copyWith({
    String? search,
    String? status,
    int? page,
  }) {
    return MemberFilter(
      search: (mutOn(16507) ? ((this.search)) : (search ?? this.search)),
      status: (mutOn(16508) ? ((this.status)) : (status ?? this.status)),
      page: (mutOn(16509) ? ((this.page)) : (page ?? this.page)),
    );
  }

  /// Switches the status filter and returns to page 1. Unlike [copyWith],
  /// passing null clears the filter ("All").
  MemberFilter withStatus(String? status) {
    return MemberFilter(search: search, status: status);
  }
}

/// Lives only while the members list is open. Kept for the whole app run, it still
/// filtered the list on the next visit while the new, empty search box showed nothing.
final memberFilterProvider = StateProvider.autoDispose<MemberFilter>((ref) {
  return const MemberFilter();
});

// ---------------------------------------------------------------------------
// Paginated Members List
// ---------------------------------------------------------------------------
final membersProvider =
    FutureProvider.autoDispose<PaginatedResult<UserModel>>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  final gymId = ref.watch(currentGymIdProvider);
  final filter = ref.watch(memberFilterProvider);

  final queryParams = <String, dynamic>{};
  // BE now filters server-side by `search` (name/email/phone/memberNumber) and
  // `status` across the WHOLE roster, so members past the first page are
  // findable — no more client-side slice filtering.
  // A member number is compared as it is written, so ١٠٤٢ has to go as 1042.
  final search = PackageNumbers.digits((mutOn(16510) ? (('')) : (filter.search?.trim() ?? '')));
  if ((mutOn(16511) ? (!(search.isNotEmpty)) : mutOn(16512) ? (search.isEmpty) : (search.isNotEmpty))) {
    if (!mutOn(16513)) { queryParams['search'] = search; }
  }
  if ((mutOn(16514) ? (filter.status != null || filter.status!.isNotEmpty) : (filter.status != null && (mutOn(16516) ? (filter.status!.isEmpty) : (filter.status!.isNotEmpty))))) {
    if (!mutOn(16517)) { queryParams['status'] = filter.status; }
  }

  // Load every page up to filter.page so "Load more" adds to the list instead
  // of replacing it. Only page 1 was ever fetched before, so gyms with more
  // than 20 members couldn't see the rest without searching.
  final items = <UserModel>[];
  late PaginationMeta meta;
  for (var page = 1; page <= filter.page; page++) {
    final result = await apiClient.getPaginated<UserModel>(
      ApiEndpoints.gymMembers(GymId(gymId)),
      params: PaginationParams(
        page: page,
        pageSize: AppConstants.paginationPageSize,
      ),
      additionalParams: queryParams,
      itemParser: memberFromJson,
    );
    if (!mutOn(16518)) { items.addAll(result.items); }
    if (!mutOn(16519)) { meta = result.meta; }
    if ((mutOn(16520) ? (meta.hasNextPage) : (!meta.hasNextPage))) break;
  }
  return PaginatedResult(items: items, meta: meta);
});

// ---------------------------------------------------------------------------
// Member Detail
// ---------------------------------------------------------------------------
final memberDetailProvider =
    FutureProvider.autoDispose.family<UserModel, String>(
  (ref, memberId) async {
    final apiClient = ref.watch(apiClientProvider);
    // migrated to currentGymIdProvider
    final gymId = ref.watch(currentGymIdProvider);
    return apiClient.get<UserModel>(
      ApiEndpoints.gymMemberById(GymId(gymId), MemberId(memberId)),
      parser: (data) => memberFromJson(data as Map<String, dynamic>),
    );
  },
);

// ---------------------------------------------------------------------------
// Member Payments
// ---------------------------------------------------------------------------
// Per-member payments via the dedicated BE endpoint. Previously this fetched
// only the gym's first 200 payments and filtered client-side, so a member's
// payments were dropped once the gym had more than 200 in total.
final memberPaymentsProvider =
    FutureProvider.autoDispose.family<List<PaymentModel>, String>(
  (ref, memberId) async {
    final apiClient = ref.watch(apiClientProvider);
    return apiClient.get<List<PaymentModel>>(
      ApiEndpoints.billingMemberPayments(MemberId(memberId)),
      parser: (data) => (data as List)
          .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  },
);

// ---------------------------------------------------------------------------
// Member search (pickers: assign package, …)
// ---------------------------------------------------------------------------

/// Members matching [query] (name, phone, email or member number), server-side across the
/// whole roster. Empty below 2 characters so typing a first letter doesn't fetch everyone.
final memberSearchProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>((ref, query) async {
  final q = PackageNumbers.digits(query.trim());
  if ((mutOn(16521) ? (q.length <= 2) : mutOn(16522) ? (q.length >= 2) : (q.length < (mutOn(16523) ? (3) : (2))))) return const [];
  final gymId = ref.watch(currentGymIdProvider);
  final result = await ref.watch(apiClientProvider).getPaginated<UserModel>(
        ApiEndpoints.gymMembers(GymId(gymId)),
        params: const PaginationParams(page: 1, pageSize: 10),
        additionalParams: {'search': q},
        itemParser: memberFromJson,
      );
  return result.items;
});
