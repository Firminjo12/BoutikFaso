import 'package:flutter_test/flutter_test.dart';

import 'package:boutik_faso/app.dart';

void main() {
  testWidgets('affiche la page d’accueil Boutik Faso', (tester) async {
    await tester.pumpWidget(const BoutikFasoApp());
    await tester.pumpAndSettle();

    expect(find.text('Boutik Faso'), findsWidgets);
    expect(
      find.text('Gérez votre boutique simplement, sans cahier ni calculatrice.'),
      findsOneWidget,
    );
  });
}
