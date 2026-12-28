import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/desk_refresh.dart';
import '../../../core/providers.dart';
import '../../../core/router.dart';
import '../data/notices.dart';
import '../notice_place.dart';

/// Opens the page of a phone notice that was tapped, whether the tap started the app or found it
/// running, and moves the number on the bell when one comes while the app is open.
class NoticeTaps extends ConsumerStatefulWidget {
  final Widget child;

  const NoticeTaps({super.key, required this.child});

  @override
  ConsumerState<NoticeTaps> createState() => _NoticeTapsState();
}

class _NoticeTapsState extends ConsumerState<NoticeTaps> {
  late final StreamSubscription<Map<String, dynamic>> _notices;

  @override
  void initState() {
    super.initState();
    _notices = ref.read(fcmServiceProvider).onMessage.listen((_) => _arrived());
    // The tap that started the app came before anybody listened.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openTapped());
  }

  @override
  void dispose() {
    _notices.cancel();
    super.dispose();
  }

  void _arrived() {
    ref
      ..invalidate(noticesProvider)
      ..invalidate(unreadNoticesProvider);
    refreshAfterPackageChange(ref);
    _openTapped();
  }

  void _openTapped() {
    if (!mounted) return;
    final tapped = ref.read(fcmServiceProvider).takePendingTap();
    final place = ref.read(noticePlaceProvider)(tapped);
    if (place != null) unawaited(ref.read(routerProvider).push(place));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
