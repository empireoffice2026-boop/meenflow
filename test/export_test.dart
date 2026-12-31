import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/app_services.dart';
import 'package:meenflow/core/export/company_export.dart';
import 'package:meenflow/domain/entities/ledger_entry.dart';
import 'package:meenflow/main.dart';
import 'package:meenflow/presentation/widgets/export_data_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_flow_test.dart' show loadRoboto;
import 'fake_cloud.dart';

Future<void> sell(AppServices app, String customer,
        {String mode = 'Credit', double advance = 0}) =>
    app.billing.recordSale(
      allocation: app.market.allocations.firstWhere((a) => a.id == 'a1'),
      customerName: customer,
      weightKg: 10.5,
      boxes: 1,
      ratePerKg: 600,
      paymentMode: mode,
      advance: advance,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;
  setUpAll(loadRoboto);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = demoServer();
  });

  CompanyExport export(AppServices app) =>
      CompanyExport(app.billing.store, staffName: (uid) => 'Name of $uid');

  test('bills hold every amount and who billed', () async {
    final app = await startApp(FakePhone(server), 'rashid');
    await sell(app, 'Metro', advance: 300);
    await sell(app, 'Walk-in', mode: 'Cash');
    final file = await export(app).build(ExportKind.bills);
    expect(file.rows, 2);
    expect(file.name, matches(r'^meenflow_bills_\d{4}-\d\d-\d\d_\d{4}\.csv$'));
    final lines = file.csv.trim().split('\r\n');
    expect(lines[1], startsWith('MF-R-1001,'));
    expect(
        lines[1],
        endsWith('Metro,King Fish,1,10.5,600.0,6300.0,300.0,6000.0,'
            'Credit,Name of rashid'));
    expect(lines[2], contains(',6300.0,6300.0,0.0,Cash,'));
  });

  test('balances match the app and include settled customers', () async {
    final app = await startApp(FakePhone(server), 'rashid');
    Future<void> pay(String who, double amount) => app.billing.addLedgerPayment(
        partyName: who,
        partyType: LedgerPartyType.customer,
        amount: amount,
        note: 'UPI');
    await sell(app, 'Metro');
    await sell(app, 'Done');
    await pay('metro', 300.1);
    await pay('Done', 6300);
    await pay('Early', 50);
    await settle();
    final file = await export(app).build(ExportKind.balances);
    expect(file.csv.trim().split('\r\n').skip(1), [
      'Metro,5999.9,Due',
      'Done,0.0,Settled',
      'Early,-50.0,Paid in advance'
    ]);
    expect(app.billing.customerBalances['Metro'], closeTo(5999.9, 0.001));
    expect((await export(app).build(ExportKind.ledger)).rows, 5);
  });

  test('offline gives an error, never a partial file', () async {
    final phone = FakePhone(server);
    final app = await startApp(phone, 'owner');
    phone.online = false;
    await expectLater(
        export(app).build(ExportKind.bills), throwsA(isA<StateError>()));
  });

  test('names cannot break the columns or run as formulas', () {
    expect(
        toCsv([
          ['A, "B"', '=1+1', '-5', -5, 'മീൻ ₹', 'x\ny']
        ]),
        '\uFEFF"A, ""B""",\'=1+1,\'-5,-5,മീൻ ₹,"x\ny"\r\n');
  });

  Future<AppServices> openRoles(
      WidgetTester tester, FakePhone phone, String who) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppServices(phone);
    await tester.pumpWidget(app.provide(const MeenFlowApp()));
    await tester.pumpAndSettle();
    await app.auth.signIn('$who@x.test', 'test-pass');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.byTooltip('Roles')));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('owner exports; offline shows an error and saves nothing',
      (tester) async {
    final saved = <String, String>{};
    final original = ExportDataCard.save;
    ExportDataCard.save = (name, text) async => saved[name] = text;
    addTearDown(() => ExportDataCard.save = original);
    final phone = FakePhone(server);
    final app = await openRoles(tester, phone, 'owner');

    Future<void> tapExport(String label) async {
      ScaffoldMessenger.of(tester.element(find.text('Export Data')))
          .removeCurrentSnackBar();
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tapExport('Bills');
    expect(find.textContaining('nothing to export yet'), findsOneWidget);
    expect(saved, isEmpty);

    await sell(app, 'Metro');
    await tester.pumpAndSettle();
    await tapExport('Bills');
    expect(saved.values.single, contains('MF-O-1001'));
    expect(saved.values.single, contains('Market Owner'));
    expect(find.textContaining('1 rows exported'), findsOneWidget);

    phone.online = false;
    await tapExport('Customer Balances');
    expect(find.textContaining('Could not export'), findsOneWidget);
    expect(saved, hasLength(1));
  });

  testWidgets('a manager who is not the owner gets no export', (tester) async {
    server.docs['roles/role-sales'] = {
      'name': 'Manager',
      'permissions': ['manageUsers', 'viewAccounts', 'createSales'],
    };
    await openRoles(tester, FakePhone(server), 'rashid');
    expect(find.text('Company Settings'), findsOneWidget);
    expect(find.text('Export Data'), findsNothing);
  });
}
