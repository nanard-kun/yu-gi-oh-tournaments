import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _BanlistEra { goat, edison, redu, classic }

enum _BanlistView { text, images }

enum _BanlistLayout { detailed, compact }

enum _BanlistCategory { forbidden, limited, semiLimited }

enum _CardType { normal, effect, ritual, fusion, synchro, xyz, spell, trap }

enum _CardFamily { monsters, spells, traps }

extension on _BanlistEra {
  String get label => switch (this) {
    _BanlistEra.goat => 'GOAT',
    _BanlistEra.edison => 'Edison',
    _BanlistEra.redu => 'REDU',
    _BanlistEra.classic => 'Classique',
  };
}

extension on _BanlistCategory {
  String get label => switch (this) {
    _BanlistCategory.forbidden => 'Interdites',
    _BanlistCategory.limited => 'Limitées',
    _BanlistCategory.semiLimited => 'Semi-limitées',
  };

  String get directory => switch (this) {
    _BanlistCategory.forbidden => 'forbidden',
    _BanlistCategory.limited => 'limited',
    _BanlistCategory.semiLimited => 'semi-limited',
  };

  IconData get icon => switch (this) {
    _BanlistCategory.forbidden => Icons.block,
    _BanlistCategory.limited => Icons.looks_one,
    _BanlistCategory.semiLimited => Icons.filter_2,
  };
}

extension on _CardType {
  _CardFamily get family => switch (this) {
    _CardType.normal ||
    _CardType.effect ||
    _CardType.ritual ||
    _CardType.fusion ||
    _CardType.synchro ||
    _CardType.xyz => _CardFamily.monsters,
    _CardType.spell => _CardFamily.spells,
    _CardType.trap => _CardFamily.traps,
  };

  String get label => switch (this) {
    _CardType.normal => 'Monstres normaux',
    _CardType.effect => 'Monstres à effet',
    _CardType.ritual => 'Monstres rituels',
    _CardType.fusion => 'Monstres fusion',
    _CardType.synchro => 'Monstres synchro',
    _CardType.xyz => 'Monstres Xyz',
    _CardType.spell => 'Magie',
    _CardType.trap => 'Piège',
  };

  String get directory => switch (this) {
    _CardType.normal => 'Monstre/Normal',
    _CardType.effect => 'Monstre/Effet',
    _CardType.ritual => 'Monstre/Ritual',
    _CardType.fusion => 'Monstre/Fusion',
    _CardType.synchro => 'Monstre/Synchro',
    _CardType.xyz => 'Monstre/Xyz',
    _CardType.spell => 'Magie',
    _CardType.trap => 'Piège',
  };
}

extension on _CardFamily {
  String get label => switch (this) {
    _CardFamily.monsters => 'Monstres',
    _CardFamily.spells => 'Magies',
    _CardFamily.traps => 'Pièges',
  };
}

class _BanlistCard {
  final String name;
  final String smallAsset;
  final String largeAsset;

  const _BanlistCard({
    required this.name,
    required this.smallAsset,
    required this.largeAsset,
  });
}

class _BanlistGroup {
  final _CardType type;
  final List<_BanlistCard> cards;

  const _BanlistGroup({required this.type, required this.cards});
}

class BanlistScreen extends StatefulWidget {
  final AssetBundle? assetBundle;

  const BanlistScreen({super.key, this.assetBundle});

  @override
  State<BanlistScreen> createState() => _BanlistScreenState();
}

class _BanlistScreenState extends State<BanlistScreen> {
  _BanlistEra _era = _BanlistEra.goat;
  _BanlistView _view = _BanlistView.images;
  _BanlistLayout _layout = _BanlistLayout.detailed;
  final Set<_CardFamily> _visibleFamilies = Set.of(_CardFamily.values);
  late final Future<
    Map<_BanlistEra, Map<_BanlistCategory, List<_BanlistGroup>>>
  >
  _cards;

  @override
  void initState() {
    super.initState();
    _cards = _loadCards(widget.assetBundle ?? rootBundle);
  }

  Future<Map<_BanlistEra, Map<_BanlistCategory, List<_BanlistGroup>>>>
  _loadCards(AssetBundle assetBundle) async {
    final manifest = await AssetManifest.loadFromAssetBundle(assetBundle);
    final assets = manifest.listAssets();
    return {
      for (final era in [
        _BanlistEra.goat,
        _BanlistEra.edison,
        _BanlistEra.redu,
      ])
        era: {
          for (final category in _BanlistCategory.values)
            category: [
              for (final type in _CardType.values)
                if (_cardsForType(assets, era, category, type).isNotEmpty)
                  _BanlistGroup(
                    type: type,
                    cards: _cardsForType(assets, era, category, type),
                  ),
            ],
        },
    };
  }

  List<_BanlistCard> _cardsForType(
    List<String> assets,
    _BanlistEra era,
    _BanlistCategory category,
    _CardType type,
  ) {
    final prefix =
        'assets/banlist/${era.name}/${category.directory}/'
        '${type.directory}/';
    final smallPrefix = '${prefix}small/';
    final largePrefix = '${prefix}large/';
    final largeByLowerName = {
      for (final asset in assets.where(
        (asset) => asset.startsWith(largePrefix),
      ))
        asset.substring(largePrefix.length).toLowerCase(): asset,
    };
    final cards = <_BanlistCard>[
      for (final smallAsset in assets.where(
        (asset) => asset.startsWith(smallPrefix),
      ))
        _BanlistCard(
          name: _cardName(smallAsset.substring(smallPrefix.length)),
          smallAsset: smallAsset,
          largeAsset:
              largeByLowerName[smallAsset
                  .substring(smallPrefix.length)
                  .toLowerCase()] ??
              smallAsset,
        ),
    ];
    cards.sort(
      (first, second) =>
          first.name.toLowerCase().compareTo(second.name.toLowerCase()),
    );
    return cards;
  }

