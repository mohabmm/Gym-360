import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/friendly_error.dart';
import '../../../../core/reloads.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../providers/nutrition_providers.dart';
import '../water_amounts.dart';

/// The day's last glasses, the newest first; one pressed by mistake can be taken back.
class TodaysGlasses extends StatelessWidget {
  final List<WaterEntryModel> glasses;
  final bool isArabic;

  const TodaysGlasses({super.key, required this.glasses, required this.isArabic});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic ? 'السجل اليومي' : "Today's Log",
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final glass in glasses.reversed.take(8)) _Glass(key: ValueKey(glass.id), glass: glass, isArabic: isArabic),
        ],
      );
}

class _Glass extends ConsumerStatefulWidget {
  final WaterEntryModel glass;
  final bool isArabic;

  const _Glass({super.key, required this.glass, required this.isArabic});

  @override
  ConsumerState<_Glass> createState() => _GlassState();
}

class _GlassState extends ConsumerState<_Glass> {
  bool _leaving = false;

  Future<void> _takeBack() async {
    setState(() => _leaving = true);
    final app = appOf(context);
    try {
      await app.read(nutritionRepositoryProvider).deleteWaterEntry(widget.glass.id);
      app
        ..invalidate(waterLogProvider)
        ..invalidate(todaysWaterProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _leaving = false);
      showFriendlyError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = widget.isArabic;
    // The server says it in UTC; the row reads at the phone's own time.
    final at = widget.glass.loggedAt.toLocal();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.water_drop, color: Colors.cyan, size: 20),
      title: Text(mlText(widget.glass.amountMl, isArabic: isArabic)),
      subtitle: Text(DateFormat('h:mm a', isArabic ? 'ar' : 'en').format(at)),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline, size: 20),
        tooltip: isArabic ? 'امسح الكوباية' : 'Remove this glass',
        onPressed: _leaving ? null : _takeBack,
      ),
    );
  }
}
