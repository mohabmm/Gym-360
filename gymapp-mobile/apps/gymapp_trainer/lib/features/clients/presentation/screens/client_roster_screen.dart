import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/coach_lists.dart';
import '../../../../core/error_text.dart';
import '../../../../core/widgets/pull_to_refresh_lists.dart';
import '../../../sessions/presentation/pt/client_tile.dart';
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
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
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
                data: (clients) {
                  final filtered = _searchQuery.isEmpty
                      ? clients
                      : clients.where((c) {
                          final name = '${c.user.firstName} ${c.user.lastName}'
                              .toLowerCase();
                          return name.contains(_searchQuery.toLowerCase());
                        }).toList();

                  if (filtered.isEmpty) {
                    return EmptyState(
                      icon: Icons.people_outline,
                      title: isArabic ? 'لا يوجد عملاء' : 'No clients found',
                      subtitle: _searchQuery.isNotEmpty
                          ? (isArabic
                              ? 'جرّب بحثًا مختلفًا'
                              : 'Try a different search')
                          : (isArabic
                              ? 'سيظهر عملاؤك هنا'
                              : 'Your clients will appear here'),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final client = filtered[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ClientTile(
                          memberId: client.user.id,
                          name: '${client.user.firstName} ${client.user.lastName}'.trim(),
                          photoUrl: client.user.photoUrl,
                          package: packagesByMember[client.user.id],
                          goalTags: client.goalTags,
                        ),
                      );
                    },
                  );
                },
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
}
