class Client {
  const Client({
    required this.id,
    required this.name,
    required this.phone,
    required this.totalPurchases,
    required this.outstandingBalance,
    this.address = '',
    this.notes = '',
    this.lastActivity,
  });

  final String id;
  final String name;
  final String phone;
  final String address;
  final String notes;
  final int totalPurchases;
  final int outstandingBalance;
  final DateTime? lastActivity;

  Client copyWith({
    String? id,
    String? name,
    String? phone,
    String? address,
    String? notes,
    int? totalPurchases,
    int? outstandingBalance,
    DateTime? lastActivity,
  }) => Client(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    notes: notes ?? this.notes,
    totalPurchases: totalPurchases ?? this.totalPurchases,
    outstandingBalance: outstandingBalance ?? this.outstandingBalance,
    lastActivity: lastActivity ?? this.lastActivity,
  );
}

enum ClientTransactionType { creditSale, repayment, paidSale }

class ClientTransaction {
  const ClientTransaction({
    required this.id,
    required this.clientId,
    required this.type,
    required this.amount,
    required this.date,
    required this.description,
    this.saleReference,
    this.dueDate,
    this.note = '',
    this.method,
  });

  final String id;
  final String clientId;
  final ClientTransactionType type;
  final int amount;
  final DateTime date;
  final String description;
  final String? saleReference;
  final DateTime? dueDate;
  final String note;

  /// Mode de paiement d’un remboursement, par exemple « Espèces ».
  final String? method;
}

enum DebtStatus {
  overdue('En retard'),
  partial('Partiel'),
  unpaid('Non payé'),
  settled('Soldé');

  const DebtStatus(this.label);

  final String label;
}

/// Crédit en cours d’un client, depuis la dernière fois où il ne devait rien.
class Debt {
  const Debt({
    required this.client,
    required this.initial,
    required this.repaid,
    required this.status,
    this.since,
    this.dueDate,
    this.lastActivity,
  });

  /// Reconstitue la dette à partir du carnet du client. Les remboursements
  /// soldent d’abord les crédits les plus anciens.
  factory Debt.fromLedger(Client client, Iterable<ClientTransaction> ledger) {
    final entries =
        ledger
            .where((item) => item.type != ClientTransactionType.paidSale)
            .toList()
          ..sort((a, b) {
            final byDate = a.date.compareTo(b.date);
            // À date égale, le crédit précède son remboursement.
            return byDate != 0 ? byDate : a.type.index.compareTo(b.type.index);
          });
    var initial = 0;
    var repaid = 0;
    DateTime? since;
    final credits = <({int coveredAt, DateTime? dueDate})>[];
    for (final entry in entries) {
      if (entry.type == ClientTransactionType.repayment) {
        repaid += entry.amount;
        continue;
      }
      if (repaid >= initial) {
        initial = 0;
        repaid = 0;
        since = entry.date;
        credits.clear();
      }
      initial += entry.amount;
      credits.add((coveredAt: initial, dueDate: entry.dueDate));
    }
    final settled = client.outstandingBalance <= 0;
    final dueDates = [
      for (final credit in credits)
        if (settled || credit.coveredAt > repaid) ?credit.dueDate,
    ]..sort();
    final dueDate = settled ? dueDates.lastOrNull : dueDates.firstOrNull;
    final now = DateTime.now();
    return Debt(
      client: client,
      initial: initial,
      repaid: repaid,
      since: since,
      dueDate: dueDate,
      lastActivity: entries.lastOrNull?.date,
      status: settled
          ? DebtStatus.settled
          : dueDate != null &&
                dueDate.isBefore(DateTime(now.year, now.month, now.day))
          ? DebtStatus.overdue
          : repaid > 0
          ? DebtStatus.partial
          : DebtStatus.unpaid,
    );
  }

  final Client client;
  final int initial;
  final int repaid;
  final DebtStatus status;
  final DateTime? since;
  final DateTime? dueDate;
  final DateTime? lastActivity;

  int get balance => client.outstandingBalance;
}
