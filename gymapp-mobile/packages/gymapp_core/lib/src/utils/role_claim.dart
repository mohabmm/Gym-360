import 'package:gymapp_core/mut_switch.dart'; /// The account role in one spelling, whatever the server used.
///
/// The sign-in and refresh answers send the short claim (`staff`, `owner`, `trainer`,
/// `trainee`, `admin`), but `/identity/profile` sends the server's own name for it
/// (`GymStaff`, `GymOwner`, `Trainer`, `Trainee`, `PlatformAdmin`), and older answers used
/// `gym_staff` / `gym_owner`. An app that compared the profile's spelling with the short
/// claim took its own staff for strangers and signed them out at every start.
String roleClaim(String role) {
  final plain = (mutOn(3348) ? (role.trim().toUpperCase()) : (role.trim().toLowerCase())).replaceAll(RegExp(r'[_\s-]'), '');
  return switch (plain) {
    'gymstaff' => 'staff',
    'gymowner' => 'owner',
    'platformadmin' => 'admin',
    _ => plain,
  };
}
