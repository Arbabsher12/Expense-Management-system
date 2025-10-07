class Txn {
  int? id;
  DateTime date;
  double amount;
  bool isIncome;
  String category;
  String? subcategory;
  String? notes;
  bool isDone;

  Txn({
    this.id,
    required this.date,
    required this.amount,
    required this.isIncome,
    required this.category,
    this.subcategory,
    this.notes,
    this.isDone = true,
  });

  Map<String, dynamic> toMap() => {
    'date': date.millisecondsSinceEpoch,
    'amount': amount,
    'isIncome': isIncome ? 1 : 0,
    'category': category,
    'subcategory': subcategory,
    'notes': notes,
    'isDone': isDone ? 1 : 0,
  };

  factory Txn.fromMap(Map<String, dynamic> m) => Txn(
    id: m['id'] as int?,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    amount: (m['amount'] as num).toDouble(),
    isIncome: (m['isIncome'] as int?) == 1,
    category: (m['category'] as String?) ?? '',
    subcategory: m['subcategory'] as String?,
    notes: m['notes'] as String?,
    isDone: (m['isDone'] as int?) == 1,
  );
}
