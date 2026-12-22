import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_core/gymapp_core.dart';

void main() {
  test('the profile endpoint spelling becomes the sign-in spelling', () {
    expect(roleClaim('GymStaff'), 'staff');
    expect(roleClaim('GymOwner'), 'owner');
    expect(roleClaim('Trainer'), 'trainer');
    expect(roleClaim('Trainee'), 'trainee');
    expect(roleClaim('PlatformAdmin'), 'admin');
  });

  test('the sign-in spelling and the older underscore spelling stay what they mean', () {
    expect(roleClaim('staff'), 'staff');
    expect(roleClaim('owner'), 'owner');
    expect(roleClaim('gym_staff'), 'staff');
    expect(roleClaim('gym_owner'), 'owner');
    expect(roleClaim(' Admin '), 'admin');
  });

  test('a role nobody knows is only lower-cased, never turned into staff', () {
    expect(roleClaim('Auditor'), 'auditor');
    expect(roleClaim(''), '');
  });
}
