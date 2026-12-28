import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/widgets.dart';

/// Arabic-first labels for the coach's voice report (trainer and trainee apps).
class VoiceNoteStrings {
  final bool isArabic;

  const VoiceNoteStrings({required this.isArabic});

  factory VoiceNoteStrings.of(BuildContext context) =>
      VoiceNoteStrings(isArabic: (mutOn(3438) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar')));

  String _r(String ar, String en) => (mutOn(3439) ? (!(isArabic)) : (isArabic)) ? ar : en;

  String get title => _r('تقرير الكابتن بالصوت', "Coach's voice report");
  String coachTitle(String? name) => name == null || (mutOn(3442) ? (name.trim().isNotEmpty) : (name.trim().isEmpty))
      ? title
      : _r('تقرير كابتن $name بالصوت', "Coach $name's voice report");
  String get listen => _r('اسمع', 'Listen');
  String get pause => _r('إيقاف مؤقت', 'Pause');
  String get loadFailed => _r('مش قادرين نشغّل التسجيل دلوقتي', "Couldn't play the recording right now");
  String get retry => _r('حاول تاني', 'Try again');
  String get textTitle => _r('مكتوب', 'As text');
  String get textPending => _r('النص لسه بيتجهز', 'The text is on its way');
  String get textMissing => _r('الكابتن لسه ماكتبش النص، اسمع التسجيل', 'No text yet, listen to the recording');

  // Trainer app.
  String get recordTitle => _r('سجّل تقرير الحصة بالصوت', 'Record a voice report');
  String get recordHint => _r(
      'قول للمتدرب عمل إيه النهارده وإيه المطلوب المرة الجاية. هيسمعه ويقراه مكتوب في صفحة الحصة.',
      'Tell your client what they did today and what comes next. They hear it and read it as text on the session page.');
  String get start => _r('ابدأ التسجيل', 'Start recording');
  String get stop => _r('وقّف وابعت', 'Stop and send');
  String get cancel => _r('إلغاء', 'Cancel');
  String get recordAgain => _r('سجّل من جديد', 'Record again');
  String get sending => _r('بنبعت التسجيل...', 'Sending...');
  String get sent => _r('اتبعت للمتدرب', 'Sent to your client');
  String get sendFailed => _r('التسجيل ماتبعتش، جرب تاني', "The recording wasn't sent, try again");
  String get sendAgain => _r('ابعت نفس التسجيل تاني', 'Send the same recording again');
  String get micDenied => _r('محتاجين إذن المايك علشان نسجل', 'Microphone permission is needed to record');
  String get micFailed => _r('المايك ماشتغلش. اقفل أي تطبيق تاني بيستخدمه وجرب تاني.',
      "The microphone didn't start. Close any other app using it and try again.");
  String get notSentYet => _r('التسجيل ده لسه ماتبعتش للمتدرب.', "This recording hasn't been sent to your client yet.");
  String get editText => _r('عدّل النص', 'Edit text');
  String get typeText => _r('اكتب النص', 'Type the text');
  String get save => _r('احفظ', 'Save');
  String get saved => _r('اتحفظ', 'Saved');
  String get textHint => _r('اكتب ملخص الحصة هنا', 'Write the session summary here');
  String get noKeyNote => _r(
      'تحويل الصوت لنص مش متفعّل على السيرفر لسه. المتدرب هيسمع التسجيل، وتقدر تكتب النص بنفسك.',
      "Speech to text isn't set up on the server yet. Your client can listen, and you can type the text.");
  String get failedNote => _r('ماقدرناش نحوّل الصوت لنص.', "We couldn't turn the audio into text.");
  String get transcribeAgain => _r('حوّل لنص تاني', 'Turn into text again');
  String get toExercises => _r('حوّله لتمارين', 'Turn into exercises');
  String get toExercisesHint => _r('هتراجع التمارين الأول. مفيش حاجة هتظهر للمتدرب غير لما تأكد.',
      'You review the exercises first. Your client sees nothing until you confirm.');
  String get openAction => _r('تقرير بالصوت', 'Voice report');

  String duration(int seconds) {
    final m = (mutOn(3443) ? (seconds * 60) : (seconds ~/ (mutOn(3444) ? (61) : (60))));
    final s = ((mutOn(3445) ? (seconds * 60) : (seconds % (mutOn(3446) ? (61) : (60))))).toString().padLeft((mutOn(3447) ? (3) : (2)), '0');
    return '$m:$s';
  }
}
