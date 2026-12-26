import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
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
    if (!mutOn(8394)) { _searchController.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = (mutOn(8395) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    final clientsAsync = ref.watch(clientRosterProvider);
    // pt.packages: remaining sessions and trial badge per client.
    final packagesByMember =
        (mutOn(8396) ? (!(ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages)))) : (ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptPackages))))
            ? {
                for (final p
                    in ref.watch(activeClientsProvider).valueOrNull ??
                        const <SessionPackageModel>[])
                  p.memberId: p,
              }
            : const <String, SessionPackageModel>{};

    return Scaffold(
      appBar: AppBar(
        title: Text((mutOn(8397) ? (!(isArabic)) : (isArabic)) ? 'العملاء' : 'Clients'),
      ),
      body: TabletBody(child: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: AppSearchField(
              controller: _searchController,
              hint: (mutOn(8398) ? (!(isArabic)) : (isArabic)) ? 'ابحث عن عميل...' : 'Search clients...',
              onChanged: (value) => setState(() => _searchQuery = value),
              onClear: () => setState(() {
                if (!mutOn(8399)) { _searchQuery = ''; }
                if (!mutOn(8400)) { _searchController.clear(); }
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
                  final filtered = (mutOn(8401) ? (!(_searchQuery.isEmpty)) : mutOn(8402) ? (_searchQuery.isNotEmpty) : (_searchQuery.isEmpty))
                      ? clients
                      : clients.where((c) {
                          final name = (mutOn(8403) ? ('${c.user.firstName} ${c.user.lastName}'
                              .toUpperCase()) : ('${c.user.firstName} ${c.user.lastName}'
                              .toLowerCase()));
                          return name.contains((mutOn(8404) ? (_searchQuery.toUpperCase()) : (_searchQuery.toLowerCase())));
                        }).toList();

                  if ((mutOn(8405) ? (!(filtered.isEmpty)) : mutOn(8406) ? (filtered.isNotEmpty) : (filtered.isEmpty))) {
                    return EmptyState(
                      icon: Icons.people_outline,
                      title: (mutOn(8407) ? (!(isArabic)) : (isArabic)) ? 'لا يوجد عملاء' : 'No clients found',
                      subtitle: (mutOn(8408) ? (!(_searchQuery.isNotEmpty)) : mutOn(8409) ? (_searchQuery.isEmpty) : (_searchQuery.isNotEmpty))
                          ? ((mutOn(8410) ? (!(isArabic)) : (isArabic))
                              ? 'جرّب بحثًا مختلفًا'
                              : 'Try a different search')
                          : ((mutOn(8411) ? (!(isArabic)) : (isArabic))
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
