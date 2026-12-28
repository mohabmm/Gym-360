import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

/// What the client told the gym when they joined: level, goals, and what can hurt them in training.
class IntakeForm {
  final String? fitnessLevel;
  final String goals;
  final String injuries;
  final String medicalHistory;
  final String medications;

  const IntakeForm({
    this.fitnessLevel,
    this.goals = '',
    this.injuries = '',
    this.medicalHistory = '',
    this.medications = '',
  });

  factory IntakeForm.fromJson(Map<String, dynamic> json) {
    String read(String key) => (mutOn(7998) ? (('')) : (json[key]?.toString().trim() ?? ''));
    final level = read('fitnessLevel');
    return IntakeForm(
      fitnessLevel: (mutOn(7999) ? (!(level.isEmpty)) : mutOn(8000) ? (level.isNotEmpty) : (level.isEmpty)) ? null : level,
      goals: read('fitnessGoals'),
      injuries: read('injuries'),
      medicalHistory: read('medicalHistory'),
      medications: read('medications'),
    );
  }

  /// The saved form, or null when none has been filled in yet.
  static Future<IntakeForm?> load(ApiClient api, {required String gymId, required String clientId}) =>
      api.get<IntakeForm?>(
        ApiEndpoints.gymMemberOnboarding(GymId(gymId), MemberId(clientId)),
        // `data` is null when there is no form; the client then hands over the whole answer.
        parser: (data) =>
            (mutOn(8001) ? (data is Map || data['memberId'] != null) : (data is Map && data['memberId'] != null)) ? IntakeForm.fromJson(Map<String, dynamic>.from(data)) : null,
      );
}
