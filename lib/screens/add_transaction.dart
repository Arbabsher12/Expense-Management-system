import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../db/database_helper.dart';

class AddTransactionPage extends StatefulWidget {
  final Txn? existing;
  const AddTransactionPage({super.key, this.existing});

  @override
  _AddTransactionPageState createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  String type = "Income";
  String category = "";
  String subCategory = "";
  final TextEditingController amountCtrl = TextEditingController();
  final TextEditingController descCtrl = TextEditingController();
  DateTime selectedDate = DateTime.now();
  // Overtime breakdown controllers (used when Income + Overtime)
  final TextEditingController overtimeCtrl = TextEditingController();
  final TextEditingController overOvertimeCtrl = TextEditingController();
  final TextEditingController addaCtrl = TextEditingController();

  void _recalculateOvertimeSum() {
    if (!(type == 'Income' && category == 'Overtime')) return;
    final double o1 = double.tryParse(overtimeCtrl.text.trim()) ?? 0.0;
    final double o2 = double.tryParse(overOvertimeCtrl.text.trim()) ?? 0.0;
    final double o3 = double.tryParse(addaCtrl.text.trim()) ?? 0.0;
    final double sum = o1 + o2 + o3;
    amountCtrl.text = sum > 0 ? sum.toStringAsFixed(2) : '';
    setState(() {});
  }

  // Categories loaded from database
  List<String> incomeCategories = [];
  List<String> expenseCategories = [];
  final Map<String, List<String>> subCategories = {};
  final Map<String, int> categoryIds = {}; // Store category IDs for updates/deletes
  final Map<String, bool> categoryDeletable = {}; // Store whether category can be deleted

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    // load both income and expense categories and normalize data
    final inc = await DatabaseHelper.instance.getCategories('income');
    final exp = await DatabaseHelper.instance.getCategories('expense');

