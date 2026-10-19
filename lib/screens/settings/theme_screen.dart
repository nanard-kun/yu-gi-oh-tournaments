import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../providers/wallpaper_provider.dart';

class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  static const _textColors = [
    Color(0xFF1C1B1F),
    Colors.white,
    Color(0xFF002171),
    Color(0xFF7F0000),
    Color(0xFF1B5E20),
    Color(0xFF4A148C),
    Color(0xFF5D4037),
    Color(0xFFFFEB3B),
  ];
  static const _surfaceColors = [
    Colors.white,
    Color(0xFFF5F5F5),
    Color(0xFFE3F2FD),
    Color(0xFFE8F5E9),
    Color(0xFFFFF3E0),
    Color(0xFFF3E5F5),
    Color(0xFF263238),
    Color(0xFF212121),
  ];
  static const _playerColors = [
    Colors.blue,
    Colors.red,
    Colors.green,
    Colors.orange,
    Colors.purple,
    Colors.cyan,
    Colors.pink,
    Colors.amber,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final wallpaper = context.watch<WallpaperProvider>();
    final landscapeAlignment = wallpaper.landscapeAlignment;
    return Scaffold(
      appBar: AppBar(title: const Text('Thème')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mode d’affichage',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode),
                        label: Text('Clair'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode),
                        label: Text('Sombre'),
                      ),
                    ],
                    selected: {
                      theme.isDarkMode ? ThemeMode.dark : ThemeMode.light,
                    },
                    onSelectionChanged: (_) => theme.toggleTheme(),
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Couleur de fond des cases',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Revenir à la couleur par défaut',
                        onPressed: theme.resetSurfaceColor,
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final color in _surfaceColors)
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: color == theme.textColor
                              ? null
                              : () => theme.setSurfaceColor(color),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: color,
                            child: theme.surfaceColor == color
                                ? Icon(
                                    Icons.check,
                                    color: color.computeLuminance() > 0.5
                                        ? Colors.black
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      _customColorButton(
                        context,
                        theme.surfaceColor ?? Colors.white,
                        (color) => theme.setSurfaceColor(color),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Opacité des blocs',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text('${(theme.surfaceOpacity * 100).round()} %'),
                      IconButton(
                        tooltip: 'Revenir à la valeur par défaut',
                        onPressed: theme.resetSurfaceOpacity,
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ],
                  ),
                  Slider(
                    value: theme.surfaceOpacity,
                    min: 0.15,
                    max: 1,
                    divisions: 17,
                    label: '${(theme.surfaceOpacity * 100).round()} %',
                    onChanged: theme.setSurfaceOpacity,
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Couleur du texte',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Revenir à la couleur par défaut',
                        onPressed: theme.resetTextColor,
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final color in _textColors)
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: color == theme.surfaceColor
                              ? null
                              : () => theme.setTextColor(color),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: color,
                            child: theme.textColor == color
                                ? Icon(
                                    Icons.check,
                                    color: color.computeLuminance() > 0.5
                                        ? Colors.black
                                        : Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      _customColorButton(
                        context,
                        theme.textColor ??
                            Theme.of(context).colorScheme.onSurface,
                        (color) => theme.setTextColor(color),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _playerColorCard(context, theme, 0, 'Joueur 1'),
          _playerColorCard(context, theme, 1, 'Joueur 2'),
          _LandscapeWallpaperPositioner(
            wallpaper: wallpaper,
            alignment: landscapeAlignment,
          ),
        ],
      ),
    );
  }

  Widget _playerColorCard(
    BuildContext context,
    ThemeProvider theme,
    int playerIndex,
    String label,
  ) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Couleur PV, score et calculs rapides — $label',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Revenir à la couleur par défaut',
                onPressed: () => theme.resetPlayerColor(playerIndex),
                icon: const Icon(Icons.restart_alt),
              ),
            ],
          ),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final color in _playerColors)
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => theme.setPlayerColor(playerIndex, color),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: color,
                    child: theme.playerColor(playerIndex) == color
                        ? Icon(
                            Icons.check,
                            color: color.computeLuminance() > 0.5
                                ? Colors.black
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              _customColorButton(
                context,
                theme.playerColor(playerIndex),
                (color) => theme.setPlayerColor(playerIndex, color),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _customColorButton(
    BuildContext context,
    Color initialColor,
    ValueChanged<Color> onSelected,
  ) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: () async {
      final color = await showDialog<Color>(
        context: context,
        builder: (_) => _CustomColorDialog(initialColor: initialColor),
      );
      if (color != null) onSelected(color);
    },
    child: CircleAvatar(
      radius: 18,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.palette),
    ),
  );
}

class _CustomColorDialog extends StatefulWidget {
  final Color initialColor;

  const _CustomColorDialog({required this.initialColor});

  @override
  State<_CustomColorDialog> createState() => _CustomColorDialogState();
}

class _CustomColorDialogState extends State<_CustomColorDialog> {
  late Color _color = widget.initialColor;
  bool _rgbMode = false;
  late final TextEditingController _hexController;
  late final TextEditingController _redController;
  late final TextEditingController _greenController;
  late final TextEditingController _blueController;

  static const _swatches = [
    ...Colors.primaries,
    ...Colors.accents,
    Colors.black,
    Colors.white,
    Colors.grey,
  ];

