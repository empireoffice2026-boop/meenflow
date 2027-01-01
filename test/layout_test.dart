import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_driver.dart';

/// Every tab of every job, on a small phone, a tablet and computers.
void main() {
  setUpAll(loadRoboto);

  const jobs = {
    'lr': ['createLR'],
    'intake': ['acceptVehicles'],
    'share': ['allocateBoxes', 'setBottomPrice'],
    'keeper': ['manageCrates'],
    'seller': ['createSales'],
    'office': ['manageCustomers'],
    'babu': ['collectPayments'],
  };

  for (final (name, size) in [
    ('small phone', const Size(320, 568)),
    ('phone', phoneSize),
    ('tablet', const Size(768, 1024)),
    ('short window', const Size(1024, 480)),
    ('computer', desktopSize),
  ]) {
    testWidgets('every job fits on a $name', (tester) async {
      await pumpApp(tester, size: size);
      for (final j in jobs.entries) {
        addPerson(j.key, j.value);
      }
      phone.server.docs['locations/l1'] = {
        'name': 'Aluva',
        'collectorIds': ['babu']
      };
      phone.server.docs['mainCustomers/m1']!['locationId'] = 'l1';
      phone.online = true;
      for (final who in ['owner', ...jobs.keys]) {
        await signIn(tester, '$who@x.test');
        expect(tester.takeException(), isNull, reason: '$who home');
        for (final t in await tabs(tester)) {
          await openTab(tester, t);
          expect(tester.takeException(), isNull, reason: '$who $t');
        }
        if (who == 'owner') {
          await openTab(tester, 'Masters');
          for (final t in [
            'Suppliers',
            'Origins',
            'Locations',
            'Main Customers',
            'Sub-Customers'
          ]) {
            await press(tester, t);
            expect(tester.takeException(), isNull, reason: 'masters $t');
          }
        }
        await signOut(tester);
      }
    });
  }

  testWidgets('a role that is taken away closes its tab', (tester) async {
    await pumpApp(tester);
    addPerson('office', ['manageCustomers']);
    await signIn(tester, 'office@x.test');
    await openTab(tester, 'Masters');
    phone.server.docs['roles/role-office']!['permissions'] = ['createLR'];
    phone.online = true;
    await tester.pumpAndSettle();
    expect(await tabs(tester), ['Home', 'LR', 'Flow']);
    expect(find.textContaining('Hello'), findsOneWidget);
  });
}
