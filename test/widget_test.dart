import 'package:flutter_test/flutter_test.dart';

import 'package:boutik_faso/app.dart';

void main() {
  testWidgets('affiche la page d’accueil Boutik Faso', (tester) async {
    await tester.pumpWidget(const BoutikFasoApp());
    await tester.pumpAndSettle();

    expect(find.text('BoutikFaso'), findsWidgets);
    expect(find.text('Votre boutique,\nmieux organisée.'), findsOneWidget);
    expect(find.text('Commencer'), findsOneWidget);
  });
}
