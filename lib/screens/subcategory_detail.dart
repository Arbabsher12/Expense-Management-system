import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/transaction_provider.dart';
import '../models/transaction_model.dart';
import 'add_transaction.dart';

class SubcategoryDetailScreen extends StatefulWidget {
  final String categoryName;
  final String subcategoryName;
  
  const SubcategoryDetailScreen({
    super.key,
    required this.categoryName,
    required this.subcategoryName,
  });

  @override
  State<SubcategoryDetailScreen> createState() => _SubcategoryDetailScreenState();
}

class _SubcategoryDetailScreenState extends State<SubcategoryDetailScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.categoryName} - ${widget.subcategoryName}'),
        backgroundColor: Colors.teal,
        centerTitle: true,
      ),
      body: Builder(
        builder: (context) {
          try {
            final provider = Provider.of<TransactionProvider>(context, listen: true);
            // Get all transactions for this category and subcategory
            final subcategoryTransactions = provider.transactions
                .where((transaction) => 
                    transaction.category == widget.categoryName &&
                    transaction.subcategory == widget.subcategoryName)
                .toList();

            if (subcategoryTransactions.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.receipt_long,
                      size: 64,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'No transactions found',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Add some transactions to see them here',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
            }

            // Calculate totals
            final totalIncome = subcategoryTransactions
                .where((t) => t.isIncome)
                .fold(0.0, (sum, t) => sum + t.amount);
            
            final totalExpense = subcategoryTransactions
                .where((t) => !t.isIncome)
                .fold(0.0, (sum, t) => sum + t.amount);
            
            final balance = totalIncome - totalExpense;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Statistics Card (scrollable, not fixed)
                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        // Balance
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.teal.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.account_balance_wallet, color: Colors.teal),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Balance',
                                    style: TextStyle(
                                      color: Colors.teal,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'PKR ${NumberFormat('#,##0.00').format(balance)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Income and Expense
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.arrow_upward, color: Colors.green, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Income',
                                          style: TextStyle(
                                            color: Colors.green,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'PKR ${NumberFormat('#,##0.00').format(totalIncome)}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.arrow_downward, color: Colors.red, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Expense',
                                          style: TextStyle(
                                            color: Colors.red,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'PKR ${NumberFormat('#,##0.00').format(totalExpense)}',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 16),
                
                // Transactions List
                ...subcategoryTransactions.map((transaction) {
                  final isIncome = transaction.isIncome;
                  final color = isIncome ? Colors.green : Colors.red;
                  
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: color.withOpacity(0.1),
                        child: Icon(
                          isIncome ? Icons.arrow_upward : Icons.arrow_downward,
                          color: color,
                        ),
                      ),
                      title: Text(
                        'PKR ${NumberFormat('#,##0.00').format(transaction.amount)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: color,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('EEE, dd MMM, yyyy').format(transaction.date),
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Chip(
                                label: Text(
                                  transaction.isDone ? 'Done' : 'Pending',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                backgroundColor: (transaction.isDone ? Colors.blue : Colors.orange).withOpacity(0.1),
                                labelStyle: TextStyle(
                                  color: transaction.isDone ? Colors.blue : Colors.orange,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              if (transaction.notes != null && transaction.notes!.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    transaction.notes!,
                                    style: const TextStyle(fontSize: 12),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: Icon(
                              transaction.isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                              color: transaction.isDone ? Colors.blue : Colors.orange,
                            ),
                            onPressed: () async {
                              final updatedTransaction = Txn(
                                id: transaction.id,
                                date: transaction.date,
                                amount: transaction.amount,
                                isIncome: transaction.isIncome,
                                category: transaction.category,
                                subcategory: transaction.subcategory,
                                notes: transaction.notes,
                                isDone: !transaction.isDone,
                              );
                              await provider.updateTransaction(updatedTransaction);
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.teal),
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AddTransactionPage(existing: transaction),
                                ),
                              );
                              if (context.mounted) {
                                await provider.loadAll();
                              }
                            },
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async {
                              final confirmed = await showDialog<bool>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Delete Transaction'),
                                  content: const Text('Are you sure you want to delete this transaction?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(context, true),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirmed == true && transaction.id != null) {
                                await provider.deleteTransaction(transaction.id!);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ],
            );
          } catch (e) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error,
                    size: 64,
                    color: Colors.red,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Error loading subcategory details',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.red,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Error: $e',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }
}