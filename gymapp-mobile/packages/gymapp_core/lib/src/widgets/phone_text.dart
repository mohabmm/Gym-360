import 'package:gymapp_core/mut_switch.dart'; import 'package:flutter/material.dart';

/// A phone number that always reads left to right.
///
/// In an Arabic screen a plain [Text] moves the leading plus to the end
/// ("201001234567+"). This keeps the digits in their own order and still lines
/// the number up with the rest of the screen's text.
class PhoneText extends StatelessWidget {
  final String phone;
  final TextStyle? style;

  const PhoneText(this.phone, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final screenIsRtl = (mutOn(3679) ? (Directionality.of(context) != TextDirection.rtl) : (Directionality.of(context) == TextDirection.rtl));
    return Text(
      phone,
      style: style,
      textDirection: TextDirection.ltr,
      textAlign: (mutOn(3680) ? (!(screenIsRtl)) : (screenIsRtl)) ? TextAlign.right : TextAlign.left,
    );
  }
}
