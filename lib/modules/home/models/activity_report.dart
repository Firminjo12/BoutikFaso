import '../../../core/utils/formatters.dart';
import '../../expenses/models/expense.dart';
import '../../sales/models/sale.dart';

enum ReportPeriod {
  today('Aujourd’hui', 1),
  week('7 jours', 7),
  month('30 jours', 30);

  const ReportPeriod(this.label, this.days);

  final String label;
  final int days;
}

/// Point d’un graphique.
typedef ReportPoint = ({String label, int value});

/// Chiffres des [days] derniers jours, aujourd’hui compris.
class ActivityReport {
  ActivityReport({
    required Iterable<Sale> sales,
    required Iterable<Expense> expenses,
    required this.days,
    DateTime? now,
  }) : _allSales = sales.where((sale) => !sale.voided).toList(),
       end = now ?? DateTime.now() {
    this.sales = _between(_allSales, start, _dayAfter(end));
    this.expenses = [
      for (final item in expenses)
        if (!item.date.isBefore(start) && item.date.isBefore(_dayAfter(end)))
          item,
    ];
  }

  /// Achats de marchandises : déjà comptés dans le coût des produits vendus.
  static const stockPurchases = 'Approvisionnement';

  static const _weekdays = [
    'Lun.',
    'Mar.',
    'Mer.',
    'Jeu.',
    'Ven.',
    'Sam.',
    'Dim.',
  ];

  final List<Sale> _allSales;
  final int days;
  final DateTime end;
  late final List<Sale> sales;
  late final List<Expense> expenses;

  DateTime get start => DateTime(end.year, end.month, end.day - days + 1);

  static DateTime _dayAfter(DateTime date) =>
      DateTime(date.year, date.month, date.day + 1);

  static List<Sale> _between(
    Iterable<Sale> sales,
    DateTime start,
    DateTime end,
  ) => [
    for (final sale in sales)
      if (!sale.date.isBefore(start) && sale.date.isBefore(end)) sale,
  ];

  static int _total(Iterable<Sale> sales) =>
      sales.fold(0, (sum, sale) => sum + sale.total);

  late final int revenue = _total(sales);

  /// Coût d’achat des produits vendus.
  late final int cost = sales.fold(
    0,
    (sum, sale) =>
        sum +
        sale.lines.fold(
          0,
          (lineSum, line) => lineSum + line.quantity * line.purchasePrice,
        ),
  );
  int get grossMargin => revenue - cost;
  int get profit => grossMargin - runningCosts;
  int get averageBasket => sales.isEmpty ? 0 : (revenue / sales.length).round();

  /// Dépenses, hors achats de stock.
  late final int runningCosts = costsByCategory.fold(
    0,
    (sum, item) => sum + item.value,
  );

  /// Dépenses par catégorie, de la plus élevée à la plus faible.
  late final List<ReportPoint> costsByCategory = () {
    final totals = <String, int>{};
    for (final item in expenses) {
      if (item.category == stockPurchases) continue;
      totals.update(
        item.category,
        (value) => value + item.amount,
        ifAbsent: () => item.amount,
      );
    }
    return [
      for (final entry in totals.entries)
        (label: entry.key, value: entry.value),
    ]..sort((a, b) => b.value.compareTo(a.value));
  }();

  /// Ventes encaissées par mode de paiement. Le crédit est suivi à part.
  late final Map<PaymentMethod, int> paidByMethod = {
    for (final method in const [
      PaymentMethod.cash,
      PaymentMethod.orangeMoney,
      PaymentMethod.moovMoney,
    ])
      method: _total(sales.where((sale) => sale.paymentMethod == method)),
  };
  int get paidTotal =>
      paidByMethod.values.fold(0, (sum, amount) => sum + amount);

  /// Évolution par rapport aux [days] jours précédents, en pourcentage.
  int? get growth {
    final previous = _total(
      _between(
        _allSales,
        DateTime(start.year, start.month, start.day - days),
        start,
      ),
    );
    if (previous == 0) return null;
    return ((revenue - previous) * 100 / previous).round();
  }

  /// Ventes par jour, ou par tranche de trois heures pour une seule journée.
  late final List<ReportPoint> points = days == 1
      ? [
          for (var hour = 0; hour < 24; hour += 3)
            (
              label: '$hour h',
              value: _total(
                sales.where((sale) => sale.date.hour ~/ 3 == hour ~/ 3),
              ),
            ),
        ]
      : [
          for (var index = 0; index < days; index++)
            _dayPoint(DateTime(start.year, start.month, start.day + index)),
        ];

  ReportPoint _dayPoint(DateTime day) => (
    label: days <= 7
        ? _weekdays[day.weekday - 1]
        : (end.day - day.day) % 5 == 0 && day.month == end.month || day == start
        ? '${day.day}'
        : '',
    value: _total(_between(sales, day, _dayAfter(day))),
  );

  /// Par exemple `Dim. 15`.
  List<ReportPoint> get datedPoints => [
    for (final (index, point) in points.indexed)
      (
        label:
            '${point.label} ${DateTime(start.year, start.month, start.day + index).day}',
        value: point.value,
      ),
  ];

  /// Ventes des six derniers mois, mois en cours compris.
  late final List<({DateTime month, int value})> monthly = [
    for (var back = 5; back >= 0; back--)
      (
        month: DateTime(end.year, end.month - back),
        value: _total(
          _between(
            _allSales,
            DateTime(end.year, end.month - back),
            DateTime(end.year, end.month - back + 1),
          ),
        ),
      ),
  ];

  /// Produits les plus vendus, par quantité.
  late final List<({String name, int quantity, int revenue})> bestSellers = () {
    final totals = <String, ({String name, int quantity, int revenue})>{};
    for (final line in sales.expand((sale) => sale.lines)) {
      final current = totals[line.productId];
      totals[line.productId] = (
        name: line.productName,
        quantity: (current?.quantity ?? 0) + line.quantity,
        revenue: (current?.revenue ?? 0) + line.total,
      );
    }
    return totals.values.toList()
      ..sort((a, b) => b.quantity.compareTo(a.quantity));
  }();

  /// Par exemple `15–21 novembre`.
  String get rangeLabel => formatDateRange(start, end);
}
