import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/print/receipts.dart';

import 'app_driver.dart';

/// Signing in, billing, payments and the owner's settings.
void main() {
  setUpAll(loadRoboto);

  Future<void> sell(String customer, {double kg = 10, String by = 'Credit'}) =>
      app.billing.recordSale(
        allocation: app.market.allocations.firstWhere((a) => a.id == 'a1'),
        customerName: customer,
        weightKg: kg,
        boxes: 1,
        ratePerKg: 600,
        paymentMode: by,
      );

  testWidgets('wrong password stays on login; Enter signs in', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test', 'wrong-one');
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'), 'test-pass');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Market Owner • Owner / Admin'), findsOneWidget);
  });

  testWidgets('salesperson bills only own stock and sees no profit',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
    expect(find.text('Profit & Commission'), findsNothing);
    expect(find.text('Accept Vehicle'), findsNothing);
    expect(find.text('My Stock'), findsOneWidget);
    expect(find.text('Return Unsold'), findsOneWidget);

    await press(tester, 'New Bill');
    // The only lot is chosen; the customer never is.
    expect(find.textContaining('10 boxes left • Min ₹560/kg'), findsOneWidget);
    await type(tester, 'Boxes', '99');
    await type(tester, 'Weight (kg)', '60');
    await type(tester, 'Rate ₹/kg', '562.5');
    expect(find.text('₹33,750.00'), findsOneWidget);
    await press(tester, 'Generate Bill');
    expect(app.billing.invoices, isEmpty);
    expect(find.text('Select the customer'), findsOneWidget);
    expect(find.text('Only 10 left'), findsOneWidget);

    await pick(tester, 'Customer', 'Metro Fish Traders');
    await type(tester, 'Boxes', '3');
    await type(tester, 'Rate ₹/kg', '500');
    await press(tester, 'Generate Bill');
    expect(app.billing.invoices, isEmpty, reason: 'below the bottom price');

    // 600 kg in 3 boxes is a slip, so the app asks.
    await type(tester, 'Rate ₹/kg', '562.5');
    await type(tester, 'Weight (kg)', '600');
    await press(tester, 'Generate Bill');
    await press(tester, 'Go back');
    expect(app.billing.invoices, isEmpty);

    await type(tester, 'Weight (kg)', '60');
    await press(tester, 'Generate Bill');
    final bill = app.billing.invoices.single;
    expect((
      bill.invoiceNumber,
      bill.customerName
    ), (
      'MF-R-1001',
      'Metro Fish Traders',
    ));
    expect(app.market.allocations.firstWhere((a) => a.id == 'a1').soldBoxes, 3);
    await press(tester, 'Metro Fish Traders');
    expect(find.text('Bill MF-R-1001'), findsOneWidget);
    expect(find.text('₹562.5 / kg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('salespeople do not see each other\'s bills', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
    await sell('Metro Fish Traders');
    await tester.pumpAndSettle();
    await openTab(tester, 'Billing');
    expect(find.text('My Bills (1)'), findsOneWidget);
    await signOut(tester);
    await signIn(tester, 'nizar@x.test');
    await openTab(tester, 'Billing');
    expect(find.text('My Bills (0)'), findsOneWidget);
    await signOut(tester);
    await signIn(tester, 'owner@x.test');
    await openTab(tester, 'Billing');
    expect(find.text('All Bills (1)'), findsOneWidget);
  });

  testWidgets('unsold boxes go back only after asking', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
    await press(tester, 'Return Unsold');
    await press(tester, 'Cancel');
    expect(app.market.allocations.first.availableBoxes, 10);
    await press(tester, 'Return Unsold');
    await press(tester, 'Return 10 boxes');
    expect(find.text('No boxes with you now.'), findsOneWidget);
  });

  testWidgets('a half-typed form survives a look at another tab',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
    await openTab(tester, 'Billing');
    await type(tester, 'Weight (kg)', '21.5');
    await openTab(tester, 'Home');
    await openTab(tester, 'Billing');
    expect(find.text('21.5'), findsOneWidget);
  });

  testWidgets('home shows today, and older days on request', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test');
    await sell('Metro Fish Traders', by: 'Cash');
    final old = Map.of(phone.server.docs['invoices/MF-O-1001']!)
      ..['createdAt'] = '2026-01-02T05:00:00'
      ..['invoiceNumber'] = 'MF-O-1000';
    phone.server.docs['invoices/MF-O-1000'] = old;
    phone.online = true;
    await tester.pumpAndSettle();
    expect(find.text('1 bill • Collected ₹6,000.00'), findsOneWidget);
    await press(tester, 'All');
    expect(find.text('2 bills • Collected ₹12,000.00'), findsOneWidget);
  });

  testWidgets('payment picked from the list reduces the balance',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test');
    await sell('Metro Fish Traders → Metro Branch 1');
    await tester.pumpAndSettle();
    await openTab(tester, 'Ledger');
    await press(tester, 'Record Payment');
    expect(app.billing.ledgerEntries, hasLength(1));
    await pick(tester, 'Customer', 'Metro Fish Traders → Metro Branch 1');
    await type(tester, 'Amount (₹)', '1000.50');
    await press(tester, 'Record Payment');
    expect(app.billing.customerBalances.values.single, 4999.5);

    // More than the due is asked about first.
    await pick(tester, 'Customer', 'Metro Fish Traders → Metro Branch 1');
    await type(tester, 'Amount (₹)', '9000');
    await press(tester, 'Record Payment');
    await press(tester, 'Go back');
    expect(app.billing.customerBalances.values.single, 4999.5);

    await press(tester, 'Ledger Reports');
    expect(find.text('Due ₹4,999.50'), findsOneWidget);
    await press(tester, 'Due ₹4,999.50');
    expect(find.text('Balance due ₹4,999.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('credit needs a customer from the office', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
    await openTab(tester, 'Billing');
    await pick(tester, 'Customer', 'Walk-in Customer');
    await type(tester, 'Weight (kg)', '20');
    await type(tester, 'Rate ₹/kg', '600');
    await press(tester, 'Cash');
    await press(tester, 'Credit');
    await press(tester, 'Generate Bill');
    expect(app.billing.invoices, isEmpty);
    await press(tester, 'Credit');
    await press(tester, 'Cash');
    await press(tester, 'Generate Bill');
    expect(app.billing.invoices.single.customerName, 'Walk-in Customer');
  });

  testWidgets('a login without access sees nothing but the notice',
      (tester) async {
    await pumpApp(tester);
    phone.server.passwords['new@x.test'] = (uid: 'new', password: 'test-pass');
    await signIn(tester, 'new@x.test');
    expect(find.textContaining('does not have access'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('a refused bill is shown and can be deleted after asking',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@x.test');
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

  testWidgets('owner manages users, roles and the company name',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test');
    await openTab(tester, 'Roles');
    expect(find.textContaining('Bills MF-R-'), findsOneWidget);
    // Two salespeople, but no button for the owner's own account.
    expect(find.text('Disable'), findsNWidgets(2));
    await tester.ensureVisible(find.text('Disable').first);
    await tester.tap(find.text('Disable').first);
    await tester.pumpAndSettle();
    await press(tester, 'Disable');
    expect(find.textContaining('(disabled)'), findsOneWidget);

    await press(tester, 'Add Role');
    await press(tester, 'Save Role');
    expect(find.text('Enter the role name.'), findsOneWidget);
    await type(tester, 'Role Name', 'Night');
    await press(tester, 'Enter LR');
    await press(tester, 'Save Role');
    final night = app.directory.roles.firstWhere((r) => r.name == 'Night');
    expect(night.permissions.map((p) => p.name), ['createLR']);

    await tester.ensureVisible(find.text('Edit').last);
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    await type(tester, 'Full Name', 'Rashid K');
    await press(tester, 'Salesperson');
    await press(tester, 'Night');
    await press(tester, 'Save');
    final rashid = app.directory.userById('rashid')!;
    expect((rashid.name, rashid.roleId), ('Rashid K', night.id));

    await tester.ensureVisible(find.byTooltip('Edit Company Name'));
    await tester.tap(find.byTooltip('Edit Company Name'));
    await tester.pumpAndSettle();
    await type(tester, 'Company / Market Name', '');
    await press(tester, 'Save');
    expect(find.text('Enter the company name.'), findsOneWidget);
    await type(tester, 'Company / Market Name', 'New Fish Co');
    await press(tester, 'Save');
    expect(app.directory.companyName, 'New Fish Co');
    expect(tester.takeException(), isNull);
  });

  testWidgets('printed papers cannot carry code from a name', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test');
    await sell('<img src=x onerror=alert(1)>');
    await tester.pumpAndSettle();
    final bill = billHtml(app.billing.invoices.single, company: 'A & B');
    final paper = statementHtml(
        '<b>x</b>', statementOf(app.billing.ledgerEntries),
        company: 'A & B');
    expect(bill, contains('A &amp; B'));
    expect(bill, isNot(contains('<img')));
    expect(paper, isNot(contains('<b>x')));
    expect(paper, contains('6,000.00'));
  });
}
