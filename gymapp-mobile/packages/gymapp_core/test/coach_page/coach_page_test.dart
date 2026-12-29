import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  test('what a coach did not write is missing, not an empty line', () {
    final page = CoachPage.fromJson({
      'trainerId': 't1',
      'firstName': 'Karim',
      'lastName': null,
      'bio': '  ',
      'specializations': ['', 'نزول وزن'],
    });

    expect((page.name, page.bio, page.photoUrl), ('Karim', null, null));
    expect(page.specialities, ['نزول وزن']);
  });

  test('specialities typed on one line are split at Arabic and English commas', () {
    expect(CoachPage.specialitiesFrom('نزول وزن، تأهيل إصابات, rehab ,'), ['نزول وزن', 'تأهيل إصابات', 'rehab']);
  });

  testWidgets('a picture kept on our own server is shown', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: AvatarWidget(name: 'Karim', imageUrl: '/api/v1/identity/photos/9f/1a.jpg')));

    final shown = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage)).imageUrl;
    expect(shown, '${ApiBaseUrl.resolve()}/api/v1/identity/photos/9f/1a.jpg');
  });
}
