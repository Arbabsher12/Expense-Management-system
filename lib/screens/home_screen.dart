import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'dart:io';
import 'dart:convert';
import '../providers/transaction_provider.dart';
import '../models/transaction_model.dart';
import 'add_transaction.dart';
import 'category_detail.dart';
import 'subcategory_detail.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // Export transactions to CSV file
  Future<void> _exportTransactions() async {
    try {
      final transactions = context.read<TransactionProvider>().transactions;
      if (transactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No transactions to export')),
        );
        return;
      }

      // Create CSV data
      final List<List<dynamic>> csvData = [
        ['Date', 'Amount', 'Type', 'Category', 'Subcategory', 'Notes', 'Status']
      ];

      for (final transaction in transactions) {
        csvData.add([
          DateFormat('yyyy-MM-dd').format(transaction.date),
          transaction.amount,
          transaction.isIncome ? 'Income' : 'Expense',
          transaction.category,
          transaction.subcategory ?? '',
          transaction.notes ?? '',
          transaction.isDone ? 'Done' : 'Pending',
        ]);
      }

      // Convert to CSV string and then to bytes
      final csvString = const ListToCsvConverter().convert(csvData);
      final csvBytes = utf8.encode(csvString);

      // Let user choose where to save the file
      final fileName = 'expense_manager_export_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv';
      final String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Export File',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['csv'],
        bytes: csvBytes,
      );

      if (outputFile != null) {
        // File is already saved by FilePicker, just show success message
        final file = File(outputFile);

        // Show success message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Transactions exported successfully!\nSaved to: ${file.path}'),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        // User cancelled the save dialog
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Export cancelled')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  // Import transactions from CSV file
  Future<void> _importTransactions() async {
    try {
      // Pick CSV file
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return; // User cancelled
      }

      final file = File(result.files.first.path!);
      if (!await file.exists()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected file does not exist')),
        );
        return;
      }

      // Read and parse CSV
      final csvString = await file.readAsString();
      final csvData = const CsvToListConverter().convert(csvString);

      if (csvData.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CSV file is empty')),
        );
        return;
      }

      // Skip header row and parse transactions
      final List<Txn> importedTransactions = [];
      final dateFormat = DateFormat('yyyy-MM-dd');

      for (int i = 1; i < csvData.length; i++) {
        final row = csvData[i];
        if (row.length < 7) continue; // Skip incomplete rows

        try {
          final date = dateFormat.parse(row[0].toString());
          final amount = double.parse(row[1].toString());
          final isIncome = row[2].toString().toLowerCase() == 'income';
          final category = row[3].toString();
          final subcategory = row[4].toString().isEmpty ? null : row[4].toString();
          final notes = row[5].toString().isEmpty ? null : row[5].toString();
          final isDone = row[6].toString().toLowerCase() == 'done';

          final transaction = Txn(
            date: date,
            amount: amount,
            isIncome: isIncome,
            category: category,
            subcategory: subcategory,
            notes: notes,
            isDone: isDone,
          );

          importedTransactions.add(transaction);
        } catch (e) {
          // Skip invalid rows
          continue;
        }
      }

      if (importedTransactions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid transactions found in the file')),
        );
        return;
      }

      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Import Transactions'),
          content: Text('Import ${importedTransactions.length} transactions?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Import'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        // Add transactions to database
        final provider = context.read<TransactionProvider>();
        for (final transaction in importedTransactions) {
          await provider.addTransaction(transaction);
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Successfully imported ${importedTransactions.length} transactions'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTransactions = context.watch<TransactionProvider>().transactions;
    
    final currencyFormat = NumberFormat('#,##0.00');
    String formatCurrency(double amount) => 'PKR ${currencyFormat.format(amount)}';
    final dateFormat = DateFormat('EEE, dd MMM, yyyy');

    // Helper functions for filtering
    bool matchesSearch(Txn t) {
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isEmpty) return true;
      final fields = [t.category, t.subcategory ?? '', t.notes ?? '']
          .map((s) => s.toLowerCase());
      return fields.any((f) => f.contains(q));
    }

    bool matchesCategory(Txn t) {
      if (_selectedCategory == 'All') return true;
      return t.category == _selectedCategory;
    }

    bool matchesDate(Txn t) {
      if (_startDate != null) {
        final sd = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
        if (t.date.isBefore(sd)) return false;
      }
      if (_endDate != null) {
        final ed = DateTime(_endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59, 999);
        if (t.date.isAfter(ed)) return false;
      }
      return true;
    }

    // Compute filtered list and totals
    final filtered = allTransactions.where((t) =>
      matchesCategory(t) &&
      matchesSearch(t) &&
      matchesDate(t)
    ).toList();

    final double totalIncome = filtered.where((t) => t.isIncome).fold(0.0, (sum, t) => sum + t.amount);
    final double totalExpense = filtered.where((t) => !t.isIncome).fold(0.0, (sum, t) => sum + t.amount);
    final double balance = totalIncome - totalExpense;

    final categories = <String>{'All', ...allTransactions.map((t) => t.category).where((c) => c.isNotEmpty)}.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        title: const Text("Expense Manager"),
        centerTitle: true,
        backgroundColor: Colors.teal,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'export') {
                await _exportTransactions();
              } else if (value == 'import') {
                await _importTransactions();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'export',
                child: Row(
                  children: [
                    Icon(Icons.download, color: Colors.teal),
                    SizedBox(width: 8),
                    Text('Export Data'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import',
                child: Row(
                  children: [
                    Icon(Icons.upload, color: Colors.teal),
                    SizedBox(width: 8),
                    Text('Import Data'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: allTransactions.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.receipt_long, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'No transactions yet',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Tap the + button to add your first transaction',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: () => context.read<TransactionProvider>().loadAll(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Quick Stats Card (scrollable, not fixed)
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
                                  formatCurrency(balance),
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
                                        formatCurrency(totalIncome),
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
                                        formatCurrency(totalExpense),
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
                  
                  // Filters Card (scrollable, not fixed)
                  Card(
                    elevation: 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Filters',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Search Field
                          TextField(
                            controller: _searchCtrl,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Search transactions',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          // Category Dropdown
                          DropdownButtonFormField<String>(
                            value: _selectedCategory,
                            items: categories
                                .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                                .toList(),
                            onChanged: (val) => setState(() => _selectedCategory = val ?? 'All'),
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Date Filters
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.calendar_today, size: 18),
                                  label: Text(
                                    _startDate == null
                                        ? 'Start Date'
                                        : DateFormat('dd/MM/yyyy').format(_startDate!),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _startDate ?? DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2101),
                                    );
                                    if (picked != null) {
                                      setState(() => _startDate = picked);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.calendar_month, size: 18),
                                  label: Text(
                                    _endDate == null
                                        ? 'End Date'
                                        : DateFormat('dd/MM/yyyy').format(_endDate!),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  onPressed: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _endDate ?? DateTime.now(),
                                      firstDate: DateTime(2000),
                                      lastDate: DateTime(2101),
                                    );
                                    if (picked != null) {
                                      setState(() => _endDate = picked);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Clear Filters',
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  setState(() {
                                    _selectedCategory = 'All';
                                    _startDate = null;
                                    _endDate = null;
                                    _searchCtrl.clear();
                                  });
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Transactions List
                  if (filtered.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.search_off, size: 48, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'No transactions found',
                              style: TextStyle(fontSize: 16, color: Colors.grey),
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Try adjusting your filters',
                              style: TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...filtered.map((t) {
                      final Color tone = t.isIncome ? Colors.green : Colors.red;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Main content row
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Icon
                                  CircleAvatar(
                                    backgroundColor: tone.withOpacity(0.15),
                                    child: Icon(t.isIncome ? Icons.arrow_upward : Icons.arrow_downward, color: tone),
                                  ),
                                  const SizedBox(width: 12),
                                  // Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Amount
                                        Text(
                                          formatCurrency(t.amount),
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: tone,
                                            fontSize: 18,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        // Date
                                        Text(
                                          dateFormat.format(t.date),
                                          style: const TextStyle(
                                            color: Colors.grey,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        // Tags row
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            Chip(
                                              label: Text(t.isIncome ? 'Income' : 'Expense'),
                                              backgroundColor: tone.withOpacity(0.1),
                                              labelStyle: TextStyle(
                                                color: tone,
                                                fontSize: 11,
                                              ),
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            ),
                                            Chip(
                                              label: Text(t.isDone ? 'Done' : 'Pending'),
                                              backgroundColor: (t.isDone ? Colors.blue : Colors.orange).withOpacity(0.1),
                                              labelStyle: TextStyle(
                                                color: t.isDone ? Colors.blue : Colors.orange,
                                                fontSize: 11,
                                              ),
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            ),
                                            if (t.category.isNotEmpty)
                                              InkWell(
                                                onTap: () {
                                                  try {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => CategoryDetailScreen(categoryName: t.category),
                                                      ),
                                                    );
                                                  } catch (e) {
                                                    showDialog(
                                                      context: context,
                                                      builder: (context) => AlertDialog(
                                                        title: const Text('Navigation Error'),
                                                        content: Text('Failed to navigate to category: $e'),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(context),
                                                            child: const Text('OK'),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: Chip(
                                                  label: Text(t.category),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                  labelStyle: const TextStyle(fontSize: 11),
                                                ),
                                              ),
                                            if ((t.subcategory ?? '').isNotEmpty)
                                              InkWell(
                                                onTap: () {
                                                  try {
                                                    Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => SubcategoryDetailScreen(
                                                          categoryName: t.category,
                                                          subcategoryName: t.subcategory!,
                                                        ),
                                                      ),
                                                    );
                                                  } catch (e) {
                                                    showDialog(
                                                      context: context,
                                                      builder: (context) => AlertDialog(
                                                        title: const Text('Navigation Error'),
                                                        content: Text('Failed to navigate to subcategory: $e'),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(context),
                                                            child: const Text('OK'),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  }
                                                },
                                                child: Chip(
                                                  label: Text(t.subcategory!),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                  labelStyle: const TextStyle(fontSize: 11),
                                                ),
                                              ),
                                          ],
                                        ),
                                        // Notes
                                        if ((t.notes ?? '').isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 8.0),
                                            child: Text(
                                              '• ${t.notes}',
                                              style: const TextStyle(
                                                color: Colors.black87,
                                                fontSize: 13,
                                              ),
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // Action buttons
                              Padding(
                                padding: const EdgeInsets.only(top: 12.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                  children: [
                                    IconButton(
                                      tooltip: t.isDone ? 'Mark as Pending' : 'Mark as Done',
                                      icon: Icon(
                                        t.isDone ? Icons.check_circle : Icons.radio_button_unchecked,
                                        color: t.isDone ? Colors.blue : Colors.orange,
                                      ),
                                      onPressed: () async {
                                        final updated = Txn(
                                          id: t.id,
                                          date: t.date,
                                          amount: t.amount,
                                          isIncome: t.isIncome,
                                          category: t.category,
                                          subcategory: t.subcategory,
                                          notes: t.notes,
                                          isDone: !t.isDone,
                                        );
                                        await context.read<TransactionProvider>().updateTransaction(updated);
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Edit',
                                      icon: const Icon(Icons.edit, color: Colors.teal),
                                      onPressed: () async {
                                        await Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) => AddTransactionPage(existing: t),
                                          ),
                                        );
                                        if (context.mounted) {
                                          await context.read<TransactionProvider>().loadAll();
                                        }
                                      },
                                    ),
                                    IconButton(
                                      tooltip: 'Delete',
                                      icon: const Icon(Icons.delete, color: Colors.red),
                                      onPressed: () async {
                                        final confirmed = await showDialog<bool>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('Delete Transaction'),
                                            content: const Text('Are you sure you want to delete this transaction?'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(ctx, false),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () => Navigator.pop(ctx, true),
                                                child: const Text('Delete'),
                                              ),
                                            ],
                                          ),
                                        );
                                        if (confirmed == true && t.id != null) {
                                          await context.read<TransactionProvider>().deleteTransaction(t.id!);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.pushNamed(context, "/add");
          if (result == true) {
            // Refresh data if needed
          }
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}