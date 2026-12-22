import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymapp_trainer/features/clients/presentation/widgets/client_whatsapp_button.dart';

/// With in-app chat off the client page had no way to reach the client.
void main() {
  Widget host(String? phone, List<Uri> opened) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(actions: [
            ClientWhatsAppButton(
              phone: phone,
              launch: (link) async {
                opened.add(link);
                return true;
              },
            ),
          ]),
        ),
      );

  testWidgets('a client with a mobile number gets a WhatsApp button that opens their chat', (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(host('010 1234 5678', opened));

    await tester.tap(find.byKey(const ValueKey('client-whatsapp')));

    expect(opened.single.host, 'wa.me');
    expect(opened.single.path, '/201012345678');
  });

  testWidgets('no usable number: no button', (tester) async {
    for (final phone in [null, '', '12']) {
      await tester.pumpWidget(host(phone, []));
      expect(find.byKey(const ValueKey('client-whatsapp')), findsNothing);
    }
  });
}
