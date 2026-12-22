import '../entities/fish_lot.dart';
import '../entities/ledger_entry.dart';
import '../entities/sale_invoice.dart';

/// Cloud-agnostic repository contract for MeenFlow.
/// Implementations can target Local+Firebase (Phase 1) or REST/Postgres (Phase 2).
abstract class WholesaleRepository {
  Future<void> initialize();

  List<FishLot> get lots;
  List<SaleInvoice> get invoices;
  List<LedgerEntry> get ledgerEntries;

  Future<void> addFishLot(FishLot lot);
  Future<void> recordSale(SaleInvoice invoice);
  Future<void> addLedgerPayment({
    required String tenantId,
    required String partyName,
    required LedgerPartyType partyType,
    required double amount,
    required String note,
  });

  Future<void> syncPending();
}
