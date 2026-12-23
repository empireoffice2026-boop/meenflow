import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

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

class CrateService extends ChangeNotifier {
  static const _cratesKey = 'meenflow_numbered_crates_v1';
  final Uuid _uuid = const Uuid();

  List<NumberedCrate> _crates = [];
  List<NumberedCrate> get crates => List.unmodifiable(_crates);

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cratesKey);
    if (raw != null) {
      _crates = (jsonDecode(raw) as List)
          .map((e) => NumberedCrate.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (_crates.isEmpty) {
      final now = DateTime.now();
      _crates = [
        NumberedCrate(id: 'c-101', crateNumber: 'CR-101', updatedAt: now),
        NumberedCrate(id: 'c-102', crateNumber: 'CR-102', updatedAt: now),
        NumberedCrate(
          id: 'c-103',
          crateNumber: 'CR-103',
          status: CrateStatus.dispatched,
          assignedTo: 'Rashid (Sales) → Metro Fish Traders',
          updatedAt: now,
        ),
      ];
      await _persist();
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _cratesKey, jsonEncode(_crates.map((e) => e.toJson()).toList()));
  }

  Future<void> addCratesBatch(int count) async {
    if (count <= 0) return;
    int maxNum = 100;
    for (final c in _crates) {
      final match = RegExp(r'CR-(\d+)').firstMatch(c.crateNumber);
      if (match != null) {
        final numVal = int.tryParse(match.group(1) ?? '') ?? 0;
        if (numVal > maxNum) maxNum = numVal;
      }
    }
    final now = DateTime.now();
    for (int i = 1; i <= count; i++) {
      _crates.insert(
        0,
        NumberedCrate(
          id: _uuid.v4(),
          crateNumber: 'CR-${maxNum + i}',
          updatedAt: now,
        ),
      );
    }
    await _persist();
    notifyListeners();
  }

  Future<void> dispatchCrate(String crateId, String assignedTo) async {
    final idx = _crates.indexWhere((c) => c.id == crateId);
    if (idx == -1) return;
    _crates[idx] = _crates[idx].copyWith(
      status: CrateStatus.dispatched,
      assignedTo: assignedTo.trim(),
      updatedAt: DateTime.now(),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> collectCrate(String crateId) async {
    final idx = _crates.indexWhere((c) => c.id == crateId);
    if (idx == -1) return;
    _crates[idx] = _crates[idx].copyWith(
      status: CrateStatus.available,
      assignedTo: null,
      updatedAt: DateTime.now(),
    );
    await _persist();
    notifyListeners();
  }
}
