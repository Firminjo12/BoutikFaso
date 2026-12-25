import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/remote_data_controller.dart';
import '../../../core/api/offline_sync_service.dart';
import '../models/expense.dart';

class ExpensesController extends GetxController {
  final expenses = <Expense>[].obs;
  final selectedFilter = 'Toutes'.obs;
  final Map<String, Future<String?>> _pendingExpenseCreates = {};

  static const categories = <String>[
    'Transport',
    'Électricité',
    'Loyer',
    'Approvisionnement',
    'Autres',
  ];

  /// Premier des sept derniers jours, aujourd’hui compris.
  static DateTime get weekStart {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - 6);
  }

  List<Expense> get filteredExpenses {
    final items = expenses
        .where(
          (expense) =>
              selectedFilter.value == 'Toutes' ||
              expense.category == selectedFilter.value,
        )
        .toList();
    items.sort((a, b) => b.date.compareTo(a.date));
    return items;
  }

  int get total => expenses.fold(0, (sum, item) => sum + item.amount);

  int get todayTotal {
    final now = DateTime.now();
    return expenses
        .where((item) => _sameDay(item.date, now))
        .fold(0, (sum, item) => sum + item.amount);
  }

  int get monthTotal {
    final now = DateTime.now();
    return expenses
        .where(
          (item) => item.date.year == now.year && item.date.month == now.month,
        )
        .fold(0, (sum, item) => sum + item.amount);
  }

  int get weekTotal {
    final start = weekStart;
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day + 1);
    return expenses
        .where((item) => !item.date.isBefore(start) && item.date.isBefore(end))
        .fold(0, (sum, item) => sum + item.amount);
  }

  void addExpense({
    required String description,
    required String category,
    required int amount,
    required DateTime date,
    String note = '',
  }) {
    final item = Expense(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      description: description.trim(),
      category: category,
      amount: amount,
      date: date,
      note: note.trim(),
    );
    expenses.insert(0, item);
    _pendingExpenseCreates[item.id] = _persistExpense(item);
  }

  void deleteExpense(String id) {
    expenses.removeWhere((item) => item.id == id);
    unawaited(_deleteExpense(id));
  }

  /// Renvoie l’identifiant définitif, ou `null` si la création est refusée.
  Future<String?> _persistExpense(Expense expense) async {
    final sync = Get.find<OfflineSyncService>();
    final operationId = sync.createOperationId();
    try {
      final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
        '${ApiClient.instance.merchantPath}/expenses',
        data: {
          'label': expense.description,
          'category': expense.category,
          'amount': expense.amount,
          'note': expense.note,
          'spent_at': expense.date.toUtc().toIso8601String(),
        },
        options: Options(
          headers: {'Idempotency-Key': sync.idempotencyKeyFor(operationId)},
        ),
      );
      await Get.find<RemoteDataController>().loadFromServer();
      return response.data?['id']?.toString();
    } on DioException catch (e) {
      if (e.response == null) {
        final id = await sync.enqueue(
          'expense.create',
          {
            'label': expense.description,
            'category': expense.category,
            'amount': expense.amount,
            'note': expense.note.isEmpty ? null : expense.note,
            'spent_at': expense.date.toUtc().toIso8601String(),
          },
          operationId: operationId,
          occurredAt: expense.date,
        );
        final index = expenses.indexWhere((item) => item.id == expense.id);
        if (index >= 0) {
          expenses[index] = Expense(
            id: id,
            description: expense.description,
            category: expense.category,
            amount: expense.amount,
            date: expense.date,
            note: expense.note,
          );
        }
        return id;
      }
      final data = e.response?.data;
      Get.snackbar(
        'Dépense non enregistrée',
        data is Map ? '${data['detail']}' : e.message ?? 'Erreur serveur.',
      );
      await Get.find<RemoteDataController>().loadFromServer();
      return null;
    }
  }

  Future<void> _deleteExpense(String localId) async {
    // La création peut être encore en cours : attendre l’identifiant définitif.
    final pending = _pendingExpenseCreates[localId];
    final id = pending == null ? localId : await pending;
    if (id == null) return;
    try {
      await ApiClient.instance.dio.delete<void>(
        '${ApiClient.instance.merchantPath}/expenses/$id',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    } on DioException catch (e) {
      if (e.response == null) {
        await Get.find<OfflineSyncService>().enqueue('expense.delete', {
          'expense_id': id,
        });
        return;
      }
      final data = e.response?.data;
      Get.snackbar(
        'Dépense non annulée',
        data is Map ? '${data['detail']}' : e.message ?? 'Erreur serveur.',
      );
      await Get.find<RemoteDataController>().loadFromServer();
    }
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
