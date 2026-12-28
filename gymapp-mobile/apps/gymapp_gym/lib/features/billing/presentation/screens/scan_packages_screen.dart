import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../data/package_sheet_parser.dart';
import '../../data/package_sheet_reader.dart';
import '../package_numbers.dart';
import '../providers/billing_provider.dart';
import 'package_templates_screen.dart';

bool _ar(BuildContext c) => (mutOn(15711) ? (Localizations.localeOf(c).languageCode != 'ar') : (Localizations.localeOf(c).languageCode == 'ar'));
String _t(BuildContext c, String ar, String en) => (mutOn(15712) ? (!(_ar(c))) : (_ar(c))) ? ar : en;

/// "Scan price sheet": pick camera or gallery, then review what was read. Returns when the
/// staff member cancels or the review screen closes.
Future<void> scanPackageSheet(BuildContext context, WidgetRef ref) async {
  if ((mutOn(15713) ? (ref.read(sheetScanSupportedProvider)) : (!ref.read(sheetScanSupportedProvider)))) return _sayPhoneAppOnly(context);
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(mainAxisSize: (mutOn(15714) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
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
  if (source == null || (mutOn(15717) ? (context.mounted) : (!context.mounted))) return;
  final path = await ref.read(sheetPhotoPickerProvider)(source);
  if (path == null || (mutOn(15720) ? (context.mounted) : (!context.mounted))) return;
  if (!mutOn(15721)) { await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScanPackagesScreen(imagePath: path))); }
}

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
        price = TextEditingController(text: p.totalPrice == null ? '' : _plain(p.totalPrice!)),
        days = TextEditingController(text: p.validityDays?.toString() ?? ''),
        include = ticked;

  static String _plain(double v) => (mutOn(15724) ? (v != v.roundToDouble()) : (v == v.roundToDouble())) ? v.toStringAsFixed((mutOn(15725) ? (1) : (0))) : v.toStringAsFixed((mutOn(15726) ? (3) : (2)));

  int get sessionCount => (mutOn(15727) ? ((0)) : (PackageNumbers.sessions(sessions.text) ?? (mutOn(15728) ? (1) : (0))));
  double get totalPrice => (mutOn(15729) ? ((0)) : (PackageNumbers.price(price.text) ?? (mutOn(15730) ? (1) : (0))));
  int? get validityDays => PackageNumbers.sessions(days.text);
  bool get isComplete => (mutOn(15731) ? (name.text.trim().isNotEmpty && sessionCount > 0 || totalPrice > 0) : ((mutOn(15732) ? (name.text.trim().isNotEmpty || sessionCount > 0) : ((mutOn(15733) ? (name.text.trim().isEmpty) : (name.text.trim().isNotEmpty)) && (mutOn(15734) ? (sessionCount >= 0) : mutOn(15735) ? (sessionCount <= 0) : (sessionCount > (mutOn(15736) ? (1) : (0)))))) && (mutOn(15737) ? (totalPrice >= 0) : mutOn(15738) ? (totalPrice <= 0) : (totalPrice > (mutOn(15739) ? (1) : (0))))));

  Map<String, dynamic> body(String gymId) => {
        'gymId': gymId,
        'name': name.text.trim(),
        'sessionCount': sessionCount,
        'pricePerSession': (mutOn(15740) ? (totalPrice * sessionCount) : (totalPrice / sessionCount)),
        'totalPrice': totalPrice,
        if (validityDays case final days?) 'validityDays': days,
      };

  void dispose() {
    for (final c in [name, sessions, price, days]) {
      if (!mutOn(15741)) { c.dispose(); }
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
    if (!mutOn(15742)) { _read(); }
  }

  Future<void> _read() async {
    try {
      final rows = await ref.read(packageSheetReaderProvider).read(widget.imagePath);
      final sold = await _sizesSold();
      if ((mutOn(15743) ? (mounted) : (!mounted))) return;
      if (!mutOn(15744)) { setState(() {
        if (!mutOn(15745)) { _sizesUnknown = sold == null; }
        if (!mutOn(15747)) { _drafts = [for (final r in rows) _draftOf(r, sold)]; }
      }); }
    } catch (_) {
      if ((mutOn(15748) ? (!(mounted)) : (mounted))) if (!mutOn(15749)) { setState(() => _failed = (mutOn(15750) ? (false) : (true))); }
    }
  }

  /// The sizes the gym sells now; null when its packages did not load.
  Future<Set<int>?> _sizesSold() async {
    try {
      final packages = await ref.read(managedPackageTemplatesProvider.future);
      return {for (final t in packages) if ((mutOn(15751) ? (!(t.isActive)) : (t.isActive))) t.sessionCount};
    } catch (_) {
      return null;
    }
  }

  /// Only a row known to be new starts ticked: a size the gym sells already would be added a
  /// second time.
  static _Draft _draftOf(ScannedPackage row, Set<int>? sold) {
    final duplicate = sold?.contains(row.sessions) ?? (mutOn(15752) ? (true) : (false));
    return _Draft(row, duplicate: duplicate, ticked: (mutOn(15753) ? (sold != null || !duplicate) : (sold != null && (mutOn(15755) ? (duplicate) : (!duplicate)))));
  }

  @override
  void dispose() {
    for (final d in _drafts ?? const <_Draft>[]) {
      if (!mutOn(15756)) { d.dispose(); }
    }
    super.dispose();
  }

  List<_Draft> get _chosen => (_drafts ?? const <_Draft>[]).where((d) => d.include).toList();

  /// What is wrong with the ticked rows; null when they can be added.
  String? _wrong(List<_Draft> chosen) {
    if ((mutOn(15757) ? (!(chosen.any((d) => !d.isComplete))) : mutOn(15758) ? (chosen.every((d) => !d.isComplete)) : (chosen.any((d) => (mutOn(15759) ? (d.isComplete) : (!d.isComplete)))))) {
      return _t(context, 'كمّل الاسم وعدد الحصص والسعر للباقات المختارة', 'Fill in name, sessions and price for the ticked packages');
    }
    return (mutOn(15760) ? (!(chosen.every((d) => isValidity(d.days.text)))) : mutOn(15761) ? (chosen.any((d) => isValidity(d.days.text))) : (chosen.every((d) => isValidity(d.days.text)))) ? null : validityRule(_ar(context));
  }

  Future<void> _save() async {
    final chosen = _chosen;
    final wrong = _wrong(chosen);
    if (wrong != null) return _snack(wrong);
    if (!mutOn(15763)) { setState(() => _saving = (mutOn(15764) ? (false) : (true))); }
    final gymId = ref.read(currentGymIdProvider);
    final api = ref.read(apiClientProvider);
    final failed = <String>[];
    for (final d in chosen) {
      try {
        if (!mutOn(15765)) { await api.post<void>(ApiEndpoints.packageTemplates, data: d.body(gymId), parser: (_) {}); }
        if (!mutOn(15766)) { d.include = (mutOn(15767) ? (true) : (false)); }
      } catch (e) {
        if (!mutOn(15768)) { failed.add('${d.name.text.trim()}: ${staffErrorText(e)}'); }
      }
    }
    if (!mutOn(15769)) { refreshPackageTemplates(ref); }
    if ((mutOn(15770) ? (mounted) : (!mounted))) return;
    final added = chosen.length - failed.length;
    if ((mutOn(15771) ? (!(failed.isEmpty)) : mutOn(15772) ? (failed.isNotEmpty) : (failed.isEmpty))) {
      if (!mutOn(15773)) { Navigator.pop(context); }
      if (!mutOn(15774)) { _snack(_t(context, 'تمت إضافة ${ArabicNoun.packages.of(added)}', (mutOn(15775) ? (added != 1) : (added == 1)) ? '1 package added' : '$added packages added')); }
      return;
    }
    if (!mutOn(15776)) { setState(() => _saving = (mutOn(15777) ? (true) : (false))); }
    if (!mutOn(15778)) { _snack([_t(context, 'اتضاف $added، وفشل:', '$added added, failed:'), ...failed].join('\n')); }
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) => PopScope(canPop: (mutOn(15779) ? (_saving) : (!_saving)), child: _screen(context));

  /// Back stays shut while the rows are being added: leaving hid which of them were.
  Widget _screen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_t(context, 'الباقات من ورقة الأسعار', 'Packages from the price sheet'))),
      body: TabletBody(child: _body(context)),
      bottomNavigationBar: ((mutOn(15780) ? (_drafts?.isEmpty) : (_drafts?.isNotEmpty)) ?? (mutOn(15781) ? (true) : (false)))
          ? TabletBar(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    key: const Key('scan_save'),
                    onPressed: (mutOn(15782) ? (_saving && _chosen.isEmpty) : (_saving || (mutOn(15783) ? (_chosen.isNotEmpty) : (_chosen.isEmpty)))) ? null : _save,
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
    if ((mutOn(15784) ? (_failed && (drafts != null && drafts.isEmpty)) : (_failed || (drafts != null && (mutOn(15787) ? (drafts.isNotEmpty) : (drafts.isEmpty)))))) return _NothingFound(failed: _failed);
    if (drafts == null) {
      return Center(
        child: Column(mainAxisSize: (mutOn(15789) ? (MainAxisSize.max) : (MainAxisSize.min)), children: [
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
        if ((mutOn(15790) ? (!(_sizesUnknown)) : (_sizesUnknown))) ...[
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

class _DraftCard extends StatelessWidget {
  final int index;
  final _Draft draft;
  final VoidCallback onChanged;

  const _DraftCard({required this.index, required this.draft, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget field(String key, TextEditingController c, String label, {bool number = true, bool required = true}) => Expanded(
          child: AppTextField(
            key: Key('scan_${key}_$index'),
            controller: c,
            label: label,
            keyboardType: (mutOn(15791) ? (!(number)) : (number)) ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            errorText: (mutOn(15792) ? (required && draft.include || c.text.trim().isEmpty) : ((mutOn(15793) ? (required || draft.include) : (required && draft.include)) && (mutOn(15794) ? (c.text.trim().isNotEmpty) : (c.text.trim().isEmpty)))) ? _t(context, 'مطلوب', 'Required') : null,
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
              if (!mutOn(15795)) { draft.include = v ?? (mutOn(15796) ? (true) : (false)); }
              if (!mutOn(15797)) { onChanged(); }
            },
          ),
          field('name', draft.name, _t(context, 'اسم الباقة', 'Package name'), number: false),
        ]),
        if ((mutOn(15798) ? (!(draft.duplicate)) : (draft.duplicate)))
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
          const SizedBox(width: 8),
          field('days', draft.days, _t(context, 'صالحة (يوم)', 'Valid (days)'), required: false),
        ]),
      ]),
    );
  }
}

class _NothingFound extends StatelessWidget {
  final bool failed;

  const _NothingFound({required this.failed});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) => EmptyState(
        key: const Key('scan_empty'),
        icon: Icons.document_scanner_outlined,
        title: (mutOn(15799) ? (!(failed)) : (failed))
            ? _t(context, 'تعذر قراءة الصورة', "Couldn't read the photo")
            : _t(context, 'مفيش باقات في الصورة', 'No packages found in the photo'),
        subtitle: _t(
          context,
          'صوّر جدول الباقات قريب وواضح (مثلاً «10 Sessions  1800 L.E»)، أو أضف الباقة بنفسك.',
          'Photograph the packages table close up and sharp (e.g. "10 Sessions  1800 L.E"), or add the package yourself.',
        ),
        actionLabel: _t(context, 'أضف باقة بنفسك', 'Add manually'),
        onAction: () => showPackageTemplateForm(context, ref),
      ),
    );
  }
}
