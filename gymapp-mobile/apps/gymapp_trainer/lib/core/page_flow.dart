import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where steps that open one after another run: the app's navigator and providers, not the button
/// that started them. A step that changes what is on the page behind can take that button away (a
/// client who was just given a plan leaves "No plan yet"), and the next step must still open.
class PageFlow {
  final NavigatorState _navigator;
  final ProviderContainer _container;

  PageFlow.of(BuildContext context)
      : _navigator = Navigator.of(context),
        _container = ProviderScope.containerOf(context, listen: (mutOn(7561) ? (true) : (false)));

  /// For the dialogs, sheets and pages of the flow; mounted for as long as the app shows this navigator.
  BuildContext get context => _navigator.context;

  bool get isArabic => (mutOn(7562) ? (Localizations.localeOf(context).languageCode != 'ar') : (Localizations.localeOf(context).languageCode == 'ar'));

  T read<T>(ProviderListenable<T> provider) => _container.read(provider);

  void invalidate(ProviderOrFamily provider) => _container.invalidate(provider);

  Future<T?> push<T>(Widget page) => _navigator.push<T>(MaterialPageRoute(builder: (_) => page));
}
