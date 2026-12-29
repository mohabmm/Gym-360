import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gymapp_core/gymapp_core.dart';

import '../../../../core/close_screen.dart';
import '../../../../core/desk_ui.dart';
import '../../../../core/error_text.dart';
import '../../../../core/providers.dart';
import '../../../../core/router.dart';
import '../../../billing/presentation/package_numbers.dart';

/// The gym as the server keeps it: what this page does not show (its website, its place on the map)
/// goes back exactly as it came.
final _gymAsKeptProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) => ref.watch(apiClientProvider).get(
      ApiEndpoints.gymById(GymId(ref.watch(currentGymIdProvider))),
      parser: (data) => Map<String, dynamic>.from(data as Map),
    ));

/// What the server writes for an address nobody has filled in yet.
const _noStreet = 'TBD';

/// The gym's name, phone, email and address, as its members see them. Owner and manager only.
class EditGymScreen extends ConsumerWidget {
  const EditGymScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'بيانات الجيم' : 'Gym details')),
      body: TabletBody(
        child: ref.watch(_gymAsKeptProvider).when(
              data: (gym) => _GymForm(gym),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => AppErrorWidget(
                message: isArabic ? 'خطأ في التحميل' : 'Error loading gym',
                onRetry: () => ref.invalidate(_gymAsKeptProvider),
              ),
            ),
      ),
    );
  }
}

class _GymForm extends ConsumerStatefulWidget {
  final Map<String, dynamic> gym;

  const _GymForm(this.gym);

  @override
  ConsumerState<_GymForm> createState() => _GymFormState();
}

class _GymFormState extends ConsumerState<_GymForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _address = _part('address');
  late final Map<String, dynamic> _contact = _part('contact');
  late final _hasAddress = _address['street'] != _noStreet;
  late final _name = TextEditingController(text: widget.gym['name'] as String?);
  late final _phone = TextEditingController(text: _contact['phone'] as String?);
  late final _email = TextEditingController(text: _contact['email'] as String?);
  late final _street = TextEditingController(text: _hasAddress ? _address['street'] as String? : null);
  late final _city = TextEditingController(text: _hasAddress ? _address['city'] as String? : null);
  bool _saving = false;
  String? _problem;

  Map<String, dynamic> _part(String key) => Map<String, dynamic>.from(widget.gym[key] as Map? ?? const {});

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String _t(String ar, String en) => _isArabic ? ar : en;

  @override
  void dispose() {
    for (final box in [_name, _phone, _email, _street, _city]) {
      box.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> get _changed => {
        'name': _name.text.trim(),
        'contact': {..._contact, 'phone': PackageNumbers.western(_phone.text), 'email': _email.text.trim()},
        if (_street.text.trim().isNotEmpty)
          'address': {
            'state': '',
            'zipCode': '',
            'country': 'Egypt',
            ..._address,
            'street': _street.text.trim(),
            'city': _city.text.trim(),
          },
      };

  Future<void> _save() async {
    if (!_form.currentState!.validateInView()) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final gym = ApiEndpoints.gymById(GymId(ref.read(currentGymIdProvider)));
    setState(() {
      _saving = true;
      _problem = null;
    });
    try {
      await ref.read(apiClientProvider).put<void>(gym, data: _changed, parser: (_) {});
      container.invalidate(activeGymProvider);
      if (mounted) closeScreen(context, fallback: RoutePaths.gymProfile);
    } catch (e) {
      if (mounted) setState(() => _problem = staffErrorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? typed) => (typed ?? '').trim().isEmpty ? _t('مطلوب', 'Required') : null;

  /// The city goes with the street: the address is saved whole or not at all.
  String? _cityWanted(String? typed) => _street.text.trim().isEmpty ? null : _required(typed);

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_saving,
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            AppTextField(controller: _name, label: _t('اسم الجيم', 'Gym name'), validator: _required),
            const SizedBox(height: 16),
            AppTextField(
              controller: _phone,
              label: _t('رقم التليفون', 'Phone'),
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              validator: _required,
            ),
            const SizedBox(height: 16),
            AppTextField(
              controller: _email,
              label: _t('البريد الإلكتروني', 'Email'),
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              validator: _required,
            ),
            const SizedBox(height: 16),
            AppTextField(controller: _street, label: _t('العنوان', 'Street address')),
            const SizedBox(height: 16),
            AppTextField(controller: _city, label: _t('المدينة', 'City'), validator: _cityWanted),
            if (_problem case final problem?) FormProblem(problem),
            const SizedBox(height: 24),
            AppButton(text: _t('حفظ', 'Save'), isLoading: _saving, onPressed: _save),
          ]),
        ),
      );
}
