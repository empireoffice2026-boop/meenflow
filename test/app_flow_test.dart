import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/app_services.dart';
import 'package:meenflow/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_cloud.dart';

late AppServices app;
late FakePhone phone;

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  phone = FakePhone(demoServer());
  app = AppServices(phone);
  await tester.pumpWidget(app.provide(const MeenFlowApp()));
  await tester.pumpAndSettle();
}

Future<void> signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.widgetWithText(TextFormField, 'Email'), email);
  await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'), password);
  await tester.ensureVisible(find.text('Sign In'));
  await tester.tap(find.text('Sign In'));
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
      of: find.byType(NavigationBar), matching: find.byTooltip(label)));
  await tester.pumpAndSettle();
}

/// The default test font is far wider than Roboto and reports false overflows.
Future<void> loadRoboto() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('$dir/Roboto-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  setUpAll(loadRoboto);

  testWidgets('wrong password stays on login', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test', 'wrong-one');
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('salesperson bills only own stock and sees no profit',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test', 'test-pass');
    expect(find.text('Profit & Commission'), findsNothing);
    expect(find.text('Accept Vehicle'), findsNothing);
    expect(find.text('Return Unsold'), findsOneWidget);

    await tester.tap(find.text('New Bill'));
    await tester.pumpAndSettle();
    expect(find.text('Generate Bill'), findsOneWidget);
    expect(find.textContaining('King Fish'), findsWidgets);
    expect(find.textContaining('Mackerel'), findsNothing);

    Future<void> fill(String label, String v) =>
        tester.enterText(find.widgetWithText(TextFormField, label), v);
    await fill('3. Weight (kg)', '300');
    await fill('4. Rate ₹/kg', '600');
    await fill('Boxes', '99');
    await tester.ensureVisible(find.text('Generate Bill'));
    await tester.tap(find.text('Generate Bill'));
    await tester.pumpAndSettle();
    expect(app.billing.invoices, isEmpty);

    await fill('Boxes', '3');
    await tester.tap(find.text('Generate Bill'));
    await tester.pumpAndSettle();
    expect(app.billing.invoices.single.invoiceNumber, 'MF-R-1001');
    expect(app.market.allocations.firstWhere((a) => a.id == 'a1').soldBoxes, 3);
  });

  testWidgets('payment picked from suggestions reduces the balance',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test', 'test-pass');
    await app.billing.recordSale(
      allocation: app.market.allocations.firstWhere((a) => a.id == 'a1'),
      customerName: 'Metro Fish Traders → Metro Branch 1',
      weightKg: 10,
      boxes: 1,
      ratePerKg: 600,
      paymentMode: 'Credit',
    );
    await tester.pumpAndSettle();
    await openTab(tester, 'Ledger');
    await tester.tap(find.widgetWithText(TextField, 'Customer Name'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Customer Name'), 'metro');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Metro Fish Traders → Metro Branch 1'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Paid (₹)'), '1000');
    await tester.tap(find.text('Record Payment'));
    await tester.pumpAndSettle();
    expect(app.billing.customerBalances.values.single, 5000);

    await tester.tap(find.text('Ledger Reports'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5,000.00'), findsOneWidget);
  });

  testWidgets('owner can open every tab on a phone without layout errors',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test', 'test-pass');
    expect(find.text('Test Fish Co'), findsOneWidget);
    expect(find.text('Profit & Commission'), findsOneWidget);
    for (final t in [
      'LR',
      'Intake',
      'Billing',
      'Masters',
      'Crates',
      'Ledger',
      'Roles',
      'Flow'
    ]) {
      await openTab(tester, t);
      expect(tester.takeException(), isNull, reason: t);
    }
  });

  testWidgets('a login without access sees nothing but the notice',
      (tester) async {
    await pumpApp(tester);
    phone.server.passwords['new@x.test'] = (uid: 'new', password: 'test-pass');
    await signIn(tester, 'new@x.test', 'test-pass');
    expect(find.textContaining('does not have access'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('a refused bill is shown and can be deleted after asking',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test', 'test-pass');
    phone.online = false;
    await app.billing.recordSale(
      allocation: app.market.allocations.firstWhere((a) => a.id == 'a1'),
      customerName: 'Metro',
      weightKg: 10,
      boxes: 5,
      ratePerKg: 600,
      paymentMode: 'Cash',
    );
    phone.server.docs['allocations/a1']!['soldBoxes'] = 8;
    phone.online = true;
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('1 not accepted'));
    await tester.pumpAndSettle();
    expect(find.textContaining('MF-R-1001'), findsWidgets);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(app.queue.refused, hasLength(1));
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(app.queue.refused, isEmpty);
    expect(find.textContaining('not accepted'), findsNothing);
  });

  testWidgets('owner sees staff with their bill series and can disable them',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test', 'test-pass');
    await openTab(tester, 'Roles');
    expect(find.textContaining('Bills MF-R-'), findsOneWidget);
    // Two salespeople, but no button for the owner's own account.
    expect(find.text('Disable'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Disable').first);
    await tester.tap(find.text('Disable').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('(disabled)'), findsOneWidget);
  });
}
