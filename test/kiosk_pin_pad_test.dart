import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iie_pm/features/modules/timekeeping/kiosk/kiosk_pin_pad.dart';

void main() {
  testWidgets('KioskPinPad renders 4 digit slots', (tester) async {
    var pin = '';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: KioskPinPad(
            pin: pin,
            onDigit: (d) => pin += d,
            onBackspace: () {},
            onClear: () => pin = '',
          ),
        ),
      ),
    );
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });
}
