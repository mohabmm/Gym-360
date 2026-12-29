import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_sheet_parser.dart';
import '../../data/package_sheet_reader.dart';
import '../package_numbers.dart';
import '../providers/billing_provider.dart';
import '../widgets/package_form_dialog.dart';

bool _ar(BuildContext c) => Localizations.localeOf(c).languageCode == 'ar';
String _t(BuildContext c, String ar, String en) => _ar(c) ? ar : en;

/// "Scan price sheet": pick camera or gallery, then review what was read. Returns when the
/// staff member cancels or the review screen closes.
Future<void> scanPackageSheet(BuildContext context, WidgetRef ref) async {
  if (!ref.read(sheetScanSupportedProvider)) return _sayPhoneAppOnly(context);
  final path = await _pickPhoto(context, ref);
  if (path == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScanPackagesScreen(imagePath: path)));
}

/// Camera or gallery, then the photo; null when either was left.
Future<String?> _pickPhoto(BuildContext context, WidgetRef ref) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 4), child: Text(_englishOnly(sheet))),
        ListTile(
          key: const Key('scan_source_camera'),
          leading: const Icon(Icons.photo_camera_outlined),
          title: Text(_t(sheet, 'صوّر ورقة الأسعار', 'Take a photo of the price sheet')),
          onTap: () => Navigator.pop(sheet, ImageSource.camera),
        ),
        ListTile(
          key: const Key('scan_source_gallery'),
          leading: const Icon(Icons.photo_library_outlined),
          title: Text(_t(sheet, 'اختار صورة من المعرض', 'Choose a photo')),
          onTap: () => Navigator.pop(sheet, ImageSource.gallery),
        ),
      ]),
    ),
  );
  return source == null ? null : ref.read(sheetPhotoPickerProvider)(source);
}

/// The reader knows Latin letters only.
String _englishOnly(BuildContext context) =>
    _t(context, 'بتقرا الورق المطبوع بالإنجليزي بس.', 'It reads sheets printed in English only.');

/// On the web link: says where scanning works instead of asking for a photo it cannot read.
Future<void> _sayPhoneAppOnly(BuildContext context) => showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const Key('scan_phone_app_only'),
        title: Text(_t(dialog, 'متاحة في تطبيق الموبايل', 'Available in the phone app')),
        content: Text(_t(
          dialog,
          'قراءة ورقة الأسعار بالكاميرا شغالة في تطبيق جيم 360 على الموبايل بس. افتح التطبيق على موبايلك، أو ضيف الباقات بنفسك من هنا.',
          'Reading the price sheet with the camera works in the Gym 360 phone app only. Open the app on your phone, or add the packages yourself here.',
        )),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(dialog), child: Text(_t(dialog, 'تمام', 'OK'))),
        ],
      ),
    );

/// One row read off the sheet, as the staff member edits it.
class _Draft {
  final TextEditingController name;
  final TextEditingController sessions;
  final TextEditingController price;
  final TextEditingController days;
  bool include;
  final bool duplicate;

  _Draft(ScannedPackage p, {required this.duplicate, required bool ticked})
      : name = TextEditingController(text: p.name),
        sessions = TextEditingController(text: '${p.sessions}'),
        price = TextEditingController(text: p.totalPrice == null ? '' : plainAmount(p.totalPrice!)),
        days = TextEditingController(text: p.validityDays?.toString() ?? ''),
        include = ticked;

  int get sessionCount => PackageNumbers.sessions(sessions.text) ?? 0;
  double get totalPrice => PackageNumbers.price(price.text) ?? 0;
  int? get validityDays => PackageNumbers.sessions(days.text);
  bool get isComplete => name.text.trim().isNotEmpty && sessionCount > 0 && totalPrice > 0;

  Map<String, dynamic> body(String gymId, {required bool daysCount}) => {
        'gymId': gymId,
        'name': name.text.trim(),
        'sessionCount': sessionCount,
        'pricePerSession': totalPrice / sessionCount,
        'totalPrice': totalPrice,
        if (validityDays case final days? when daysCount) 'validityDays': days,
      };

  void dispose() {
    for (final c in [name, sessions, price, days]) {
      c.dispose();
    }
  }
}

