import 'package:flutter/material.dart';

class Palette {
  Palette._();
  static const redOchre = Color(0xFFC92F00);
  static const green = Color(0xFF306F00);
  static const yellow = Color(0xFFFFC800);
  static const pumpkin = Color(0xFFFF6600);
  static const navy = Color(0xFF002664);
  static const brandy = Color(0xFF732C17);
  static const cornflower = Color(0xFF5C98FF);
  static const purple = Color(0xFF64006F);
}

class DinerColors {
  DinerColors._();
  static const maroon = Color(0xFFA8261F);
  static const cream = Color(0xFFF3E6C9);
  static const darkMaroon = Color(0xFF6B1A14);
  static const darkCream = Color(0xFFA8957A);
  static const outline = Color(0xFF3B1810);
  static const neon = Color(0xFFFFD54A);
  static const fontFamily = 'Lobster';
}

class AppColors {
  AppColors._();

  static const bannerText = Colors.white;
  static const closeHover = Color(0xFFE81123);

  static const inventoryAccent = Color.fromARGB(255, 43, 98, 0);
  static const recipesAccent = Palette.redOchre;
  static const accountAccent = Palette.navy;
  static const homeAccent = Color(0xFFB84A00);

  static const inventoryBg = [Color.fromARGB(255, 230, 247, 226), Color.fromARGB(255, 201, 225, 170)];
  static const inventoryBgDark = [Color.fromARGB(255, 8, 21, 0), Color.fromARGB(255, 0, 0, 0)];
  static const recipesBg = [Color.fromARGB(255, 255, 236, 236), Color(0xFFFFD6BA)];
  static const recipesBgDark = [Color.fromARGB(255, 56, 13, 1), Color.fromARGB(255, 0, 0, 0)];
  static const accountBg = [Color.fromARGB(255, 239, 245, 255), Color(0xFFD9E1EE)];
  static const accountBgDark = [Color(0xFF111A2B), Color.fromARGB(255, 7, 13, 23)];
  static const homeBg = [Color(0xFFFFF6DB), Color(0xFFFFE2B8)];
  static const homeBgDark = [Color(0xFF2A1D0B), Color(0xFF1F1508)];

  static const faqAccent = Palette.purple;
  static const faqBg = [Color(0xFFF6ECFA), Color(0xFFE7D4F0)];
  static const faqBgDark = [Color(0xFF211026), Color(0xFF120816)];

  static const contactAccent = Color(0xFF00695C);
  static const contactBg = [Color(0xFFE4F5F2), Color(0xFFC8E8E2)];
  static const contactBgDark = [Color(0xFF0B221F), Color(0xFF061311)];

  static const bun = Color(0xFFECB862);
  static const lettuce = Color(0xFF6DB33F);
  static const cheese = Color(0xFFFFC800);
  static const patty = Color(0xFF6B3A1E);
  static const onion = Color(0xFFE9D8F2);
  static const tomato = Color(0xFFC62D1A);

  static const pantryLight = Color(0xFFF4E4D9);
  static const pantry = Color(0xFFA0522D);
  static const pantryDark = Palette.brandy;

  static const fridgeLight = Color(0xFFE2EDFF);
  static const fridge = Palette.cornflower;
  static const fridgeDark = Color(0xFF2A62CC);

  static const freezerLight = Color(0xFFF3DFF5);
  static const freezer = Color(0xFF9C3AA8);
  static const freezerDark = Palette.purple;

  static Color accentFor(Color accent, bool dark) =>
      dark ? Color.lerp(accent, Colors.white, 0.5)! : accent;

  static Color sidebarFor(Color accent, bool dark) => dark
      ? Color.lerp(accent, Colors.black, 0.7)!
      : Color.lerp(accent, Colors.white, 0.85)!;

  static List<Color> lightBgFor(Color accent) => [
        Color.lerp(accent, Colors.white, 0.92)!,
        Color.lerp(accent, Colors.white, 0.78)!,
      ];

  static List<Color> darkBgFor(Color accent) => [
        Color.lerp(accent, Colors.black, 0.82)!,
        Color.lerp(accent, Colors.black, 0.94)!,
      ];

  static Color onColor(Color background) =>
      background.computeLuminance() > 0.18 ? const Color(0xFF1F1A14) : Colors.white;
}

class AppShades extends ThemeExtension<AppShades> {
  final Color ink;
  final Color muted;
  final Color surface;
  final Color card;
  final Color matchComplete;
  final Color matchPartial;

  const AppShades({
    required this.ink,
    required this.muted,
    required this.surface,
    required this.card,
    required this.matchComplete,
    required this.matchPartial,
  });

  static const light = AppShades(
    ink: Color(0xFF1F1A14),
    muted: Color(0xFF5E554C),
    surface: Color(0xFFFFFBF2),
    card: Colors.white,
    matchComplete: Palette.green,
    matchPartial: Color(0xFFE85D00),
  );

  static const dark = AppShades(
    ink: Color(0xFFF2EDE6),
    muted: Color(0xFFB5AA9D),
    surface: Color(0xFF161412),
    card: Color(0xFF24211E),
    matchComplete: Color(0xFF98B780),
    matchPartial: Color(0xFFFF8A3D),
  );

  static AppShades of(BuildContext context) => Theme.of(context).extension<AppShades>()!;

  @override
  AppShades copyWith({
    Color? ink,
    Color? muted,
    Color? surface,
    Color? card,
    Color? matchComplete,
    Color? matchPartial,
  }) =>
      AppShades(
        ink: ink ?? this.ink,
        muted: muted ?? this.muted,
        surface: surface ?? this.surface,
        card: card ?? this.card,
        matchComplete: matchComplete ?? this.matchComplete,
        matchPartial: matchPartial ?? this.matchPartial,
      );

  @override
  AppShades lerp(ThemeExtension<AppShades>? other, double t) {
    if (other is! AppShades) return this;
    return AppShades(
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      matchComplete: Color.lerp(matchComplete, other.matchComplete, t)!,
      matchPartial: Color.lerp(matchPartial, other.matchPartial, t)!,
    );
  }
}

ThemeData buildAppTheme([Color accent = AppColors.inventoryAccent, bool dark = false]) {
  final shades = dark ? AppShades.dark : AppShades.light;
  final primary = AppColors.accentFor(accent, dark);

  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: primary,
    onPrimary: dark ? AppShades.light.ink : AppColors.onColor(primary),
    surface: shades.card,
    onSurface: shades.ink,
    error: dark ? const Color(0xFFFF8A65) : Palette.redOchre,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: shades.surface,
    extensions: [shades],
    cardTheme: CardThemeData(
      color: shades.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: shades.ink.withValues(alpha: 0.08)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: shades.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: shades.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
    ),
  );
}