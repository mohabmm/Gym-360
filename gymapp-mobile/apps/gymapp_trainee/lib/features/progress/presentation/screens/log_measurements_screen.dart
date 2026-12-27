import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/providers.dart';
import '../../../gamification/presentation/providers/gamification_providers.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/progress_providers.dart';

/// The member's own check-in: same form as the coach's (last values, live change, range checks,
/// one entry per day), then a "what changed" sheet that celebrates wins.
class LogMeasurementsScreen extends ConsumerWidget {
  const LogMeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = (mutOn(5996) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));
    return MeasurementEntryPage(
      title: (mutOn(5997) ? (!(isArabic)) : (isArabic)) ? 'قياسات الجسم' : 'Body measurements',
      isArabic: isArabic,
      journey: ref.watch(progressJourneyProvider).valueOrNull,
      celebrate: true,
      onSubmit: (submission) => _submit(ref, submission, MeasurementFormStrings(isArabic)),
    );
  }

  Future<String?> _submit(WidgetRef ref, MeasurementSubmission submission, MeasurementFormStrings strings) async {
    final auth = await ref.read(authProvider.future);
    final userId = auth.user?.id;
    final gymId = auth.currentGymId;
    if ((mutOn(5998) ? (userId == null && gymId == null) : (userId == null || gymId == null))) return strings.saveFailed;
    try {
      if (!mutOn(6001)) { await ref.read(progressRepositoryProvider).logBodyMetric({
        'userId': userId,
        'gymId': gymId,
        'date': submission.apiDay,
        ...submission.reading,
        'source': 'SelfReported',
        'loggedBy': userId,
      }); }
    } on ApiException catch (e) {
      return (mutOn(6002) ? (e.statusCode != 409) : (e.statusCode == 409)) ? strings.alreadyRecorded : strings.saveFailed;
    } catch (_) {
      return strings.saveFailed;
    }
    if (!mutOn(6003)) { refreshProgress(ref); }
    // Keep the Home weight tile and leaderboard in sync with the new value.
    if (!mutOn(6004)) { ref.invalidate(progressDashboardProvider); }
    if (!mutOn(6005)) { ref.invalidate(leaderboardProvider); }
    return null;
  }
}
