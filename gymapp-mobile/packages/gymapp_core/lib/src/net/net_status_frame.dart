import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import '../theme/surface_tones.dart';
import 'net_providers.dart';
import 'net_status.dart';
import 'net_status_words.dart';

/// Around the whole app, above its pages, windows and sheets: while Gym 360 cannot be reached, one
/// line on top says why and what to do. The page moves down for it, so nothing is covered and nothing
/// typed is lost; it goes by itself, after saying that all is well again.
class NetStatusFrame extends ConsumerStatefulWidget {
  final Widget child;

  const NetStatusFrame({super.key, required this.child});

  @override
  ConsumerState<NetStatusFrame> createState() => _NetStatusFrameState();
}

class _NetStatusFrameState extends ConsumerState<NetStatusFrame> {
  static const _goodNewsStays = Duration(seconds: 3);

  late final AppLifecycleListener _app;
  Timer? _goodNews;
  NetNews? _news;

  /// Kept while the line closes, so that it does not empty first.
  NetNews? _lastNews;

  @override
  void initState() {
    super.initState();
    final monitor = ref.read(netMonitorProvider.notifier);
    _app = AppLifecycleListener(onPause: monitor.appLeft, onResume: monitor.appBack);
    ref.listenManual(netMonitorProvider, _netChanged);
    // After the first frame: watching may change the status at once.
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? unawaited(monitor.watch()) : null);
  }

  @override
  void dispose() {
    _goodNews?.cancel();
    _app.dispose();
    super.dispose();
  }

  void _netChanged(NetStatus? before, NetStatus now) {
    _goodNews?.cancel();
    if (!now.isOnline) return _show(NetNews.trouble(now));
    _show(NetNews.over(before ?? now));
    _goodNews = Timer(_goodNewsStays, () => _show(null));
  }

  void _show(NetNews? news) => setState(() {
        _news = news;
        _lastNews = news ?? _lastNews;
      });

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: _news == null ? 0 : 1),
      duration: still ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      builder: (context, open, page) => Column(
        children: [
          ClipRect(
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: open,
              child: _lastNews == null || open == 0 ? null : _NetLine(_lastNews!),
            ),
          ),
          // A page of its own for a screen reader too: an open page hides what is drawn before it.
          Expanded(child: Semantics(container: true, explicitChildNodes: true, child: _RoomForClock(left: 1 - open, child: page!))),
        ],
      ),
      child: widget.child,
    );
  }
}

/// The phone's clock is on the line while the line is there, so the page keeps only the part of that
/// room which is [left].
class _RoomForClock extends StatelessWidget {
  final double left;
  final Widget child;

  const _RoomForClock({required this.left, required this.child});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    return MediaQuery(
      data: screen.copyWith(
        padding: screen.padding.copyWith(top: screen.padding.top * left),
        viewPadding: screen.viewPadding.copyWith(top: screen.viewPadding.top * left),
      ),
      child: child,
    );
  }
}

class _NetLine extends StatelessWidget {
  final NetNews news;

  const _NetLine(this.news);

  static const _good = Color(0xFF166534);

  Color _fill(BuildContext context) {
    if (news.isGood) return _good;
    return context.isDarkMode ? AppColors.grey700 : AppColors.grey900;
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.white, fontWeight: FontWeight.w600);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: _fill(context),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(news.icon, size: 18, color: AppColors.white),
                const SizedBox(width: 8),
                Flexible(child: Semantics(container: true, liveRegion: true, child: Text(news.words(isArabic: isArabic), style: style))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
