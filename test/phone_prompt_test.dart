import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simulizi/app_state.dart';
import 'package:simulizi/custom_code/ui/phone_prompt.dart';
import 'package:simulizi/flutter_flow/internationalization.dart';

void main() {
  setUpAll(() {
    FlutterSecureStorage.setMockInitialValues({});
    FFAppState().secureStorage = const FlutterSecureStorage();
  });

  test('Tanzanian numbers normalise like the server does', () {
    for (final raw in ['0712345678', '712345678', '255712345678', '+255 712 345 678', '00255712345678', '0712-345-678']) {
      expect(PhoneNumber.normalize(raw), '255712345678', reason: raw);
    }
  });

  test('foreign numbers need a country code', () {
    expect(PhoneNumber.normalize('+254 712 345 678'), '+254712345678');
    expect(PhoneNumber.normalize('0044 7911 123456'), '+447911123456');
  });

  test('rejects what is not a phone number', () {
    for (final raw in ['', '0712', '0512345678', '07123456789', 'abc', '+255 512 345 678', '+12']) {
      expect(PhoneNumber.normalize(raw), isNull, reason: raw);
    }
  });

  test('guesses the mobile-money network', () {
    expect(PhoneNumber.network('255754000000'), 'M-Pesa');
    expect(PhoneNumber.network('255680000000'), 'Airtel Money');
    expect(PhoneNumber.network('+254712345678'), isNull);
    expect(PhoneNumber.network(null), isNull);
  });

  Future<List<bool>> openForPayment(WidgetTester tester) async {
    final results = <bool>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await PhonePrompt.ensureForPayment(context)),
          child: const Text('buy'),
        ),
      ),
    ));
    await tester.tap(find.text('buy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return results;
  }

  testWidgets('payment continues without a prompt when a number is on file', (tester) async {
    FFAppState().phonenumber = '255712345678';
    addTearDown(() => FFAppState().phonenumber = '');
    final results = await openForPayment(tester);
    expect(find.byType(PhonePromptSheet), findsNothing);
    expect(results, [true]);
  });

  testWidgets('payment stops when the prompt is cancelled, and a bad number is explained', (tester) async {
    FFAppState().phonenumber = '';
    final results = await openForPayment(tester);
    expect(find.byType(PhonePromptSheet), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '0712');
    await tester.tap(find.text(trs('phone_prompt_save')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(trs('phone_prompt_invalid')), findsOneWidget);
    expect(FFAppState().phonenumber, isEmpty);

    await tester.tap(find.text(trs('cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PhonePromptSheet), findsNothing);
    expect(results, [false]);
  });
}
