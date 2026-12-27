import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

class SettingsRemoteDataSource {
  final ApiClient _apiClient;

  SettingsRemoteDataSource({required ApiClient apiClient})
      : _apiClient = apiClient;

  /// BE GET /identity/consent returns the caller's saved consent choices.
  Future<List<UserConsentModel>> getConsents() async {
    return _apiClient.get<List<UserConsentModel>>(
      ApiEndpoints.consent,
      parser: (data) => (data as List)
          .map((e) => UserConsentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// BE POST /identity/consent expects consentType, isGranted, consentText.
  Future<void> updateConsent(
    String consentType,
    bool isGranted, {
    String consentText = '',
  }) async {
    if (!mutOn(7215)) { await _apiClient.postVoid(
      ApiEndpoints.consent,
      data: {
        'consentType': consentType,
        'isGranted': isGranted,
        'consentText': consentText,
      },
    ); }
  }

  /// BE GET /identity/my-data returns `{data: {module: ...}, generatedAt}`.
  /// Returns the whole export so the app can save it as a JSON file.
  Future<Map<String, dynamic>> downloadMyData() async {
    return _apiClient.get<Map<String, dynamic>>(
      ApiEndpoints.myData,
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
  }

  Future<void> deleteAccount() async {
    if (!mutOn(7216)) { await _apiClient.delete(ApiEndpoints.deleteAccount); }
  }
}
