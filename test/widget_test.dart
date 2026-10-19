// Test smoke basique : vérifie que l'application se lance sans erreur et affiche l'accueil.

import 'package:flutter_test/flutter_test.dart';

import 'package:yugioh_tournaments/main.dart';

void main() {
  testWidgets('App launches and shows home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const YugiohTournamentsApp());
    await tester.pumpAndSettle();

    expect(find.text('Yu-Gi-Oh Tournaments'), findsOneWidget);
    expect(find.text('Tournois'), findsOneWidget);
    expect(find.text('Informations'), findsOneWidget);
    expect(find.text('Statistiques'), findsOneWidget);
  });
}
