import 'package:flutter/material.dart';

import 'net_status.dart';

/// What the line on top says: a trouble with what to do about it, or that it is over.
class NetNews {
  final IconData icon;
  final bool isGood;
  final String _ar;
  final String _en;

  const NetNews._(this._ar, this._en, {required this.icon, this.isGood = false});

  static const _noNetwork = NetNews._(
    'مفيش نت. افتح الواي فاي أو الداتا.',
    'No internet. Connect to Wi-Fi or mobile data.',
    icon: Icons.wifi_off_rounded,
  );

  static const _noInternet = NetNews._(
    'متوصّل بس النت مش شغال. جرّب شبكة تانية أو مكان إشارته أحسن.',
    'Connected, but there is no internet. Try another network or a spot with better signal.',
    icon: Icons.wifi_off_rounded,
  );

  static const _serverDown = NetNews._(
    'جيم 360 واقف دلوقتي. المشكلة من عندنا، وهيرجع لوحده.',
    "Gym 360 is down right now. The problem is on our side, and it will come back by itself.",
    icon: Icons.cloud_off_rounded,
  );

  static const _netIsBack = NetNews._('النت رجع.', 'Back online.', icon: Icons.wifi_rounded, isGood: true);

  static const _serverIsBack = NetNews._('جيم 360 رجع يشتغل.', 'Gym 360 is back.', icon: Icons.cloud_done_rounded, isGood: true);

  /// [now] is not [NetStatus.online].
  factory NetNews.trouble(NetStatus now) => switch (now) {
        NetStatus.noNetwork => _noNetwork,
        NetStatus.noInternet => _noInternet,
        NetStatus.serverDown || NetStatus.online => _serverDown,
      };

  /// What was wrong [before] is over.
  factory NetNews.over(NetStatus before) => before == NetStatus.serverDown ? _serverIsBack : _netIsBack;

  String words({required bool isArabic}) => isArabic ? _ar : _en;
}
