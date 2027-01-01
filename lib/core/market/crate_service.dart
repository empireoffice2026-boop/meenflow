import 'package:uuid/uuid.dart';

import '../../domain/entities/box_move.dart';
import '../../domain/entities/lr_entry.dart';
import '../cloud/cloud_backend.dart';
import '../cloud/cloud_service.dart';

enum CrateStatus { available, dispatched }

class NumberedCrate {
  final String id;
  final String crateNumber;
  final CrateStatus status;
  final String? assignedTo;
  final DateTime updatedAt;

  const NumberedCrate({
    required this.id,
    required this.crateNumber,
    this.status = CrateStatus.available,
    this.assignedTo,
    required this.updatedAt,
  });

  NumberedCrate copyWith({
    CrateStatus? status,
    String? assignedTo,
    DateTime? updatedAt,
  }) =>
      NumberedCrate(
        id: id,
        crateNumber: crateNumber,
        status: status ?? this.status,
        assignedTo: assignedTo,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'crateNumber': crateNumber,
        'status': status.name,
        'assignedTo': assignedTo,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory NumberedCrate.fromJson(Map<String, dynamic> json) => NumberedCrate(
        id: json['id'] as String,
        crateNumber: json['crateNumber'] as String,
        status: CrateStatus.values.byName(json['status'] as String),
        assignedTo: json['assignedTo'] as String?,
        updatedAt: DateTime.parse(json['updatedAt'] as String),
      );
}

/// The company's own numbered crates, and suppliers' boxes to be returned.
class CrateService extends CloudService {
  static const _supplierCol = 'supplierBoxes';
  static const _col = 'crates';
  static const _movesCol = 'boxMoves';
  static const maxBatch = 400; // The database accepts 500 changes at once.

  List<NumberedCrate> _crates = [];
  List<SupplierBoxes> _supplierBoxes = [];
  List<BoxMove> _moves = [];

  CrateService(super.queue);

  /// Highest number first.
  List<NumberedCrate> get crates => List.unmodifiable(_crates);

  /// Fish boxes collected back, newest first.
  List<BoxMove> get moves => List.unmodifiable(_moves);

  /// Boxes still to be returned first, then newest first.
  List<SupplierBoxes> get supplierBoxes => List.unmodifiable(_supplierBoxes);

  static int _numberOf(NumberedCrate c) =>
      int.tryParse(
          RegExp(r'CR-(\d+)').firstMatch(c.crateNumber)?.group(1) ?? '') ??
      0;

  @override
  void startWatching() {
    watchList(
        _movesCol,
        (r) => _moves = parseAll(r, BoxMove.fromJson)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)));
    watchList(
        _col,
        (records) => _crates = parseAll(records, NumberedCrate.fromJson)
          ..sort((a, b) => _numberOf(b).compareTo(_numberOf(a))));
    watchList(
        _supplierCol,
        (records) => _supplierBoxes = parseAll(records, SupplierBoxes.fromJson)
          ..sort((a, b) {
            if ((a.pending > 0) != (b.pending > 0)) {
              return a.pending > 0 ? -1 : 1;
            }
            return b.receivedAt.compareTo(a.receivedAt);
          }));
  }

  @override
  void clear() {
    _crates = [];
    _supplierBoxes = [];
    _moves = [];
  }

  // The crate number is the id, so two phones cannot create the same crate
  // twice.
  RecordWrite _write(NumberedCrate c) =>
      RecordWrite.set(_col, c.id, c.toJson()..remove('id'));

  Future<void> addCratesBatch(int count) async {
    if (count <= 0) return;
    if (count > maxBatch) {
      throw StateError('Add at most $maxBatch crates at a time.');
    }
    final last = _crates.isEmpty ? 0 : _numberOf(_crates.first);
    final start = last < 100 ? 100 : last;
    final now = DateTime.now();
    queue.submitSimple([
      for (var i = 1; i <= count; i++)
        _write(NumberedCrate(
          id: 'CR-${start + i}',
          crateNumber: 'CR-${start + i}',
          updatedAt: now,
        )),
    ]);
  }

  /// Gives crates to a salesperson, optionally for one of their customers.
  Future<void> giveCrates(Iterable<String> crateIds,
      {required String salesperson, String customer = ''}) async {
    final to = customer.trim().isEmpty
        ? salesperson.trim()
        : '${salesperson.trim()} → ${customer.trim()}';
    final ids = crateIds.toSet();
    final free = _crates
        .where((c) => ids.contains(c.id) && c.status == CrateStatus.available);
    if (free.isEmpty) return;
    if (free.length > maxBatch) {
      throw StateError('Give at most $maxBatch crates at a time.');
    }
    final now = DateTime.now();
    queue.submitSimple([
      for (final c in free)
        _write(c.copyWith(
            status: CrateStatus.dispatched, assignedTo: to, updatedAt: now)),
    ]);
  }

  Future<void> collectCrates(Iterable<String> crateIds) async {
    final ids = crateIds.toSet();
    final out = _crates
        .where((c) => ids.contains(c.id) && c.status == CrateStatus.dispatched);
    if (out.isEmpty) return;
    if (out.length > maxBatch) {
      throw StateError('Collect at most $maxBatch crates at a time.');
    }
    final now = DateTime.now();
    queue.submitSimple([
      for (final c in out)
        _write(c.copyWith(status: CrateStatus.available, updatedAt: now)),
    ]);
  }

  /// Removes crates made by mistake or broken. Only ones in the company.
  Future<void> deleteCrates(Iterable<String> crateIds) async {
    final ids = crateIds.toSet();
    final free = _crates
        .where((c) => ids.contains(c.id) && c.status == CrateStatus.available);
    if (free.isEmpty) return;
    if (free.length > maxBatch) {
      throw StateError('Delete at most $maxBatch crates at a time.');
    }
    queue.submitSimple([for (final c in free) RecordWrite.delete(_col, c.id)]);
  }

  /// Records boxes coming back from [from], to the company or to the
  /// salesperson [toSeller] who picked them up at a customer.
  Future<void> collectBoxes(
    BoxHolding from, {
    required int boxes,
    required String by,
    String toSeller = '',
  }) async {
    if (boxes <= 0 || boxes > from.empty) {
      throw StateError('Enter 1 to ${from.empty} boxes.');
    }
    queue.submitSimple([
      RecordWrite.set(_movesCol, const Uuid().v4(), {
        'boxType': from.boxType,
        'boxes': boxes,
        'fromKind': from.kind.name,
        'from': from.key,
        'fromName': from.name,
        'to': toSeller,
        'createdBy': by,
        'createdAt': DateTime.now().toIso8601String(),
      }),
    ]);
  }

  /// Takes back a collection entered by mistake.
  Future<void> undoMove(String id) async =>
      queue.submitSimple([RecordWrite.delete(_movesCol, id)]);

  Future<void> returnSupplierBoxes(String id, int count) async {
    final b = _supplierBoxes.where((b) => b.id == id).firstOrNull;
    if (b == null) return;
    if (count <= 0 || count > b.pending) {
      throw StateError('Enter 1 to ${b.pending} boxes.');
    }
    queue.submitSimple([
      RecordWrite.update(
          _supplierCol, id, {'returnedAt': DateTime.now().toIso8601String()},
          increments: {'returnedBoxes': count}),
    ]);
  }
}
