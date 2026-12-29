import 'package:flutter/material.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/session_status.dart';

typedef SessionStatusLook = ({Color color, IconData icon, String ar, String en});

/// How a session's state reads to the coach. Any state not named here is still planned.
// The spelling differs by server version ("LateCancelled", "late_cancelled"): both read the same.
SessionStatusLook sessionStatusLook(String status) => _looks[status.toLowerCase().replaceAll('_', '')] ?? _planned;

const SessionStatusLook _planned = (color: AppColors.info, icon: Icons.schedule, ar: 'مجدولة', en: 'Scheduled');
const SessionStatusLook _cancelled = (color: AppColors.error, icon: Icons.cancel, ar: 'ملغية', en: 'Cancelled');

const Map<String, SessionStatusLook> _looks = {
  'completed': (color: AppColors.success, icon: Icons.check_circle, ar: 'مكتملة', en: 'Completed'),
  kSessionUnderReview: (color: AppColors.warning, icon: Icons.help_outline, ar: 'قيد المراجعة', en: 'Under review'),
  kSessionTakenBack: (color: AppColors.error, icon: Icons.cancel, ar: 'لم تُحتسب', en: 'Taken back'),
  'pending': (color: AppColors.info, icon: Icons.schedule, ar: 'في انتظار الرد', en: 'Waiting for an answer'),
  'inprogress': (color: AppColors.info, icon: Icons.schedule, ar: 'جارية', en: 'In progress'),
  'cancelled': _cancelled,
  'cancelledbytrainer': _cancelled,
  'cancelledbymember': (color: AppColors.error, icon: Icons.cancel, ar: 'ألغاها المتدرب', en: 'Cancelled by trainee'),
  'latecancelled': (color: AppColors.error, icon: Icons.cancel, ar: 'إلغاء متأخر', en: 'Late Cancel'),
  'noshow': (color: AppColors.grey500, icon: Icons.person_off, ar: 'لم يحضر', en: 'No Show'),
};