    setState(() {
      incomeCategories = inc.map((c) => c['name'] as String).toList();
      expenseCategories = exp.map((c) => c['name'] as String).toList();

      subCategories.clear();
      categoryIds.clear();
      categoryDeletable.clear();
      for (final c in [...inc, ...exp]) {
        final name = c['name'] as String;
        final id = c['id'] as int;
        final subs = (c['subcategories'] is List) ? List<String>.from(c['subcategories']) : <String>[];
        final isDeletable = c['isDeletable'] as bool? ?? true;
        subCategories[name] = subs;
        categoryIds[name] = id;
        categoryDeletable[name] = isDeletable;
      }

      // ensure default selection exists for current type
      final currentList = type == 'Income' ? incomeCategories : expenseCategories;
      if (currentList.isNotEmpty) {
        category = currentList.first;
        final subs = subCategories[category] ?? [];
        subCategory = subs.isNotEmpty ? subs.first : '';
      } else {
        // fallback to empty
        category = '';
        subCategory = '';
      }
    });
  }

  @override
  void dispose() {
    amountCtrl.dispose();
    descCtrl.dispose();
    overtimeCtrl.dispose();
    overOvertimeCtrl.dispose();
    addaCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amountText = amountCtrl.text.trim();
    if (amountText.isEmpty || double.tryParse(amountText) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    // If overtime breakdown provided, sum and auto-fill amount if empty
    double parsedAmount = double.parse(amountText);
    if (type == 'Income' && category == 'Overtime') {
      final o1 = double.tryParse(overtimeCtrl.text.trim()) ?? 0.0;
      final o2 = double.tryParse(overOvertimeCtrl.text.trim()) ?? 0.0;
      final o3 = double.tryParse(addaCtrl.text.trim()) ?? 0.0;
      final sum = o1 + o2 + o3;
      if (sum > 0) {
        parsedAmount = sum;
        if (amountCtrl.text.trim().isEmpty || (double.tryParse(amountCtrl.text.trim()) ?? 0.0) != sum) {
          amountCtrl.text = sum.toStringAsFixed(2);
        }
      }
      // append breakdown to notes
      final breakdown = 'OT: ${o1.toStringAsFixed(2)}, Over OT: ${o2.toStringAsFixed(2)}, Adda: ${o3.toStringAsFixed(2)}';
      final existing = descCtrl.text.trim();
      descCtrl.text = existing.isEmpty ? breakdown : '$existing | $breakdown';
    }

    final String? subcatForSave = subCategories.containsKey(category)
        ? (subCategory.trim().isEmpty ? null : subCategory)
        : null;

    final txn = Txn(
      id: widget.existing?.id,
      date: selectedDate,
      amount: parsedAmount,
      isIncome: type == 'Income',
      category: category,
      subcategory: subcatForSave,
      notes: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
    );

    if (widget.existing?.id != null) {
      await context.read<TransactionProvider>().updateTransaction(txn);
    } else {
      await context.read<TransactionProvider>().addTransaction(txn);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  void _addNewCategory(bool isIncome) {
    TextEditingController newCatCtrl = TextEditingController();
    List<String> subcategories = [];
    TextEditingController subcatCtrl = TextEditingController();
    bool wantsSubcats = false;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.add_circle, color: Colors.teal),
              SizedBox(width: 8),
              Text("Add New Category"),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: newCatCtrl,
                  decoration: InputDecoration(
                    hintText: "Enter category name",
                    prefixIcon: Icon(Icons.category, color: Colors.teal),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Add sub-categories?',
                    style: TextStyle(fontSize: 16),
                  ),
                  subtitle: Text(
                    'Check this if you want to add subcategories for this category',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  value: wantsSubcats,
                  onChanged: (v) => setLocal(() => wantsSubcats = v ?? false),
                  activeColor: Colors.teal,
                ),
                if (wantsSubcats) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: subcatCtrl,
                          decoration: InputDecoration(
                            hintText: "Add subcategory",
                            prefixIcon: Icon(Icons.add, color: Colors.teal),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onSubmitted: (value) {
                            if (value.trim().isNotEmpty) {
                              setLocal(() {
                                subcategories.add(value.trim());
                                subcatCtrl.clear();
                              });
                            }
                          },
                        ),
                      ),
                      SizedBox(width: 8),
                      IconButton(
                        onPressed: () {
                          if (subcatCtrl.text.trim().isNotEmpty) {
                            setLocal(() {
                              subcategories.add(subcatCtrl.text.trim());
                              subcatCtrl.clear();
                            });
                          }
                        },
                        icon: Icon(Icons.add_circle, color: Colors.teal),
                        tooltip: "Add subcategory",
                      ),
                    ],
                  ),
                  if (subcategories.isNotEmpty) ...[
                    SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Subcategories:",
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                          SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: subcategories.map((sub) => Chip(
                              label: Text(sub),
                              deleteIcon: Icon(Icons.close, size: 18),
                              onDeleted: () {
                                setLocal(() {
                                  subcategories.remove(sub);
                                });
                              },
                              backgroundColor: Colors.teal[50],
                              deleteIconColor: Colors.teal[700],
                            )).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: Icon(Icons.cancel, color: Colors.grey[600]),
              label: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final newName = newCatCtrl.text.trim();
                if (newName.isNotEmpty) {
                  final parts = wantsSubcats && subcategories.isNotEmpty ? subcategories : null;
                  
                  // use lowercase 'income'/'expense' to match DB rows
                  await DatabaseHelper.instance.insertCategory(newName, isIncome ? 'income' : 'expense', parts);
                  await _loadCategories(); // Reload from database
                  setState(() {
                    category = newName;
                    if (parts != null && parts.isNotEmpty) {
                      subCategory = parts.first;
                    } else {
                      subCategory = '';
                    }
                  });
                }
                Navigator.pop(context);
              },
              icon: Icon(Icons.add),
              label: Text("Add Category"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentList = type == 'Income' ? incomeCategories : expenseCategories;
    if (currentList.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.existing == null ? "Add Transaction" : "Edit Transaction"),
          centerTitle: true,
          backgroundColor: Colors.teal,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.category_outlined,
                size: 80,
                color: Colors.grey[400],
              ),
              SizedBox(height: 20),
              Text(
                'No ${type.toLowerCase()} categories found.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600], fontSize: 18),
              ),
              SizedBox(height: 10),
              Text(
                'Add a category to get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[500], fontSize: 14),
              ),
              SizedBox(height: 30),
              ElevatedButton.icon(
                onPressed: () => _addNewCategory(type == "Income"),
                icon: Icon(Icons.add),
                label: Text("Add ${type} Category"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.teal,
                  padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? "Add Transaction" : "Edit Transaction"),
        centerTitle: true,
        backgroundColor: Colors.teal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            // Transaction Type
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: DropdownButtonFormField(
                  initialValue: type,
                  items: ["Income", "Expense"]
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Row(
                              children: [
                                Icon(
                                  t == "Income" ? Icons.arrow_upward : Icons.arrow_downward,
                                  color: t == "Income" ? Colors.green : Colors.red,
                                ),
                                SizedBox(width: 10),
                                Text(t),
                              ],
                            ),
                          ))
                      .toList(),
                  onChanged: (val) {
                    setState(() {
                      type = val.toString();
                      final currentList = type == "Income" ? incomeCategories : expenseCategories;
                      if (currentList.isNotEmpty) {
                        category = currentList.first;
                        final subs = subCategories[category] ?? [];
                        subCategory = subs.isNotEmpty ? subs.first : '';
                      } else {
                        category = '';
                        subCategory = '';
                      }
                    });
                  },
                  decoration: InputDecoration(labelText: "Transaction Type"),
                ),
              ),
            ),

            SizedBox(height: 12),

            // Category
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField(
                        initialValue: category,
                        items: currentList
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (val) => setState(() {
                          category = val.toString();
                          // Reset subcategory for selected category
                          if (subCategories.containsKey(category) && subCategories[category]!.isNotEmpty) {
                            subCategory = subCategories[category]!.first;
                          } else {
                            subCategory = '';
                          }
                        }),
                        decoration: InputDecoration(labelText: "Category"),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.add_circle, color: Colors.teal),
                      onPressed: () => _addNewCategory(type == "Income"),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Manage category',
                      itemBuilder: (ctx) {
                        final items = <PopupMenuItem<String>>[
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, color: Colors.blue[600], size: 20),
                                SizedBox(width: 12),
                                Text('Edit category name'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'subcats',
                            child: Row(
                              children: [
                                Icon(Icons.list_alt, color: Colors.orange[600], size: 20),
                                SizedBox(width: 12),
                                Text('Edit sub-categories'),
                              ],
                            ),
                          ),
                        ];
                        // Only show delete option for deletable categories
                        if (categoryDeletable[category] == true) {
                          items.add(PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, color: Colors.red[600], size: 20),
                                SizedBox(width: 12),
                                Text('Delete category'),
                              ],
                            ),
                          ));
                        }
                        return items;
                      },
                      onSelected: (value) async {
                        if (value == 'edit') {
                          final ctrl = TextEditingController(text: category);
                          final newName = await showDialog<String>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Row(
                                children: [
                                  Icon(Icons.edit, color: Colors.teal),
                                  SizedBox(width: 8),
                                  Text('Edit category name'),
                                ],
                              ),
                              content: TextField(
                                controller: ctrl,
                                decoration: InputDecoration(
                                  hintText: "Enter new category name",
                                  prefixIcon: Icon(Icons.category, color: Colors.teal),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              actions: [
                                TextButton.icon(
                                  onPressed: () => Navigator.pop(ctx),
                                  icon: Icon(Icons.cancel, color: Colors.grey[600]),
                                  label: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                                  icon: Icon(Icons.save),
                                  label: Text("Save"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (newName != null && newName.isNotEmpty) {
                            final catId = categoryIds[category];
                            if (catId != null) {
                              await DatabaseHelper.instance.updateCategory(catId, newName, subCategories[category]);
                              await _loadCategories();
                              setState(() => category = newName);
                            }
                          }
                        } else if (value == 'subcats') {
                          List<String> subcategories = List.from(subCategories[category] ?? []);
                          TextEditingController subcatCtrl = TextEditingController();
                          
                          final updated = await showDialog<List<String>>(
                            context: context,
                            builder: (ctx) => StatefulBuilder(
                              builder: (context, setLocal) => AlertDialog(
                                title: Row(
                                  children: [
                                    Icon(Icons.edit, color: Colors.teal),
                                    SizedBox(width: 8),
                                    Text('Edit sub-categories'),
                                  ],
                                ),
                                content: SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextField(
                                              controller: subcatCtrl,
                                              decoration: InputDecoration(
                                                hintText: "Add subcategory",
                                                prefixIcon: Icon(Icons.add, color: Colors.teal),
                                                border: OutlineInputBorder(
                                                  borderRadius: BorderRadius.circular(12),
                                                ),
                                              ),
                                              onSubmitted: (value) {
                                                if (value.trim().isNotEmpty) {
                                                  setLocal(() {
                                                    subcategories.add(value.trim());
                                                    subcatCtrl.clear();
                                                  });
                                                }
                                              },
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          IconButton(
                                            onPressed: () {
                                              if (subcatCtrl.text.trim().isNotEmpty) {
                                                setLocal(() {
                                                  subcategories.add(subcatCtrl.text.trim());
                                                  subcatCtrl.clear();
                                                });
                                              }
                                            },
                                            icon: Icon(Icons.add_circle, color: Colors.teal),
                                            tooltip: "Add subcategory",
                                          ),
                                        ],
                                      ),
                                      if (subcategories.isNotEmpty) ...[
                                        SizedBox(height: 12),
                                        Container(
                                          width: double.infinity,
                                          padding: EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Colors.grey[100],
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.grey[300]!),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                "Subcategories:",
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.grey[700],
                                                ),
                                              ),
                                              SizedBox(height: 8),
                                              Wrap(
                                                spacing: 8,
                                                runSpacing: 4,
                                                children: subcategories.map((sub) => Chip(
                                                  label: Text(sub),
                                                  deleteIcon: Icon(Icons.close, size: 18),
                                                  onDeleted: () {
                                                    setLocal(() {
                                                      subcategories.remove(sub);
                                                    });
                                                  },
                                                  backgroundColor: Colors.teal[50],
                                                  deleteIconColor: Colors.teal[700],
                                                )).toList(),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton.icon(
                                    onPressed: () => Navigator.pop(ctx),
                                    icon: Icon(Icons.cancel, color: Colors.grey[600]),
                                    label: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
                                  ),
                                  ElevatedButton.icon(
                                    onPressed: () => Navigator.pop(ctx, subcategories),
                                    icon: Icon(Icons.save),
                                    label: Text("Save"),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.teal,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (updated != null) {
                            final catId = categoryIds[category];
                            if (catId != null) {
                              await DatabaseHelper.instance.updateCategory(catId, category, updated.isEmpty ? null : updated);
                              await _loadCategories();
                              setState(() {
                                subCategory = updated.isNotEmpty ? updated.first : '';
                              });
                            }
                          }
                        } else if (value == 'delete') {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: Row(
                                children: [
                                  Icon(Icons.warning_amber, color: Colors.orange[600]),
                                  SizedBox(width: 8),
                                  Text('Delete category?'),
                                ],
                              ),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.delete_outline, size: 48, color: Colors.red[400]),
                                  SizedBox(height: 16),
                                  Text(
                                    'This will remove "$category" from the selector.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 16),
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'This action cannot be undone.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton.icon(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  icon: Icon(Icons.cancel, color: Colors.grey[600]),
                                  label: Text("Cancel", style: TextStyle(color: Colors.grey[600])),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  icon: Icon(Icons.delete),
                                  label: Text("Delete"),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red[600],
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true) {
                            final catId = categoryIds[category];
                            if (catId != null) {
                              await DatabaseHelper.instance.deleteCategory(catId);
                              await _loadCategories();
                              setState(() {
                                final list = type == 'Income' ? incomeCategories : expenseCategories;
                                category = list.isNotEmpty ? list.first : '';
                                if (subCategories.containsKey(category) && subCategories[category]!.isNotEmpty) {
                                  subCategory = subCategories[category]!.first;
                                } else {
                                  subCategory = '';
                                }
                              });
                            }
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Subcategory (only when category has subcategories)
            if (category.isNotEmpty && 
                subCategories.containsKey(category) && 
                subCategories[category] != null && 
                subCategories[category]!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: DropdownButtonFormField(
                      initialValue: (subCategory.isNotEmpty
                          ? subCategory
                          : subCategories[category]!.first),
                      items: subCategories[category]!
                          .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (val) => setState(() => subCategory = val.toString()),
                      decoration: InputDecoration(
                        labelText: "Sub Category",
                        prefixIcon: Icon(Icons.list_alt, color: Colors.teal),
                      ),
                    ),
                  ),
                ),
              ),

            SizedBox(height: 12),

            // Overtime breakdown (only when Income + Overtime)
            if (type == 'Income' && category == 'Overtime')
              Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Overtime Breakdown', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: overtimeCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                              decoration: const InputDecoration(labelText: '1) Overtime', prefixText: 'PKR '),
                              onChanged: (_) => _recalculateOvertimeSum(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: overOvertimeCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                              decoration: const InputDecoration(labelText: '2) Over Overtime', prefixText: 'PKR '),
                              onChanged: (_) => _recalculateOvertimeSum(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: addaCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                        decoration: const InputDecoration(labelText: '3) Adda', prefixText: 'PKR '),
                        onChanged: (_) => _recalculateOvertimeSum(),
                      ),
                    ],
                  ),
                ),
              ),

            SizedBox(height: 12),

            // Amount
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextFormField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  readOnly: (type == 'Income' && category == 'Overtime'),
                  decoration: InputDecoration(
                    labelText: "Amount",
                    prefixText: 'PKR ',
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),

            SizedBox(height: 12),

            // Description
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextFormField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    labelText: "Description",
                    prefixIcon: Icon(Icons.notes, color: Colors.teal),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),

            SizedBox(height: 12),

            // Date Picker
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 4,
              child: ListTile(
                leading: Icon(Icons.calendar_today, color: Colors.teal),
                title: Text(
                  "Date: ${DateFormat('dd/MM/yyyy').format(selectedDate)}",
                  style: TextStyle(fontSize: 16),
                ),
                trailing: Icon(Icons.edit, color: Colors.grey),
                onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: selectedDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2101),
                  );
                  if (picked != null && picked != selectedDate) {
                    setState(() {
                      selectedDate = picked;
                    });
                  }
                },
              ),
            ),

            SizedBox(height: 20),

            // Save Button
            ElevatedButton.icon(
              onPressed: _save,
              icon: Icon(Icons.save),
              label: Text("Save Transaction", style: TextStyle(fontSize: 18)),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                padding: EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
            )
          ],
        ),
      ),
    );
  }
}
