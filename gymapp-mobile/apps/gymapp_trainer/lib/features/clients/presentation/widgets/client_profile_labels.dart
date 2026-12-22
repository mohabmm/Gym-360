/// The server sends a client's level and gender as English words ("Intermediate", "Male").
/// These show them in the coach's language; an unknown value is shown as it came.
String fitnessLevelLabel(String value, bool isArabic) => switch (value.trim().toLowerCase()) {
      'beginner' => isArabic ? 'مبتدئ' : 'Beginner',
      'intermediate' => isArabic ? 'متوسط' : 'Intermediate',
      'advanced' => isArabic ? 'متقدم' : 'Advanced',
      _ => value,
    };

String genderLabel(String value, bool isArabic) => switch (value.trim().toLowerCase()) {
      'male' => isArabic ? 'ذكر' : 'Male',
      'female' => isArabic ? 'أنثى' : 'Female',
      _ => value,
    };
