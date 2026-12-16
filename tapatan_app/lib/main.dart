import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/auth_screen.dart';
import 'screens/card_tap_popup_screen.dart';
import 'screens/security_info_screen.dart';
import 'screens/main_shell.dart';
import 'ui/motion.dart';
import 'ui/tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

class BantayApp extends StatelessWidget {
  final String? initialRouteOverride;

  const BantayApp({super.key, this.initialRouteOverride});

  @override
  Widget build(BuildContext context) {
    final nativeDefault = PlatformDispatcher.instance.defaultRouteName;
    final effectiveInitialRoute = initialRouteOverride ??
        (nativeDefault == '/nfc-quick-activate'
            ? '/nfc-quick-activate'
            : '/auth');
    return MaterialApp(
      title: 'tap@tan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        fontFamily: T.sansFamily,
        scaffoldBackgroundColor: T.bg,
        canvasColor: T.bg,
        primaryColor: T.teal,
        colorScheme: const ColorScheme.light(
          primary: T.teal,
          secondary: T.sky,
          surface: T.card,
          error: T.red500,
          onPrimary: Colors.white,
          onSurface: T.ink,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: T.sansFamily,
          bodyColor: T.ink,
          displayColor: T.ink,
        ),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        snackBarTheme: SnackBarThemeData(
          backgroundColor: T.ink,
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
      ),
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
