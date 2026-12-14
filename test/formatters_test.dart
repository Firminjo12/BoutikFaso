import 'package:flutter_test/flutter_test.dart';

import 'package:boutik_faso/core/utils/formatters.dart';

void main() {
  test('formate les montants en FCFA', () {
    expect(formatFcfa(0), '0 FCFA');
    expect(formatFcfa(700), '700 FCFA');
    expect(formatFcfa(8500), '8 500 FCFA');
    expect(formatFcfa(125000), '125 000 FCFA');
    expect(formatFcfa(-1500), '−1 500 FCFA');
  });

  test('formate les dates à la française', () {
    final date = DateTime(2026, 11, 21, 14, 36);
    expect(formatLongDate(date), 'Samedi 21 novembre 2026');
    expect(formatDate(date), '21 nov. 2026');
    expect(formatShortDate(date), '21 nov.');
    expect(formatTime(date), '14:36');
    expect(formatDateTime(date), '21 nov. 2026 à 14:36');
  });
}
