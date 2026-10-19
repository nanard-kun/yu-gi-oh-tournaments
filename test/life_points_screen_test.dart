import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yugioh_tournaments/providers/life_points_settings_provider.dart';
import 'package:yugioh_tournaments/providers/theme_provider.dart';
import 'package:yugioh_tournaments/screens/life_points_screen.dart';

void main() {
  testWidgets('face-to-face mode keeps player 1 upright and fits controls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'lifePoints.faceToFacePortrait': true,
    });
    final settings = LifePointsSettingsProvider();
    final theme = ThemeProvider();
    await settings.load();
    await theme.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: const MaterialApp(
          home: LifePointsScreen(gameId: 'face-to-face-test'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final playerOne = find.byKey(const ValueKey('life-points-player-0'));
    final playerTwo = find.byKey(const ValueKey('life-points-player-1'));
    expect(tester.widget<Text>(find.text('8000').first).style?.fontSize, 64);
    expect(
      find.ancestor(of: playerOne, matching: find.byType(RotatedBox)),
      findsNothing,
    );
    expect(
      find.ancestor(of: playerTwo, matching: find.byType(RotatedBox)),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(playerTwo).dy,
      lessThan(tester.getTopLeft(playerOne).dy),
    );

    await tester.tap(find.byTooltip('Afficher/masquer le chronomètre'));
    await tester.tap(find.byTooltip('Afficher/masquer les calculs rapides'));
    await tester.tap(find.byTooltip('Afficher/masquer les outils'));
    await tester.pumpAndSettle();

    expect(find.text('Dé'), findsOneWidget);
    expect(find.text('Pièce'), findsOneWidget);
    expect(find.text('Historique'), findsOneWidget);
    final playerOneActions = find.byKey(
      const ValueKey('quick-actions-player-0'),
    );
    final playerTwoActions = find.byKey(
      const ValueKey('quick-actions-player-1'),
    );
    expect(
      tester.getTopLeft(playerTwoActions).dy,
      lessThan(tester.getTopLeft(playerTwo).dy),
    );
    expect(
      tester.getTopLeft(playerOneActions).dy,
      lessThan(tester.getTopLeft(playerOne).dy),
    );
    final layoutRect = tester.getRect(
      find.byKey(const ValueKey('face-to-face-layout')),
    );
    final playerTwoZone = tester.getRect(
      find.byKey(const ValueKey('face-to-face-zone-player-1')),
    );
    final centerControls = tester.getRect(
      find.byKey(const ValueKey('face-to-face-center-controls')),
    );
    final playerOneZone = tester.getRect(
      find.byKey(const ValueKey('face-to-face-zone-player-0')),
    );
    expect(
      (playerTwoZone.center.dy - layoutRect.top) / layoutRect.height,
      closeTo(0.25, 0.01),
    );
    expect(
      (playerOneZone.center.dy - layoutRect.top) / layoutRect.height,
      closeTo(0.75, 0.01),
    );
    expect(playerTwoZone.overlaps(centerControls), isFalse);
    expect(playerOneZone.overlaps(centerControls), isFalse);
    expect(find.byTooltip('Abandon duelliste 2'), findsNWidgets(2));
    expect(find.byTooltip('Passer en addition'), findsNWidgets(2));
    expect(
      find.byTooltip('Nouvelle manche : réinitialiser les PV'),
      findsOneWidget,
    );
    final resetMatch = tester.getTopLeft(
      find.byTooltip('Nouveau match : réinitialiser les résultats'),
    );
    final undo = tester.getTopLeft(
      find.byTooltip('Annuler la dernière modification'),
    );
    final resetRound = tester.getTopLeft(
      find.byTooltip('Nouvelle manche : réinitialiser les PV'),
    );
    expect(resetMatch.dy, undo.dy);
    expect(undo.dy, resetRound.dy);
    expect(_lifePointsScrollExtent(tester), 0);
    expect(
      tester.getRect(find.text('Historique')).bottom,
      lessThanOrEqualTo(740),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('calculator and damage popup can share a 180-degree rotation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'lifePoints.faceToFacePortrait': true,
    });
    final settings = LifePointsSettingsProvider();
    final theme = ThemeProvider();
    await settings.load();
    await theme.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: const MaterialApp(
          home: LifePointsScreen(gameId: 'rotation-dialog-test'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('life-points-player-1')));
    await tester.pumpAndSettle();
    expect(find.text('PV de duelliste 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Retourner à 180°'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remettre à l’endroit'), findsOneWidget);

    await tester.tap(find.text('Calculer des dégâts'));
    await tester.pumpAndSettle();
    expect(find.text('Calcul de dégâts'), findsOneWidget);
    expect(find.byTooltip('Remettre à l’endroit'), findsNWidgets(2));

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('Ajouter de l’attaque'), findsOneWidget);
    expect(find.byTooltip('Remettre à l’endroit'), findsNWidgets(3));
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    final damageDialog = find.ancestor(
      of: find.text('Calcul de dégâts'),
      matching: find.byType(AlertDialog),
    );
    await tester.tap(
      find.descendant(
        of: damageDialog,
        matching: find.byTooltip('Remettre à l’endroit'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retourner à 180°'), findsNWidgets(2));

    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('PV de duelliste 2'), findsOneWidget);
    expect(find.byTooltip('Retourner à 180°'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('portrait tools remain visible with all sections enabled', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final settings = LifePointsSettingsProvider();
    final theme = ThemeProvider();
    await settings.load();
    await theme.load();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider.value(value: theme),
        ],
        child: const MaterialApp(
          home: LifePointsScreen(gameId: 'portrait-layout-test'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Afficher/masquer le chronomètre'));
    await tester.tap(find.byTooltip('Afficher/masquer les calculs rapides'));
    await tester.tap(find.byTooltip('Afficher/masquer les outils'));
    await tester.pumpAndSettle();

    expect(find.text('Historique'), findsOneWidget);
    expect(_lifePointsScrollExtent(tester), 0);
    expect(
      tester.getRect(find.text('Historique')).bottom,
      lessThanOrEqualTo(740),
    );
    expect(tester.takeException(), isNull);
  });
}

double _lifePointsScrollExtent(WidgetTester tester) {
  final scrollable = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );
  return tester.state<ScrollableState>(scrollable).position.maxScrollExtent;
}
