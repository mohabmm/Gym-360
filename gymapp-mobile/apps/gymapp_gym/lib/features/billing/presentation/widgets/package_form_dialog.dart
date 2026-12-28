import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../package_numbers.dart';
import '../providers/billing_provider.dart';

/// Whether packages end by date in this gym. While they do not, no page asks for a number of days or
/// promises one: a member read «صالحة 30 يوم» and nothing ever happened after them.
final daysCountProvider = Provider.autoDispose<bool>((ref) => ref.watch(isFeatureEnabledProvider(FeatureFlagKeys.ptAutoExpiry)));

/// Whether [typed] can be a package's validity: nothing (no end date), or 1 to 730 days.
bool isValidity(String typed) {
  if (typed.trim().isEmpty) return true;
  final days = PackageNumbers.sessions(typed);
  return days != null && days >= 1 && days <= 730;
}

String validityRule(bool isArabic) => isArabic ? 'مدة الصلاحية من 1 إلى 730 يوم' : 'Valid days must be 1 to 730';

void refreshPackageTemplates(ProviderContainer container) => container
  ..invalidate(managedPackageTemplatesProvider)
  ..invalidate(packageTemplatesProvider);

/// Add (no [existing]) or edit a package. The staff types the package's TOTAL price: that is how
/// Egyptian gyms quote packages. The form shows the per-session price live, which the API stores.
Future<void> showPackageTemplateForm(BuildContext context, {SessionPackageTemplateModel? existing}) => showDialog<void>(
      context: context,
      builder: (_) => PackageFormDialog(existing: existing),
    );

enum _Box { name, sessions, price, validity }

/// What is wrong, and in which box; no box when the server refused the save.
typedef _Problem = ({_Box? box, String text});

class PackageFormDialog extends ConsumerStatefulWidget {
  final SessionPackageTemplateModel? existing;

  const PackageFormDialog({super.key, this.existing});

  @override
  ConsumerState<PackageFormDialog> createState() => _PackageFormDialogState();
}

class _PackageFormDialogState extends ConsumerState<PackageFormDialog> {
  late final Map<_Box, TextEditingController> _typed = {
    _Box.name: TextEditingController(text: widget.existing?.name),
    _Box.sessions: TextEditingController(text: widget.existing?.sessionCount.toString()),
    _Box.price: TextEditingController(text: widget.existing == null ? null : plainAmount(widget.existing!.totalPrice)),
    _Box.validity: TextEditingController(text: widget.existing?.validityDays?.toString()),
  };
  bool _busy = false;
  _Problem? _problem;

  bool get _isEdit => widget.existing != null;
  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String get _name => _typed[_Box.name]!.text.trim();
  int get _sessions => PackageNumbers.sessions(_typed[_Box.sessions]!.text) ?? 0;
  double get _price => PackageNumbers.price(_typed[_Box.price]!.text) ?? 0;
  String get _days => _typed[_Box.validity]!.text;

  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  void dispose() {
    for (final box in _typed.values) {
      box.dispose();
    }
    super.dispose();
  }

  _Problem? _check() {
    if (_name.isEmpty) return (box: _Box.name, text: _t('اكتب اسم الباقة', 'Enter a package name'));
    if (_sessions <= 0) return (box: _Box.sessions, text: _t('عدد الحصص لازم يكون أكبر من صفر', 'Sessions must be greater than 0'));
    if (_price <= 0) return (box: _Box.price, text: _t('السعر لازم يكون أكبر من صفر', 'Price must be greater than 0'));
    if (!isValidity(_days)) return (box: _Box.validity, text: validityRule(_isArabic));
    return null;
  }

  /// The validity part of a save: the days typed, or, on an edit with the box emptied, the server's
  /// switch that removes the validity. Leaving the days out was read as "no change", so a validity once
  /// set could never be taken off. Nothing is sent while days are not applied: what is kept stays.
  Map<String, Object> _validityFields() {
    if (!ref.read(daysCountProvider)) return const {};
    final days = PackageNumbers.sessions(_days);
    return {
      if (days != null) 'validityDays': days,
      if (days == null && _isEdit) 'clearValidity': true,
    };
  }

