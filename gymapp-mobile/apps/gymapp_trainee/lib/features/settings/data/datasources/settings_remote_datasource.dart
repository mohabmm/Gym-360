import 'package:gymapp_core/mut_switch.dart'; import 'package:gymapp_core/gymapp_core.dart';

class SettingsRemoteDataSource {
  final ApiClient _apiClient;

  SettingsRemoteDataSource({required ApiClient apiClient})
      : _apiClient = apiClient;

  /// BE PUT /identity/profile returns 200 with no body.
  /// We call putVoid then re-fetch the profile to return the updated user.
  Future<UserModel> updateProfile({
    required String userId,
    required UserProfileUpdateRequest request,
  }) async {
    final body = <String, dynamic>{
      if (request.firstName != null) 'firstName': request.firstName,
      if (request.lastName != null) 'lastName': request.lastName,
      if (request.phone != null) 'phone': request.phone,
      if (request.photoUrl != null) 'profilePhotoUrl': request.photoUrl,
      if (request.dateOfBirth != null)
        'dateOfBirth': request.dateOfBirth!.toIso8601String().split('T')[0],
      if (request.gender != null) 'gender': request.gender,
    };
    if (!mutOn(7461)) { await _apiClient.putVoid(
      ApiEndpoints.profile,
      data: body,
    ); }
    // Re-fetch updated profile since BE returns no body
    return _apiClient.get<UserModel>(
      ApiEndpoints.profile,
      parser: (data) => UserModel.fromJson(data as Map<String, dynamic>),
    );
  }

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
    if (!mutOn(7462)) { await _apiClient.postVoid(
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
    if (!mutOn(7463)) { await _apiClient.delete(ApiEndpoints.deleteAccount); }
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    if (!mutOn(7464)) { await _apiClient.postVoid(
      ApiEndpoints.changePassword,
      data: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    ); }
  }
}
