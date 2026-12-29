import 'package:flutter/material.dart';

import '../network/api_exceptions.dart';
import '../network/connection_error_text.dart';
import '../widgets/app_text_field.dart';
import '../widgets/first_problem.dart';
import 'password_change.dart';
import 'password_helper.dart';

/// What is typed to change a password and how sending it went: behind "change my password" in
/// settings and "choose a new password" after the sign-in.
class PasswordForm extends ChangeNotifier {
  final _key = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();

  /// The new one is typed twice.
  final bool typesItTwice;

  /// Whom to ask when they forgot the current one.
  final PasswordHelper helper;

  /// The current one, when they typed it a moment ago; null shows a field for it.
  String? _known;

  bool _isSaving = false;
  Object? _refusal;

  PasswordForm({this.typesItTwice = false, this.helper = PasswordHelper.reception, String? knownCurrent}) : _known = knownCurrent;

  bool get isSaving => _isSaving;

  /// The last try got no answer: the password may be changed already.
  bool get mayBeChanged => switch (_refusal) {
        ApiException(errorCode: ConnectionErrorText.timeoutCode || ConnectionErrorText.networkCode) => true,
        _ => false,
      };

  String get _currentText => _known ?? _current.text;

  /// Sends what is typed with [save]. True once the server took it; otherwise the form says why.
  Future<bool> send(Future<void> Function(PasswordChange) save) async {
    if (_isSaving || !_key.currentState!.validateInView()) return false;
    _show(isSaving: true);
    try {
      await save(PasswordChange(current: _currentText, next: _next.text));
      _show(isSaving: false);
      return true;
    } catch (e) {
      if (e is ApiException && e.errorCode == ApiException.wrongPasswordCode) _known = null;
      _show(isSaving: false, refusal: e);
      return false;
    }
  }

  bool _isGone = false;

  void _show({required bool isSaving, Object? refusal}) {
    if (_isGone) return;
    _isSaving = isSaving;
    _refusal = refusal;
    notifyListeners();
  }

  @override
  void dispose() {
    _isGone = true;
    for (final field in [_current, _next, _again]) {
      field.dispose();
    }
    super.dispose();
  }
}

/// The fields of a [PasswordForm], and under them why the server refused.
class PasswordFormFields extends StatelessWidget {
  final PasswordForm form;

  const PasswordFormFields({super.key, required this.form});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: form,
        builder: (context, _) => Form(
          key: form._key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _fields(_Words(context, form.helper)),
          ),
        ),
      );

  List<Widget> _fields(_Words words) {
    final refusal = form._refusal;
    return [
      if (form._known == null) ...[
        AppPasswordField(
          label: words.t('كلمة المرور الحالية', 'Current password'),
          controller: form._current,
          validator: (typed) => (typed ?? '').isEmpty ? words.t('اكتب كلمة المرور الحالية', 'Type your current password') : null,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
      ],
      AppPasswordField(
        label: words.t('كلمة المرور الجديدة', 'New password'),
        controller: form._next,
        validator: (typed) => _checkNext(typed ?? '', words),
        textInputAction: form.typesItTwice ? TextInputAction.next : TextInputAction.done,
      ),
      if (form.typesItTwice) ...[
        const SizedBox(height: 12),
        AppPasswordField(
          label: words.t('اكتبها تاني', 'Type it again'),
          controller: form._again,
          validator: (typed) => typed == form._next.text ? null : words.t('مش زي اللي فوق', 'Not the same as above'),
          textInputAction: TextInputAction.done,
        ),
      ],
      if (refusal != null) ...[
        const SizedBox(height: 12),
        Text(form.mayBeChanged ? words.mayBeChanged : words.refusal(refusal), style: TextStyle(color: Theme.of(words.context).colorScheme.error)),
      ],
    ];
  }

  String? _checkNext(String next, _Words words) {
    if (next.length < 8) return words.t('8 حروف أو أرقام على الأقل', 'At least 8 characters');
    return next == form._currentText ? words.notChanged : null;
  }
}

class _Words {
  final BuildContext context;
  final PasswordHelper helper;

  const _Words(this.context, this.helper);

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';
  String t(String ar, String en) => _isArabic ? ar : en;

  String get notChanged => t('اختار كلمة مرور غير الحالية', 'Choose one that is not the current one');

  String get mayBeChanged => t(
        'النت فصل قبل ما الرد يوصل، وممكن تكون كلمة المرور اتغيّرت فعلاً. لما النت يرجع، الحفظ تاني هيأكد.',
        'The connection dropped before the answer came, and the password may be changed already. '
            'Save again once you are back online to make sure.',
      );

  String refusal(Object error) =>
      ConnectionErrorText.of(error, isArabic: _isArabic) ??
      switch (error is ApiException ? error.errorCode : null) {
        ApiException.wrongPasswordCode =>
          '${t('كلمة المرور الحالية مش صح.', 'The current password is not right.')} ${helper.text(isArabic: _isArabic)}',
        ApiException.samePasswordCode => notChanged,
        ApiException.sharedPasswordCode => t(
            'دي كلمة المرور اللي الكل بيبدأ بيها. اختار واحدة انت بس اللي عارفها.',
            'This is the password everybody starts with. Choose one only you know.',
          ),
        'VALIDATION_ERROR' => t(
            'كلمة المرور الجديدة ضعيفة. اختار واحدة أطول.',
            'The new password is too weak. Choose a longer one.',
          ),
        _ => t('ماقدرناش نغيّر كلمة المرور. جرّب تاني.', 'Could not change the password. Try again.'),
      };
}
