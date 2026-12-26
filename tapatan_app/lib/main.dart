import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers/theme_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/card_tap_popup_screen.dart';
import 'screens/security_info_screen.dart';
import 'screens/main_shell.dart';
import 'ui/motion.dart';
import 'ui/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GestureBinding.instance.resamplingEnabled = true;
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.dumpErrorToConsole(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) debugPrint('Unhandled: $error\n$stack');
    return true;
  };
  await SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
  final isPopupLaunch =
      PlatformDispatcher.instance.defaultRouteName == '/nfc-quick-activate';
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: isPopupLaunch ? Colors.transparent : T.bg,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(
    const ProviderScope(
      child: BantayApp(),
    ),
  );
}

class BantayApp extends ConsumerWidget {
  final String? initialRouteOverride;

  const BantayApp({super.key, this.initialRouteOverride});

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF070D16) : const Color(0xFFF2F7F9);
    final ink = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0B1220);

    return ThemeData(
      brightness: brightness,
      fontFamily: T.sansFamily,
      scaffoldBackgroundColor: bg,
      canvasColor: bg,
      primaryColor: T.teal,
      colorScheme: isDark
          ? const ColorScheme.dark(
              primary: T.teal,
              secondary: T.sky,
              surface: Color(0xFF0F1A28),
              error: T.red500,
              onPrimary: Colors.white,
              onSurface: Color(0xFFF1F5F9),
            )
          : const ColorScheme.light(
              primary: T.teal,
              secondary: T.sky,
              surface: Color(0xFFFFFFFF),
              error: T.red500,
              onPrimary: Colors.white,
              onSurface: Color(0xFF0B1220),
            ),
      textTheme: (isDark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(
            fontFamily: T.sansFamily,
            bodyColor: ink,
            displayColor: ink,
          ),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF162233) : const Color(0xFF0B1220),
        contentTextStyle: T.text(12.5, w: T.w600, color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      useMaterial3: true,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    T.setDarkMode(isDark);

    final nativeDefault = PlatformDispatcher.instance.defaultRouteName;
    final effectiveInitialRoute = initialRouteOverride ??
        (nativeDefault == '/nfc-quick-activate'
            ? '/nfc-quick-activate'
            : '/auth');

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: effectiveInitialRoute == '/nfc-quick-activate'
            ? Colors.transparent
            : T.bg,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
    );

    return MaterialApp(
      title: 'tap@tan',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      initialRoute: effectiveInitialRoute,
      onGenerateInitialRoutes: (String initialRoute) {
        final routeName = initialRoute == '/nfc-quick-activate'
            ? '/nfc-quick-activate'
            : effectiveInitialRoute;
        return <Route<dynamic>>[
          _buildRoute(RouteSettings(name: routeName)),
        ];
      },
      onGenerateRoute: _buildRoute,
    );
  }

  static Route<dynamic> _buildRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/nfc-quick-activate':
        return PageRouteBuilder<void>(
          opaque: false,
          barrierColor: Colors.transparent,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          settings: settings,
          pageBuilder: (_, _, _) => const CardTapPopupScreen(),
        );
      case '/main':
        return CardFlightPageRoute(
          settings: settings,
          builder: (_) => const MainShell(),
        );
      case '/security':
        return SlideRevealPageRoute(
          settings: settings,
          builder: (_) => const SecurityInfoScreen(),
        );
      case '/auth':
      default:
        return CardFlightPageRoute(
          settings: settings,
          builder: (_) => const AuthScreen(),
        );
    }
  }
}
