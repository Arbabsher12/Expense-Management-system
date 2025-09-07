import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/transaction_provider.dart';
import '../models/transaction_model.dart';
import 'add_transaction.dart';

class SubcategoryDetailScreen extends StatefulWidget {
  final String categoryName;
  final String subcategoryName;
  const SubcategoryDetailScreen({super.key, required this.categoryName, required this.subcategoryName});

  @override
  State<SubcategoryDetailScreen> createState() => _SubcategoryDetailScreenState();
}

class _SubcategoryDetailScreenState extends State<SubcategoryDetailScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  DateTime? _startDate;
  DateTime? _endDate;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final txns = context.watch<TransactionProvider>().transactions
        .where((t) => t.category == widget.categoryName && (t.subcategory ?? '') == widget.subcategoryName)
        .toList();

    final currencyFormat = NumberFormat.currency(symbol: 'PKR', decimalDigits: 2);
    final dateFormat = DateFormat('EEE, dd MMM, yyyy');

    // helpers
    bool matchesSearch(Txn t) {
      final q = _searchCtrl.text.trim().toLowerCase();
      if (q.isEmpty) return true;
      final fields = [t.category, t.subcategory ?? '', t.notes ?? '']
          .map((s) => s.toLowerCase());
      return fields.any((f) => f.contains(q));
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

    final filtered = txns.where((t) => matchesSearch(t) && matchesDate(t)).toList();

    final double totalIncome = filtered.where((t) => t.isIncome).fold(0.0, (s, t) => s + t.amount);
    final double totalExpense = filtered.where((t) => !t.isIncome).fold(0.0, (s, t) => s + t.amount);
    final double balance = totalIncome - totalExpense;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.categoryName} - ${widget.subcategoryName}'),
        backgroundColor: Colors.teal,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // stats
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    _Stat(label: 'Balance', value: currencyFormat.format(balance), color: Colors.teal, icon: Icons.account_balance_wallet),
                    const SizedBox(width: 12),
                    _Stat(label: 'Income', value: currencyFormat.format(totalIncome), color: Colors.green, icon: Icons.arrow_upward),
                    const SizedBox(width: 12),
                    _Stat(label: 'Expense', value: currencyFormat.format(totalExpense), color: Colors.red, icon: Icons.arrow_downward),
                  ],
                ),
              ),
            ),
          ),

          // search + date filters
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
                              hintText: 'Search notes',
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
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(
                              _startDate == null ? 'Start date' : DateFormat('dd/MM/yyyy').format(_startDate!),
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _startDate ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2101),
                              );
                              if (picked != null) setState(() => _startDate = picked);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_month, size: 18),
                            label: Text(
                              _endDate == null ? 'End date' : DateFormat('dd/MM/yyyy').format(_endDate!),
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _endDate ?? DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2101),
                              );
                              if (picked != null) setState(() => _endDate = picked);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Clear filters',
                          icon: const Icon(Icons.filter_alt_off),
                          onPressed: () {
                            setState(() {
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
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.receipt_long, size: 64, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('No transactions', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final t = filtered[index];
                      final tone = t.isIncome ? Colors.green : Colors.red;
                      return Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 2,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: tone.withOpacity(0.15),
                            child: Icon(t.isIncome ? Icons.arrow_upward : Icons.arrow_downward, color: tone),
                          ),
                          title: Text(currencyFormat.format(t.amount), style: TextStyle(color: tone, fontWeight: FontWeight.w700)),
                          subtitle: Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(dateFormat.format(t.date)),
                              Chip(
                                label: Text(t.isDone ? 'Done' : 'Pending'),
                                backgroundColor: (t.isDone ? Colors.blue : Colors.orange).withOpacity(0.1),
                                labelStyle: TextStyle(color: t.isDone ? Colors.blue : Colors.orange),
                                visualDensity: VisualDensity.compact,
                              ),
                              if ((t.notes ?? '').isNotEmpty) Text('• ${t.notes!}'),
                            ],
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
                                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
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
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final IconData icon;
  const _Stat({required this.label, required this.value, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(color: color.withOpacity(0.08), borderRadius: BorderRadius.circular(12)),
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
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}


