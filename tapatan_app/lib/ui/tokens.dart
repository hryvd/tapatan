import 'package:flutter/material.dart';

/// Design tokens matching `tapatan v2.0 design language` (`theme.css`, `fonts.css`, `ui.tsx`)
/// with synchronized Light & Obsidian-Ocean Dark mode palettes.
class T {
  T._();

  static bool _dark = false;
  static bool get isDark => _dark;
  static void setDarkMode(bool dark) => _dark = dark;

  // ── Adaptive Canvas & Ink Hierarchy ─────────────────────────────────────────
  static Color get bg => _dark ? const Color(0xFF070D16) : const Color(0xFFF2F7F9);
  static Color get bgDeep => _dark ? const Color(0xFF04080F) : const Color(0xFFE4EEF3);
  static Color get fg => _dark ? const Color(0xFFF1F5F9) : const Color(0xFF0B1220);
  static Color get ink => _dark ? const Color(0xFFF1F5F9) : const Color(0xFF0B1220);
  static Color get inkMid => _dark ? const Color(0xFFCBD5E1) : const Color(0xFF334155);
  static Color get inkSub => _dark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
  static Color get inkMuted => _dark ? const Color(0xFF94A3B8) : const Color(0xFF5B6B7C);
  static Color get inkSubtle => _dark ? const Color(0xFF7C8EA3) : const Color(0xFF64748B);
  static Color get inkFaint => _dark ? const Color(0xFF526479) : const Color(0xFF94A3B8);
  static Color get card => _dark ? const Color(0xFF0F1A28) : const Color(0xFFFFFFFF);
  static const obsidian = Color(0xFF080D14);
  static const destructive = Color(0xFFDC2626);
  static const black = Color(0xFF000000);

  // ── Ocean-Teal & Sky Palette ────────────────────────────────────────────────
  static const teal = Color(0xFF0D9488);
  static Color get tealPressed => _dark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
  static const tealBright = Color(0xFF14B8A6);
  static const tealMint = Color(0xFF2DD4BF);
  static const tealLight = Color(0xFF5EEAD4);
  static Color get tealDark => _dark ? const Color(0xFF2DD4BF) : const Color(0xFF0F766E);
  static Color get tealPale => _dark ? const Color(0xFF0D3333) : const Color(0xFFCCFBF1);

