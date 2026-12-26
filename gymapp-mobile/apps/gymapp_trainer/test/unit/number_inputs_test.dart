import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/core/number_inputs.dart';

/// Number fields filtered to 0-9 dropped what an Arabic keyboard types (٠-٩) without a word.
void main() {
  String typed(String text, {int digits = 3, int decimals = 0, String before = ''}) =>
      NumberInputFormatter(digits: digits, decimals: decimals)
          .formatEditUpdate(TextEditingValue(text: before), TextEditingValue(text: text))
          .text;

  const whole = (digits: 3, decimals: 0);
  const kilos = (digits: 3, decimals: 2);
  final cases = <(String, ({int digits, int decimals}), String, String)>[
    ('Arabic-Indic digits become western ones', whole, '١٢', '12'),
    ('western digits stay as typed', whole, '45', '45'),
    ('the Arabic decimal mark is a point', kilos, '٢٢٫٥', '22.5'),
    ('a comma is a point too', kilos, '22,5', '22.5'),
    ('a whole-number field takes no decimal mark', whole, '١٢٫', ''),
    ('letters are refused, the field keeps what it had', whole, '12a', ''),
    ('more digits than the field holds are refused', whole, '١٢٣٤', ''),
  ];

  for (final (name, field, input, expected) in cases) {
    test(name, () => expect(typed(input, digits: field.digits, decimals: field.decimals), expected));
  }

  test('numbers are read whichever digits they were typed in', () {
    expect(parseWholeNumber(' ٣٠ '), 30);
    expect(parseDecimalNumber('٧٢٫٥'), 72.5);
    expect(parseWholeNumber('abc'), isNull);
  });

  testWidgets('a field with the formatter shows western digits when ٠-٩ are typed', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TextField(controller: controller, inputFormatters: const [NumberInputFormatter(decimals: 1)]),
      ),
    ));

    await tester.enterText(find.byType(TextField), '١٦٥');

    expect(controller.text, '165');
  });
}
