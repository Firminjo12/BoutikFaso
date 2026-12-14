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

String _capitalize(String value) => value.isEmpty
    ? value
    : '${value[0].toUpperCase()}${value.substring(1)}';
