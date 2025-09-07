// lib/widgets/add_transaction_form.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../db/database_helper.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';

class AddTransactionForm extends StatefulWidget {
  const AddTransactionForm({super.key});

  @override
  State<AddTransactionForm> createState() => _AddTransactionFormState();
}

class _AddTransactionFormState extends State<AddTransactionForm> {
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _subCtrl = TextEditingController();

  DateTime _date = DateTime.now();
  bool _isIncome = true;
  String? _selectedCategoryName;
  String? _selectedSubName;

  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadDropdowns();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    _subCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDropdowns() async {
    final cats = await DatabaseHelper.instance.getCategories(_isIncome ? 'income' : 'expense');
    setState(() {
      _categories = cats;
      // keep selection if possible, otherwise pick first
      if (_selectedCategoryName == null || !_categories.any((c) => c['name'] == _selectedCategoryName)) {
        _selectedCategoryName = _categories.isNotEmpty ? _categories.first['name'] as String : null;
        _selectedSubName = null;
        if (_selectedCategoryName != null) {
          final found = _categories.firstWhere((c) => c['name'] == _selectedCategoryName, orElse: () => {});
          final subs = (found['subcategories'] as List?) ?? [];
          if (subs.isNotEmpty) _selectedSubName = subs.first as String?;
        }
      } else {
        final found = _categories.firstWhere((c) => c['name'] == _selectedCategoryName, orElse: () => {});
        final subs = (found['subcategories'] as List?) ?? [];
        if (subs.isNotEmpty && ( _selectedSubName == null || !subs.contains(_selectedSubName) )) {
          _selectedSubName = subs.isNotEmpty ? subs.first as String : null;
        }
      }
    });
  }

  Future<void> _addCategoryDialog() async {
    final nameCtrl = TextEditingController();
    final subsCtrl = TextEditingController();
    final type = _isIncome ? 'income' : 'expense';

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add category'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Category name')),
            const SizedBox(height: 8),
            TextField(controller: subsCtrl, decoration: const InputDecoration(labelText: 'Subcategories (comma separated)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (result == true && nameCtrl.text.trim().isNotEmpty) {
      final subs = subsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      await DatabaseHelper.instance.insertCategory(nameCtrl.text.trim(), type, subs);
      await _loadDropdowns();
      if (context.mounted) {
        await context.read<TransactionProvider>().loadAll();
      }
      // select the newly added category
      setState(() {
        _selectedCategoryName = nameCtrl.text.trim();
        _selectedSubName = subs.isNotEmpty ? subs.first : null;
      });
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text);
    if (amount == null || _selectedCategoryName == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Provide amount and category')));
      }
      return;
    }

    final txn = Txn(
      id: null,
      date: _date,
      amount: amount,
      isIncome: _isIncome,
      category: _selectedCategoryName ?? '',
      subcategory: (_selectedSubName?.trim().isEmpty ?? true) ? null : _selectedSubName,
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      isDone: false,
    );

    await Provider.of<TransactionProvider>(context, listen: false).addTransaction(txn);
    if (context.mounted) {
      await context.read<TransactionProvider>().loadAll();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved')));
    }
    _amountCtrl.clear();
    _notesCtrl.clear();
    setState(() {
      _selectedSubName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat.yMMMMd().add_jm().format(_date);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
              ),
              const SizedBox(width: 8),
              ToggleButtons(
                isSelected: [_isIncome, !_isIncome],
                onPressed: (i) {
                  setState(() {
                    _isIncome = (i == 0);
                    _selectedCategoryName = null;
                    _selectedSubName = null;
                    _loadDropdowns();
                  });
                },
                children: const [Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Income')), Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('Expense'))],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedCategoryName,
                  items: _categories.map((c) => DropdownMenuItem<String>(
                    value: c['name'] as String,
                    child: Text(c['name'] as String),
                  )).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedCategoryName = val;
                      final found = _categories.firstWhere((c) => c['name'] == val, orElse: () => {});
                      final subs = (found['subcategories'] as List?) ?? [];
                      _selectedSubName = subs.isNotEmpty ? subs.first as String : null;
                    });
                  },
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
              ),
              IconButton(
                tooltip: 'Add category',
                icon: const Icon(Icons.add),
                onPressed: _addCategoryDialog,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // subcategory: choose from category's subs or free text
          Builder(builder: (ctx) {
            final found = _categories.firstWhere((c) => c['name'] == _selectedCategoryName, orElse: () => {});
            final subs = (found['subcategories'] as List?) ?? [];
            if (subs.isNotEmpty) {
              return DropdownButtonFormField<String>(
                value: _selectedSubName,
                items: subs.map((s) => DropdownMenuItem(value: s as String, child: Text(s as String))).toList(),
                onChanged: (v) => setState(() => _selectedSubName = v),
                decoration: const InputDecoration(labelText: 'Subcategory'),
              );
            } else {
              return TextFormField(
                controller: _subCtrl,
                decoration: const InputDecoration(labelText: 'Subcategory (optional)'),
                onChanged: (v) => _selectedSubName = v.trim().isEmpty ? null : v.trim(),
              );
            }
          }),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notesCtrl,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.calendar_today),
                label: Text(dateLabel),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) {
                    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
                    setState(() {
                      _date = DateTime(picked.year, picked.month, picked.day, time?.hour ?? _date.hour, time?.minute ?? _date.minute);
                    });
                  }
                },
              ),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save),
                label: const Text('Save'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