  String _cardName(String filename) =>
      filename.replaceFirst(RegExp(r'\.[^.]+$'), '');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Banlist'),
      actions: [
        IconButton(
          tooltip: _view == _BanlistView.images
              ? 'Afficher la liste textuelle'
              : 'Afficher les images',
          onPressed: () => setState(
            () => _view = _view == _BanlistView.images
                ? _BanlistView.text
                : _BanlistView.images,
          ),
          icon: Icon(
            _view == _BanlistView.images
                ? Icons.format_list_bulleted
                : Icons.grid_view,
          ),
        ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<_BanlistEra>(
            segments: [
              for (final era in _BanlistEra.values)
                ButtonSegment(value: era, label: Text(era.label)),
            ],
            selected: {_era},
            onSelectionChanged: (selection) =>
                setState(() => _era = selection.first),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              for (final family in _CardFamily.values)
                FilterChip(
                  label: Text(family.label),
                  selected: _visibleFamilies.contains(family),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _visibleFamilies.add(family);
                    } else {
                      _visibleFamilies.remove(family);
                    }
                  }),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<_BanlistLayout>(
            segments: const [
              ButtonSegment(
                value: _BanlistLayout.detailed,
                label: Text('Détaillé'),
              ),
              ButtonSegment(
                value: _BanlistLayout.compact,
                label: Text('Compact'),
              ),
            ],
            selected: {_layout},
            onSelectionChanged: (selection) =>
                setState(() => _layout = selection.first),
          ),
        ),
        Expanded(
          child: _era == _BanlistEra.classic
              ? Center(
                  child: Text(
                    'La banlist ${_era.label} sera disponible prochainement.',
                  ),
                )
              : FutureBuilder<
                  Map<_BanlistEra, Map<_BanlistCategory, List<_BanlistGroup>>>
                >(
                  future: _cards,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'Impossible de charger les banlists : '
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return _banlist(snapshot.data![_era]!);
                  },
                ),
        ),
      ],
    ),
  );

  Widget _banlist(Map<_BanlistCategory, List<_BanlistGroup>> cards) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    children: [
      for (final category in _BanlistCategory.values)
        _BanlistSection(
          category: category,
          allGroups: cards[category]!,
          groups: cards[category]!
              .where((group) => _visibleFamilies.contains(group.type.family))
              .toList(),
          layout: _layout,
          view: _view,
          onOpen: _showCard,
        ),
    ],
  );

  void _showCard(_BanlistCard card) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: Text(card.name),
            actions: [
              IconButton(
                tooltip: 'Fermer',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          body: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: SizedBox.expand(
              child: Image.asset(
                card.largeAsset,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Center(
                  child: Text('Image grand format indisponible.'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BanlistSection extends StatelessWidget {
  final _BanlistCategory category;
  final List<_BanlistGroup> allGroups;
  final List<_BanlistGroup> groups;
  final _BanlistLayout layout;
  final _BanlistView view;
  final ValueChanged<_BanlistCard> onOpen;

  const _BanlistSection({
    required this.category,
    required this.allGroups,
    required this.groups,
    required this.layout,
    required this.view,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      initiallyExpanded: true,
      leading: Icon(category.icon),
      title: Text(
        '${category.label} '
        '(${groups.fold<int>(0, (total, group) => total + group.cards.length)})',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      children: [
        if (groups.isEmpty)
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              allGroups.isEmpty
                  ? 'Aucune carte dans cette catégorie.'
                  : 'Aucune carte visible avec les filtres sélectionnés.',
            ),
          )
        else if (layout == _BanlistLayout.compact)
          _BanlistCardDisplay(
            cards: [for (final group in groups) ...group.cards],
            view: view,
            compact: true,
            onOpen: onOpen,
          )
        else
          for (final group in groups)
            _BanlistTypeSection(group: group, view: view, onOpen: onOpen),
      ],
    ),
  );
}

class _BanlistTypeSection extends StatelessWidget {
  final _BanlistGroup group;
  final _BanlistView view;
  final ValueChanged<_BanlistCard> onOpen;

  const _BanlistTypeSection({
    required this.group,
    required this.view,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${group.type.label} (${group.cards.length})',
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        _BanlistCardDisplay(cards: group.cards, view: view, onOpen: onOpen),
      ],
    ),
  );
}

class _BanlistCardDisplay extends StatelessWidget {
  final List<_BanlistCard> cards;
  final _BanlistView view;
  final bool compact;
  final ValueChanged<_BanlistCard> onOpen;

  const _BanlistCardDisplay({
    required this.cards,
    required this.view,
    required this.onOpen,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    if (view == _BanlistView.text) {
      return Column(
        children: [
          for (final card in cards)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(card.name),
              trailing: const Icon(Icons.zoom_in),
              onTap: () => onOpen(card),
            ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final baseColumns = constraints.maxWidth >= 700 ? 6 : 3;
        final columns = compact ? (baseColumns * 5 / 3).round() : baseColumns;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 0.68,
          ),
          itemCount: cards.length,
          itemBuilder: (_, index) {
            final card = cards[index];
            return InkWell(
              key: ValueKey('banlist-card-${card.name}'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => onOpen(card),
              child: Image.asset(
                card.smallAsset,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Center(child: Icon(Icons.broken_image_outlined)),
              ),
            );
          },
        );
      },
    );
  }
}
