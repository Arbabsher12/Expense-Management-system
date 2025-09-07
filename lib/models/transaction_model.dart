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
    'date': date.toIso8601String(),
    'amount': amount,
    'type': isIncome ? 'Income' : 'Expense',
    'category': category,
    'subcategory': subcategory,
    'notes': notes,
    'status': isDone ? 'done' : 'pending',
  };

  factory Txn.fromMap(Map<String, dynamic> m) => Txn(
    id: m['id'] as int?,
    date: DateTime.parse(m['date'] as String),
    amount: (m['amount'] as num).toDouble(),
    isIncome: (m['type'] as String?) == 'Income',
    category: (m['category'] as String?) ?? '',
    subcategory: m['subcategory'] as String?,
    notes: m['notes'] as String?,
    isDone: ((m['status'] as String?) ?? 'done') == 'done',
  );
}
