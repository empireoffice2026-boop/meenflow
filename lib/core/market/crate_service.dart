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

class CrateService extends CloudService {
  static const _col = 'crates';
  static const maxBatch = 400; // The database accepts 500 changes at once.

  List<NumberedCrate> _crates = [];

  CrateService(super.queue);

  /// Highest number first.
  List<NumberedCrate> get crates => List.unmodifiable(_crates);

  static int _numberOf(NumberedCrate c) =>
      int.tryParse(
          RegExp(r'CR-(\d+)').firstMatch(c.crateNumber)?.group(1) ?? '') ??
      0;

  @override
  void startWatching() => watchList(
      _col,
      (records) => _crates = records.map(NumberedCrate.fromJson).toList()
        ..sort((a, b) => _numberOf(b).compareTo(_numberOf(a))));

  @override
  void clear() => _crates = [];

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

  Future<void> dispatchCrate(String crateId, String assignedTo) =>
      _change(crateId, CrateStatus.dispatched, assignedTo.trim());

  Future<void> collectCrate(String crateId) =>
      _change(crateId, CrateStatus.available, null);

  Future<void> _change(String id, CrateStatus status, String? to) async {
    final crate = _crates.where((c) => c.id == id).firstOrNull;
    if (crate == null) return;
    queue.submitSimple([
      _write(crate.copyWith(
          status: status, assignedTo: to, updatedAt: DateTime.now()))
    ]);
  }
}