  static const sky = Color(0xFF0EA5E9);
  static Color get skyDeep => _dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
  static Color get skyText => _dark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1);
  static const skyLight = Color(0xFF38BDF8);
  static Color get skyPale => _dark ? const Color(0xFF0E2942) : const Color(0xFFE0F2FE);
  static Color get skyBorder => _dark ? const Color(0xFF1A466B) : const Color(0xFFBAE6FD);

  static const cyan200 = Color(0xFFA5F3FC);
  static const cyan300 = Color(0xFF67E8F9);
  static const cyan400 = Color(0xFF22D3EE);
  static const cyan500 = Color(0xFF06B6D4);
  static const cyan600 = Color(0xFF0891B2);
  static Color get cyanPale => _dark ? const Color(0xFF0D313F) : const Color(0xFFCFFAFE);
  static Color get cyanText => _dark ? const Color(0xFF67E8F9) : const Color(0xFF0E7490);
  static Color get bluePale => _dark ? const Color(0xFF14264A) : const Color(0xFFDBEAFE);
  static Color get blueText => _dark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8);
  static const indigo500 = Color(0xFF6366F1);

  static const emerald = Color(0xFF10B981);
  static const emerald300 = Color(0xFF6EE7B7);
  static const emerald400 = Color(0xFF34D399);
  static Color get emeraldText => _dark ? const Color(0xFF34D399) : const Color(0xFF059669);
  static Color get emeraldPale => _dark ? const Color(0xFF0D3327) : const Color(0xFFD1FAE5);

  static const red500 = Color(0xFFDC2626);
  static const red400 = Color(0xFFEF4444);
  static const red300 = Color(0xFFFCA5A5);
  static Color get redPale => _dark ? const Color(0xFF38141C) : const Color(0xFFFEE2E2);
  static Color get redBorder => _dark ? const Color(0xFF5F222E) : const Color(0xFFFECACA);

  static const amber500 = Color(0xFFF59E0B);
  static const amber300 = Color(0xFFFCD34D);
  static Color get amberPale => _dark ? const Color(0xFF36260E) : const Color(0xFFFEF3C7);
  static Color get amberText => _dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
  static Color get amberBorder => _dark ? const Color(0xFF5C4014) : const Color(0xFFFDE68A);

  static const slate900 = Color(0xFF0F172A);
  static Color get slate200 => _dark ? const Color(0xFF243449) : const Color(0xFFE2E8F0);
  static Color get slate300 => _dark ? const Color(0xFF334861) : const Color(0xFFCBD5E1);

  /// Color opacity helpers.
  static Color white([double o = 1]) => Color.fromRGBO(255, 255, 255, o);
  static Color blk([double o = 1]) => Color.fromRGBO(0, 0, 0, o);
  static Color inkOp([double o = 1]) =>
      _dark ? Color.fromRGBO(3, 8, 16, o) : Color.fromRGBO(11, 18, 32, o);
  static Color op(Color c, double o) => c.withValues(alpha: o);

  // ── Adaptive Frosted Glass Surfaces & Hairline Oceanic Borders ──────────────
  static Color get surface => _dark
      ? const Color.fromRGBO(16, 28, 44, .88)
      : const Color.fromRGBO(255, 255, 255, .92);
  static Color get surfaceStrong => _dark
      ? const Color.fromRGBO(14, 24, 38, .95)
      : const Color.fromRGBO(255, 255, 255, .96);
  static Color get surfaceTint => _dark
      ? const Color.fromRGBO(20, 184, 166, .16)
      : const Color.fromRGBO(20, 184, 166, .11);
  static Color get surfacePill => _dark
      ? const Color.fromRGBO(22, 36, 54, .88)
      : const Color.fromRGBO(255, 255, 255, .92);
  static Color get surfaceBorder => _dark
      ? const Color.fromRGBO(148, 184, 212, .12)
      : const Color.fromRGBO(14, 56, 78, .06);
  static Color get divider => _dark
      ? const Color.fromRGBO(148, 184, 212, .10)
      : const Color.fromRGBO(15, 23, 42, .06);
  static Color get trackBg => _dark ? const Color(0xFF162233) : const Color(0xFFE5EFF3);
  static Color get trackMuted => _dark ? const Color(0xFF1E2E42) : const Color(0xFFDCE6EC);

  static Color get glassTop => _dark ? const Color.fromRGBO(20, 34, 52, .94) : white(.95);
  static Color get glassBottom => _dark ? const Color.fromRGBO(14, 25, 40, .88) : white(.88);
  static Color get glassBorder => surfaceBorder;
  static Color get glassStrongFill => surfaceStrong;
  static Color get glassStrongBorder => _dark
      ? const Color.fromRGBO(148, 184, 212, .16)
      : const Color.fromRGBO(14, 56, 78, .07);
  static Color get tintBorder => _dark
      ? const Color.fromRGBO(56, 189, 248, .22)
      : const Color.fromRGBO(14, 165, 233, .14);
  static Color get glassPillFill => surfacePill;
  static Color get glassPillBorder => surfaceBorder;

  static Color get navFill => _dark
      ? const Color.fromRGBO(13, 22, 36, .84)
      : const Color.fromRGBO(255, 255, 255, .74);
  static Color get inputFill => _dark ? const Color(0xFF121F30) : const Color(0xFFEEF4F6);
  static Color get inputFillFocus => _dark ? const Color(0xFF17283D) : const Color(0xFFE4EFF3);
  static const inputBorder = Colors.transparent;
  static const inputBorderFocus = Color.fromRGBO(20, 184, 166, .32);

  // ── Gradients ───────────────────────────────────────────────────────────────
  static LinearGradient get glassGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _dark
            ? const [
                Color.fromRGBO(20, 34, 52, .94),
                Color.fromRGBO(14, 25, 40, .88),
              ]
            : const [
                Color.fromRGBO(255, 255, 255, .95),
                Color.fromRGBO(255, 255, 255, .90),
              ],
      );
  static LinearGradient get tintGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _dark
            ? const [
                Color.fromRGBO(20, 184, 166, .18),
                Color.fromRGBO(14, 165, 233, .15),
              ]
            : const [
                Color.fromRGBO(20, 184, 166, .11),
                Color.fromRGBO(14, 165, 233, .10),
              ],
      );
  static const btnLiquidGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, sky],
  );
  static LinearGradient get navLensGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: _dark
            ? const [
                Color.fromRGBO(20, 184, 166, .24),
                Color.fromRGBO(14, 165, 233, .22),
              ]
            : const [
                Color.fromRGBO(20, 184, 166, .16),
                Color.fromRGBO(14, 165, 233, .14),
              ],
      );

  // ── Radii & Spacing ─────────────────────────────────────────────────────────
  static const rGlass = 26.0;
  static const rStrong = 20.0;
  static const rSheet = 32.0;
  static const rBtn = 18.0;
  static const rField = 14.0;
  static const rKey = 18.0;
  static const rNav = 999.0;
  static const rNavItem = 999.0;
  static const rCard = 22.0;

  static const s1 = 4.0, s2 = 8.0, s3 = 12.0, s4 = 16.0, s5 = 20.0, s6 = 24.0, s8 = 32.0;
  static const screenPad = 20.0; // px-5
  static const navBottomPad = 112.0; // pb-28
  static const btnH = 48.0, fieldH = 44.0, keyH = 52.0;

  // ── Crisp Oceanic Elevation Shadows ─────────────────────────────────────────
  static List<BoxShadow> get glassShadow => _dark
      ? const [
          BoxShadow(color: Color.fromRGBO(0, 0, 0, .38), blurRadius: 20, spreadRadius: -4, offset: Offset(0, 6)),
        ]
      : const [
          BoxShadow(color: Color.fromRGBO(12, 46, 66, .06), blurRadius: 18, spreadRadius: -4, offset: Offset(0, 4)),
          BoxShadow(color: Color.fromRGBO(12, 46, 66, .03), blurRadius: 3, offset: Offset(0, 1)),
        ];
  static List<BoxShadow> get strongShadow => _dark
      ? const [
          BoxShadow(color: Color.fromRGBO(0, 0, 0, .55), blurRadius: 40, spreadRadius: -10, offset: Offset(0, 18)),
        ]
      : const [
          BoxShadow(color: Color.fromRGBO(11, 28, 44, .16), blurRadius: 44, spreadRadius: -12, offset: Offset(0, 18)),
          BoxShadow(color: Color.fromRGBO(11, 28, 44, .05), blurRadius: 8, offset: Offset(0, 2)),
        ];
  static List<BoxShadow> get tintShadow => _dark
      ? const [
          BoxShadow(color: Color.fromRGBO(0, 0, 0, .32), blurRadius: 18, spreadRadius: -6, offset: Offset(0, 4)),
        ]
      : const [
          BoxShadow(color: Color.fromRGBO(14, 116, 144, .08), blurRadius: 16, spreadRadius: -6, offset: Offset(0, 4)),
        ];
  static List<BoxShadow> get pillShadow => _dark
      ? const [
          BoxShadow(color: Color.fromRGBO(0, 0, 0, .28), blurRadius: 10, offset: Offset(0, 2)),
        ]
      : const [
          BoxShadow(color: Color.fromRGBO(14, 56, 78, .06), blurRadius: 8, offset: Offset(0, 2)),
        ];
  static const btnShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(13, 148, 136, .36), blurRadius: 20, spreadRadius: -6, offset: Offset(0, 10)),
  ];
  static List<BoxShadow> get navShadow => _dark
      ? const [
          BoxShadow(color: Color.fromRGBO(0, 0, 0, .52), blurRadius: 28, spreadRadius: -8, offset: Offset(0, 10)),
        ]
      : const [
          BoxShadow(color: Color.fromRGBO(11, 36, 54, .14), blurRadius: 28, spreadRadius: -8, offset: Offset(0, 10)),
        ];
  static List<BoxShadow> glow(Color c, [double blur = 12]) => [
        BoxShadow(color: c.withValues(alpha: .22), blurRadius: blur, spreadRadius: -4, offset: const Offset(0, 6)),
      ];

  // ── Typography (Bundled Plus Jakarta Sans / JetBrains Mono / Etna) ───────────
  static const sansFamily = 'PlusJakartaSans';
  static const monoFamily = 'JetBrainsMono';
  static const brandFamily = 'Etna';

  static TextStyle text(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? color,
    double? height,
    double? ls,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: sansFamily,
        fontFamilyFallback: const ['Roboto', 'SF Pro Display', 'Helvetica Neue', 'sans-serif'],
        fontSize: size,
        fontWeight: w,
        color: color ?? ink,
        height: height,
        letterSpacing: ls ?? size * -0.01,
        shadows: shadows,
      );

  static TextStyle mono(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? color,
    double? height,
    double ls = 0,
  }) =>
      TextStyle(
        fontFamily: monoFamily,
        fontFamilyFallback: const ['monospace'],
        fontSize: size,
        fontWeight: w,
        color: color ?? ink,
        height: height,
        letterSpacing: ls,
      );

  static TextStyle brand(double size, {Color? color}) => TextStyle(
        fontFamily: brandFamily,
        fontFamilyFallback: const [sansFamily, 'sans-serif'],
        fontSize: size,
        fontWeight: w800,
        color: color ?? ink,
        letterSpacing: -0.02 * size,
        height: 1.0,
      );

  static const w500 = FontWeight.w500, w600 = FontWeight.w600, w700 = FontWeight.w700, w800 = FontWeight.w800;

  static TextStyle get h1 => text(24, w: w800);
  static TextStyle get h2 => text(22, w: w800);
  static TextStyle get h3 => text(17, w: w700);
  static TextStyle get body => text(14);
  static TextStyle get label => text(11, w: w600, color: inkMuted);
  static TextStyle get caption => text(11.5, color: inkMuted);
  static TextStyle get btn => text(14, w: w700, color: Colors.white);
}
