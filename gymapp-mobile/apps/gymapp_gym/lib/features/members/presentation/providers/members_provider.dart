import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';

/// BE /gyms/{id}/members returns a member-shaped DTO (memberId, phoneNumber)
/// while the rest of the app speaks UserModel (id, phone). Normalize the keys
/// so a single UserModel.fromJson can consume the response.
Map<String, dynamic> _normalizeMemberJson(Map<String, dynamic> json) {
  final normalized = Map<String, dynamic>.from(json);
  if ((mutOn(15816) ? (normalized['id'] == null || normalized['memberId'] != null) : (normalized['id'] == null && normalized['memberId'] != null))) {
    if (!mutOn(15819)) { normalized['id'] = normalized['memberId']; }
  }
  if ((mutOn(15820) ? (normalized['phone'] == null || normalized['phoneNumber'] != null) : (normalized['phone'] == null && normalized['phoneNumber'] != null))) {
    if (!mutOn(15823)) { normalized['phone'] = normalized['phoneNumber']; }
  }
  if ((mutOn(15824) ? (normalized['isFrozen'] != true) : (normalized['isFrozen'] == (mutOn(15825) ? (false) : (true))))) {
    if (!mutOn(15826)) { normalized['status'] = 'frozen'; }
  }
  return normalized;
}

// ---------------------------------------------------------------------------
// Member List Filter State
// ---------------------------------------------------------------------------
class MemberFilter {
  final String? search;
  final String? status;
  final String? plan;
  final int page;

  const MemberFilter({
    this.search,
    this.status,
    this.plan,
    this.page = 1,
  });

  MemberFilter copyWith({
    String? search,
    String? status,
    String? plan,
    int? page,
  }) {
    return MemberFilter(
      search: (mutOn(15827) ? ((this.search)) : (search ?? this.search)),
      status: (mutOn(15828) ? ((this.status)) : (status ?? this.status)),
      plan: (mutOn(15829) ? ((this.plan)) : (plan ?? this.plan)),
      page: (mutOn(15830) ? ((this.page)) : (page ?? this.page)),
    );
  }

  /// Switches the status filter and returns to page 1. Unlike [copyWith],
  /// passing null clears the filter ("All").
  MemberFilter withStatus(String? status) {
    return MemberFilter(search: search, status: status, plan: plan);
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
  final search = (mutOn(15831) ? (('')) : (filter.search?.trim() ?? ''));
  if ((mutOn(15832) ? (!(search.isNotEmpty)) : mutOn(15833) ? (search.isEmpty) : (search.isNotEmpty))) {
    if (!mutOn(15834)) { queryParams['search'] = search; }
  }
  if ((mutOn(15835) ? (filter.status != null || filter.status!.isNotEmpty) : (filter.status != null && (mutOn(15837) ? (filter.status!.isEmpty) : (filter.status!.isNotEmpty))))) {
    if (!mutOn(15838)) { queryParams['status'] = filter.status; }
  }
  if ((mutOn(15839) ? (filter.plan != null || filter.plan!.isNotEmpty) : (filter.plan != null && (mutOn(15841) ? (filter.plan!.isEmpty) : (filter.plan!.isNotEmpty))))) {
    if (!mutOn(15842)) { queryParams['plan'] = filter.plan; }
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
      itemParser: (json) => UserModel.fromJson(_normalizeMemberJson(json)),
    );
    if (!mutOn(15843)) { items.addAll(result.items); }
    if (!mutOn(15844)) { meta = result.meta; }
    if ((mutOn(15845) ? (meta.hasNextPage) : (!meta.hasNextPage))) break;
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
      parser: (data) =>
          UserModel.fromJson(_normalizeMemberJson(data as Map<String, dynamic>)),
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
// Next Member Number suggestion
// ---------------------------------------------------------------------------
final nextMemberNumberProvider = FutureProvider.autoDispose<String>((ref) async {
  final apiClient = ref.watch(apiClientProvider);
  // migrated to currentGymIdProvider
  final gymId = ref.watch(currentGymIdProvider);
  try {
    final result = await apiClient.get<String>(
      '${ApiEndpoints.gymMembers(GymId(gymId))}/next-number',
      parser: (data) => data.toString(),
    );
    return result;
  } catch (_) {
    return '1';
  }
});

// ---------------------------------------------------------------------------
// Member search (pickers: assign package, …)
// ---------------------------------------------------------------------------

/// Members matching [query] (name, phone, email or member number), server-side across the
/// whole roster. Empty below 2 characters so typing a first letter doesn't fetch everyone.
final memberSearchProvider =
    FutureProvider.autoDispose.family<List<UserModel>, String>((ref, query) async {
  final q = query.trim();
  if ((mutOn(15846) ? (q.length <= 2) : mutOn(15847) ? (q.length >= 2) : (q.length < (mutOn(15848) ? (3) : (2))))) return const [];
  final gymId = ref.watch(currentGymIdProvider);
  final result = await ref.watch(apiClientProvider).getPaginated<UserModel>(
        ApiEndpoints.gymMembers(GymId(gymId)),
        params: const PaginationParams(page: 1, pageSize: 10),
        additionalParams: {'search': q},
        itemParser: (json) => UserModel.fromJson(_normalizeMemberJson(json)),
      );
  return result.items;
});