  @override
  void initState() {
    super.initState();
    _hexController = TextEditingController();
    _redController = TextEditingController();
    _greenController = TextEditingController();
    _blueController = TextEditingController();
    _syncControllers();
  }

  @override
  void dispose() {
    _hexController.dispose();
    _redController.dispose();
    _greenController.dispose();
    _blueController.dispose();
    super.dispose();
  }

  void _syncControllers() {
    final red = (_color.r * 255).round();
    final green = (_color.g * 255).round();
    final blue = (_color.b * 255).round();
    _hexController.text =
        '#${red.toRadixString(16).padLeft(2, '0')}'
                '${green.toRadixString(16).padLeft(2, '0')}'
                '${blue.toRadixString(16).padLeft(2, '0')}'
            .toUpperCase();
    _redController.text = red.toString();
    _greenController.text = green.toString();
    _blueController.text = blue.toString();
  }

  void _setColor(Color color) {
    setState(() {
      _color = color;
      _syncControllers();
    });
  }

  void _setFromRgb() {
    final red = int.tryParse(_redController.text);
    final green = int.tryParse(_greenController.text);
    final blue = int.tryParse(_blueController.text);
    if (red == null || green == null || blue == null) return;
    _setColor(
      Color.fromARGB(
        255,
        red.clamp(0, 255).toInt(),
        green.clamp(0, 255).toInt(),
        blue.clamp(0, 255).toInt(),
      ),
    );
  }

  void _setFromHex() {
    final value = _hexController.text.replaceAll('#', '').trim();
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) return;
    _setColor(Color(int.parse('FF$value', radix: 16)));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Couleur personnalisée'),
    content: SizedBox(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Ruche')),
              ButtonSegment(value: true, label: Text('RGB / Hexa')),
            ],
            selected: {_rgbMode},
            onSelectionChanged: (value) =>
                setState(() => _rgbMode = value.first),
          ),
          const SizedBox(height: 16),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: _color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Theme.of(context).colorScheme.outline),
            ),
          ),
          const SizedBox(height: 16),
          if (_rgbMode) _rgbInputs() else _honeycomb(),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _color),
        child: const Text('Valider'),
      ),
    ],
  );

  Widget _honeycomb() => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: WrapAlignment.center,
    children: [
      for (final color in _swatches)
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _setColor(color),
          child: CircleAvatar(
            radius: 16,
            backgroundColor: color,
            child: _color == color
                ? Icon(
                    Icons.check,
                    color: color.computeLuminance() > 0.5
                        ? Colors.black
                        : Colors.white,
                  )
                : null,
          ),
        ),
    ],
  );

  Widget _rgbInputs() => Column(
    children: [
      TextField(
        controller: _hexController,
        decoration: const InputDecoration(
          labelText: 'Code hexadécimal (#RRGGBB)',
        ),
        onChanged: (_) => _setFromHex(),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(child: _rgbInput(_redController, 'Rouge')),
          const SizedBox(width: 8),
          Expanded(child: _rgbInput(_greenController, 'Vert')),
          const SizedBox(width: 8),
          Expanded(child: _rgbInput(_blueController, 'Bleu')),
        ],
      ),
    ],
  );

  Widget _rgbInput(TextEditingController controller, String label) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => _setFromRgb(),
  );
}

class _LandscapeWallpaperPositioner extends StatefulWidget {
  final WallpaperProvider wallpaper;
  final Alignment alignment;

  const _LandscapeWallpaperPositioner({
    required this.wallpaper,
    required this.alignment,
  });

  @override
  State<_LandscapeWallpaperPositioner> createState() =>
      _LandscapeWallpaperPositionerState();
}

class _LandscapeWallpaperPositionerState
    extends State<_LandscapeWallpaperPositioner> {
  late Alignment _alignment = widget.alignment;

  @override
  void didUpdateWidget(covariant _LandscapeWallpaperPositioner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alignment != widget.alignment) {
      _alignment = widget.alignment;
    }
  }

  void _move(DragUpdateDetails details, Size size) {
    setState(() {
      _alignment = Alignment(
        (_alignment.x + (details.delta.dx / size.width) * 2)
            .clamp(-1.0, 1.0)
            .toDouble(),
        (_alignment.y + (details.delta.dy / size.height) * 2)
            .clamp(-1.0, 1.0)
            .toDouble(),
      );
    });
  }

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Cadrage du fond en paysage',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Centrer le fond',
                onPressed: () => widget.wallpaper.resetLandscapeAlignment(),
                icon: const Icon(Icons.center_focus_strong),
              ),
            ],
          ),
          const Text('Faites glisser l’image pour choisir la zone visible.'),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) => GestureDetector(
              onPanUpdate: (details) => _move(
                details,
                Size(constraints.maxWidth, constraints.maxWidth / 16 * 9),
              ),
              onPanEnd: (_) =>
                  widget.wallpaper.setLandscapeAlignment(_alignment),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      image: DecorationImage(
                        image: widget.wallpaper.imageProvider(
                          widget.wallpaper.selected,
                        ),
                        fit: BoxFit.cover,
                        alignment: _alignment,
                      ),
                    ),
                    child: const Center(child: Icon(Icons.open_with, size: 32)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
