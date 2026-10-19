import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yugioh_tournaments/screens/banlist_screen.dart';

const _testAssets = [
  'assets/banlist/goat/forbidden/Magie/small/Changement de Cœur.jpg',
  'assets/banlist/goat/forbidden/Magie/large/Changement de Cœur.jpg',
  'assets/banlist/goat/forbidden/Magie/small/Choix Douloureux.jpg',
  'assets/banlist/goat/forbidden/Magie/large/Choix Douloureux.jpg',
  'assets/banlist/goat/forbidden/Monstre/Normal/small/'
      'Blue-Eyes White Dragon.jpg',
  'assets/banlist/goat/forbidden/Monstre/Normal/large/'
      'Blue-Eyes White Dragon.jpg',
  'assets/banlist/goat/forbidden/Piège/small/Call of the Haunted.jpg',
  'assets/banlist/goat/forbidden/Piège/large/Call of the Haunted.jpg',
  'assets/banlist/redu/semi-limited/Magie/small/A Hero Lives.jpg',
  'assets/banlist/redu/semi-limited/Magie/large/A Hero Lives.jpg',
  'assets/banlist/redu/semi-limited/Monstre/Synchro/small/'
      'Dewloren, Tiger King of the Ice Barrier.jpg',
  'assets/banlist/redu/semi-limited/Monstre/Synchro/large/'
      'Dewloren, Tiger King of the Ice Barrier.jpg',
];

void main() {
  testWidgets('loads and alphabetizes the GOAT banlist', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Afficher la liste textuelle'));
    await tester.pumpAndSettle();

    final changement = find.text('Changement de Cœur');
    final choix = find.text('Choix Douloureux');
    expect(changement, findsOneWidget);
    expect(choix, findsOneWidget);
    expect(
      tester.getTopLeft(changement).dy,
      lessThan(tester.getTopLeft(choix).dy),
    );
  });

  testWidgets('opens a card image in a fullscreen viewer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Afficher la liste textuelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Changement de Cœur'));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byTooltip('Fermer'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('loads categorized REDU cards', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('REDU'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Afficher la liste textuelle'));
    await tester.pumpAndSettle();

    expect(find.text('A Hero Lives'), findsOneWidget);
    expect(
      find.text('Dewloren, Tiger King of the Ice Barrier'),
      findsOneWidget,
    );
  });

  testWidgets('can hide and show each card family', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Afficher la liste textuelle'));
    await tester.pumpAndSettle();

    expect(find.text('Blue-Eyes White Dragon'), findsOneWidget);
    expect(find.text('Changement de Cœur'), findsOneWidget);
    expect(find.text('Call of the Haunted'), findsOneWidget);

    await tester.tap(find.text('Magies'));
    await tester.pumpAndSettle();

    expect(find.text('Changement de Cœur'), findsNothing);
    expect(find.text('Blue-Eyes White Dragon'), findsOneWidget);
    expect(find.text('Call of the Haunted'), findsOneWidget);

    await tester.tap(find.text('Magies'));
    await tester.pumpAndSettle();
    expect(find.text('Changement de Cœur'), findsOneWidget);
  });

  testWidgets('compact text view preserves card order without type headings', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Afficher la liste textuelle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compact'));
    await tester.pumpAndSettle();

    final monster = find.text('Blue-Eyes White Dragon');
    final spell = find.text('Changement de Cœur');
    final trap = find.text('Call of the Haunted');
    expect(
      tester.getTopLeft(monster).dy,
      lessThan(tester.getTopLeft(spell).dy),
    );
    expect(tester.getTopLeft(spell).dy, lessThan(tester.getTopLeft(trap).dy));
    expect(find.text('Monstres normaux'), findsNothing);
    expect(find.text('Magie'), findsNothing);
    expect(find.text('Piège'), findsNothing);
  });

  testWidgets('compact image cards are about 40 percent narrower', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: BanlistScreen(assetBundle: _ManifestAssetBundle(_testAssets)),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('banlist-card-Changement de Cœur'));
    final detailedWidth = tester.getSize(card).width;
    await tester.tap(find.text('Compact'));
    await tester.pumpAndSettle();

    final compactWidth = tester.getSize(card).width;
    expect(compactWidth, lessThan(detailedWidth * 0.63));
    expect(compactWidth, greaterThan(detailedWidth * 0.55));
  });
}

class _ManifestAssetBundle extends CachingAssetBundle {
  final List<String> assets;

  _ManifestAssetBundle(this.assets);

  @override
  Future<ByteData> load(String key) async {
    if (key != 'AssetManifest.bin') {
      throw FlutterError('Unexpected test asset request: $key');
    }

    final manifest = {
      for (final asset in assets)
        asset: [
          {'asset': asset, 'dpr': 1.0},
        ],
    };
    return const StandardMessageCodec().encodeMessage(manifest)!;
  }
}
