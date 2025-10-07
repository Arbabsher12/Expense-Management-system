import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/transaction_provider.dart'; 
import 'screens/add_transaction.dart';
import 'screens/home_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  // Initialize database factory based on platform
  if (kIsWeb) {
    // For web, use the default database factory
    // No additional initialization needed - sqflite handles web automatically
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    // For desktop platforms, use FFI
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  // For mobile platforms (Android/iOS), use default factory
  
  runApp(
    ChangeNotifierProvider(
      create: (_) {
        final provider = TransactionProvider();
        // Load data asynchronously to avoid blocking the UI
        provider.loadAll().catchError((error) {
          // Handle any initialization errors
          print('Error loading transactions: $error');
        });
        return provider;
      },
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
      routes: {
        '/add': (context) => const AddTransactionPage(),
      },
    );
  }
}