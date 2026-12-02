import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens matching `tapatan v2.0 design language` (`theme.css`, `fonts.css`, `ui.tsx`).
class T {
  T._();

  // ── Airy Light-Mode Canvas & Ink Hierarchy ─────────────────────────────────
  static const bg = Color(0xFFF2F7F9); // --background
  static const bgDeep = Color(0xFFE4EEF3); // outer shell background
  static const fg = Color(0xFF0B1220); // --foreground
  static const ink = Color(0xFF0B1220);
  static const inkMid = Color(0xFF334155);
  static const inkSub = Color(0xFF475569);
  static const inkMuted = Color(0xFF5B6B7C); // --muted-foreground
  static const inkSubtle = Color(0xFF64748B);
  static const inkFaint = Color(0xFF94A3B8);
  static const card = Color(0xFFFFFFFF);
  static const obsidian = Color(0xFF080D14);
  static const destructive = Color(0xFFDC2626);
  static const black = Color(0xFF000000);

  // ── Ocean-Teal & Sky Palette ────────────────────────────────────────────────
  static const teal = Color(0xFF0D9488);
  static const tealPressed = Color(0xFF0F766E);
  static const tealBright = Color(0xFF14B8A6);
  static const tealMint = Color(0xFF2DD4BF);
  static const tealLight = Color(0xFF5EEAD4);
  static const tealDark = Color(0xFF0F766E);
  static const tealPale = Color(0xFFCCFBF1);

  static const sky = Color(0xFF0EA5E9);
  static const skyDeep = Color(0xFF0284C7);
  static const skyText = Color(0xFF0369A1);
  static const skyLight = Color(0xFF38BDF8);
  static const skyPale = Color(0xFFE0F2FE);
  static const skyBorder = Color(0xFFBAE6FD);

  static const cyan200 = Color(0xFFA5F3FC);
  static const cyan300 = Color(0xFF67E8F9);
  static const cyan400 = Color(0xFF22D3EE);
  static const cyan500 = Color(0xFF06B6D4);
  static const cyan600 = Color(0xFF0891B2);
  static const cyanPale = Color(0xFFCFFAFE);
  static const cyanText = Color(0xFF0E7490);
  static const bluePale = Color(0xFFDBEAFE);
  static const blueText = Color(0xFF1D4ED8);
  static const indigo500 = Color(0xFF6366F1);

  static const emerald = Color(0xFF10B981);
  static const emerald300 = Color(0xFF6EE7B7);
  static const emerald400 = Color(0xFF34D399);
  static const emeraldText = Color(0xFF059669);
  static const emeraldPale = Color(0xFFD1FAE5);

  static const red500 = Color(0xFFDC2626);
  static const red400 = Color(0xFFEF4444);
  static const red300 = Color(0xFFFCA5A5);
  static const redPale = Color(0xFFFEE2E2);
  static const redBorder = Color(0xFFFECACA);

  static const amber500 = Color(0xFFF59E0B);
  static const amber300 = Color(0xFFFCD34D);
  static const amberPale = Color(0xFFFEF3C7);
  static const amberText = Color(0xFFB45309);
  static const amberBorder = Color(0xFFFDE68A);

  static const slate900 = Color(0xFF0F172A);
  static const slate200 = Color(0xFFE2E8F0);
  static const slate300 = Color(0xFFCBD5E1);

  /// Color opacity helpers.
  static Color white([double o = 1]) => Color.fromRGBO(255, 255, 255, o);
  static Color blk([double o = 1]) => Color.fromRGBO(0, 0, 0, o);
  static Color inkOp([double o = 1]) => Color.fromRGBO(11, 18, 32, o);
  static Color op(Color c, double o) => c.withValues(alpha: o);

  // ── Light-Mode Frosted Glass Surfaces & Hairline Oceanic Borders ────────────
  static const surface = Color.fromRGBO(255, 255, 255, .92);
  static const surfaceStrong = Color.fromRGBO(255, 255, 255, .96);
  static const surfaceTint = Color.fromRGBO(20, 184, 166, .11);
  static const surfacePill = Color.fromRGBO(255, 255, 255, .92);
  static const surfaceBorder = Color.fromRGBO(14, 56, 78, .06);
  static const divider = Color.fromRGBO(15, 23, 42, .06);
  static const trackBg = Color(0xFFE5EFF3);
  static const trackMuted = Color(0xFFDCE6EC);

