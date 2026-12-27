import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/auth/auth_service.dart';
import 'package:meenflow/core/auth/user_directory_service.dart';
import 'package:meenflow/core/connectivity/connectivity_service.dart';
import 'package:meenflow/core/market/crate_service.dart';
import 'package:meenflow/core/market/market_operations_service.dart';
import 'package:meenflow/core/market/masters_service.dart';
import 'package:meenflow/core/sync/sync_outbox.dart';
import 'package:meenflow/data/local/local_wholesale_repository.dart';
import 'package:meenflow/domain/entities/sale_invoice.dart';
import 'package:meenflow/main.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InstantAdapter implements CloudSyncAdapter {
  @override
  Future<void> pushOutboxItem(SyncOutboxItem item) async {}
}

late LocalWholesaleRepository repo;
late MarketOperationsService market;

Future<void> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final auth = AuthService();
  final dir = UserDirectoryService();
  final masters = MastersService();
  final crates = CrateService();
  final net = ConnectivityService();
  final status = SyncStatusNotifier();
  market = MarketOperationsService();
  repo = LocalWholesaleRepository(
      connectivity: net, cloudAdapter: _InstantAdapter(), syncStatus: status);
  await auth.initialize();
  await dir.initialize();
  await masters.initialize();
  await crates.initialize();
  await market.initialize();
  await repo.initialize();
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: dir),
      ChangeNotifierProvider.value(value: market),
      ChangeNotifierProvider.value(value: masters),
      ChangeNotifierProvider.value(value: crates),
      ChangeNotifierProvider.value(value: net),
      ChangeNotifierProvider.value(value: status),
      ChangeNotifierProvider.value(value: repo),
    ],
    child: const MeenFlowApp(),
  ));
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
    await signIn(tester, 'owner@meenflow.app', 'wrong-one');
    expect(find.text('Wrong email or password.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('salesperson bills only own stock and sees no profit',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@meenflow.app', 'demo1234');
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
    expect(repo.invoices, isEmpty);

    await fill('Boxes', '3');
    await tester.tap(find.text('Generate Bill'));
    await tester.pumpAndSettle();
    expect(repo.invoices.single.invoiceNumber, 'MF-1001');
    expect(
        market.allocations.firstWhere((a) => a.id == 'alloc-1').soldBoxes, 3);
  });

  testWidgets('payment picked from suggestions reduces the balance',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'rashid@meenflow.app', 'demo1234');
    await repo.recordSale(
      SaleInvoice(
        id: 'b1',
        tenantId: 't',
        invoiceNumber: 'MF-1001',
        customerName: 'Metro Fish Traders → Metro Branch 1',
        lotId: 'item-goa-1',
        species: 'King Fish',
        weightKg: 10,
        cratesIssued: 1,
        ratePerKg: 600,
        totalAmount: 6000,
        paidAmount: 0,
        paymentMode: 'Credit',
        createdAt: DateTime(2026),
      ),
      fromAllocation: true,
    );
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
    expect(repo.customerBalances.values.single, 5000);

    await tester.tap(find.text('Ledger Reports'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5,000.00'), findsOneWidget);
  });

  testWidgets('owner can open every tab on a phone without layout errors',
      (tester) async {
    await pumpApp(tester);
    await tester.ensureVisible(find.text('Quick Demo Sign-In'));
    await tester.tap(find.text('Quick Demo Sign-In'));
    await tester.pumpAndSettle();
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
}
