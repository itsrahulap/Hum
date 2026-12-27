import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'library.dart';

class Skin {
  const Skin(
    this.label, {
    required this.hero,
    required this.lime,
    required this.lav,
    required this.mint,
    required this.cream,
    this.onHero = Colors.white,
    this.fade = const Color(0xFFA9BFC6),
    this.sheet = Colors.white,
    this.soft = const Color(0xFFF4F5F8),
    this.ink = onTint,
    this.mute = const Color(0xFF5F6570),
    this.line = const Color(0xFFE6E7EC),
    required this.btn,
    this.onBtn = Colors.white,
  });
  final String label;
  final Color hero, onHero, fade, sheet, soft, ink, mute, line, lime, lav, mint, cream, btn, onBtn;
  Color get glass => onHero.withValues(alpha: .12);
  List<Color> get tints => [lav, lime, mint, cream];
}

const onTint = Color(0xFF111418);
const artInk = Color(0xFF24424D);
const danger = Color(0xFFC2413B);

const skins = {
  'pine': Skin(
    'Pine',
    hero: Color(0xFF24424D),
    lime: Color(0xFFCDF267),
    lav: Color(0xFFCFC3F2),
    mint: Color(0xFF82D08B),
    cream: Color(0xFFF8EFE7),
    btn: Color(0xFF24424D),
  ),
  'mint': Skin(
    'Mint',
    hero: Color(0xFFBFD9CB),
    onHero: Color(0xFF171A18),
    fade: Color(0xFF45554D),
    sheet: Color(0xFFF7F6EF),
    soft: Colors.white,
    lime: Color(0xFFE8DC84),
    lav: Color(0xFFB5D3C4),
    mint: Color(0xFFDAD5BC),
    cream: Color(0xFFEEECDD),
    btn: Color(0xFF1F1F1F),
  ),
  'mono': Skin(
    'Mono',
    hero: Color(0xFF0B0B0C),
    fade: Color(0xFF9A9AA0),
    soft: Color(0xFFF6F4F1),
    lime: Color(0xFFC9E1DC),
    lav: Color(0xFFE3DDEE),
    mint: Color(0xFFEFEBE5),
    cream: Color(0xFFF3E4D7),
    btn: Color(0xFF0B0B0C),
  ),
  'sky': Skin(
    'Sky',
    hero: Color(0xFFB9CBE6),
    onHero: Color(0xFF1B2438),
    fade: Color(0xFF3F4D70),
    sheet: Color(0xFFEDF1FA),
    soft: Color(0xFFF8FAFF),
    lime: Color(0xFF8FE3B4),
    lav: Color(0xFFC8D6F0),
    mint: Color(0xFFD5EFE6),
    cream: Color(0xFFE4E9F7),
    btn: Color(0xFF26345C),
  ),
  'dark': Skin(
    'Dark',
    hero: Color(0xFF1B1E29),
    fade: Color(0xFF9298AD),
    sheet: Color(0xFF0F1117),
    soft: Color(0xFF1A1E28),
    ink: Color(0xFFF1F3F9),
    mute: Color(0xFF9298AD),
    line: Color(0xFF2A2F3D),
    lime: Color(0xFFC6EF6B),
    lav: Color(0xFFC9BEF5),
    mint: Color(0xFF86D8C0),
    cream: Color(0xFFF1D3B8),
    btn: Color(0xFF5B52E0),
  ),
};

Skin get skin => skins[library.look] ?? skins.values.first;

bool isDark(Color color) => ThemeData.estimateBrightnessForColor(color) == Brightness.dark;

SystemUiOverlayStyle overlayOn(Color background) =>
    isDark(background) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;

ThemeData themeOf(Skin s) {
  final dark = s.sheet.computeLuminance() < .5;
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: s.btn,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(primary: dark ? const Color(0xFFA9A3FF) : s.btn, surface: s.sheet, onSurface: s.ink, error: danger),
    scaffoldBackgroundColor: s.sheet,
    splashFactory: NoSplash.splashFactory,
    tooltipTheme: const TooltipThemeData(preferBelow: false),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: onTint,
      contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.soft,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
    ),
  );
}
