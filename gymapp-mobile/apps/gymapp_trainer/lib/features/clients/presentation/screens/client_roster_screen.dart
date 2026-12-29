import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/error_text.dart';
import '../../../../core/widgets/pull_to_refresh_lists.dart';
import '../../../sessions/presentation/pt/client_tile.dart';
import '../../../sessions/presentation/pt/finished_packages.dart';
import '../../../sessions/presentation/pt/pt_coach_widgets.dart';

import '../providers/client_providers.dart';

class ClientRosterScreen extends ConsumerStatefulWidget {
  const ClientRosterScreen({super.key});

  @override
  ConsumerState<ClientRosterScreen> createState() => _ClientRosterScreenState();
}

class _ClientRosterScreenState extends ConsumerState<ClientRosterScreen> {
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _isArabic;
    final clientsAsync = ref.watch(clientRosterProvider);
    // pt.packages: remaining sessions and trial badge per client.
    final packagesByMember =
        ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))
            ? {
                for (final p
                    in ref.watch(activeClientsProvider).valueOrNull ??
                        const <SessionPackageModel>[])
                  p.memberId: p,
              }
            : const <String, SessionPackageModel>{};

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'العملاء' : 'Clients'),
      ),
      body: TabletBody(child: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppSearchField(
              controller: _searchController,
              hint: isArabic ? 'ابحث عن عميل...' : 'Search clients...',
              onChanged: (value) => setState(() => _searchQuery = value),
              onClear: () => setState(() {
                _searchQuery = '';
                _searchController.clear();
              }),
            ),
          ),

          // Client list
          Expanded(
            child: RefreshIndicator(
              // The clients and what is left on their packages, not the names alone.
              onRefresh: () => pullToRefreshCoachLists(ref, [clientRosterProvider.future]),
              child: clientsAsync.whenLastData(
                data: (clients) => _list(context, clients, packagesByMember),
                loading: () => ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: 6,
                  itemBuilder: (_, __) => const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: ShimmerCard(height: 80),
                  ),
                ),
                error: (e, _) => AppErrorWidget(
                  message: loadFailureText(e, isArabic: isArabic),
                  onRetry: () => ref.invalidate(clientRosterProvider),
                ),
              ),
            ),
          ),
        ],
      )),
    );
  }

  bool _isWanted(String name) => plainText(name).contains(plainText(_searchQuery));

  /// Clients with sessions left, then the ones whose package is used up: a search finds both.
  Widget _list(BuildContext context, List<ClientSummary> clients, Map<String, SessionPackageModel> packages) {
    final running = [
      for (final c in clients)
        if (_isWanted(_nameOf(c.user))) c,
    ];
    final finished = [
      if (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages)))
        for (final p in ref.watch(finishedClientsProvider))
          if (!clients.any((c) => c.user.id == p.memberId) && _isWanted(p.memberName ?? '')) p,
    ];
    if (running.isEmpty && finished.isEmpty) return _nobody(context);
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final c in running)
          _tile(memberId: c.user.id, name: _nameOf(c.user), photoUrl: c.user.photoUrl, package: packages[c.user.id]),
        if (finished.isNotEmpty) _finishedTitle(context),
        for (final p in finished) _tile(memberId: p.memberId, name: p.memberName ?? '', package: p),
      ],
    );
  }

  static String _nameOf(UserModel user) => '${user.firstName} ${user.lastName}'.trim();

  Widget _tile({required String memberId, required String name, String? photoUrl, SessionPackageModel? package}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: ClientTile(memberId: memberId, name: name, photoUrl: photoUrl, package: package),
      );

  Widget _finishedTitle(BuildContext context) => Padding(
        key: const ValueKey('finished-clients'),
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text(_isArabic ? 'باقات خلصت' : 'Finished packages', style: Theme.of(context).textTheme.titleSmall),
      );

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  Widget _nobody(BuildContext context) => EmptyState(
        icon: Icons.people_outline,
        title: _isArabic ? 'لا يوجد عملاء' : 'No clients found',
        subtitle: _searchQuery.isNotEmpty
            ? (_isArabic ? 'جرّب بحثًا مختلفًا' : 'Try a different search')
            : (_isArabic ? 'سيظهر عملاؤك هنا' : 'Your clients will appear here'),
      );
}
