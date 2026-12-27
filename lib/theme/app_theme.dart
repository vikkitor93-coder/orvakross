import 'package:material_ui/material_ui.dart';

/// Theme A is the default ("Bjartur og skýr"). Theme B is "Hlýtt borðspil".
/// All colours live in this file.
enum AppThemeId { bright, warm }

class GameColors {
  const GameColors({
    required this.background,
    required this.surface,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.primaryDark,
    required this.onPrimary,
    required this.clueFill,
    required this.clueInk,
    required this.letterFill,
    required this.gridLine,
    required this.tileTop,
    required this.tileBottom,
    required this.tileEdge,
    required this.tileInk,
    required this.lockedInk,
    required this.hintFill,
    required this.scoreActive,
    required this.scoreIdle,
    required this.danger,
    required this.dailyHeaderTop,
    required this.dailyHeaderBottom,
    required this.tabBar,
  });

  final Color background;
  final Color surface;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color primaryDark;
  final Color onPrimary;
  final Color clueFill;
  final Color clueInk;
  final Color letterFill;
  final Color gridLine;
  final Color tileTop;
  final Color tileBottom;
  final Color tileEdge;
  final Color tileInk;
  final Color lockedInk;
  final Color hintFill;
  final Color scoreActive;
  final Color scoreIdle;
  final Color danger;
  final Color dailyHeaderTop;
  final Color dailyHeaderBottom;
  final Color tabBar;
}

const GameColors brightColors = GameColors(
  background: Color(0xFFE7EEF6),
  surface: Color(0xFFF7FAFD),
  ink: Color(0xFF1C2B3A),
  muted: Color(0xFF6B7C8F),
  primary: Color(0xFF2F6FE0),
  primaryDark: Color(0xFF1E54B7),
  onPrimary: Color(0xFFFFFFFF),
  clueFill: Color(0xFFD5E4F5),
  clueInk: Color(0xFF24384C),
  letterFill: Color(0xFFFFFFFF),
  gridLine: Color(0xFFB7C9DC),
  tileTop: Color(0xFFF6E7C8),
  tileBottom: Color(0xFFE2C48A),
  tileEdge: Color(0xFFC4A36A),
  tileInk: Color(0xFF2A2116),
  lockedInk: Color(0xFF1A4E9A),
  hintFill: Color(0xFFD9F5D0),
  scoreActive: Color(0xFF2F6FE0),
  scoreIdle: Color(0xFFD5DEE8),
  danger: Color(0xFFC44536),
  dailyHeaderTop: Color(0xFF3D8BFF),
  dailyHeaderBottom: Color(0xFF1E5AD6),
  tabBar: Color(0xFFF4F8FC),
);

const GameColors warmColors = GameColors(
  background: Color(0xFFF3E6D4),
  surface: Color(0xFFFFF8EE),
  ink: Color(0xFF3A2A1C),
  muted: Color(0xFF8A7058),
  primary: Color(0xFFC4622D),
  primaryDark: Color(0xFF9A4520),
  onPrimary: Color(0xFFFFF8EE),
  clueFill: Color(0xFFE7D3B8),
  clueInk: Color(0xFF3E2C1C),
  letterFill: Color(0xFFFFFCF7),
  gridLine: Color(0xFFD2B898),
  tileTop: Color(0xFFF3D7A4),
  tileBottom: Color(0xFFD7B06A),
  tileEdge: Color(0xFFB88945),
  tileInk: Color(0xFF2C2116),
  lockedInk: Color(0xFF8A3E1C),
  hintFill: Color(0xFFE5F0C8),
  scoreActive: Color(0xFFC4622D),
  scoreIdle: Color(0xFFE6D3BE),
  danger: Color(0xFFA33B2B),
  dailyHeaderTop: Color(0xFF1F4E4A),
  dailyHeaderBottom: Color(0xFF163834),
  tabBar: Color(0xFFFFF6EA),
);

GameColors colorsFor(AppThemeId id) =>
    id == AppThemeId.warm ? warmColors : brightColors;

ThemeData materialTheme(GameColors c) {
  final scheme = ColorScheme.fromSeed(
    seedColor: c.primary,
    brightness: Brightness.light,
    primary: c.primary,
    surface: c.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'NotoSans',
    textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'NotoSans',
          bodyColor: c.ink,
          displayColor: c.ink,
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.ink,
      elevation: 0,
      centerTitle: true,
    ),
  );
}
