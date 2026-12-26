import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:secure_nfc_pay/main.dart';
import 'package:secure_nfc_pay/providers/theme_provider.dart';
import 'package:secure_nfc_pay/providers/user_provider.dart';
import 'package:secure_nfc_pay/providers/wallet_cards_provider.dart';
import 'package:secure_nfc_pay/screens/analytics_screen.dart';
import 'package:secure_nfc_pay/screens/auth_screen.dart';
import 'package:secure_nfc_pay/screens/card_tap_popup_screen.dart';
import 'package:secure_nfc_pay/screens/home_screen.dart';
import 'package:secure_nfc_pay/screens/nfc_flow_screen.dart';
import 'package:secure_nfc_pay/screens/profile_screen.dart';
import 'package:secure_nfc_pay/screens/virtual_cards_screen.dart';
import 'package:secure_nfc_pay/services/account_backend_service.dart';
import 'package:secure_nfc_pay/services/generational_features.dart';
import 'package:secure_nfc_pay/ui/shipbits_wallet.dart';
import 'package:secure_nfc_pay/ui/tokens.dart';
import 'package:secure_nfc_pay/ui/widgets.dart';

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

  group('Generational Leap Core Engines', () {
    test('ExpressTransitConfig enforces cap, daily usage, and reset', () {
      const disabled = ExpressTransitConfig();
      expect(disabled.remaining, 0.0);
      expect(disabled.canAutoTap(25.0), isFalse);

      const enabled = ExpressTransitConfig(
        enabled: true,
        capAmount: 150.0,
        spentToday: 35.0,
      );
      expect(enabled.remaining, 115.0);
      expect(enabled.canAutoTap(115.0), isTrue);
      expect(enabled.canAutoTap(116.0), isFalse);
      expect(enabled.canAutoTap(0.0), isFalse);
    });

    test('ProgrammableCardGuard checks freeze, limit, categories, and schedule windows', () {
      final weekdayMorning = DateTime(2026, 4, 15, 10, 30); // Wed 10:30 AM
      final weekdayNight = DateTime(2026, 4, 15, 22, 0); // Wed 10:00 PM
      final saturdayAfternoon = DateTime(2026, 4, 18, 14, 0); // Sat 2:00 PM

      expect(
        ProgrammableCardGuard.isWithinScheduleWindow(
            'Mon–Fri · 8AM–6PM', weekdayMorning),
        isTrue,
      );
      expect(
        ProgrammableCardGuard.isWithinScheduleWindow(
            'Mon–Fri · 8AM–6PM', weekdayNight),
        isFalse,
      );
      expect(
        ProgrammableCardGuard.isWithinScheduleWindow(
            'Weekends Only', saturdayAfternoon),
        isTrue,
      );
      expect(
        ProgrammableCardGuard.isWithinScheduleWindow(
            'Weekends Only', weekdayMorning),
        isFalse,
      );

      final user = UserState(
        name: 'Fleet Driver',
        virtualCards: [
          CardData(
            id: 'card-fleet',
            provider: 'Delivery Van Card',
            cardNumber: '4000 •••• •••• 2201',
            holderName: 'FLEET DRIVER',
            expiry: '12/29',
            cvv: '111',
            type: 'visa',
            colors: const [Color(0xFF0D9488), Color(0xFF0EA5E9)],
          ),
        ],
      );
      final resolved = resolveWalletCards(user, const {
        'card-fleet': WalletCardMeta(
          role: 'fleet',
          limit: 1500,
          allowedCategories: ['Fuel & Fleet', 'Commute & Transit'],
          scheduleWindow: 'Mon–Fri · 8AM–6PM',
        ),
      }).first;

      expect(resolved.tag, 'Fleet · Controlled');
      expect(
        ProgrammableCardGuard.evaluateSpend(
          card: resolved,
          amount: 1200,
          category: 'Fuel & Fleet',
          now: weekdayMorning,
        ).allowed,
        isTrue,
      );
      expect(
        ProgrammableCardGuard.evaluateSpend(
          card: resolved,
          amount: 1200,
          category: 'Food & Sar-E',
          now: weekdayMorning,
        ).allowed,
        isFalse,
      );
      expect(
        ProgrammableCardGuard.evaluateSpend(
          card: resolved,
          amount: 2000,
          category: 'Fuel & Fleet',
          now: weekdayMorning,
        ).allowed,
        isFalse,
      );
      expect(
        ProgrammableCardGuard.evaluateSpend(
          card: resolved,
          amount: 500,
          category: 'Fuel & Fleet',
          now: saturdayAfternoon,
        ).allowed,
        isFalse,
      );
      expect(
        ProgrammableCardGuard.evaluateSpend(
          card: resolved,
          amount: 500,
          category: 'Fuel & Fleet',
          now: weekdayMorning,
          frozen: true,
        ).allowed,
        isFalse,
      );
    });

    test('SmartRoutingEngine routes by category and falls back automatically', () {
      final user = UserState(
        name: 'Elena Reyes',
        virtualCards: [
          CardData(
            id: 'card-primary',
            provider: 'Tapat Smart Card',
            cardNumber: '4532 •••• •••• 8821',
            holderName: 'ELENA REYES',
            expiry: '12/29',
            cvv: '882',
            type: 'visa',
            colors: const [Color(0xFF0369A1), Color(0xFF0891B2)],
          ),
          CardData(
            id: 'card-biz',
            provider: 'Biz Supplies',
            cardNumber: '5412 •••• •••• 9912',
            holderName: 'ELENA REYES',
            expiry: '12/29',
            cvv: '442',
            type: 'mastercard',
            colors: const [Color(0xFF0F766E), Color(0xFF14B8A6)],
          ),
        ],
      );
      final cards = resolveWalletCards(user, const {
        'card-biz': WalletCardMeta(
          role: 'business',
          limit: 5000,
          allowedCategories: ['Business Supplies'],
          scheduleWindow: 'Always',
        ),
      });

      final direct = SmartRoutingEngine.resolve(
        category: 'Business Supplies',
        amount: 950,
        rules: const [
          SmartRoutingRule(
            category: 'Business Supplies',
            preferredCardId: 'card-biz',
            fallbackEnabled: true,
          ),
        ],
        cards: cards,
        workspaceMode: WorkspaceMode.business,
      );
      expect(direct.resolvedCardId, 'card-biz');
      expect(direct.usedFallback, isFalse);

      final fallback = SmartRoutingEngine.resolve(
        category: 'Business Supplies',
        amount: 950,
        rules: const [
          SmartRoutingRule(
            category: 'Business Supplies',
            preferredCardId: 'card-biz',
            fallbackEnabled: true,
          ),
        ],
        cards: cards,
        workspaceMode: WorkspaceMode.business,
        frozenCardIds: {'card-biz'},
      );
      expect(fallback.resolvedCardId, 'card-primary');
      expect(fallback.usedFallback, isTrue);
    });

    test('TapToSplitCalculator splits bills accurately with and without host share', () {
      expect(TapToSplitCalculator.perPersonShare(1200, 4), 300.0);
      expect(TapToSplitCalculator.perPersonShare(1000, 3), 333.33);
      expect(
        TapToSplitCalculator.expectedCollectibleCount(4, includeHost: true),
        3,
      );
      expect(
        TapToSplitCalculator.expectedCollectibleTotal(
          1200,
          4,
          includeHost: true,
        ),
        900.0,
      );
      expect(
        TapToSplitCalculator.expectedCollectibleTotal(
          1200,
          4,
          includeHost: false,
        ),
        1200.0,
      );
    });

    test('DigitalReceiptBuilder calculates 12% VAT e-OR and escapes RFC-4180 BIR CSV', () {
      final saleTx = TransactionData(
        id: 'tx-1770000000000',
        name: 'Aling Nena "Main", Sar-E',
        amount: -1120.0,
        icon: Icons.nfc,
        color: Colors.teal,
        time: 'Today 2:15 PM',
        type: 'nfc',
        workspace: 'business',
        category: 'Food & Sar-E',
        cardUsed: 'Tapat Smart Card',
      );
      final cashInTx = TransactionData(
        id: 'tx-1770000001000',
        name: 'Cash In · Partner Outlet',
        amount: 2000.0,
        icon: Icons.call_received,
        color: Colors.teal,
        time: 'Yesterday',
        type: 'receive',
      );

      final saleReceipt = DigitalReceiptBuilder.fromTransaction(
        saleTx,
        holderName: 'Elena Reyes',
        workspace: 'business',
        category: 'Food & Sar-E',
        defaultCardName: 'Tapat Smart Card',
        business: const BusinessProfile(
          businessName: 'Reyes Retail Co.',
          tin: '123-456-789-000',
        ),
      );
      expect(saleReceipt.receiptNo, startsWith('OR-'));
      expect(saleReceipt.isVatable, isTrue);
      expect(saleReceipt.vatableSales, 1000.0);
      expect(saleReceipt.vatAmount, 120.0);
      expect(saleReceipt.formattedText(), contains('BIR TIN: 123-456-789-000'));

      final cashInReceipt = DigitalReceiptBuilder.fromTransaction(
        cashInTx,
        holderName: 'Elena Reyes',
        workspace: 'personal',
        category: 'Cash In & Receipts',
        defaultCardName: 'Tapat Smart Card',
      );
      expect(cashInReceipt.isVatable, isFalse);
      expect(cashInReceipt.vatAmount, 0.0);

      final csv = DigitalReceiptBuilder.exportBirCsv(
        [saleTx, cashInTx],
        workspaceOf: (t) => t.workspace,
        categoryOf: (t) => t.category.isEmpty ? 'Cash In' : t.category,
        defaultCardName: 'Tapat Smart Card',
      );
      final lines = csv.trim().split('\n');
      expect(lines.length, 3);
      expect(
        lines[0],
        'ReceiptNo,Date,Workspace,Category,Merchant,Type,GrossPHP,VatableSalesPHP,VAT12PHP,CardUsed',
      );
      expect(lines[1], contains('"Aling Nena ""Main"", Sar-E"'));
      expect(lines[1], contains('-1120.00,1000.00,120.00'));
    });

    test('GenerationalPrefsNotifier persists workspace, express cap, routing, and receipt tags', () async {
      SharedPreferences.setMockInitialValues({});
      final notifier = GenerationalPrefsNotifier();
      await notifier.setWorkspaceMode(WorkspaceMode.business);
      await notifier.toggleExpressTransit(true);
      await notifier.setExpressCap(300.0);
      await notifier.recordExpressTapSpend(45.0);
      await notifier.setRoutingRule('Commute & Transit', 'card-custom-1');
      await notifier.tagTransactionWorkspace('tx-abc', 'business');
      await notifier.updateBusinessProfile(
        businessName: 'Sar-E Hub',
        tin: '987-654-321-000',
        adaptiveRiskThreshold: 2500.0,
      );

      final reloaded = GenerationalPrefsNotifier();
      await reloaded.reload(force: true);
      expect(reloaded.state.workspaceMode, WorkspaceMode.business);
      expect(reloaded.state.expressTransit.enabled, isTrue);
      expect(reloaded.state.expressTransit.capAmount, 300.0);
      expect(reloaded.state.expressTransit.remaining, 255.0);
      expect(reloaded.state.txWorkspaces['tx-abc'], 'business');
      expect(reloaded.state.businessProfile.businessName, 'Sar-E Hub');
      expect(reloaded.state.businessProfile.adaptiveRiskThreshold, 2500.0);
    });
  });

  group('Generational Leap UI & Overflow QA', () {
    testWidgets('HomeScreen removes Personal/Business & color dots, supports Receive -> Tap-to-Split & Digital e-OR at 360x780 & 390x844', (tester) async {
      for (final vp in [const Size(360, 780), const Size(390, 844)]) {
        SharedPreferences.setMockInitialValues({});
        await AccountBackendService.initialize();

        tester.view.physicalSize = vp;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(vp),
            child: const MaterialApp(home: Scaffold(body: HomeScreen())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        // 0. Home has zero Personal / Business toggle and zero wallet color dots
        final homeWallet = tester.widget<ShipbitsWallet>(find.byType(ShipbitsWallet));
        expect(homeWallet.showLeatherPicker, isFalse);
        expect(homeWallet.enableTapToOpen, isTrue);
        expect(find.text('Personal'), findsNothing);
        expect(find.text('Business'), findsNothing);
        expect(find.bySemanticsLabel('brown wallet leather'), findsNothing);

        // 1. Open Receive sheet -> Tap-to-Split offline share calculator
        await tester.tap(find.text('Receive'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Split a bill with friends · Tap-to-Split'));
        await tester.pumpAndSettle();
        expect(find.text('PER-PERSON SHARE'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).first, '1200');
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('₱300.00'), findsOneWidget);
        expect(find.text('0 / 3 taps'), findsOneWidget);
        await tester.tapAt(Offset(vp.width / 2, 40));
        await tester.pumpAndSettle();

        // 2. Seeding a transaction & tapping it opens BIR Digital e-OR sheet
        final homeContainer =
            ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
        homeContainer.read(userProvider.notifier).topUp(1500, source: 'Initial Cash In');
        homeContainer.read(userProvider.notifier).sendMoney(
              224.0,
              recipient: 'Sar-E Mini Mart',
              type: 'nfc',
              workspace: 'personal',
              category: 'Food & Sar-E',
            );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.drag(find.byType(ListView).first, const Offset(0, -450));
        await tester.pump(const Duration(milliseconds: 250));

        await tester.tap(find.text('Sar-E Mini Mart'));
        await tester.pumpAndSettle();
        expect(find.text('DIGITAL OFFICIAL RECEIPT'), findsOneWidget);
        expect(find.text('VATable Sales'), findsOneWidget);
        expect(find.text('₱200.00'), findsOneWidget);
        expect(find.text('₱24.00'), findsOneWidget);
        await tester.tap(find.text('Tag: Business'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('BUSINESS'), findsOneWidget);
        await tester.tapAt(Offset(vp.width / 2, 40));
        await tester.pumpAndSettle();

        expect(find.text('BIZ'), findsWidgets);
        expect(tester.takeException(), isNull);
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('VirtualCardsScreen supports Smart Auto-Routing & programmable Business/Allowance card creation', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AccountBackendService.initialize();

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: Scaffold(body: VirtualCardsScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));

      // Create a programmable Business/Allowance card via Add Card Studio
      await tester.tap(find.text('Add Card or Pass'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Business / Allowance card'));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.enterText(find.byType(TextFormField).first, 'Courier Fuel');
      await tester.pump();
      await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -420));
      await tester.pump();
      await tester.tap(find.text('Review'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('ALLOWANCE'), findsOneWidget);

        await tester.ensureVisible(find.byType(SlideToConfirm));
      await tester.pump();
      final knobStart =
          tester.getTopLeft(find.byType(SlideToConfirm)) + const Offset(27, 27);
      await tester.dragFrom(knobStart, const Offset(320, 0));
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.text('Courier Fuel added'), findsOneWidget);
      await tester.tap(find.text('View card'));
      await tester.pumpAndSettle();

      // Expand Smart Auto-Routing accordion & cycle first category card
      final routingHeader = find.text('Smart Auto-Routing');
      await tester.ensureVisible(routingHeader);
      await tester.tap(routingHeader);
      await tester.pumpAndSettle();
      expect(find.text('Commute & Transit'), findsOneWidget);

      await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -320));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Commute & Transit'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('AnalyticsScreen filters by Business workspace and exports BIR CSV; Profile Settings exposes Express & CNN-LSTM controls', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AccountBackendService.initialize();

      String? copiedClipboard;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedClipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(userProvider.notifier).topUp(3000, source: 'Capital In');
      container.read(userProvider.notifier).sendMoney(
            560.0,
            recipient: 'Office Warehouse',
            type: 'nfc',
            workspace: 'business',
            category: 'Business Supplies',
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: AnalyticsScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Business'));
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.text('Export BIR CSV'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('BIR Digital e-OR Ledger'), findsOneWidget);
      await tester.tap(find.text('Export BIR CSV'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(seconds: 3));
      expect(copiedClipboard, isNotNull);
      expect(copiedClipboard!, contains('ReceiptNo,Date,Workspace,Category,Merchant'));
      expect(copiedClipboard!, contains('Office Warehouse'));
      expect(tester.takeException(), isNull);

      // Profile Personalization & Settings Hub @ 360x780
      addTearDown(() => T.setDarkMode(false));
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: ProfileScreen())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Personal <-> Business workspace switcher lives cleanly on Profile
      expect(find.text('Personal'), findsOneWidget);
      expect(find.text('Business'), findsOneWidget);
      await tester.tap(find.text('Business'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        container.read(generationalPrefsProvider).workspaceMode,
        WorkspaceMode.business,
      );

      // Personalization sheet provides Dark Mode + Wallet Finish + Workspace Mode
      await tester.tap(find.text('Personalization'));
      await tester.pumpAndSettle();
      expect(find.text('Dark Mode'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Dark Mode toggle'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.dark);
      expect(T.isDark, isTrue);

      await tester.tap(find.bySemanticsLabel('brown wallet leather'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(container.read(walletLeatherProvider), WalletLeatherFinish.brown);

      await tester.tap(find.bySemanticsLabel('Dark Mode toggle'));
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);
      expect(T.isDark, isFalse);

      await tester.tapAt(const Offset(180, 40));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Single-Tap Auto-Lock'), findsOneWidget);
      expect(find.text('Express Transit Micro-Slot'), findsOneWidget);
      expect(find.text('Adaptive CNN-LSTM Step-Up'), findsOneWidget);
      expect(find.text('Business Profile & TIN'), findsOneWidget);
      expect(find.text('Security & Protection'), findsOneWidget);
      await tester.tapAt(const Offset(180, 40));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('NfcFlowScreen honors configurable Adaptive CNN-LSTM highRiskThreshold without Email OTP', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: NfcFlowScreen(
            cardId: 'CARD_ADAPTIVE_01',
            highRiskThreshold: 2500.0,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('₱1200'));
      await tester.pump();
      expect(
        find.text('Elevated Tier · Requires Card or PIN (≥ ₱500)'),
        findsOneWidget,
      );
      expect(find.textContaining('Email OTP'), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          key: ValueKey('high-1000'),
          home: NfcFlowScreen(
            cardId: 'CARD_ADAPTIVE_01',
            highRiskThreshold: 1000.0,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.text('₱1200'));
      await tester.pump();
      expect(
        find.text('High-Value Tier · JCOP4 Card Step-Up (No Email OTP, ≥ ₱1000)'),
        findsOneWidget,
      );

      await tester.tap(find.text('Pay with PIN'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Enter 6-digit PIN · Step 1 of 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BantayApp routes /nfc-quick-activate directly to CardTapPopupScreen (not AuthScreen)', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: BantayApp(initialRouteOverride: '/nfc-quick-activate'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CardTapPopupScreen), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
