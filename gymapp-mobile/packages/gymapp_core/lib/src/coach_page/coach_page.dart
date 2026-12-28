/// A coach as their clients meet them: the server's `TrainerDto`, without what is the gym's own.
class CoachPage {
  final String trainerId;
  final String name;
  final String? photoUrl;

  /// A word about themselves; null until they write one.
  final String? bio;
  final List<String> specialities;

  const CoachPage({required this.trainerId, required this.name, this.photoUrl, this.bio, this.specialities = const []});

  factory CoachPage.fromJson(Map<String, dynamic> json) => CoachPage(
        trainerId: '${json['trainerId']}',
        name: [json['firstName'], json['lastName']].whereType<String>().join(' ').trim(),
        photoUrl: _text(json['profilePhotoUrl']),
        bio: _text(json['bio']),
        specialities: [
          for (final s in json['specializations'] as List? ?? const [])
            if (_text(s) case final speciality?) speciality,
        ],
      );

  static String? _text(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;

  /// Specialities as somebody types them on one line: «نزول وزن، تأهيل» or "fat loss, rehab".
  static List<String> specialitiesFrom(String typed) =>
      [for (final part in typed.split(RegExp('[,،\n]'))) if (part.trim().isNotEmpty) part.trim()];
}
