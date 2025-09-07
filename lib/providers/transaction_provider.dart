import 'package:flutter/material.dart';
import '../db/database_helper.dart';
import '../models/transaction_model.dart';

class TransactionProvider extends ChangeNotifier {
  List<Txn> transactions = [];

  Future<void> loadAll() async {
    final rows = await DatabaseHelper.getAllTransactions();
    transactions = rows.map((r) => Txn.fromMap(r)).toList();
    notifyListeners();
  }

  Future<void> addTransaction(Txn txn) async {
  await DatabaseHelper.insertTransactionStatic(txn.toMap());
    await loadAll();
  }

  Future<void> updateTransaction(Txn txn) async {
    if (txn.id == null) return;
    await DatabaseHelper.updateTransactionStatic(txn.id!, txn.toMap());
    await loadAll();
  }

  Future<void> deleteTransaction(int id) async {
    await DatabaseHelper.deleteTransactionStatic(id);
    await loadAll();
  }
}