  static final glassTop = white(.95);
  static final glassBottom = white(.88);
  static const glassBorder = Color.fromRGBO(14, 56, 78, .06);
  static const glassStrongFill = Color.fromRGBO(255, 255, 255, .96);
  static const glassStrongBorder = Color.fromRGBO(14, 56, 78, .07);
  static const tintBorder = Color.fromRGBO(14, 165, 233, .14);
  static const glassPillFill = Color.fromRGBO(255, 255, 255, .92);
  static const glassPillBorder = Color.fromRGBO(14, 56, 78, .06);

  static const navFill = Color.fromRGBO(255, 255, 255, .74);
  static const inputFill = Color(0xFFEEF4F6);
  static const inputFillFocus = Color(0xFFE4EFF3);
  static const inputBorder = Colors.transparent;
  static const inputBorderFocus = Color.fromRGBO(20, 184, 166, .32);

  // ── Gradients ───────────────────────────────────────────────────────────────
  static const glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color.fromRGBO(255, 255, 255, .95), Color.fromRGBO(255, 255, 255, .90)],
  );
  static const tintGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color.fromRGBO(20, 184, 166, .11), Color.fromRGBO(14, 165, 233, .10)],
  );
  static const btnLiquidGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, sky],
  );
  static const navLensGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color.fromRGBO(20, 184, 166, .16), Color.fromRGBO(14, 165, 233, .14)],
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

  // ── Crisp Oceanic Elevation Shadows (matching theme.css) ────────────────────
  static const glassShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(12, 46, 66, .06), blurRadius: 18, spreadRadius: -4, offset: Offset(0, 4)),
    BoxShadow(color: Color.fromRGBO(12, 46, 66, .03), blurRadius: 3, offset: Offset(0, 1)),
  ];
  static const strongShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(11, 28, 44, .16), blurRadius: 44, spreadRadius: -12, offset: Offset(0, 18)),
    BoxShadow(color: Color.fromRGBO(11, 28, 44, .05), blurRadius: 8, offset: Offset(0, 2)),
  ];
  static const tintShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(14, 116, 144, .08), blurRadius: 16, spreadRadius: -6, offset: Offset(0, 4)),
  ];
  static const pillShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(14, 56, 78, .06), blurRadius: 8, offset: Offset(0, 2)),
  ];
  static const btnShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(13, 148, 136, .36), blurRadius: 20, spreadRadius: -6, offset: Offset(0, 10)),
  ];
  static const navShadow = <BoxShadow>[
    BoxShadow(color: Color.fromRGBO(11, 36, 54, .14), blurRadius: 28, spreadRadius: -8, offset: Offset(0, 10)),
  ];
  static List<BoxShadow> glow(Color c, [double blur = 12]) => [
        BoxShadow(color: c.withValues(alpha: .22), blurRadius: blur, spreadRadius: -4, offset: const Offset(0, 6)),
      ];

  // ── Typography (Plus Jakarta Sans / JetBrains Mono / Etna) ──────────────────
  static final String? _sansFamily = _resolveFontFamily(GoogleFonts.plusJakartaSans);
  static final String? _monoFamily = _resolveFontFamily(GoogleFonts.jetBrainsMono);

  static String? _resolveFontFamily(TextStyle Function() fn) {
    try {
      return fn().fontFamily;
    } catch (_) {
      return null;
    }
  }

  static TextStyle text(
    double size, {
    FontWeight w = FontWeight.w400,
    Color? color,
    double? height,
    double? ls,
    List<Shadow>? shadows,
  }) =>
      TextStyle(
        fontFamily: _sansFamily,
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
        fontFamily: _monoFamily,
        fontSize: size,
        fontWeight: w,
        color: color ?? ink,
        height: height,
        letterSpacing: ls,
      );

  static TextStyle brand(double size, {Color color = ink}) => TextStyle(
        fontFamily: 'Etna',
        fontFamilyFallback: _sansFamily != null ? [_sansFamily!] : null,
        fontSize: size,
        fontWeight: w800,
        color: color,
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
