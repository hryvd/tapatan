import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:secure_nfc_pay/providers/user_provider.dart';
import 'package:secure_nfc_pay/providers/wallet_cards_provider.dart';
import 'package:secure_nfc_pay/screens/analytics_screen.dart';
import 'package:secure_nfc_pay/screens/auth_screen.dart';
import 'package:secure_nfc_pay/screens/camera_capture_overlay.dart';
import 'package:secure_nfc_pay/screens/card_tap_popup_screen.dart';
import 'package:secure_nfc_pay/screens/face_liveness_screen.dart';
import 'package:secure_nfc_pay/screens/home_screen.dart';
import 'package:secure_nfc_pay/screens/nfc_flow_screen.dart';
import 'package:secure_nfc_pay/screens/nfc_unlock_screen.dart';
import 'package:secure_nfc_pay/screens/profile_screen.dart';
import 'package:secure_nfc_pay/screens/security_info_screen.dart';
import 'package:secure_nfc_pay/screens/virtual_cards_screen.dart';
import 'package:secure_nfc_pay/services/account_backend_service.dart';
import 'package:secure_nfc_pay/ui/card_face.dart' as ui_card;
import 'package:secure_nfc_pay/ui/card_nfc_scanner.dart';
import 'package:secure_nfc_pay/ui/motion.dart';
import 'package:secure_nfc_pay/ui/shipbits_icons.dart';
import 'package:secure_nfc_pay/ui/shipbits_ui.dart';
import 'package:secure_nfc_pay/ui/shipbits_wallet.dart';
import 'package:secure_nfc_pay/ui/tapatan_brand.dart';
import 'package:secure_nfc_pay/ui/tapat_card_3d.dart';
import 'package:secure_nfc_pay/ui/tokens.dart';
import 'package:secure_nfc_pay/ui/widgets.dart';
import 'package:secure_nfc_pay/utils/error_messages.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUpAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
      (_) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/sensors/accelerometer'),
      (_) async => null,
    );
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();
  });

  test('UI v2.0 tokens and 3D card materials initialized cleanly', () {
    expect(T.bg.toARGB32(), 0xFFF2F7F9);
    expect(T.teal.toARGB32(), 0xFF0D9488);
    expect(T.glassShadow, isNotEmpty);
    expect(T.strongShadow, isNotEmpty);
    expect(T.tintShadow, isNotEmpty);
    expect(T.btnShadow, isNotEmpty);
    expect(T.navShadow, isNotEmpty);
    expect(T.glow(T.teal), isNotEmpty);
    expect(T.surface.a, lessThan(1.0));
    expect(T.surfaceBorder, isNot(Colors.transparent));
    expect(T.glassBorder, isNot(Colors.transparent));
    expect(T.btnLiquidGradient.colors, containsAll([T.teal, T.sky]));
    expect(ui_card.kMaterials.keys, containsAll(['obsidian', 'cyber', 'emerald', 'indigo']));
  });

  testWidgets('AuthScreen shows v2.0 landing copy, Hardware Sign In, and 6-digit PIN auto-login', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AuthScreen(showSplash: false)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final landingHeadline = find.text('Your card is your password.\nYour wallet is your card.');
    expect(landingHeadline, findsOneWidget);
    expect(
      tester.widget<Text>(landingHeadline).style?.fontFamily,
      'PlusJakartaSans',
    );

    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Tap Card / Sign In'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('HARDWARE SIGN IN'), findsOneWidget);
    expect(find.text('Sign in with card or PIN'), findsOneWidget);
    expect(find.text('Tap to sign in'), findsOneWidget);
    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Auto-logs in on 6th PIN digit'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
    expect(find.byType(PinDots), findsNothing);
    expect(find.byType(TapatCard3D), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('UserNotifier.updateProfileName updates cards and persists to AccountBackendService', () async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    final reg = await AccountBackendService.registerAccount(
      name: 'Juan Dela Cruz',
      email: 'juan.v2@tapat.ph',
      pin: '123456',
      cardId: 'CARD_JUAN_V2',
    );
    expect(reg.success, isTrue);

    final notifier = UserNotifier();
    await notifier.applyAuthenticatedAccount(reg.account!);
    expect(notifier.state.activeCard?.holderName, 'JUAN DELA CRUZ');

    notifier.updateProfileName('Maria Clara');
    expect(notifier.state.name, 'Maria Clara');
    expect(notifier.state.activeCard?.holderName, 'MARIA CLARA');

    // Guard: "Richard" placeholder must be ignored
    notifier.updateProfileName('Richard');
    expect(notifier.state.name, 'Maria Clara');
  });

  testWidgets('AuthScreen opens directly to remembered quick-unlock + 6-digit PIN and links to Switch page', (tester) async {
    await tester.runAsync(() async {
      final reg = await AccountBackendService.registerAccount(
        name: 'Elena Reyes',
        email: 'elena.quick@tapat.ph',
        pin: '654321',
        cardId: 'CARD_ELENA_Q',
      );
      expect(reg.success, isTrue);
      await AccountBackendService.signOut();
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          routes: {
            '/auth': (_) => const AuthScreen(showSplash: false),
            '/main': (_) => const Scaffold(body: Text('MAIN_SHELL')),
          },
          home: const AuthScreen(showSplash: false),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Dedicated returning-user quick-unlock view (PIN progress lives inside the card only)
    expect(find.text('Welcome back, Elena'), findsOneWidget);
    expect(find.text('elena.quick@tapat.ph'), findsOneWidget);
    expect(find.text('Switch'), findsOneWidget);
    expect(find.text('Use another account'), findsOneWidget);
    expect(find.byType(PinDots), findsNothing);
    expect(find.byType(TapatCard3D), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'PIN progress: 0 of 6 digits')),
      findsOneWidget,
    );
    expect(find.byType(Numpad), findsOneWidget);
    expect(find.text('Email address'), findsNothing);
    expect(find.text('Confirm'), findsNothing);
    expect(tester.takeException(), isNull);

    // Entering two PIN digits lights pads inside the card with zero PinDots strip
    await tester.tap(find.descendant(of: find.byType(Numpad), matching: find.text('1')));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(Numpad), matching: find.text('2')));
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'PIN progress: 2 of 6 digits')),
      findsOneWidget,
    );

    // Switch leads to Hardware Sign In & saved accounts list
    await tester.tap(find.text('Switch'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('HARDWARE SIGN IN'), findsOneWidget);
    expect(find.text('Previous accounts'), findsOneWidget);
    expect(find.text('Elena Reyes'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pump();
    expect(find.text('6-digit PIN'), findsOneWidget);
    expect(find.text('Forge your card'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AuthScreen direct unlock activates automatically on 6th PIN digit', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          routes: {
            '/auth': (_) => const AuthScreen(showSplash: false),
            '/main': (_) => const Scaffold(body: Text('MAIN_SHELL')),
          },
          home: const AuthScreen(showSplash: false),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Welcome back, Elena'), findsOneWidget);
    for (final ch in ['6', '5', '4', '3', '2', '1']) {
      await tester.tap(
        find.descendant(of: find.byType(Numpad), matching: find.text(ch)),
      );
      await tester.pump();
    }
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('MAIN_SHELL'), findsOneWidget);
  });

  testWidgets('Glass stretches to full Expanded/ListView slot width and uniform row height', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: T.bg,
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              const Glass(
                key: ValueKey('hero-glass'),
                kind: GlassKind.tint,
                padding: EdgeInsets.all(22),
                child: Column(
                  children: [
                    Text('Tap JCOP4 Card to Sign In'),
                    Text('Short'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: const [
                    Expanded(
                      child: Glass(
                        key: ValueKey('mini-1'),
                        padding: EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [Text('A')],
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Glass(
                        key: ValueKey('mini-2'),
                        padding: EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [Text('Longer\nTwo Lines')],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Row(
                children: [
                  Glass(
                    key: ValueKey('pill-loose'),
                    kind: GlassKind.pill,
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text('Account Rules'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Translucent BackdropFilter blur without stroke/border, stretching to outer width
    expect(
      find.descendant(of: find.byType(Glass), matching: find.byType(BackdropFilter)),
      findsWidgets,
    );
    final glassContainers = tester.widgetList<Container>(
      find.descendant(of: find.byType(Glass), matching: find.byType(Container)),
    );
    for (final c in glassContainers) {
      final deco = c.decoration as BoxDecoration?;
      if (deco != null) {
        expect(deco.border, isNotNull);
        if (deco.color != null) {
          expect(deco.color!.a, lessThan(1.0));
        } else {
          expect(deco.gradient, isNotNull);
        }
      }
    }

    final heroOuterSize = tester.getSize(find.byKey(const ValueKey('hero-glass')));
    final heroInnerSize = tester.getSize(
      find.descendant(
        of: find.byKey(const ValueKey('hero-glass')),
        matching: find.byType(Container),
      ).first,
    );
    expect(heroOuterSize.width, 350.0);
    expect(heroInnerSize.width, 350.0);

    final m1Outer = tester.getSize(find.byKey(const ValueKey('mini-1')));
    final m2Outer = tester.getSize(find.byKey(const ValueKey('mini-2')));
    final m1Inner = tester.getSize(
      find.descendant(
        of: find.byKey(const ValueKey('mini-1')),
        matching: find.byType(Container),
      ).first,
    );
    expect(m1Outer.width, closeTo(171.0, 0.5));
    expect(m1Inner.width, closeTo(m1Outer.width, 0.1));
    expect(m1Outer.height, m2Outer.height);
    expect(m1Inner.height, m2Outer.height);

    // Loose pill must stay compact rather than expanding to full row width
    final pillSize = tester.getSize(find.byKey(const ValueKey('pill-loose')));
    expect(pillSize.width, lessThan(250.0));
  });

  testWidgets('Btn renders v2.0 liquid gradient, glass pill, and danger styles', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: T.bg,
          body: Column(
            children: [
              Btn.text('Primary Action', onTap: () {}),
              Btn.text('Glass Variant', variant: BtnVariant.glass, onTap: () {}),
              Btn.text('Danger Variant', variant: BtnVariant.danger, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final containers = tester
        .widgetList<Container>(
          find.descendant(of: find.byType(Btn), matching: find.byType(Container)),
        )
        .toList();
    expect(containers.length, 3);

    final primaryDeco = containers[0].decoration as BoxDecoration;
    expect(primaryDeco.gradient, T.btnLiquidGradient);
    expect(primaryDeco.boxShadow, T.btnShadow);
    expect(primaryDeco.color, isNull);

    final glassDeco = containers[1].decoration as BoxDecoration;
    expect(glassDeco.color, T.skyPale);
    expect(glassDeco.border, isNotNull);
    expect(glassDeco.gradient, isNull);

    final dangerDeco = containers[2].decoration as BoxDecoration;
    expect(dangerDeco.color, T.redPale);
    expect(dangerDeco.border, isNotNull);
    expect(dangerDeco.gradient, isNull);
  });

  testWidgets('SecurityInfoScreen renders Overview, NFC Key, and ML Model tabs without overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SecurityInfoScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Security Center'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('NFC Key'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('JCOP4 J3R150 / Feitian A40CR'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('ML Model'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Model Architecture'), findsOneWidget);
    expect(find.text('Output'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('CameraCaptureOverlay and FaceLivenessScreen initialize safely without crash', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CameraCaptureOverlay(
          title: 'Scan Valid ID',
          subtitle: 'Position your government ID within the frame',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Scan Valid ID'), findsOneWidget);
    final scanRect = CameraCaptureOverlay.computeScanRect(
      const Size(390, 844),
      EdgeInsets.zero,
    );
    final overlayRect = tester.getRect(
      find.byKey(const ValueKey('id-scan-bottom-overlay')),
    );
    expect(overlayRect.top, greaterThanOrEqualTo(scanRect.bottom));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MaterialApp(
        home: FaceLivenessScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Face Liveness Check'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HomeScreen shows v2.0 activation states and Analytics shows Insights empty state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Tap to Activate Card'), findsOneWidget);
    expect(find.text('Arm card for NFC payment'), findsNothing);
    expect(find.text('Enrolled'), findsNothing);
    expect(find.text('KYC Verified'), findsNothing);
    expect(find.text('TPT'), findsNothing);
    expect(tester.takeException(), isNull);

    // Armed HomeScreen renders Tap to Pay + Hold · Tuck hold button
    final homeContainer =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    homeContainer.read(userProvider.notifier).armCard();
    await tester.pump();
    expect(find.text('Tap to Pay'), findsOneWidget);
    expect(find.text('Hold · Tuck'), findsOneWidget);
    expect(find.byType(HoldButton), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: AnalyticsScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('No activity yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Card3D delivers back-face Tap to reveal taps and horizontal stack swipes', (tester) async {
    var revealed = false;
    var swipedDir = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: T.bg,
          body: Center(
            child: ui_card.Card3D(
              gyro: false,
              flipped: true,
              onSwipeHorizontal: (dir) => swipedDir = dir,
              front: (_, _) => const SizedBox(key: ValueKey('front-face')),
              back: Center(
                child: GestureDetector(
                  onTap: () => revealed = true,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Tap to reveal'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Tap to reveal'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(revealed, isTrue);

    await tester.fling(find.byType(ui_card.Card3D), const Offset(-220, 0), 800);
    await tester.pump(const Duration(milliseconds: 300));
    expect(swipedDir, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('NfcFlowScreen supports Card OR 6-digit PIN with no Confirm button', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: NfcFlowScreen(cardId: 'CARD_TEST_01'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Tap Card to Pay'), findsOneWidget);
    expect(find.text('Pay with PIN'), findsOneWidget);

    await tester.tap(find.text('₱150'));
    await tester.pump();
    await tester.tap(find.text('Pay with PIN'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Enter 6-digit PIN'), findsOneWidget);
    expect(find.text('Confirm'), findsNothing);
    expect(find.byType(PinDots), findsNothing);
    expect(find.byType(TapatCard3D), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'PIN progress: 0 of 6 digits')),
      findsOneWidget,
    );
    expect(find.text('Arm via Provisioned JCOP4 Card'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bundled clean sans typography, live vault SplashIntro, Sign Up forge steps, and card Hero tag work smoothly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    expect(T.text(16).fontFamily, 'PlusJakartaSans');
    expect(T.mono(12).fontFamily, 'JetBrainsMono');
    expect(T.brand(24).fontFamily, 'Etna');

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1. Live vault-split SplashIntro sits above the live AuthScreen and completes cleanly
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AuthScreen(showSplash: true)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SplashIntro), findsOneWidget);
    expect(find.byType(AppBackground), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2650));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(SplashIntro), findsNothing);

    // 2. Remembered user opens directly to Quick Unlock with clean PlusJakartaSans & Hero card
    expect(find.text('Welcome back, Elena'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Welcome back, Elena')).style?.fontFamily,
      'PlusJakartaSans',
    );
    expect(
      tester.widgetList<Hero>(find.byType(Hero)).any((h) => h.tag == kHeroCardTag),
      isTrue,
    );
    expect(tester.takeException(), isNull);

    // 3. Navigate to 4-step Card Forge Sign Up & advance smoothly Step 1 -> 2 -> 3
    await tester.tap(find.text('Create account'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('STEP 1 OF 4 · CARD IDENTITY'), findsOneWidget);
    expect(find.text('Engrave your identity.'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Engrave your identity.')).style?.fontFamily,
      'PlusJakartaSans',
    );
    expect(find.byType(TapatCard3D), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Rosa Santos');
    await tester.enterText(fields.at(2), 'rosa.santos@tapat.ph');
    await tester.pump();
    await tester.drag(find.byType(ListView).first, const Offset(0, -280));
    await tester.pump();
    await tester.tap(find.text('Next: Inspect Silicon X-Ray'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('STEP 2 OF 4 · SILICON X-RAY'), findsOneWidget);
    expect(find.text('Provisioning Blueprint'), findsOneWidget);
    await tester.tap(find.text('Next: Program 6-Digit PIN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('STEP 3 OF 4 · 6-PIN GOLD CONTACTS'), findsOneWidget);
    expect(find.text('Solder 6-Digit PIN'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 4. HomeScreen wallet pocket exposes shared kHeroCardTag Hero for card flight transitions
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final homeHero = tester.widget<Hero>(find.byType(Hero).first);
    expect(homeHero.tag, kHeroCardTag);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Commercial QA: zero 350/demo presets, clean Profile->Settings, all cards out at 360x780 & 390x844, card scanner & frosted alerts', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    // 1. humanizeError strips hex/exception codes cleanly
    expect(
      humanizeError('SW 0x6982 · SECURITY_STATUS_NOT_SATISFIED'),
      'This card does not match your account. Try your linked tap@tan card.',
    );
    expect(
      humanizeError('NFC error: PlatformException(tag_lost, Tag was lost, null)'),
      'Card moved too soon. Hold it steady against the back of your phone.',
    );
    expect(
      humanizeError('NFC is disabled on this device.'),
      'NFC is turned off. Enable NFC in phone settings to continue.',
    );

    // Test on compact 360x780 viewport first
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 2. Receive Open Amount sheet has ZERO 350 preset / @andres / demo packet; QR has no Simulate scan
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Receive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('350'), findsNothing);
    expect(find.textContaining('@andres'), findsNothing);
    await tester.tap(find.text('Open Amount'));
    await tester.pump();
    expect(find.textContaining('350'), findsNothing);
    expect(find.textContaining('@andres'), findsNothing);
    expect(find.text('Demo incoming packet'), findsNothing);
    expect(find.text('Dinner split'), findsNothing);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Scan QR'));
    await tester.pumpAndSettle();
    expect(find.text('Simulate scan'), findsNothing);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cash In').first);
    await tester.pumpAndSettle();
    expect(find.text('Enter amount to Cash In'), findsOneWidget);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.textContaining('@andres · ₱'), findsNothing);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Compact 360x780 overflow check on AnalyticsScreen & AuthScreen
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: AnalyticsScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('No activity yet'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: AuthScreen(showSplash: false)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);

    // 3. Profile hides secondary/dev items and exposes clean Settings hub
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: ProfileScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Thesis security metrics'), findsNothing);
    expect(find.text('Account settings'), findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Single-Tap Auto-Lock'), findsOneWidget);
    expect(find.text('Security & Protection'), findsOneWidget);
    expect(find.text('Change 6-digit PIN'), findsOneWidget);
    expect(find.text('Re-sync Smart Card'), findsOneWidget);
    expect(find.text('Report Lost Card'), findsOneWidget);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 4. VirtualCardsScreen renders all cards out cleanly on both 360x780 & 390x844
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: VirtualCardsScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));
    final cardsContainer =
        ProviderScope.containerOf(tester.element(find.byType(VirtualCardsScreen)));
    cardsContainer.read(userProvider.notifier).addVirtualCard(
          CardData(
            id: 'card-tapat-primary',
            provider: 'Tapat Smart Card',
            cardNumber: '4532 •••• •••• 8821',
            holderName: 'TAPAT MEMBER',
            expiry: '12/29',
            cvv: '882',
            type: 'visa',
            colors: const [Color(0xFF0369A1), Color(0xFF0891B2)],
          ),
        );
    cardsContainer.read(userProvider.notifier).addVirtualCard(
          CardData(
            id: 'card-extra-1',
            provider: 'BPI Savings',
            cardNumber: '5412 •••• •••• 9912',
            holderName: 'TAPAT MEMBER',
            expiry: '10/29',
            cvv: '321',
            type: 'bank',
            colors: const [Color(0xFF1E3A8A), Color(0xFF0284C7)],
          ),
        );
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('CARDS OUT OF WALLET'), findsOneWidget);
    expect(find.text('BPI Savings'), findsWidgets);
    await tester.tap(find.text('Spread'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('All Cards Out (2)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 5. CardNfcScanStage renders all 5 states cleanly without overflow
    tester.view.physicalSize = const Size(390, 844);
    for (final st in CardScanState.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CardNfcScanStage(
                state: st,
                handle: '@qauser',
                retrySecondsLeft: 3,
                statusLabel: 'Status for ${st.name}',
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(TapatCard3D), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    // 6. NfcUnlockScreen has zero bypass buttons
    await tester.pumpWidget(
      MaterialApp(
        home: NfcUnlockScreen(
          userName: 'Elena Reyes',
          cardId: 'CARD_ELENA',
          onUnlocked: () {},
          onBack: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(PinDots), findsNothing);
    expect(find.text('Arm via Provisioned JCOP4 Card'), findsNothing);
    await tester.tap(find.text('Tap card instead'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CardNfcScanStage), findsOneWidget);
    expect(find.text('Arm via Provisioned JCOP4 Card'), findsNothing);
    expect(tester.takeException(), isNull);

    // 7. Frosted error notification renders without harsh solid red box
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () =>
                    showToast(ctx, 'SW 0x6982 · SECURITY_STATUS_NOT_SATISFIED', isError: true),
                child: const Text('Trigger Toast'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Trigger Toast'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text('This card does not match your account. Try your linked tap@tan card.'),
      findsOneWidget,
    );
    final toastContainers = tester.widgetList<Container>(find.byType(Container));
    for (final c in toastContainers) {
      final deco = c.decoration as BoxDecoration?;
      if (deco?.color != null) {
        expect(deco!.color, isNot(T.red500));
      }
    }
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Icon-only AppBottomNav renders 5 ShipbitsMonoIcon tabs with zero visible text labels', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var currentIdx = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (ctx, setState) => Scaffold(
            backgroundColor: T.bg,
            body: Stack(
              children: [
                const Center(child: Text('BODY')),
                AppBottomNav.positioned(
                  index: currentIdx,
                  onTap: (next) => setState(() => currentIdx = next),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.descendant(of: find.byType(AppBottomNav), matching: find.byType(ShipbitsMonoIcon)),
      findsNWidgets(5),
    );
    expect(
      find.descendant(of: find.byType(AppBottomNav), matching: find.byType(Text)),
      findsNothing,
    );
    for (final label in ['Home', 'Cards', 'Sar-E', 'Analytics', 'Profile']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }

    await tester.tap(find.bySemanticsLabel('Cards'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(currentIdx, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Circular-arc ShipbitsWallet syncs Home and Cards cleanly without open/close buttons at 360x780 & 390x844', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    for (final vp in [const Size(360, 780), const Size(390, 844)]) {
      tester.view.physicalSize = vp;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: VirtualCardsScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final container =
          ProviderScope.containerOf(tester.element(find.byType(VirtualCardsScreen)));
      container.read(userProvider.notifier).addVirtualCard(
            CardData(
              id: 'card-tapat-primary',
              provider: 'Tapat Smart Card',
              cardNumber: '4532 •••• •••• 8821',
              holderName: 'TAPAT MEMBER',
              expiry: '12/29',
              cvv: '882',
              type: 'visa',
              colors: const [Color(0xFF0369A1), Color(0xFF0891B2)],
            ),
          );
      container.read(userProvider.notifier).addVirtualCard(
            CardData(
              id: 'card-extra-wallet',
              provider: 'UnionBank Go',
              cardNumber: '5412 •••• •••• 7744',
              holderName: 'TAPAT MEMBER',
              expiry: '10/29',
              cvv: '321',
              type: 'bank',
              colors: const [Color(0xFF1E3A8A), Color(0xFF0284C7)],
            ),
          );
      container.read(userProvider.notifier).addVirtualCard(
            CardData(
              id: 'card-maya-virtual',
              provider: 'Maya Virtual',
              cardNumber: '4111 •••• •••• 1122',
              holderName: 'TAPAT MEMBER',
              expiry: '08/30',
              cvv: '554',
              type: 'visa',
              colors: const [Color(0xFF0F766E), Color(0xFF14B8A6)],
            ),
          );
      container.read(userProvider.notifier).setActiveCard('card-tapat-primary');
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(ShipbitsWallet), findsOneWidget);
      expect(find.text('open'), findsNothing);
      expect(find.text('close'), findsNothing);
      expect(find.bySemanticsLabel('Open wallet'), findsNothing);
      expect(find.bySemanticsLabel('Close wallet'), findsNothing);

      // Select sibling card along the circular arc
      await tester.tap(find.bySemanticsLabel(RegExp(r'Select UnionBank Go')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(container.read(userProvider).activeCardId, 'card-extra-wallet');
      expect(
        find.bySemanticsLabel(RegExp(r'Active card UnionBank Go')),
        findsOneWidget,
      );

      // Leather choice shares via walletLeatherProvider
      await tester.tap(find.bySemanticsLabel('brown wallet leather'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(container.read(walletLeatherProvider), WalletLeatherFinish.brown);
      expect(tester.takeException(), isNull);

      // Switch to HomeScreen sharing the same container and verify exact wallet parity
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: HomeScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ShipbitsWallet), findsOneWidget);
      expect(find.text('open'), findsNothing);
      expect(find.text('close'), findsNothing);
      expect(
        tester.widgetList<Hero>(find.byType(Hero)).where((h) => h.tag == kHeroCardTag).length,
        1,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'Active card UnionBank Go')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Android home NFC tap popup activates the active card from Cards page & Home header icons are compact', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AccountBackendService.initialize();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(userProvider.notifier).addVirtualCard(
          CardData(
            id: 'card-tapat-primary',
            provider: 'Tapat Smart Card',
            cardNumber: '4532 •••• •••• 8821',
            holderName: 'ELENA REYES',
            expiry: '12/29',
            cvv: '882',
            type: 'visa',
            colors: const [Color(0xFF0369A1), Color(0xFF0891B2)],
          ),
        );
    container.read(userProvider.notifier).addVirtualCard(
          CardData(
            id: 'card-bpi',
            provider: 'BPI Savings',
            cardNumber: '5412 •••• •••• 9912',
            holderName: 'ELENA REYES',
            expiry: '10/29',
            cvv: '321',
            type: 'bank',
            colors: const [Color(0xFF1E3A8A), Color(0xFF0284C7)],
          ),
        );
    container.read(userProvider.notifier).setActiveCard('card-bpi');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: CardTapPopupScreen(
            initialTapPayload: {
              'hasTag': true,
              'uid': '04:7A:93:E2:10:88:01',
              'isTapatanCard': true,
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    // Card tap payload immediately activates the active card without extra tap
    expect(container.read(userProvider).cardArmed, isTrue);
    expect(container.read(userProvider).activeCardId, 'card-bpi');
    expect(find.text('BPI Savings Active'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt(UserNotifier.kPrefsArmedUntil) ?? 0, greaterThan(0));
    expect(prefs.getString(UserNotifier.kPrefsArmedCardId), 'card-bpi');

    // User can quietly deactivate and re-arm manually from the popup if needed
    await tester.tap(find.text('Deactivate'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(container.read(userProvider).cardArmed, isFalse);
    expect(find.text('Activate BPI Savings?'), findsOneWidget);

    await tester.tap(find.text('Activate Card'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(container.read(userProvider).cardArmed, isTrue);
    expect(find.text('BPI Savings Active'), findsOneWidget);

    // HomeScreen uses smaller calm bell & lock buttons (<= 32px)
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Scaffold(body: HomeScreen())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    final headerIconBtns = tester.widgetList<GlassIconBtn>(find.byType(GlassIconBtn));
    expect(headerIconBtns.length, greaterThanOrEqualTo(2));
    for (final b in headerIconBtns) {
      expect(b.size, lessThanOrEqualTo(32));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('ShipbitsGooTabs, RollingNumber, StorageMeter, and SmoothAccordion work cleanly', (tester) async {
    var tab = 0;
    var amt = '₱1,250.00';
    var open = true;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, setState) => Scaffold(
            backgroundColor: T.bg,
            body: Column(
              children: [
                ShipbitsGooTabs(
                  labels: const ['Overview', 'Activity', 'Saved'],
                  selectedIndex: tab,
                  onChanged: (i) => setState(() => tab = i),
                ),
                ShipbitsRollingNumber(text: amt, style: T.text(24, w: T.w800)),
                ShipbitsStorageMeter(
                  caption: 'Total allocated spend',
                  capacity: 1000,
                  segments: const [
                    MeterSegment(label: 'NFC Taps', value: 600, color: T.teal, detail: '60% of spend'),
                    MeterSegment(label: 'Sar-E', value: 400, color: T.skyDeep, detail: '40% of spend'),
                  ],
                ),
                ElevatedButton(
                  onPressed: () => setState(() {
                    amt = '₱2,480.50';
                    open = !open;
                  }),
                  child: const Text('Update UI'),
                ),
                ShipbitsSmoothAccordion(
                  expanded: open,
                  child: const SizedBox(height: 48, child: Text('Accordion Body')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.bySemanticsLabel('₱1,250.00'), findsOneWidget);
    expect(find.text('Accordion Body'), findsOneWidget);

    await tester.tap(find.text('Activity'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tab, 1);

    await tester.tap(find.text('NFC Taps').first);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.text('60% of spend'), findsOneWidget);

    // Reverse accordion rapidly
    await tester.tap(find.text('Update UI'));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('Update UI'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.bySemanticsLabel('₱2,480.50'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TapatCard3D uses pure blue online, pure gold hardware, and locks pins inside scan', (tester) async {
    List<Color> chipColors(WidgetTester t) {
      final out = <Color>[];
      final boxes = t.widgetList<DecoratedBox>(find.byType(DecoratedBox));
      for (final b in boxes) {
        final d = b.decoration;
        if (d is BoxDecoration && d.gradient is LinearGradient) {
          out.addAll((d.gradient! as LinearGradient).colors);
        }
      }
      return out;
    }

    // 1. Online at rest -> pure blue, zero gold
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TapatCard3D(
            hardwareInteraction: false,
            litPads: 6,
            interactive: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp(r'blue pads forged, 6 active')), findsOneWidget);
    final restColors = chipColors(tester);
    expect(restColors, contains(const Color(0xFF38BDF8)));
    expect(restColors, isNot(contains(const Color(0xFFF5D061))));
    expect(restColors, isNot(contains(const Color(0xFFD4A63A))));

    // 2. Online progressive PIN (3/6) -> still pure blue / deep blue, NEVER half gold half blue
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TapatCard3D(
            hardwareInteraction: false,
            litPads: 3,
            interactive: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'PIN progress: 3 of 6 digits · Hardware chip: 6 blue pads forged, 3 active')),
      findsOneWidget,
    );
    final pinColors = chipColors(tester);
    expect(pinColors, contains(const Color(0xFF38BDF8)));
    expect(pinColors, contains(const Color(0xFF0F2138)));
    expect(pinColors, isNot(contains(const Color(0xFFF5D061))));
    expect(pinColors, isNot(contains(const Color(0xFFD4A63A))));

    // 3. Hardware / NFC scan -> pure gold, NEVER blue
    for (final st in CardScanState.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CardNfcScanStage(
                state: st,
                handle: '@hw',
                maxCardWidth: 260,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));
      final hwColors = chipColors(tester);
      if (st != CardScanState.retry) {
        expect(hwColors, contains(const Color(0xFFF5D061)));
        expect(hwColors, isNot(contains(const Color(0xFF38BDF8))));
      }
      expect(find.bySemanticsLabel(RegExp(r'gold pads forged')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
