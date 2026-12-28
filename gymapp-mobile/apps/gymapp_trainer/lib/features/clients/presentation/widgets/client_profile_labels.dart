/// The server sends a client's level as an English word ("Intermediate"). This shows it in the
/// coach's language; an unknown value is shown as it came.
String fitnessLevelLabel(String value, bool isArabic) => switch (value.trim().toLowerCase()) {
      'beginner' => isArabic ? 'مبتدئ' : 'Beginner',
      'intermediate' => isArabic ? 'متوسط' : 'Intermediate',
      'advanced' => isArabic ? 'متقدم' : 'Advanced',
      _ => value,
    };
