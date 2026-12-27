import 'package:flutter/material.dart';

/// Material's trend arrows, drawn the same way in Arabic as in English.
///
/// `Icons.trending_up` turns round in Arabic, but the app's charts run left to right in both
/// languages: next to them the turned arrow reads as a fall. Use these instead.
abstract final class TrendIcons {
  static const up = IconData(0xe67f, fontFamily: 'MaterialIcons');
  static const upOutlined = IconData(0xf462, fontFamily: 'MaterialIcons');
  static const upRounded = IconData(0xf0254, fontFamily: 'MaterialIcons');
  static const down = IconData(0xe67d, fontFamily: 'MaterialIcons');
}
