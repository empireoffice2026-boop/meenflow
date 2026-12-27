import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meenflow/core/connectivity/connectivity_service.dart';
import 'package:meenflow/core/sync/sync_outbox.dart';
import 'package:meenflow/data/local/local_wholesale_repository.dart';
import 'package:meenflow/domain/entities/ledger_entry.dart';
import 'package:meenflow/domain/entities/sale_invoice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _GatedAdapter implements CloudSyncAdapter {
  final gate = Completer<void>();
  final pushed = <String>[];

  @override
  Future<void> pushOutboxItem(SyncOutboxItem item) async {
    await gate.future;
    pushed.add(item.id);
  }
}

class _InstantAdapter implements CloudSyncAdapter {
  @override
  Future<void> pushOutboxItem(SyncOutboxItem item) async {}
}

SaleInvoice bill(String number, {double kg = 100, double paid = 0}) =>
    SaleInvoice(
      id: 'id-$number',
      tenantId: 't',
      invoiceNumber: number,
      customerName: 'Metro Fish Traders',
      lotId: 'item-goa-1',
      species: 'King Fish',
      weightKg: kg,
      cratesIssued: 1,
      ratePerKg: 10,
      totalAmount: kg * 10,
      paidAmount: paid,
      paymentMode: 'Credit',
      createdAt: DateTime(2026),
    );

Future<LocalWholesaleRepository> makeRepo(CloudSyncAdapter adapter) async {
  final repo = LocalWholesaleRepository(
    connectivity: ConnectivityService(),
    cloudAdapter: adapter,
    syncStatus: SyncStatusNotifier(),
  );
  await repo.initialize();
  return repo;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('allocation bills never run out of unrelated demo lot stock', () async {
    final repo = await makeRepo(_InstantAdapter());
    final before = repo.lots.map((l) => l.availableWeightKg).toList();
    await repo.recordSale(bill('MF-1001', kg: 5000), fromAllocation: true);
    expect(repo.invoices, hasLength(1));
    expect(repo.lots.map((l) => l.availableWeightKg).toList(), before);
  });

  test('payments reduce the customer balance, ignoring name case', () async {
    final repo = await makeRepo(_InstantAdapter());
    await repo.recordSale(bill('MF-1001', paid: 200), fromAllocation: true);
    expect(repo.customerBalances, {'Metro Fish Traders': 800});
    await repo.addLedgerPayment(
      tenantId: 't',
      partyName: 'metro fish traders',
      partyType: LedgerPartyType.customer,
      amount: 300,
      note: '',
    );
    expect(repo.customerBalances, {'Metro Fish Traders': 500});
  });

  test('invoice numbers are sequential', () async {
    final repo = await makeRepo(_InstantAdapter());
    expect(repo.nextInvoiceNumber(), 'MF-1001');
    await repo.recordSale(bill('MF-1001'), fromAllocation: true);
    expect(repo.nextInvoiceNumber(), 'MF-1002');
  });

  test('entries queued while a sync is running are kept and pushed once',
      () async {
    final adapter = _GatedAdapter();
    final repo = await makeRepo(adapter);
    final first = repo.recordSale(bill('MF-1001'), fromAllocation: true);
    await pumpEventQueue();
    final second = repo.recordSale(bill('MF-1002'), fromAllocation: true);
    await pumpEventQueue();
    adapter.gate.complete();
    await Future.wait([first, second]);
    await pumpEventQueue();
    // Two bills and their two ledger entries.
    expect(adapter.pushed, hasLength(4));
    expect(adapter.pushed.toSet(), hasLength(4));
  });
}