/// Review the packages read off the price sheet, fix anything misread, and add them in one go.
/// Rows matching a package the gym already has start unticked.
class ScanPackagesScreen extends ConsumerStatefulWidget {
  final String imagePath;

  const ScanPackagesScreen({super.key, required this.imagePath});

  @override
  ConsumerState<ScanPackagesScreen> createState() => _ScanPackagesScreenState();
}

class _ScanPackagesScreenState extends ConsumerState<ScanPackagesScreen> {
  List<_Draft>? _drafts;
  bool _failed = false;
  bool _saving = false;
  bool _sizesUnknown = false;

  @override
  void initState() {
    super.initState();
    _read(widget.imagePath);
  }

  /// Nothing was read: another photo is tried in the same page.
  Future<void> _tryAnother() async {
    final path = await _pickPhoto(context, ref);
    if (path == null || !mounted) return;
    setState(() {
      _failed = false;
      _drafts = null;
    });
    await _read(path);
  }

  Future<void> _read(String photo) async {
    try {
      final rows = await ref.read(packageSheetReaderProvider).read(photo);
      final sold = await _sizesSold();
      if (!mounted) return;
      setState(() {
        _sizesUnknown = sold == null;
        _drafts = [for (final r in rows) _draftOf(r, sold)];
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// The sizes the gym sells now; null when its packages did not load.
  Future<Set<int>?> _sizesSold() async {
    try {
      final packages = await ref.read(managedPackageTemplatesProvider.future);
      return {for (final t in packages) if (t.isActive) t.sessionCount};
    } catch (_) {
      return null;
    }
  }

  /// Only a row known to be new starts ticked: a size the gym sells already would be added a
  /// second time.
  static _Draft _draftOf(ScannedPackage row, Set<int>? sold) {
    final duplicate = sold?.contains(row.sessions) ?? false;
    return _Draft(row, duplicate: duplicate, ticked: sold != null && !duplicate);
  }

  @override
  void dispose() {
    for (final d in _drafts ?? const <_Draft>[]) {
      d.dispose();
    }
    super.dispose();
  }

  List<_Draft> get _chosen => (_drafts ?? const <_Draft>[]).where((d) => d.include).toList();

  /// What is wrong with the ticked rows; null when they can be added.
  String? _wrong(List<_Draft> chosen) {
    if (chosen.any((d) => !d.isComplete)) {
      return _t(context, 'كمّل الاسم وعدد الحصص والسعر للباقات المختارة', 'Fill in name, sessions and price for the ticked packages');
    }
    return !ref.read(daysCountProvider) || chosen.every((d) => isValidity(d.days.text)) ? null : validityRule(_ar(context));
  }

  Future<void> _save() async {
    final chosen = _chosen;
    final wrong = _wrong(chosen);
    if (wrong != null) return _snack(wrong);
    setState(() => _saving = true);
    final gymId = ref.read(currentGymIdProvider);
    final api = ref.read(apiClientProvider);
    final daysCount = ref.read(daysCountProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final failed = <String>[];
    for (final d in chosen) {
      try {
        await api.post<void>(ApiEndpoints.packageTemplates, data: d.body(gymId, daysCount: daysCount), parser: (_) {});
        d.include = false;
      } catch (e) {
        failed.add('${d.name.text.trim()}: ${staffErrorText(e)}');
      }
    }
    refreshPackageTemplates(container);
    if (!mounted) return;
    final added = chosen.length - failed.length;
    if (failed.isEmpty) {
      Navigator.pop(context);
      _snack(_t(context, 'تمت إضافة ${ArabicNoun.packages.of(added)}', added == 1 ? '1 package added' : '$added packages added'));
      return;
    }
    setState(() => _saving = false);
    _snack([_t(context, 'اتضاف $added، وفشل:', '$added added, failed:'), ...failed].join('\n'));
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => PopScope(canPop: !_saving, child: _screen(context));

  /// Back stays shut while the rows are being added: leaving hid which of them were.
  Widget _screen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_t(context, 'الباقات من ورقة الأسعار', 'Packages from the price sheet'))),
      body: TabletBody(child: _body(context)),
      bottomNavigationBar: (_drafts?.isNotEmpty ?? false)
          ? TabletBar(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    key: const Key('scan_save'),
                    onPressed: _saving || _chosen.isEmpty ? null : _save,
                    child: Text(_t(context, 'أضف ${ArabicNoun.packages.of(_chosen.length)}', 'Add ${_chosen.length} packages')),
                  ),
                ),
              ),
            )
          : null,
    );
  }

  Widget _body(BuildContext context) {
    final drafts = _drafts;
    if (_failed || (drafts != null && drafts.isEmpty)) return _NothingFound(failed: _failed, onTryAnother: _tryAnother);
    if (drafts == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(_t(context, 'بنقرا الورقة…', 'Reading the sheet…')),
        ]),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          _t(context, 'راجع اللي اتقرا وعدّل أي حاجة غلط قبل الإضافة.', 'Check what was read and fix anything wrong before adding.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (_sizesUnknown) ...[
          const SizedBox(height: 8),
          Text(
            _t(context, 'ما قدرناش نشوف الباقات اللي عندك دلوقتي. علّم بس على اللي مش موجودة عندك.',
                'We could not check the packages you already have. Tick only the ones that are not there yet.'),
            key: const Key('scan_sizes_unknown'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.warning),
          ),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < drafts.length; i++)
          _DraftCard(index: i, draft: drafts[i], onChanged: () => setState(() {})),
      ],
    );
  }
}

