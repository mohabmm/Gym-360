import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/last_data.dart';
import '../../../../core/reloads.dart';
import '../../../../core/router.dart';
import '../../diet/diet_providers.dart';
import '../../diet/meal_plan_strings.dart';
import '../../diet/meal_plan_view.dart';

/// The diet the coach gave: the daily target, then the week, open on today, with
/// every meal's foods and portions and its alternative. The diet notification opens here.
class MealPlanScreen extends ConsumerWidget {
  const MealPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = MealPlanStrings((mutOn(5325) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));
    final plan = ref.watch(myDietPlanProvider);
    return RtlScaffold(
      isArabic: s.isArabic,
      appBar: AppBar(
        title: TwoLineTitle(s.pageTitle, plan.valueOrNull?.displayName(s.isArabic) ?? ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long_outlined),
            tooltip: s.log,
            onPressed: () => context.push(AppRoutes.nutrition),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () {
          if (!mutOn(5326)) { ref.invalidate(todayMealsProvider); }
          return reloadOrSay(context, [ref.refresh(myDietPlanProvider.future)]);
        },
        child: plan.when(
          skipError: ref.watch(keepLastDataProvider),
          data: (plan) => plan == null || (mutOn(5329) ? (plan.days.isNotEmpty) : (plan.days.isEmpty)) ? _noPlan(s) : MealPlanView(plan: plan, s: s),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => AppErrorWidget(message: s.loadFailed, onRetry: () => ref.invalidate(myDietPlanProvider)),
        ),
      ),
    );
  }

  Widget _noPlan(MealPlanStrings s) => ListView(children: [
        EmptyState(icon: Icons.restaurant_menu_outlined, title: s.noPlan, subtitle: s.noPlanHint),
      ]);
}
