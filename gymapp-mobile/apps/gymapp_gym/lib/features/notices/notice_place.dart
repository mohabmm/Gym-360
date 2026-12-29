import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../core/providers.dart';
import '../../core/role_guard.dart';
import '../../core/router.dart';

/// Notices about a whole list open that list, when the gym has the feature it belongs to and this
/// person's role may see it.
const _lists = <String, (String, String)>{
  'session_disputed': (RoutePaths.ptReview, FeatureFlagKeys.ptDualSessionLogging),
  'package_interest': (RoutePaths.ptInterests, FeatureFlagKeys.ptPackageInterest),
  'trial_finished': (RoutePaths.ptTrials, FeatureFlagKeys.ptTrialEndAlerts),
  'package_finished': (RoutePaths.ptFinished, FeatureFlagKeys.ptPackages),
  'success_story_review': (RoutePaths.moderateStories, FeatureFlagKeys.ptSuccessStories),
};

/// A member id as the API sends it (a GUID): nothing that could change the address.
final _memberId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// The page a notice with [data] is about: its list, or the page of the member it names. Null when it
/// is about neither, like an announcement.
final noticePlaceProvider = Provider.autoDispose<String? Function(Map<String, dynamic>? data)>((ref) {
  final flags = ref.watch(featureFlagsProvider);
  final role = ref.watch(authProvider).valueOrNull?.staffRole;
  return (data) {
    if (_lists[data?['type']] case (final page, final flag) when flags.isEnabled(flag) && roleRedirect(page, role) == null) {
      return page;
    }
    final member = data?['memberId'];
    return member is String && _memberId.hasMatch(member) ? '/members/$member' : null;
  };
});
