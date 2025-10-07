import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/transaction_provider.dart';
import '../models/transaction_model.dart';
import 'add_transaction.dart';
import 'subcategory_detail.dart';

class CategoryDetailScreen extends StatefulWidget {
  final String categoryName;
  
  const CategoryDetailScreen({
    super.key,
    required this.categoryName,
  });

  @override
  State<CategoryDetailScreen> createState() => _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends State<CategoryDetailScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.categoryName),
        backgroundColor: Colors.teal,
        centerTitle: true,
      ),
      body: Builder(
        builder: (context) {
          try {
            final provider = Provider.of<TransactionProvider>(context, listen: true);
            // Get all transactions for this category
            final categoryTransactions = provider.transactions
                .where((transaction) => transaction.category == widget.categoryName)
                .toList();

            if (categoryTransactions.isEmpty) {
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
            final totalIncome = categoryTransactions
                .where((t) => t.isIncome)
                .fold(0.0, (sum, t) => sum + t.amount);
            
            final totalExpense = categoryTransactions
                .where((t) => !t.isIncome)
                .fold(0.0, (sum, t) => sum + t.amount);
            
            final balance = totalIncome - totalExpense;

            // Group by subcategory
            final Map<String, List<Txn>> subcategoryGroups = {};
            for (final transaction in categoryTransactions) {
              final subcategory = transaction.subcategory ?? 'No Subcategory';
              if (!subcategoryGroups.containsKey(subcategory)) {
                subcategoryGroups[subcategory] = [];
              }
              subcategoryGroups[subcategory]!.add(transaction);
            }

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
                
                // Subcategory Groups
                ...subcategoryGroups.entries.map((entry) {
                  final subcategory = entry.key;
                  final transactions = entry.value;
                  
                  // Calculate subcategory totals
                  final subIncome = transactions
                      .where((t) => t.isIncome)
                      .fold(0.0, (sum, t) => sum + t.amount);
                  final subExpense = transactions
                      .where((t) => !t.isIncome)
                      .fold(0.0, (sum, t) => sum + t.amount);
                  final subBalance = subIncome - subExpense;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      children: [
                        // Subcategory Header
                        InkWell(
                          onTap: subcategory != 'No Subcategory' ? () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SubcategoryDetailScreen(
                                  categoryName: widget.categoryName,
                                  subcategoryName: subcategory,
                                ),
                              ),
                            );
                          } : null,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.teal.withOpacity(0.05),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(12),
                                topRight: Radius.circular(12),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        subcategory,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${transactions.length} transaction${transactions.length == 1 ? '' : 's'}',
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      'PKR ${NumberFormat('#,##0.00').format(subBalance)}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: subBalance >= 0 ? Colors.green : Colors.red,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Inc: PKR ${NumberFormat('#,##0.00').format(subIncome)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.green,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Exp: PKR ${NumberFormat('#,##0.00').format(subExpense)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (subcategory != 'No Subcategory') ...[
                                  const SizedBox(width: 8),
                                  const Icon(Icons.chevron_right, color: Colors.teal),
                                ],
                              ],
                            ),
                          ),
                        ),
                        // Transactions
                        ...transactions.map((transaction) {
                          final isIncome = transaction.isIncome;
                          final color = isIncome ? Colors.green : Colors.red;
                          
                          return ListTile(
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
                          );
                        }),
                      ],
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
                    'Error loading category details',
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