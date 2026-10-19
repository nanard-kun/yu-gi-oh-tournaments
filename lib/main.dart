import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/friendly_provider.dart';
import 'providers/life_points_settings_provider.dart';
import 'providers/player_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/tournament_provider.dart';
import 'providers/wallpaper_provider.dart';
import 'screens/home_screen.dart';
import 'services/timer_notification_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialise le service de notifications programmées du chrono (génère les fichiers
  // audio TTS une seule fois si besoin) sans bloquer le lancement de l'app.
  TimerNotificationService.instance.init();
  runApp(const YugiohTournamentsApp());
}

class YugiohTournamentsApp extends StatelessWidget {
  const YugiohTournamentsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => PlayerProvider()),
        ChangeNotifierProvider(create: (_) => TournamentProvider()),
        ChangeNotifierProvider(create: (_) => FriendlyProvider()),
        ChangeNotifierProvider(create: (_) => LifePointsSettingsProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => WallpaperProvider()),
      ],
      child: Consumer2<ThemeProvider, WallpaperProvider>(
        builder: (context, themeProvider, wallpaperProvider, _) => MaterialApp(
          title: 'Yu-Gi-Oh Tournaments',
          debugShowCheckedModeBanner: false,
          themeMode: themeProvider.themeMode,
          theme: _appTheme(Brightness.light, themeProvider),
          darkTheme: _appTheme(Brightness.dark, themeProvider),
          builder: (context, child) {
            final wallpaperTop =
                MediaQuery.paddingOf(context).top + kToolbarHeight;
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: Theme.of(context).colorScheme.surface,
                  ),
                ),
                Positioned(
                  top: wallpaperTop,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: wallpaperProvider.imageProvider(
                          wallpaperProvider.selected,
                        ),
                        fit: BoxFit.cover,
                        alignment:
                            MediaQuery.orientationOf(context) ==
                                Orientation.landscape
                            ? wallpaperProvider.landscapeAlignment
                            : Alignment.center,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: wallpaperTop,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: const ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.20)),
                ),
                Positioned(
                  top: wallpaperTop,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color.fromRGBO(0, 0, 0, 0.2)
                        : const Color.fromRGBO(255, 255, 255, 0.2),
                  ),
                ),
                child ?? const SizedBox.shrink(),
              ],
            );
          },
          home: const HomeScreen(),
        ),
      ),
    );
  }
}

ThemeData _appTheme(Brightness brightness, ThemeProvider provider) {
  final isDark = brightness == Brightness.dark;
  final surface =
      provider.surfaceColor ?? (isDark ? Colors.black : Colors.white);
  final textColor =
      provider.textColor ?? (isDark ? Colors.white : const Color(0xFF1C1B1F));
  final colorScheme = ColorScheme.fromSeed(
    seedColor: Colors.deepPurple,
    brightness: brightness,
  ).copyWith(onSurface: textColor, onSurfaceVariant: textColor);
  final surfaceColor = surface.withValues(alpha: provider.surfaceOpacity);
  return ThemeData(
    colorScheme: colorScheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Colors.transparent,
    textTheme: ThemeData(
      brightness: brightness,
    ).textTheme.apply(bodyColor: textColor, displayColor: textColor),
    cardTheme: CardThemeData(
      color: surfaceColor,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface),
    dataTableTheme: DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(surfaceColor),
      dataRowColor: WidgetStatePropertyAll(surfaceColor),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceColor,
    ),
    chipTheme: ChipThemeData(backgroundColor: surfaceColor),
    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: textColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    useMaterial3: true,
  );
}
