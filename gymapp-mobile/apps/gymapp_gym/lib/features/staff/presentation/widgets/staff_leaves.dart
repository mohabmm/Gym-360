import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/error_text.dart';
import '../../../trainers/data/coach_work.dart';
import '../providers/staff_provider.dart';

/// «ساب الجيم» for a receptionist or a manager. Asks once, and says what happens.
class StaffLeavesButton extends ConsumerStatefulWidget {
  final StaffModel colleague;

  const StaffLeavesButton({super.key, required this.colleague});

  @override
  ConsumerState<StaffLeavesButton> createState() => _StaffLeavesButtonState();
}

class _StaffLeavesButtonState extends ConsumerState<StaffLeavesButton> {
  bool _busy = false;

  Future<void> _press(bool isArabic) async {
    final agreed = await showDialog<bool>(context: context, builder: (_) => _Question(name: widget.colleague.name, isArabic: isArabic));
    if (agreed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final desk = ProviderScope.containerOf(context, listen: false);
    setState(() => _busy = true);
    String said;
    try {
      await desk.staffLeaves(widget.colleague.userId);
      said = isArabic ? '${widget.colleague.name} مابقاش ضمن الموظفين.' : '${widget.colleague.name} is no longer on the staff.';
    } catch (e) {
      said = staffErrorText(e, isArabic: isArabic);
    }
    desk.invalidate(staffListProvider);
    messenger.showSnackBar(SnackBar(content: Text(said)));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return TextButton.icon(
      key: ValueKey('staff-leaves-${widget.colleague.userId}'),
      icon: const Icon(Icons.person_off_outlined, size: 18),
      label: Text(isArabic ? 'ساب الجيم' : 'Left the gym'),
      style: TextButton.styleFrom(foregroundColor: AppColors.error),
      onPressed: _busy ? null : () => _press(isArabic),
    );
  }
}

class _Question extends StatelessWidget {
  final String name;
  final bool isArabic;

  const _Question({required this.name, required this.isArabic});

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(isArabic ? '$name ساب الجيم؟' : 'Did $name leave the gym?'),
        content: Text(isArabic
            ? 'مش هيقدر يدخل على الجيم ده من دلوقتي، ولو فاتح التطبيق هيخرج منه. اسمه هيفضل على كل حاجة عملها، ويقدر يشتغل مع جيم تاني. ولو رجع، ضيفه تاني بنفس الإيميل.'
            : 'They cannot open this gym from now on, and an open app signs out. Their name stays on what they did, and another gym can add them. If they come back, add them again with the same email.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
          FilledButton(
            key: const ValueKey('staff-leaves-confirm'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(isArabic ? 'ساب الجيم' : 'Left the gym'),
          ),
        ],
      );
}
