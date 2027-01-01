import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/app_services.dart';
import 'package:meenflow/core/auth/auth_service.dart';
import 'package:meenflow/core/notifications/whatsapp_service.dart';
import 'package:meenflow/domain/entities/ledger_entry.dart';
import 'package:meenflow/domain/entities/lr_entry.dart';
import 'package:meenflow/domain/entities/sale_invoice.dart';
import 'package:meenflow/domain/entities/vehicle_consignment.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_cloud.dart';

Future<SaleInvoice> sell(AppServices app, String alloc, int boxes,
        {double kg = 10, String mode = 'Credit', double advance = 0}) =>
    app.billing.recordSale(
      allocation: app.market.allocations.firstWhere((a) => a.id == alloc),
      customerName: 'Metro Fish Traders',
      weightKg: kg,
      boxes: boxes,
      ratePerKg: 600,
      paymentMode: mode,
      advance: advance,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeServer server;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = demoServer();
  });

  group('sign-in', () {
    test('needs a known email and the right password', () async {
      final app = AppServices(FakePhone(server));
      await settle();
      expect(app.auth.status, AuthStatus.signedOut);
      await expectLater(
          app.auth.signIn('owner@x.test', 'wrong'), throwsStateError);
      await expectLater(
          app.auth.signIn('x@x.test', 'test-pass'), throwsStateError);
      expect(app.auth.status, AuthStatus.signedOut);
    });

    test('a login nobody added gets no company data', () async {
      server.passwords['new@x.test'] = (uid: 'new', password: 'test-pass');
      final app = await startApp(FakePhone(server), 'new');
      expect(app.auth.status, AuthStatus.noAccess);
      expect(app.market.consignments, isEmpty);
    });

    test('disabling someone closes the app on their phone', () async {
      final owner = await startApp(FakePhone(server), 'owner');
      final rashid = await startApp(FakePhone(server), 'rashid');
      expect(rashid.market.consignments, isNotEmpty);
      await owner.directory.setActive('rashid', false);
      await settle();
      expect(rashid.auth.status, AuthStatus.noAccess);
      expect(rashid.market.consignments, isEmpty);
      expect(rashid.billing.invoices, isEmpty);
    });
  });

  group('staff', () {
    test('new user gets a login and a free bill series', () async {
      final app = await startApp(FakePhone(server), 'owner');
      await app.directory.addUser(
          name: 'Rahul',
          email: 'Rahul@X.test ',
          password: 'test-pass',
          roleId: 'role-sales');
      await settle();
      final u = app.directory.users.firstWhere((u) => u.name == 'Rahul');
      expect(u.billCode, 'RA');
      expect(u.email, 'rahul@x.test');
      final rahul = await startApp(FakePhone(server), 'rahul');
      expect(rahul.auth.status, AuthStatus.signedIn);
    });

    test('duplicate emails are rejected', () async {
      final app = await startApp(FakePhone(server), 'owner');
      expect(
        app.directory.addUser(
            name: 'x',
            email: 'RASHID@x.test',
            password: 'test-pass',
            roleId: 'role-sales'),
        throwsStateError,
      );
    });

    test('a login that cannot be given access is removed again', () async {
      final app = await startApp(FakePhone(server), 'owner');
      server.refuseMembers = true;
      await expectLater(
        app.directory.addUser(
            name: 'x',
            email: 'x@x.test',
            password: 'test-pass',
            roleId: 'role-sales'),
        throwsA(anything),
      );
      expect(server.passwords.containsKey('x@x.test'), isFalse);
    });
  });

  group('shared data', () {
    test('a bill on one phone shows on another, with stock and balance',
        () async {
      final owner = await startApp(FakePhone(server), 'owner');
      final rashid = await startApp(FakePhone(server), 'rashid');
      final bill = await sell(rashid, 'a1', 3, advance: 1000);
      await settle();
      expect(bill.invoiceNumber, 'MF-R-1001');
      expect(owner.billing.invoices.single.invoiceNumber, 'MF-R-1001');
      expect(owner.billing.customerBalances, {'Metro Fish Traders': 5000});
      expect(owner.market.allocations.firstWhere((a) => a.id == 'a1').soldBoxes,
          3);
      expect(rashid.queue.pendingCount, 0);
    });

    test('each salesperson has their own numbers, also offline', () async {
      final p1 = FakePhone(server), p2 = FakePhone(server);
      final rashid = await startApp(p1, 'rashid');
      final nizar = await startApp(p2, 'nizar');
      p1.online = p2.online = false;
      final numbers = [
        (await sell(rashid, 'a1', 1)).invoiceNumber,
        (await sell(rashid, 'a1', 1)).invoiceNumber,
        (await sell(nizar, 'a2', 1)).invoiceNumber,
      ];
      expect(numbers, ['MF-R-1001', 'MF-R-1002', 'MF-N-1001']);
      await settle();
      expect(rashid.queue.pendingCount, 2);
      expect(rashid.billing.invoices, hasLength(2));
      expect(server.docs.keys.where((k) => k.startsWith('invoices/')), isEmpty);
      p1.online = p2.online = true;
      await settle();
      expect(server.docs.keys.where((k) => k.startsWith('invoices/')),
          hasLength(3));
      expect(rashid.queue.pendingCount, 0);
      expect(nizar.queue.refused, isEmpty);
    });

    test('payments reduce the balance, ignoring name case', () async {
      final app = await startApp(FakePhone(server), 'rashid');
      await sell(app, 'a1', 1);
      await app.billing.addLedgerPayment(
        partyName: 'metro fish traders',
        partyType: LedgerPartyType.customer,
        amount: 300,
        note: '',
      );
      await settle();
      expect(app.billing.customerBalances, {'Metro Fish Traders': 5700});
    });
  });

  group('two phones selling the same boxes offline', () {
    late FakePhone p1, p2;
    late AppServices a, b;
    setUp(() async {
      p1 = FakePhone(server);
      p2 = FakePhone(server);
      a = await startApp(p1, 'rashid');
      b = await startApp(p2, 'owner');
      p2.online = false;
      await sell(a, 'a1', 7);
      await sell(b, 'a1', 6);
      await settle();
      p2.online = true;
      await settle();
    });

    test('never oversell, and the refused bill is kept for review', () async {
      expect(server.docs['allocations/a1']!['soldBoxes'], 7);
      expect(b.queue.refused.single.id, 'MF-O-1001');
      expect(b.billing.invoices, hasLength(1));
      expect(b.billing.customerBalances, {'Metro Fish Traders': 6000});
    });

    test('the refused bill can be sent again once there is stock', () async {
      server.docs['allocations/a1']!['allocatedBoxes'] = 20;
      await b.billing.retry(b.queue.refused.single);
      await settle();
      expect(b.queue.refused, isEmpty);
      expect(server.docs.containsKey('invoices/MF-O-1001'), isTrue);
      expect(server.docs['allocations/a1']!['soldBoxes'], 13);
    });

    test('a deleted bill never gives its number to another bill', () async {
      await b.queue.discard(b.queue.refused.single);
      expect((await sell(b, 'a1', 1)).invoiceNumber, 'MF-O-1002');
    });

    test('a refused bill is still there after restarting the app', () async {
      final again = await startApp(FakePhone(server), 'owner');
      expect(again.queue.refused.single.id, 'MF-O-1001');
    });
  });

  test('same person on two phones: the clashing bill gets a new number',
      () async {
    final p2 = FakePhone(server);
    final a = await startApp(FakePhone(server), 'rashid');
    final b = await startApp(p2, 'rashid');
    p2.online = false;
    await sell(a, 'a1', 1);
    // The second phone does not share this phone's saved counter.
    SharedPreferences.setMockInitialValues({});
    await sell(b, 'a1', 2);
    await settle();
    p2.online = true;
    await settle();
    expect(b.queue.refused.single.id, 'MF-R-1001');
    await b.billing.retry(b.queue.refused.single);
    await settle();
    expect(b.queue.refused, isEmpty);
    expect(server.docs['invoices/MF-R-1001']!['cratesIssued'], 1);
    expect(server.docs['invoices/MF-R-1002']!['cratesIssued'], 2);
    expect(server.docs['allocations/a1']!['soldBoxes'], 3);
  });

  test('a bill that never left the phone is sent after a restart', () async {
    final phone = FakePhone(server);
    final app = await startApp(phone, 'rashid');
    phone.online = false;
    await sell(app, 'a1', 2);
    await settle();
    // App killed: a new phone object has none of the unsent writes.
    server.phones.remove(phone);
    final again = await startApp(FakePhone(server), 'rashid');
    await settle();
    expect(again.queue.pendingCount, 0);
    expect(server.docs.containsKey('invoices/MF-R-1001'), isTrue);
    expect(server.docs['allocations/a1']!['soldBoxes'], 2);
  });

  test('a refused simple change is undone and reported', () async {
    final phone = FakePhone(server);
    final app = await startApp(phone, 'owner');
    final other = await startApp(FakePhone(server), 'owner');
    phone.online = false;
    Future<void> give(AppServices s, int n) => s.market.allocateBoxes(
        consignmentId: 'v1',
        fishItemId: 'king',
        salespersonId: 'nizar',
        salespersonName: 'Nizar',
        boxes: n);
    await give(app, 10);
    await give(other, 10);
    await settle();
    phone.online = true;
    await settle();
    expect(app.queue.lastError, isNotNull);
    expect((server.docs['consignments/v1']!['allocated'] as Map)['king'], 20);
    expect(app.market.allocations, hasLength(3));
  });

  test('renaming an origin to an existing one is rejected', () async {
    final app = await startApp(FakePhone(server), 'owner');
    await expectLater(
        app.masters.updateOrigin('Goa', 'ernakulam'), throwsStateError);
    await app.masters.updateOrigin('Goa', 'GOA');
    await settle();
    expect(app.masters.origins, ['Ernakulam', 'GOA']);
  });

  test('customer phone falls back from sub to main', () async {
    final app = await startApp(FakePhone(server), 'owner');
    expect(app.masters.phoneForCustomer('Metro Fish Traders → Metro Branch 1'),
        '9847011122');
    expect(app.masters.phoneForCustomer('Nobody'), isNull);
  });

  test('phone numbers get the India country code once', () {
    expect(WhatsAppService.normalizePhone('98470 11122'), '919847011122');
    expect(WhatsAppService.normalizePhone('09847011122'), '919847011122');
    expect(WhatsAppService.normalizePhone('+91 9847011122'), '919847011122');
    expect(WhatsAppService.normalizePhone(null), '');
  });

  test('crate numbers continue from the highest', () async {
    final app = await startApp(FakePhone(server), 'owner');
    await app.crates.addCratesBatch(2);
    await app.crates.giveCrates(['CR-102', 'CR-101'],
        salesperson: 'Rashid', customer: 'Metro');
    await settle();
    expect(app.crates.crates.map((c) => c.crateNumber),
        ['CR-103', 'CR-102', 'CR-101']);
    expect(app.crates.crates.map((c) => c.assignedTo),
        [null, 'Rashid → Metro', 'Rashid → Metro']);
    await app.crates.collectCrates(['CR-102']);
    await settle();
    expect(app.crates.crates[1].assignedTo, isNull);
  });

  group('LR to stock', () {
    LrEntry lr(String number, {String id = '', int boxes = 10}) => LrEntry(
          id: id,
          lrNumber: number,
          originLocation: 'Goa',
          supplierName: 'Goa Marine',
          settlementType: SettlementType.commission,
          commissionPercent: 6,
          lrDate: DateTime(2026, 12, 31),
          lines: [LrLine(fish: 'Neymeen', boxes: boxes, kgPerBox: 22)],
        );
    Future<void> receive(AppServices app, LrEntry l, int boxes) =>
        app.market.acceptVehicle(
          lrId: l.id,
          lrNumber: l.lrNumber,
          vehicleNumber: '',
          originLocation: l.originLocation,
          supplierName: l.supplierName,
          settlementType: l.settlementType,
          commissionPercent: l.commissionPercent,
          supplierBoxes: const [(code: 'GM-BLUE', boxes: 6)],
          items: [
            ConsignmentFishItem(
                id: l.lines.first.id,
                species: 'lot',
                fish: 'Neymeen',
                totalBoxes: boxes,
                kgPerBox: 22,
                weightKg: 22.0 * boxes,
                costPerKg: 0,
                bottomPricePerKg: 0),
          ],
        );

    test('lot names keep LR, weight and date apart', () {
      String name(double kg, String src) => lotName(
          fish: 'Neymeen',
          kgPerBox: kg,
          source: src,
          date: DateTime(2026, 12, 31));
      expect(name(22, 'LR-1001'), 'Neymeen 22kg • LR-1001 • 31 Dec');
      expect(name(22.5, 'LR-1002'), 'Neymeen 22.5kg • LR-1002 • 31 Dec');
    });

    test('an LR is not stock until intake receives it', () async {
      final app = await startApp(FakePhone(server), 'owner');
      final before = app.market.consignments.length;
      expect(app.market.nextLrNumber(), 'LR-1002');
      await app.market.saveLr(lr('LR-1002'));
      await settle();
      expect(app.market.consignments, hasLength(before));
      expect(app.market.nextLrNumber(), 'LR-1003');
      await expectLater(app.market.saveLr(lr('lr-1002')), throwsStateError);
      await expectLater(app.market.saveLr(lr('LR-1001')), throwsStateError);

      final saved = app.market.pendingLrs.single;
      await receive(app, saved, 8);
      await settle();
      expect(app.market.pendingLrs, isEmpty);
      final item = app.market.consignmentById(saved.id)!.items.single;
      expect(item.id, saved.lines.single.id);
      expect(item.remainingBoxes, 8);
      expect(app.market.fishByLot[item.id], 'Neymeen');
      expect(app.masters.items.map((i) => i.name), ['King Fish']);
      await expectLater(receive(app, saved, 8), throwsStateError);
      await expectLater(
          app.market.saveLr(lr('LR-1002', id: saved.id)), throwsStateError);
    });

    test('a waiting LR can be corrected and deleted', () async {
      final app = await startApp(FakePhone(server), 'owner');
      await app.market.saveLr(lr('LR-1002'));
      await settle();
      final id = app.market.pendingLrs.single.id;
      await app.market.saveLr(lr('LR-1002', id: id, boxes: 12));
      await settle();
      expect(app.market.pendingLrs.single.totalBoxes, 12);
      await app.market.deleteLr(id);
      await settle();
      expect(app.market.lrs, isEmpty);
    });

    test('two phones receiving one LR offline make stock only once', () async {
      final p2 = FakePhone(server);
      final a = await startApp(FakePhone(server), 'owner');
      final b = await startApp(p2, 'owner');
      await a.market.saveLr(lr('LR-1002'));
      await settle();
      final l = a.market.pendingLrs.single;
      p2.online = false;
      await receive(a, l, 10);
      await receive(b, l, 9);
      await settle();
      p2.online = true;
      await settle();
      expect(b.queue.refused.single.kind, 'intake');
      expect(b.market.consignmentById(l.id)!.items.single.totalBoxes, 10);
      expect(b.crates.supplierBoxes, hasLength(1));
    });

    test('supplier boxes are counted down as they go back', () async {
      final app = await startApp(FakePhone(server), 'owner');
      await app.market.saveLr(lr('LR-1002'));
      await settle();
      await receive(app, app.market.pendingLrs.single, 10);
      await settle();
      final b = app.crates.supplierBoxes.single;
      expect((b.code, b.supplierName, b.source, b.pending),
          ('GM-BLUE', 'Goa Marine', 'LR-1002', 6));
      await expectLater(
          app.crates.returnSupplierBoxes(b.id, 7), throwsStateError);
      await app.crates.returnSupplierBoxes(b.id, 4);
      await settle();
      expect(app.crates.supplierBoxes.single.pending, 2);
    });
  });

  group('market operations', () {
    test('LR date, kg per box and cost are saved', () async {
      final app = await startApp(FakePhone(server), 'owner');
      await app.market.acceptVehicle(
        lrNumber: 'LR-1002',
        vehicleNumber: 'KL-1',
        originLocation: 'Goa',
        supplierName: 'S',
        settlementType: SettlementType.cash,
        commissionPercent: 0,
        acceptedAt: DateTime(2026, 3, 4),
        items: const [
          ConsignmentFishItem(
              id: '',
              species: 'x',
              totalBoxes: 2,
              kgPerBox: 35,
              weightKg: 70,
              costPerKg: 90,
              bottomPricePerKg: 0),
        ],
      );
      await settle();
      final c = app.market.consignments.first;
      expect(c.acceptedAt, DateTime(2026, 3, 4));
      expect(c.items.first.kgPerBox, 35);
      expect(c.items.first.costPerKg, 90);
      expect(c.lrLabel, 'LR-1002');
    });

    test('salespeople never receive purchase cost', () async {
      final app = await startApp(FakePhone(server), 'rashid');
      expect(
          app.market.consignments.expand((c) => c.items),
          everyElement(
              predicate<ConsignmentFishItem>((i) => i.costPerKg == 0)));
    });

    test('cannot sell more boxes than allocated', () async {
      final app = await startApp(FakePhone(server), 'rashid');
      await expectLater(sell(app, 'a1', 11), throwsStateError);
      await expectLater(sell(app, 'a1', 1, advance: 99999), throwsStateError);
      expect(app.billing.invoices, isEmpty);
    });

    test('returning unsold boxes keeps the sold history', () async {
      final app = await startApp(FakePhone(server), 'rashid');
      await sell(app, 'a1', 4);
      await settle();
      await app.market.returnUnsoldBoxes('a1');
      await settle();
      final a = app.market.allocations.firstWhere((a) => a.id == 'a1');
      expect(a.soldBoxes, 4);
      expect(a.availableBoxes, 0);
      expect(app.market.consignments.first.items.first.allocatedBoxes, 4);
    });

    test('a new bottom price reaches the salesperson', () async {
      final owner = await startApp(FakePhone(server), 'owner');
      final rashid = await startApp(FakePhone(server), 'rashid');
      await owner.market.updateBottomPrice(
          consignmentId: 'v1', fishItemId: 'king', newBottomPrice: 590);
      await settle();
      expect(
          rashid.market.allocations
              .firstWhere((a) => a.id == 'a1')
              .bottomPricePerKg,
          590);
    });

    test('earnings use the real commission and cost', () async {
      final app = await startApp(FakePhone(server), 'owner');
      SaleInvoice sale(String itemId) => SaleInvoice(
            invoiceNumber: 'MF-O-1',
            customerName: 'c',
            lotId: itemId,
            species: 's',
            weightKg: 10,
            cratesIssued: 1,
            ratePerKg: 800,
            totalAmount: 8000,
            paidAmount: 8000,
            paymentMode: 'Cash',
            createdAt: DateTime(2026),
          );
      final e = app.market.earnings([sale('king'), sale('prawn'), sale('old')]);
      expect(e.commission, 480); // 6% of 8000
      expect(e.margin, 1000); // 8000 - 10 kg x 700
      expect(e.untracedBills, 1);
    });
  });
}
