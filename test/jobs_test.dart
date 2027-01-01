import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_driver.dart';

/// The jobs in the market, each with its own login.
void main() {
  setUpAll(loadRoboto);

  testWidgets('office adds a customer; only its collector gets the list',
      (tester) async {
    await pumpApp(tester);
    addPerson('desk', ['manageCustomers']);
    addPerson('babu', ['collectPayments']);
    addPerson('jose', ['collectPayments']);

    await signIn(tester, 'desk@x.test');
    await openTab(tester, 'Masters');
    await press(tester, 'Main Customers');
    await type(tester, 'Main Customer Name', 'Aluva Fish Stall');
    await press(tester, 'Save Main Customer');
    expect(app.masters.mainCustomers, hasLength(1),
        reason: 'a location is required');
    await press(tester, 'Locations');
    await type(tester, 'Location Name', 'Aluva');
    await press(tester, 'babu');
    await press(tester, 'Save Location');
    expect(app.masters.locations.single.collectorIds, ['babu']);
    await press(tester, 'Main Customers');
    await type(tester, 'Main Customer Name', 'Aluva Fish Stall');
    await press(tester, 'Location');
    await press(tester, 'Aluva');
    await press(tester, 'Save Main Customer');
    expect(app.masters.mainCustomers.map((c) => c.name),
        ['Aluva Fish Stall', 'Metro Fish Traders']);
    expect(find.text('No location • 9847011122'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await signOut(tester);

    // The salesperson can only pick customers.
    await signIn(tester, 'rashid@x.test');
    expect(await tabs(tester), ['Home', 'Billing', 'Flow']);
    for (final customer in ['Aluva Fish Stall', 'Metro Fish Traders']) {
      await app.billing.recordSale(
        allocation: app.market.allocations.firstWhere((a) => a.id == 'a1'),
        customerName: customer,
        weightKg: 10,
        boxes: 1,
        ratePerKg: 600,
        paymentMode: 'Credit',
      );
    }
    await tester.pumpAndSettle();
    await signOut(tester);

    await signIn(tester, 'jose@x.test');
    expect(find.text('₹0.00'), findsOneWidget);
    await openTab(tester, 'Collect');
    expect(find.textContaining('No location is given'), findsOneWidget);
    await signOut(tester);

    await signIn(tester, 'babu@x.test');
    expect(find.text('₹6,000.00'), findsOneWidget);
    await openTab(tester, 'Collect');
    expect(find.text('Aluva Fish Stall'), findsOneWidget);
    expect(find.text('Metro Fish Traders'), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Collect'));
    await tester.pumpAndSettle();
    await press(tester, 'Save Payment');
    expect(find.text('Enter a valid amount'), findsOneWidget);
    await type(tester, 'Amount Received (₹)', '2000');
    await press(tester, 'Save Payment');
    expect(app.billing.customerBalances['Aluva Fish Stall'], 4000);
    expect(find.text('Due ₹4,000.00'), findsNWidgets(2));
    final paid =
        phone.server.docs.values.singleWhere((d) => d['creditAmount'] == 2000);
    expect(paid['mainCustomerId'], app.masters.mainCustomers.first.id);
    expect(tester.takeException(), isNull);
    await signOut(tester);

    // The office can narrow the balances to one location.
    await signIn(tester, 'desk@x.test');
    await openTab(tester, 'Ledger');
    await press(tester, 'Ledger Reports');
    await press(tester, 'All locations');
    await press(tester, 'No location');
    expect(find.text('Due ₹6,000.00'), findsOneWidget);
    expect(find.text('Due ₹4,000.00'), findsNothing);
    // Renaming would leave the balance behind.
    await openTab(tester, 'Masters');
    await press(tester, 'Main Customers');
    await tester.tap(find.byTooltip('Edit Main Customer').first);
    await tester.pumpAndSettle();
    await type(tester, 'Name', 'Other');
    await press(tester, 'Save');
    expect(find.textContaining('Cannot rename'), findsOneWidget);
    expect(app.masters.mainCustomers.first.name, 'Aluva Fish Stall');
  });

  testWidgets('boxes follow the fish and come back', (tester) async {
    await pumpApp(tester);
    addPerson('keeper', ['manageCrates']);
    (phone.server.docs['consignments/v1']!['items'] as List)[0]['boxType'] =
        'Thermocol';
    phone.online = true;

    await signIn(tester, 'rashid@x.test');
    Future<void> bill(String boxes, {required bool taken}) async {
      await openTab(tester, 'Billing');
      await pick(tester, 'Customer', 'Metro Fish Traders');
      await type(tester, 'Boxes', boxes);
      await type(tester, 'Weight (kg)', '${int.parse(boxes) * 20}');
      await type(tester, 'Rate ₹/kg', '600');
      if (taken) await press(tester, 'Customer is taking the boxes');
      await press(tester, 'Generate Bill');
    }

    await bill('4', taken: true);
    expect(app.billing.invoices.single.boxesTaken, 4);
    await bill('3', taken: false);
    expect(app.billing.invoices.first.boxesTaken, 0,
        reason: 'the tick is asked again for each bill');

    // The salesperson picks up one box at the customer.
    await openTab(tester, 'Home');
    expect(find.textContaining('company: 3 boxes (Thermocol)'), findsOneWidget);
    await press(tester, 'Collect');
    await type(tester, 'Boxes Collected', '5');
    await press(tester, 'Collect');
    expect(find.text('Enter 1 to 4 boxes.'), findsOneWidget);
    await type(tester, 'Boxes Collected', '1');
    await press(tester, 'Collect');
    expect(find.textContaining('company: 4 boxes (Thermocol)'), findsOneWidget);
    expect(find.text('3 boxes (Thermocol) to collect'), findsOneWidget);
    await signOut(tester);

    // The box keeper sees both and takes everything back.
    await signIn(tester, 'keeper@x.test');
    await openTab(tester, 'Crates');
    expect(
        find.text(
            '4 boxes (Thermocol) to collect\n3 boxes (Thermocol) with fish'),
        findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.widgetWithText(OutlinedButton, 'Collect').first);
      await tester.pumpAndSettle();
      await press(tester, 'Collect');
    }
    expect(find.textContaining('to collect'), findsNothing);
    await press(tester, 'Undo');
    await press(tester, 'Undo');
    expect(app.crates.moves, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('masters refuse empty, repeated and used names', (tester) async {
    await pumpApp(tester);
    await signIn(tester, 'owner@x.test');
    await openTab(tester, 'Masters');
    await press(tester, 'Save Fish Item');
    expect(find.text('Enter the fish name.'), findsOneWidget);
    await type(tester, 'Fish Name', 'king fish');
    await press(tester, 'Save Fish Item');
    expect(app.masters.items, hasLength(1));
    // "Fish" is part of a used name, but is not used itself.
    await type(tester, 'Fish Name', 'Fish');
    await press(tester, 'Save Fish Item');
    expect(app.masters.items, hasLength(2));
    await tester.tap(find.byTooltip('Delete Fish Item').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot delete'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete Fish Item').first);
    await tester.pumpAndSettle();
    await press(tester, 'Delete');
    expect(app.masters.items.single.name, 'King Fish');

    await press(tester, 'Suppliers');
    await type(tester, 'Supplier / Party Name', 'Goa Marine');
    await type(tester, 'Commission %', '150');
    await press(tester, 'Save Supplier');
    expect(app.masters.suppliers, isEmpty);
    await type(tester, 'Commission %', '6.5');
    await press(tester, 'Save Supplier');
    expect(find.text('Commission 6.5%'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit Supplier'));
    await tester.pumpAndSettle();
    await press(tester, 'Commission');
    await press(tester, 'Cash');
    await press(tester, 'Save');
    expect(app.masters.suppliers.single.isCommission, isFalse);

    await press(tester, 'Sub-Customers');
    await pick(tester, 'Under Main Customer', 'Metro Fish Traders');
    await type(tester, 'Sub-Customer Name', 'metro branch 1');
    await press(tester, 'Save Sub-Customer');
    expect(app.masters.subCustomers, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('each job has its own login from LR to boxes', (tester) async {
    await pumpApp(tester);
    addPerson('night', ['createLR']);
    addPerson('dock', ['acceptVehicles']);
    addPerson('share', ['allocateBoxes', 'setBottomPrice']);
    addPerson('keeper', ['manageCrates']);

    // Night: types the LR. No vehicle number is known yet.
    await signIn(tester, 'night@x.test');
    expect(await tabs(tester), ['Home', 'LR', 'Flow']);
    expect(find.text('Total Sales'), findsNothing);
    await openTab(tester, 'LR');
    expect(find.text('LR-1002'), findsOneWidget);
    await type(tester, 'Supplier Name', 'Goa Marine');
    await press(tester, 'Origin');
    await press(tester, 'Goa');
    await press(tester, 'Commission');
    await press(tester, 'Cash');
    await pick(tester, 'Fish', 'King Fish');
    await type(tester, 'Boxes', '10');
    await type(tester, 'Kg / Box', '22');
    await press(tester, 'Add Fish');
    await type(tester, 'Boxes', '4');
    await type(tester, 'Kg / Box', '18');
    await press(tester, 'Save LR');
    expect(app.market.pendingLrs.single.lines, hasLength(2));
    expect(tester.takeException(), isNull);
    await signOut(tester);

    // Intake: must tick everything; two boxes are short, one weight is wrong.
    await signIn(tester, 'dock@x.test');
    expect(await tabs(tester), ['Home', 'LR', 'Intake', 'Flow']);
    await openTab(tester, 'Intake');
    expect(find.text('Allocate'), findsNothing);
    await press(tester, 'Receive into Stock');
    expect(app.market.pendingLrs, hasLength(1));
    await type(tester, 'Received', '8');
    await type(tester, 'Cost ₹/kg (optional)', '450.5');
    await tester.enterText(
        find.widgetWithText(TextField, 'Kg / Box').last, '18.5');
    await tester.pumpAndSettle();
    expect(find.textContaining('2 short'), findsOneWidget);
    for (final box in [0, 1]) {
      await tester.ensureVisible(find.byType(Checkbox).at(box));
      await tester.tap(find.byType(Checkbox).at(box));
      await tester.pumpAndSettle();
    }
    await press(tester, 'Crate');
    await press(tester, 'Thermocol');
    await type(tester, 'Box Code', 'GM-BLUE');
    await type(tester, 'How many', '12');
    await press(tester, 'Receive into Stock');
    expect(app.market.pendingLrs, isEmpty);
    expect(app.queue.refused, isEmpty);
    expect(app.market.consignments.first.items.first.costPerKg, 450.5);
    await openTab(tester, 'LR');
    await press(tester, 'LR-1002 • Goa');
    expect(find.text('King Fish: LR 10 boxes, received 8'), findsOneWidget);
    await signOut(tester);

    // Allocation: sees the two lots apart and fixes the lowest price.
    await signIn(tester, 'share@x.test');
    expect(await tabs(tester), ['Home', 'LR', 'Allocate', 'Flow']);
    await openTab(tester, 'Allocate');
    expect(find.text('Vehicle Intake'), findsNothing);
    expect(find.textContaining('King Fish 22kg • LR-1002'), findsOneWidget);
    expect(find.textContaining('King Fish 18.5kg Thermocol • LR-1002'),
        findsOneWidget);
    expect(find.textContaining('Bottom price not set'), findsNWidgets(2));
    await tester.tap(find.text('Bottom Price').first);
    await tester.pumpAndSettle();
    await press(tester, 'Update Price');
    expect(find.text('Enter a price above 0'), findsOneWidget);
    await type(tester, 'Bottom Price (₹/kg)', '562.5');
    await press(tester, 'Update Price');
    expect(find.text('Bottom ₹562.5/kg'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Allocate').first);
    await tester.pumpAndSettle();
    await pick(tester, 'Salesperson', 'Rashid');
    await type(tester, 'Boxes to Allocate', '50');
    await press(tester, 'Allocate');
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'only 8 left');
    await type(tester, 'Boxes to Allocate', '5');
    await press(tester, 'Allocate');
    final given =
        app.market.allocations.firstWhere((a) => a.species.contains('LR-1002'));
    expect((given.allocatedBoxes, given.bottomPricePerKg), (5, 562.5));
    await signOut(tester);

    // Box keeper: gives a crate, collects it, returns the supplier's boxes.
    await signIn(tester, 'keeper@x.test');
    expect(await tabs(tester), ['Home', 'Crates', 'Flow']);
    await openTab(tester, 'Crates');
    await press(tester, 'Numbered Crates');
    await press(tester, 'Tick all');
    await press(tester, 'Give 1 to Salesperson');
    await pick(tester, 'Salesperson', 'Nizar');
    await pick(tester, 'For Customer (optional)', 'Metro Fish Traders');
    await press(tester, 'Give');
    expect(
        find.textContaining('With Nizar → Metro Fish Traders'), findsOneWidget);
    await press(tester, 'Tick all');
    await press(tester, 'Collect 1 back');
    expect(find.text('In the company'), findsOneWidget);
    await press(tester, 'Supplier Boxes (12)');
    await press(tester, 'Return');
    await type(tester, 'Boxes returned (of 12)', '12');
    await press(tester, 'Return');
    expect(find.text('Supplier Boxes (0)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