class _DraftCard extends ConsumerWidget {
  final int index;
  final _Draft draft;
  final VoidCallback onChanged;

  const _DraftCard({required this.index, required this.draft, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    Widget field(String key, TextEditingController c, String label, {bool number = true, bool required = true}) => Expanded(
          child: AppTextField(
            key: Key('scan_${key}_$index'),
            controller: c,
            label: label,
            keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            errorText: required && draft.include && c.text.trim().isEmpty ? _t(context, 'مطلوب', 'Required') : null,
            onChanged: (_) => onChanged(),
          ),
        );
    return AppCard(
      key: Key('scan_row_$index'),
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Checkbox(
            key: Key('scan_include_$index'),
            value: draft.include,
            onChanged: (v) {
              draft.include = v ?? false;
              onChanged();
            },
          ),
          field('name', draft.name, _t(context, 'اسم الباقة', 'Package name'), number: false),
        ]),
        if (draft.duplicate)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, bottom: 6),
            child: Text(
              _t(context, 'عندك باقة ${sessionsAr(draft.sessionCount)} بالفعل', 'You already have a ${draft.sessionCount}-session package'),
              key: Key('scan_duplicate_$index'),
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.warning),
            ),
          ),
        const SizedBox(height: 8),
        Row(children: [
          field('sessions', draft.sessions, _t(context, 'الحصص', 'Sessions')),
          const SizedBox(width: 8),
          field('price', draft.price, _t(context, 'السعر (جنيه)', 'Price (EGP)')),
          if (ref.watch(daysCountProvider)) ...[
            const SizedBox(width: 8),
            field('days', draft.days, _t(context, 'صالحة (يوم)', 'Valid (days)'), required: false),
          ],
        ]),
      ]),
    );
  }
}

class _NothingFound extends StatelessWidget {
  final bool failed;
  final VoidCallback onTryAnother;

  const _NothingFound({required this.failed, required this.onTryAnother});

  @override
  Widget build(BuildContext context) {
    final hint = _t(
      context,
      'صوّر جدول الباقات قريب وواضح (مثلاً «10 Sessions  1800 L.E»)، أو أضف الباقة بنفسك.',
      'Photograph the packages table close up and sharp (e.g. "10 Sessions  1800 L.E"), or add the package yourself.',
    );
    return ListView(children: [
      EmptyState(
        key: const Key('scan_empty'),
        icon: Icons.document_scanner_outlined,
        title: failed
            ? _t(context, 'تعذر قراءة الصورة', "Couldn't read the photo")
            : _t(context, 'مفيش باقات في الصورة', 'No packages found in the photo'),
        subtitle: '${_englishOnly(context)}\n$hint',
        actionLabel: _t(context, 'جرّب صورة تانية', 'Try another photo'),
        onAction: onTryAnother,
      ),
      Center(
        child: TextButton(
          onPressed: () => showPackageTemplateForm(context),
          child: Text(_t(context, 'أضف باقة بنفسك', 'Add manually')),
        ),
      ),
    ]);
  }
}
