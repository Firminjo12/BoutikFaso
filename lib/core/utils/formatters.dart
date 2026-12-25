const _months = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

const _shortMonths = <String>[
  'janv.',
  'févr.',
  'mars',
  'avr.',
  'mai',
  'juin',
  'juil.',
  'août',
  'sept.',
  'oct.',
  'nov.',
  'déc.',
];

const _weekdays = <String>[
  'lundi',
  'mardi',
  'mercredi',
  'jeudi',
  'vendredi',
  'samedi',
  'dimanche',
];

/// Formate un entier avec des espaces comme séparateurs de milliers.
String formatNumber(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(' ');
    buffer.write(digits[index]);
  }
  return '${negative ? '−' : ''}$buffer';
}

/// Nombre suivi d’un nom accordé, par exemple `2 produits`.
String formatCount(num value, String noun) =>
    '${formatNumber(value)} $noun${value.abs() > 1 ? 's' : ''}';

/// Montant complet, par exemple `75 000 FCFA`.
String formatFcfa(num value) => '${formatNumber(value)} FCFA';

/// Montant compact pour les graphiques ou les espaces réduits.
String formatCompactFcfa(num value) {
  final absolute = value.abs();
  if (absolute >= 1000000) {
    return '${(value / 1000000).toStringAsFixed(1)} M FCFA';
  }
  if (absolute >= 1000) {
    return '${(value / 1000).toStringAsFixed(0)} k FCFA';
  }
  return formatFcfa(value);
}

/// Date longue à la française, par exemple `Samedi 21 novembre 2026`.
String formatLongDate(DateTime date) {
  final weekday = _weekdays[date.weekday - 1];
  return '${_capitalize(weekday)} ${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// Date longue sans l’année, par exemple `Samedi 21 novembre`.
String formatWeekdayDate(DateTime date) =>
    '${_capitalize(_weekdays[date.weekday - 1])} ${date.day} ${_months[date.month - 1]}';

/// Période, par exemple `15–21 novembre` ou `28 nov. – 4 déc.`.
String formatDateRange(DateTime start, DateTime end) {
  if (start.month != end.month) {
    return '${formatShortDate(start)} – ${formatShortDate(end)}';
  }
  final days = start.day == end.day ? '${end.day}' : '${start.day}–${end.day}';
  return '$days ${_months[end.month - 1]}';
}

/// Date courte, par exemple `21 nov. 2026`.
String formatDate(DateTime date) =>
    '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';

/// Jour et mois, par exemple `21 nov.`.
String formatShortDate(DateTime date) =>
    '${date.day} ${_shortMonths[date.month - 1]}';

/// Heure au format `14:36`.
String formatTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

/// Date et heure, par exemple `21 nov. 2026 à 14:36`.
String formatDateTime(DateTime date) =>
    '${formatDate(date)} à ${formatTime(date)}';

/// Date en toutes lettres, par exemple `21 novembre 2026`.
String formatFullDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// Date d’un reçu, par exemple `21 novembre 2026 · 14:36`.
String formatReceiptDate(DateTime date) =>
    '${formatFullDate(date)} · ${formatTime(date)}';

/// Nom complet du mois, par exemple `Novembre`.
String formatMonth(DateTime date) => _capitalize(_months[date.month - 1]);

/// Mois abrégé, par exemple `Nov.`.
String formatShortMonth(DateTime date) =>
    _capitalize(_shortMonths[date.month - 1]);

/// Nombre décimal à la française, par exemple `26,7`.
String formatDecimal(num value, int decimals) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',').replaceAll('-', '−');

/// Milliers sans unité, par exemple `75` ou `0,5`.
String formatThousands(num value) => value == 0 || value.abs() >= 10000
    ? formatNumber(value / 1000)
    : formatDecimal(value / 1000, 1).replaceAll(',0', '');

/// Date relative courte pour les notifications.
String formatRelativeDate(DateTime date) {
  final now = DateTime.now();
  final difference = now.difference(date);
  if (difference.inMinutes < 1) return 'à l’instant';
  if (difference.inMinutes < 60) return 'il y a ${difference.inMinutes} min';
  if (difference.inHours < 24 && now.day == date.day) {
    return 'il y a ${difference.inHours} h';
  }
  if (difference.inDays < 2) return 'hier';
  if (difference.inDays < 7) return 'il y a ${difference.inDays} j';
  return formatShortDate(date);
}

String _capitalize(String value) =>
    value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
