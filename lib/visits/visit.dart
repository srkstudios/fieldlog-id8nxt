import 'package:uuid/uuid.dart';

class Visit {
  Visit({
    required this.id,
    required this.shop,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.syncedAt,
  });

  factory Visit.create(String shop, String outcome, String note) => Visit(
    id: const Uuid().v4(),
    shop: shop.trim(),
    outcome: outcome.trim(),
    note: note.trim(),
    createdAt: DateTime.now(),
  );

  final String id, shop, outcome, note;
  final DateTime createdAt;
  final DateTime? syncedAt;

  Map<String, Object?> toRow() => {
    'id': id,
    'shop': shop,
    'outcome': outcome,
    'note': note,
    'created': createdAt.millisecondsSinceEpoch,
    'synced': syncedAt?.millisecondsSinceEpoch,
  };

  factory Visit.fromRow(Map<String, Object?> row) => Visit(
    id: row['id'] as String,
    shop: row['shop'] as String,
    outcome: row['outcome'] as String,
    note: row['note'] as String,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['created'] as int),
    syncedAt: readTime(row['synced']),
  );

  static DateTime? readTime(Object? value) =>
      value == null ? null : DateTime.fromMillisecondsSinceEpoch(value as int);
}

typedef VisitLog = ({List<Visit> today, int pending, DateTime? lastSync});
