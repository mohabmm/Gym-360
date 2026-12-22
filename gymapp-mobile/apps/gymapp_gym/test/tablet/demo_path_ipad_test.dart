import 'package:flutter/material.dart';
import 'package:gymapp_gym/features/auth/presentation/screens/login_screen.dart';

import '../helpers/demo_path.dart';
import '../helpers/phone.dart';

/// The desk also runs on an iPad at the front desk, which the receptionist turns either way.
/// Every demo-path screen and the sign-in page on three iPads, standing up and on their side,
/// in Arabic and English. A row that runs off the screen fails the test.
void main() {
  testScreensFitPhones(
    {...demoPathScreens, 'login': () => const LoginScreen()},
    overrides: demoPathOverrides,
    sizes: ipadSizes,
  );
}
