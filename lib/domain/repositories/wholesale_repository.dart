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

  /// Outstanding amount per customer: credit bills minus payments received.
  /// Negative means the customer has paid in advance.
  Map<String, double> get customerBalances;

  /// Next number in the MF- series.
  String nextInvoiceNumber();

  Future<void> addFishLot(FishLot lot);

  /// Records a bill. Set [fromAllocation] when the stock comes from a
  /// salesperson's box allocation, so no warehouse lot is deducted.
  Future<void> recordSale(SaleInvoice invoice, {bool fromAllocation = false});
  Future<void> addLedgerPayment({
    required String tenantId,
    required String partyName,
    required LedgerPartyType partyType,
    required double amount,
    required String note,
  });

  Future<void> syncPending();
}
