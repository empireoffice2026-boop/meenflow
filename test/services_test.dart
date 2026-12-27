import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/auth/user_directory_service.dart';
import 'package:meenflow/core/market/market_operations_service.dart';
import 'package:meenflow/core/market/masters_service.dart';
import 'package:meenflow/core/notifications/whatsapp_service.dart';
import 'package:meenflow/domain/entities/sale_invoice.dart';
import 'package:meenflow/domain/entities/vehicle_consignment.dart';
import 'package:shared_preferences/shared_preferences.dart';

SaleInvoice sale(String itemId) => SaleInvoice(
      id: itemId,
      tenantId: 't',
      invoiceNumber: 'MF-1',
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('sign-in needs a known email and the right password', () async {
    final dir = UserDirectoryService();
    await dir.initialize();
    expect(
        dir.authenticate('Owner@meenflow.app ', 'demo1234')?.id, 'user-owner');
    expect(dir.authenticate('owner@meenflow.app', 'wrong-one'), isNull);
    expect(dir.authenticate('stranger@example.com', 'demo1234'), isNull);
  });

  test('duplicate user emails are rejected', () async {
    final dir = UserDirectoryService();
    await dir.initialize();
    expect(
      dir.addUser(
          name: 'x',
          email: 'RASHID@meenflow.app',
          password: 'abcd',
          roleId: 'role-owner'),
      throwsStateError,
    );
  });

  test('emptying fish items does not reset other masters', () async {
    final m = MastersService();
    await m.initialize();
    await m.addMainCustomer('My Customer', '');
    for (final i in m.items) {
      await m.deleteFishItem(i.id);
    }
    final reloaded = MastersService();
    await reloaded.initialize();
    expect(reloaded.items, isEmpty);
    expect(reloaded.mainCustomers.map((c) => c.name), contains('My Customer'));
  });

  test('renaming an origin to an existing one is rejected', () async {
    final m = MastersService();
    await m.initialize();
    await expectLater(m.updateOrigin('Goa', 'ernakulam'), throwsStateError);
    await m.updateOrigin('Goa', 'GOA');
    expect(m.origins.first, 'GOA');
  });

  test('customer phone falls back from sub to main', () async {
    final m = MastersService();
    await m.initialize();
    expect(m.phoneForCustomer('Metro Fish Traders → Metro Branch 1'),
        '9847011122');
    expect(m.phoneForCustomer('Nobody'), isNull);
  });

  test('phone numbers get the India country code once', () {
    expect(WhatsAppService.normalizePhone('98470 11122'), '919847011122');
    expect(WhatsAppService.normalizePhone('09847011122'), '919847011122');
    expect(WhatsAppService.normalizePhone('+91 9847011122'), '919847011122');
    expect(WhatsAppService.normalizePhone(null), '');
  });

  group('market operations', () {
    late MarketOperationsService market;
    setUp(() async {
      market = MarketOperationsService();
      await market.initialize();
    });

    test('LR date and kg per box are saved', () async {
      await market.acceptVehicle(
        lrNumber: 'LR-1001',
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
              costPerKg: 0,
              bottomPricePerKg: 0),
        ],
      );
      final c = market.consignments.first;
      expect(c.acceptedAt, DateTime(2026, 3, 4));
      expect(c.items.first.kgPerBox, 35);
      expect(c.lrLabel, 'LR-1001');
    });

    test('cannot sell more boxes than allocated', () {
      expect(market.recordAllocatedSale('alloc-1', 11), throwsStateError);
    });

    test('returning unsold boxes keeps the sold history', () async {
      await market.recordAllocatedSale('alloc-1', 4);
      await market.returnUnsoldBoxes('alloc-1');
      final a = market.allocations.firstWhere((a) => a.id == 'alloc-1');
      expect(a.soldBoxes, 4);
      expect(a.availableBoxes, 0);
      final item = market.consignments
          .expand((c) => c.items)
          .firstWhere((i) => i.id == 'item-goa-1');
      expect(item.allocatedBoxes, 4);
    });

    test('earnings use the real commission and cost', () {
      final e = market
          .earnings([sale('item-goa-1'), sale('item-ekm-1'), sale('old')]);
      expect(e.commission, 480); // 6% of 8000
      expect(e.margin, 1000); // 8000 - 10 kg x 700
      expect(e.untracedBills, 1);
    });
  });
}
