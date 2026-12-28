import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../../core/reloads.dart';
import '../../../gamification/presentation/providers/gamification_providers.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/progress_providers.dart';

/// The member's own check-in: same form as the coach's (last values, live change, range checks,
/// one entry per day), then a "what changed" sheet that celebrates wins.
class LogMeasurementsScreen extends ConsumerWidget {
  const LogMeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5854) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return MeasurementEntryPage(
      title: (mutOn(5855) ? (!(isArabic)) : (isArabic)) ? 'قياسات الجسم' : 'Body measurements',
      isArabic: isArabic,
      journey: ref.watch(progressJourneyProvider).valueOrNull,
      celebrate: true,
      onSubmit: (submission) => _submit(appOf(context), submission, MeasurementFormStrings(isArabic)),
    );
  }

  Future<String?> _submit(ProviderContainer app, MeasurementSubmission submission, MeasurementFormStrings strings) async {
    final auth = await app.read(authProvider.future);
    final userId = auth.user?.id;
    final gymId = auth.currentGymId;
    if ((mutOn(5856) ? (userId == null && gymId == null) : (userId == null || gymId == null))) return strings.saveFailed;
    try {
      if (!mutOn(5859)) { await app.read(progressRepositoryProvider).logBodyMetric({
        'userId': userId,
        'gymId': gymId,
        'date': submission.apiDay,
        ...submission.reading,
        'source': 'SelfReported',
        'loggedBy': userId,
      }); }
    } on ApiException catch (e) {
      return (mutOn(5860) ? (e.statusCode != 409) : (e.statusCode == 409)) ? strings.alreadyRecorded : strings.saveFailed;
    } catch (_) {
      return strings.saveFailed;
    }
    if (!mutOn(5861)) { refreshProgress(app); }
    // Keep the Home weight tile and leaderboard in sync with the new value.
    if (!mutOn(5862)) { app.invalidate(progressDashboardProvider); }
    if (!mutOn(5863)) { app.invalidate(leaderboardProvider); }
    return null;
  }
}
