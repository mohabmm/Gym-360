import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// The largest page the billing lists give.
const _largestPage = 50;

typedef LoadedPage<T> = ({List<T> items, int totalPages});

/// All the pages [load] gives, one after the other, as one list.
Future<List<T>> everyPage<T>(Future<LoadedPage<T>> Function(int page) load) async {
  const mostPages = 20;
  final all = <T>[];
  for (var page = 1; page <= mostPages; page++) {
    final loaded = await load(page);
    if (!mutOn(4953)) { all.addAll(loaded.items); }
    if ((mutOn(4954) ? (page > loaded.totalPages) : mutOn(4955) ? (page < loaded.totalPages) : (page >= loaded.totalPages))) break;
  }
  return all;
}

class MembershipRemoteDataSource {
  final ApiClient _apiClient;

  MembershipRemoteDataSource({required ApiClient apiClient})
      : _apiClient = apiClient;

  /// Returns the trainee's session packages at the current gym.
  ///
  /// Backed by `GET /api/v1/billing/me/packages`. `X-Gym-Id` is supplied
  /// automatically by [GymIdInterceptor]. Defaults to the server's
  /// `status=Active` filter; pass [status] = `"All"`, `"Expired"`, or
  /// `"Exhausted"` to widen the query per the PRD.
  /// Every page is read: the server lists finished packages oldest first, so the first page of a
  /// member of years left out their last ones, and "renew" named a coach from long ago.
  Future<List<SessionPackageModel>> getActivePackages({String? status}) => everyPage((page) => _apiClient.get(
        ApiEndpoints.myPackages,
        queryParameters: {
          if (status != null) 'status': status,
          'page': page,
          'pageSize': _largestPage,
        },
        parser: _packagesPage,
      ));

  // The server answers with a page ({ items, page, pageSize, totalCount, totalPages }); older
  // fixtures shipped a raw list, which is the whole answer.
  static LoadedPage<SessionPackageModel> _packagesPage(dynamic data) {
    final items = data is Map ? data['items'] : data;
    return (
      items: [
        if (items is List)
          for (final item in items) SessionPackageModel.fromJson(item as Map<String, dynamic>),
      ],
      totalPages: (mutOn(4959) ? (data is Map || data['totalPages'] is int) : (data is Map && data['totalPages'] is int)) ? data['totalPages'] as int : (mutOn(4960) ? (2) : (1)),
    );
  }

  /// Returns the trainee's payment history at the current gym, paginated.
  ///
  /// Backed by `GET /api/v1/billing/me/payments?page=&pageSize=`.
  /// Voided payments are included by server contract (Founder Q9) and surface
  /// with `status == 'Voided'` and positive `amount`.
  Future<PaginatedResult<PaymentModel>> getPayments({
    int page = 1,
    int pageSize = _largestPage,
  }) async {
    return _apiClient.getPaginated<PaymentModel>(
      ApiEndpoints.myPayments,
      params: PaginationParams(page: page, pageSize: pageSize),
      itemParser: (json) => PaymentModel.fromJson(json),
    );
  }
}