  Future<void> _save() async {
    final wrong = _check();
    if (wrong != null) return setState(() => _problem = wrong);
    final body = {
      'name': _name,
      'sessionCount': _sessions,
      'pricePerSession': _price / _sessions,
      'totalPrice': _price,
      ..._validityFields(),
    };
    final api = ref.read(apiClientProvider);
    final gymId = ref.read(currentGymIdProvider);
    await _send(
      () => _isEdit
          ? api.put<void>('${ApiEndpoints.packageTemplates}/${widget.existing!.id}', data: body, parser: (_) {})
          : api.post<void>(ApiEndpoints.packageTemplates, data: {'gymId': gymId, ...body}, parser: (_) {}),
      done: _isEdit ? _t('تم حفظ الباقة', 'Package saved') : _t('تم إنشاء الباقة', 'Package created'),
    );
  }

  /// A package nobody bought can go for good; one that was sold can only be hidden.
  Future<void> _delete() async {
    final sure = await showDialog<bool>(context: context, builder: (_) => _DeleteQuestion(_name));
    if (sure != true || !mounted) return;
    await _send(
      () => ref.read(apiClientProvider).delete('${ApiEndpoints.packageTemplates}/${widget.existing!.id}'),
      done: _t('اتمسحت الباقة', 'Package deleted'),
    );
  }

  /// Closes the window once the server has done it, or says inside the window why it did not: under
  /// the window's grey layer nobody could read it.
  Future<void> _send(Future<void> Function() change, {required String done}) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await change();
      refreshPackageTemplates(container);
      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = (box: null, text: staffErrorText(e));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Closed by a tap beside it while saving, the form could not say that the save failed.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(_isEdit ? _t('تعديل الباقة', 'Edit Package') : _t('باقة جديدة', 'New Package')),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: _boxes())),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(_t('إلغاء', 'Cancel'))),
          TextButton(
            key: const Key('package_form_save'),
            onPressed: _busy ? null : _save,
            child: Text(_isEdit ? _t('حفظ', 'Save') : _t('إضافة', 'Add')),
          ),
        ],
      ),
    );
  }

  List<Widget> _boxes() => [
        _box(_Box.name, _t('اسم الباقة', 'Package Name'), TextInputType.text),
        _box(_Box.sessions, _t('عدد الحصص', 'Sessions'), TextInputType.number),
        _box(_Box.price, _t('سعر الباقة (جنيه)', 'Package price (EGP)'), const TextInputType.numberWithOptions(decimal: true)),
        if (ref.watch(daysCountProvider))
          _box(_Box.validity, _t('صالحة لمدة (يوم) — اختياري', 'Valid for (days) — optional'), TextInputType.number),
        if (_sessions > 0 && _price > 0) _PerSession(total: _price, sessions: _sessions, isArabic: _isArabic),
        if (_problem case (box: null, :final text)) FormProblem(text),
        if (_isEdit)
          TextButton.icon(
            key: const Key('package_form_delete'),
            onPressed: _busy ? null : _delete,
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(_t('مسح الباقة', 'Delete package')),
          ),
      ];

  Widget _box(_Box box, String label, TextInputType keyboard) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppTextField(
          key: Key('package_form_${box.name}'),
          controller: _typed[box],
          label: label,
          keyboardType: keyboard,
          errorText: _problem?.box == box ? _problem?.text : null,
          onChanged: (_) => setState(() => _problem = null),
        ),
      );
}

class _PerSession extends StatelessWidget {
  final double total;
  final int sessions;
  final bool isArabic;

  const _PerSession({required this.total, required this.sessions, required this.isArabic});

  @override
  Widget build(BuildContext context) {
    final each = perSessionAmount(total, sessions);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        isArabic ? '${sessionsAr(sessions)} · $each ج.م للحصة' : '$sessions sessions · EGP $each per session',
        key: const Key('package_form_summary'),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _DeleteQuestion extends StatelessWidget {
  final String name;

  const _DeleteQuestion(this.name);

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return AlertDialog(
      title: Text(isArabic ? 'تمسح الباقة؟' : 'Delete this package?'),
      content: Text(isArabic
          ? '«$name» هتتمسح خالص. ده للباقات اللي محدش اشتراها؛ اللي اتباعت قبل كده تتخفي بس.'
          : '“$name” is removed for good. This is for packages nobody bought; one that was sold can only be hidden.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(isArabic ? 'رجوع' : 'Back')),
        FilledButton(
          key: const Key('package_delete_yes'),
          onPressed: () => Navigator.pop(context, true),
          child: Text(isArabic ? 'امسحها' : 'Delete it'),
        ),
      ],
    );
  }
}
