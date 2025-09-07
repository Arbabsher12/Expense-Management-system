import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/transaction_provider.dart'; 
import 'screens/add_transaction.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:intl/intl.dart';
import 'screens/category_detail.dart';
import 'models/transaction_model.dart';
import 'db/database_helper.dart';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import 'screens/subcategory_detail.dart';
void main() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  runApp(
  ChangeNotifierProvider(
    create: (_) => TransactionProvider()..loadAll(),
    child: const MyApp(),
  ),
);
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tinkere Expense Manager',
      theme: ThemeData(primarySwatch: Colors.teal),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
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

  Future<void> _exportData(BuildContext context) async {
    try {
      final data = await DatabaseHelper.instance.exportData();
      final encoder = const JsonEncoder.withIndent('  ');
      final content = encoder.convert(data);

      final dateStr = DateFormat('dd_MM_yy').format(DateTime.now()); // e.g. 06_09_25
      final defaultName = '${dateStr}_expense_manager.json';

      final String? savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save export file',
        fileName: defaultName,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (savePath == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Export cancelled')));
        return;
      }

      final file = File(savePath);
      await file.writeAsString(content);

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exported to ${file.path}')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _importData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Data'),
        content: const Text('This will replace all existing data. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // For desktop, use file picker
      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
        try {
          FilePickerResult? result = await FilePicker.platform.pickFiles(
            type: FileType.custom,
            allowedExtensions: ['json'],
            allowMultiple: false,
          );

          if (result != null && result.files.single.path != null) {
            final file = File(result.files.single.path!);
            final jsonString = await file.readAsString();
            
            try {
              final data = jsonDecode(jsonString);
              final success = await DatabaseHelper.instance.importData(data);
              if (success) {
                await context.read<TransactionProvider>().loadAll();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Data imported successfully from ${result.files.single.name}!')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Import failed. Check your data format.')),
                );
              }
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Invalid JSON format: $e')),
              );
            }
          }
        } catch (e) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('File picker error: $e')),
          );
        }
      } else {
        // For mobile, show manual input dialog as fallback
        final controller = TextEditingController();
        final result = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Import Data'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Paste your JSON backup data below:'),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  maxLines: 10,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Paste JSON data here...',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, controller.text),
                child: const Text('Import'),
              ),
            ],
          ),
        );

        if (result != null && result.isNotEmpty) {
          try {
            final data = jsonDecode(result);
            final success = await DatabaseHelper.instance.importData(data);
            if (success) {
              await context.read<TransactionProvider>().loadAll();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Data imported successfully!')),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Import failed. Check your data format.')),
              );
            }
          } catch (e) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Invalid JSON format: $e')),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final txnProvider = Provider.of<TransactionProvider>(context);
    final txns = txnProvider.transactions;

    // moved: declare local helper functions BEFORE using them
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

    // Now compute filtered list and totals
    final filtered = txns.where((t) =>
      matchesCategory(t) &&
      matchesSearch(t) &&
      matchesDate(t)
    ).toList();

    final double totalIncome = filtered.where((t) => t.isIncome).fold(0.0, (sum, t) => sum + t.amount);
    final double totalExpense = filtered.where((t) => !t.isIncome).fold(0.0, (sum, t) => sum + t.amount);
    final double balance = totalIncome - totalExpense;
    
    final currencyFormat = NumberFormat.currency(symbol: 'PKR', decimalDigits: 2);
    final dateFormat = DateFormat('EEE, dd MMM, yyyy');

    final categories = <String>{'All', ...txns.map((t) => t.category).where((c) => c.isNotEmpty)}.toList()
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
                await _exportData(context);
              } else if (value == 'import') {
                await _importData(context);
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    _StatTile(
                      label: 'Balance',
                      value: currencyFormat.format(balance),
                      color: Colors.teal,
                      icon: Icons.account_balance_wallet,
                    ),
                    const SizedBox(width: 12),
                    _StatTile(
                      label: 'Income',
                      value: currencyFormat.format(totalIncome),
                      color: Colors.green,
                      icon: Icons.arrow_upward,
                    ),
                    const SizedBox(width: 12),
                    _StatTile(
                      label: 'Expense',
                      value: currencyFormat.format(totalExpense),
                      color: Colors.red,
                      icon: Icons.arrow_downward,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search),
                              hintText: 'Search notes/category/subcategory',
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            if (_searchCtrl.text.isNotEmpty) {
                              _searchCtrl.clear();
                              setState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isDense: true,
                            initialValue: categories.contains(_selectedCategory) ? _selectedCategory : 'All',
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
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(
                              _startDate == null
                                  ? 'Start date'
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
                                  ? 'End date'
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
                          tooltip: 'Clear filters',
                          icon: const Icon(Icons.filter_alt_off),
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
          ),
          Expanded(
            child: txns.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.receipt_long, size: 64, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('No transactions yet', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => context.read<TransactionProvider>().loadAll(),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final t = filtered[index];
                        final Color tone = t.isIncome ? Colors.green : Colors.red;
                        return Card(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          elevation: 2,
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: tone.withOpacity(0.15),
                              child: Icon(t.isIncome ? Icons.arrow_upward : Icons.arrow_downward, color: tone),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    currencyFormat.format(t.amount),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: tone,
                                    ),
                                  ),
                                ),
                                Text(
                                  dateFormat.format(t.date),
                                  style: const TextStyle(color: Colors.grey),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4.0),
                              child: Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Chip(
                                    label: Text(t.isIncome ? 'Income' : 'Expense'),
                                    backgroundColor: tone.withOpacity(0.1),
                                    labelStyle: TextStyle(color: tone),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                  ),
                                  Chip(
                                    label: Text(t.isDone ? 'Done' : 'Pending'),
                                    backgroundColor: (t.isDone ? Colors.blue : Colors.orange).withOpacity(0.1),
                                    labelStyle: TextStyle(color: t.isDone ? Colors.blue : Colors.orange),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                  ),
                                  if (t.category.isNotEmpty)
                                    InkWell(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => CategoryDetailScreen(categoryName: t.category),
                                          ),
                                        );
                                      },
                                      child: Chip(
                                        label: Text(t.category),
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                      ),
                                    ),
                                  if ((t.subcategory ?? '').isNotEmpty)
                                    InkWell(
                                      onTap: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => SubcategoryDetailScreen(
                                              categoryName: t.category,
                                              subcategoryName: t.subcategory!,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Chip(
                                        label: Text(t.subcategory!),
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                      ),
                                    ),
                                  if ((t.notes ?? '').isNotEmpty)
                                    Container(
                                      width: double.infinity,
                                      alignment: Alignment.center,
                                      child: Text(
                                        '• ${t.notes}',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: Colors.black87),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: t.isDone ? 'Mark as pending' : 'Mark as done',
                                  icon: Icon(t.isDone ? Icons.check_circle : Icons.radio_button_unchecked, color: t.isDone ? Colors.blue : Colors.orange),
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
                                PopupMenuButton<String>(
                                  onSelected: (value) async {
                                    if (value == 'view_category') {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => CategoryDetailScreen(categoryName: t.category),
                                        ),
                                      );
                                    }
                                  },
                                  itemBuilder: (ctx) => [
                                    const PopupMenuItem(
                                      value: 'view_category',
                                      child: Text('View Category Detail'),
                                    ),
                                  ],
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
                                  icon: const Icon(Icons.delete, color: Colors.redAccent),
                                  onPressed: () async {
                                    final confirmed = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: const Text('Delete transaction?'),
                                        content: const Text('This action cannot be undone.'),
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
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => AddTransactionPage()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}
