import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/theme_provider.dart';
import '../providers/user_provider.dart';
import '../providers/wallet_cards_provider.dart';
import '../services/account_backend_service.dart';
import '../services/generational_features.dart';
import '../services/nfc_service.dart';
import '../ui/card_nfc_scanner.dart';
import '../ui/chip_wallet_sheet.dart';
import '../ui/motion.dart';
import '../ui/shipbits_icons.dart';
import '../ui/shipbits_wallet.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';
import 'security_info_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final VoidCallback? onSignOut;
  final ValueChanged<String>? onNavigate;
  final VoidCallback? onOpenSecurity;

  const ProfileScreen({
    super.key,
    this.onSignOut,
    this.onNavigate,
    this.onOpenSecurity,
  });

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  void _openEditNameSheet(UserState user) {
    final nameCtrl = TextEditingController(text: user.name);
    showAppSheet(
      context,
      title: 'Edit name',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(
            label: 'Full name',
            controller: nameCtrl,
            hint: 'Enter your name',
          ),
          const SizedBox(height: 4),
          Btn.text(
            'Save',
            width: double.infinity,
            onTap: () {
              final nextName = nameCtrl.text.trim();
              if (nextName.isEmpty) {
                showToast(context, 'Please enter a valid name', isError: true);
                return;
              }
              ref.read(userProvider.notifier).updateProfileName(nextName);
              Navigator.pop(context);
              showToast(context, 'Name updated');
            },
          ),
        ],
      ),
    );
  }

  void _openPinModal(UserState user) {
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    var busy = false;
    String? err;

    showAppSheet(
      context,
      title: 'Change 6-digit PIN',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Field(
              label: 'Current PIN',
              mono: true,
              controller: curCtrl,
              hint: '••••••',
              obscure: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
            ),
            Field(
              label: 'New 6-digit PIN',
              mono: true,
              controller: newCtrl,
              hint: '••••••',
              obscure: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 6,
            ),
            if (err != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x1AE11D48),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  humanizeError(err!),
                  textAlign: TextAlign.center,
                  style: T.text(12, w: T.w600, color: const Color(0xFFBE123C)),
                ),
              ),
            Btn.text(
              busy ? 'Updating PIN...' : 'Update PIN',
              width: double.infinity,
              disabled: busy,
              onTap: () async {
                final cur = curCtrl.text.trim();
                final next = newCtrl.text.trim();
                if (next.length != 6) {
                  setModal(() => err = 'New PIN must be exactly 6 digits.');
                  return;
                }
                setModal(() {
                  busy = true;
                  err = null;
                });
                final res = await AccountBackendService.changePin(
                  email: user.email,
                  currentPin: cur,
                  newPin: next,
                );
                if (!ctx.mounted) return;
                if (res.success) {
                  Navigator.pop(ctx);
                  if (mounted) {
                    showToast(context, '6-digit PIN updated');
                  }
                } else {
                  setModal(() {
                    busy = false;
                    err = res.error ?? 'Failed to change PIN';
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _finishLabel(WalletLeatherFinish f) => switch (f) {
        WalletLeatherFinish.ocean => 'Ocean',
        WalletLeatherFinish.obsidian => 'Obsidian',
        WalletLeatherFinish.brown => 'Espresso',
        WalletLeatherFinish.blue => 'Sky Blue',
        WalletLeatherFinish.tan => 'Sand',
      };

  void _openPersonalizationSheet() {
    showAppSheet(
      context,
      title: 'Personalization',
      child: Consumer(
        builder: (ctx, sheetRef, _) {
          final themeMode = sheetRef.watch(themeModeProvider);
          final isDark = themeMode == ThemeMode.dark;
          final leather = sheetRef.watch(walletLeatherProvider);
          final genPrefs = sheetRef.watch(generationalPrefsProvider);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('APPEARANCE',
                    style: T.label.copyWith(color: T.inkSubtle)),
              ),
              Glass(
                radius: 20,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dark Mode', style: T.text(13, w: T.w700)),
                          const SizedBox(height: 2),
                          Text(
                            isDark
                                ? 'Obsidian-ocean night theme active'
                                : 'Airy daylight frosted glass theme',
                            style: T.text(11, color: T.inkSub),
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: 'Dark Mode toggle',
                      toggled: isDark,
                      child: Switch.adaptive(
                        value: isDark,
                        activeTrackColor: T.teal,
                        onChanged: (val) => sheetRef
                            .read(themeModeProvider.notifier)
                            .setDarkMode(val),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('WALLET FINISH',
                    style: T.label.copyWith(color: T.inkSubtle)),
              ),
              Glass(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Matches translucent sleeve tint across Home & Cards',
                      style: T.text(11.5, color: T.inkSub),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final f in WalletLeatherFinish.values)
                          Expanded(
                            child: Semantics(
                              button: true,
                              container: true,
                              excludeSemantics: true,
                              selected: leather == f,
                              label: '${f.name} wallet leather',
                              child: GestureDetector(
                                onTap: () => sheetRef
                                    .read(walletLeatherProvider.notifier)
                                    .setFinish(f),
                                child: Column(
                                  children: [
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient:
                                            walletFinishPreviewGradient(f),
                                        border: Border.all(
                                          color: leather == f
                                              ? T.tealBright
                                              : T.surfaceBorder,
                                          width: leather == f ? 2.6 : 1.2,
                                        ),
                                        boxShadow: T.pillShadow,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      _finishLabel(f),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: T.text(
                                        10,
                                        w: leather == f ? T.w700 : T.w500,
                                        color:
                                            leather == f ? T.ink : T.inkSubtle,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text('WORKSPACE MODE',
                    style: T.label.copyWith(color: T.inkSubtle)),
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: T.trackBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    for (final item in [
                      (WorkspaceMode.personal, 'Personal', MonoIconName.user),
                      (WorkspaceMode.business, 'Business', MonoIconName.work),
                    ])
                      Expanded(
                        child: PressScale(
                          onTap: () => sheetRef
                              .read(generationalPrefsProvider.notifier)
                              .setWorkspaceMode(item.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: genPrefs.workspaceMode == item.$1
                                  ? T.card
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: genPrefs.workspaceMode == item.$1
                                  ? T.pillShadow
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ShipbitsMonoIcon(
                                  name: item.$3,
                                  size: 14,
                                  active: genPrefs.workspaceMode == item.$1,
                                  primaryColor:
                                      genPrefs.workspaceMode == item.$1
                                          ? (item.$1 == WorkspaceMode.business
                                              ? T.skyDeep
                                              : T.tealPressed)
                                          : T.inkMuted,
                                  accentColor: T.tealMint,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    item.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.text(
                                      12.5,
                                      w: T.w700,
                                      color: genPrefs.workspaceMode == item.$1
                                          ? T.ink
                                          : T.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openSettingsSheet(UserState user) {
    showAppSheet(
      context,
      title: 'Settings',
      tall: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text('CARD CONTROLS', style: T.label.copyWith(color: T.inkSubtle)),
          ),
          Consumer(
            builder: (ctx, sheetRef, _) {
              final current = sheetRef.watch(userProvider);
              final genPrefs = sheetRef.watch(generationalPrefsProvider);
              final express = genPrefs.expressTransit;
              final threshold = genPrefs.businessProfile.adaptiveRiskThreshold;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Glass(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Single-Tap Auto-Lock',
                                style: T.text(13, w: T.w700),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Automatically lock your card right after one payment tap',
                                style: T.text(11, color: T.inkSub),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: current.singleTapAutoLock,
                          activeTrackColor: T.teal,
                          onChanged: (val) async {
                            await sheetRef
                                .read(userProvider.notifier)
                                .setSingleTapAutoLock(val);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Glass(
                    radius: 20,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Express Transit Micro-Slot',
                                    style: T.text(13, w: T.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    express.enabled
                                        ? 'Active cap: ₱${express.capAmount.toStringAsFixed(0)}/day'
                                        : 'Capped micro-tap rail without full vault unlock',
                                    style: T.text(11, color: T.inkSub),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: express.enabled,
                              activeTrackColor: T.teal,
                              onChanged: (val) async {
                                await sheetRef
                                    .read(generationalPrefsProvider.notifier)
                                    .toggleExpressTransit(val);
                              },
                            ),
                          ],
                        ),
                        if (express.enabled) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [50, 150, 300].map((cap) {
                              final sel = express.capAmount.round() == cap;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                      right: cap == 300 ? 0 : 6),
                                  child: PressScale(
                                    onTap: () => sheetRef
                                        .read(
                                            generationalPrefsProvider.notifier)
                                        .setExpressCap(cap.toDouble()),
                                    child: Container(
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: sel ? T.tealPale : T.inputFill,
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '₱$cap',
                                        style: T.mono(
                                          11,
                                          w: T.w700,
                                          color: sel ? T.tealDark : T.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Glass(
                    radius: 20,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Adaptive CNN-LSTM Step-Up',
                          style: T.text(13, w: T.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Require physical JCOP4 card tap (replaces Email OTP) at or above ₱${threshold.toStringAsFixed(0)}',
                          style: T.text(11, color: T.inkSub),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [500, 1000, 2500, 5000].map((amt) {
                            final sel = threshold.round() == amt;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                    right: amt == 5000 ? 0 : 6),
                                child: PressScale(
                                  onTap: () => sheetRef
                                      .read(generationalPrefsProvider.notifier)
                                      .updateBusinessProfile(
                                        adaptiveRiskThreshold: amt.toDouble(),
                                      ),
                                  child: Container(
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: sel ? T.skyPale : T.inputFill,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '₱${amt >= 1000 ? '${amt ~/ 1000}k' : amt}',
                                      style: T.mono(
                                        11,
                                        w: T.w700,
                                        color: sel ? T.skyText : T.inkMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text('SECURITY & ACCOUNT', style: T.label.copyWith(color: T.inkSubtle)),
          ),
          Glass(
            radius: 22,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsTile(
                  icon: LucideIcons.shieldCheckAlt,
                  monoIcon: MonoIconName.key,
                  title: 'Security & Protection',
                  subtitle: 'How tap@tan protects your card and wallet',
                  bg: T.trackBg,
                  fg: T.teal,
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () {
                    Navigator.pop(context);
                    if (widget.onOpenSecurity != null) {
                      widget.onOpenSecurity!();
                    } else {
                      Navigator.of(context).push(
                        SlideRevealPageRoute(
                          builder: (_) => const SecurityInfoScreen(),
                        ),
                      );
                    }
                  },
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.lockKeyhole,
                  monoIcon: MonoIconName.lock,
                  title: 'Change 6-digit PIN',
                  subtitle: 'Update your sign-in and card payment PIN',
                  bg: T.trackBg,
                  fg: T.skyDeep,
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () {
                    Navigator.pop(context);
                    _openPinModal(user);
                  },
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.refreshCw,
                  monoIcon: MonoIconName.touch,
                  title: 'Re-sync Smart Card',
                  subtitle: 'Refresh account data on your physical card',
                  bg: T.trackBg,
                  fg: T.cyan600,
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () {
                    Navigator.pop(context);
                    _openResyncCardSheet(user);
                  },
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.cpu,
                  monoIcon: MonoIconName.database,
                  title: 'Inspect Card Details',
                  subtitle: 'View live card wallet sync state',
                  bg: T.trackBg,
                  fg: T.blueText,
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () async {
                    showToast(context, 'Hold your card to inspect details…');
                    final res = await NfcService.inspectCardWallet();
                    if (!mounted) return;
                    if (res['success'] == true) {
                      final navCtx = Navigator.of(context).context;
                      Navigator.pop(context);
                      if (!navCtx.mounted) return;
                      await showChipWalletInspectorSheet(navCtx, res);
                    } else {
                      showToast(
                        context,
                        (res['error'] as String?) ??
                            'Could not read your card.',
                        isError: true,
                      );
                    }
                  },
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.store,
                  monoIcon: MonoIconName.work,
                  title: 'Business Profile & TIN',
                  subtitle: 'Set business name & TIN for BIR e-OR',
                  bg: T.trackBg,
                  fg: T.skyDeep,
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () {
                    Navigator.pop(context);
                    _openBusinessProfileSheet();
                  },
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.shieldAlert,
                  monoIcon: MonoIconName.bell,
                  title: 'Report Lost Card',
                  subtitle: 'Immediately block card payments',
                  bg: const Color(0x14E11D48),
                  fg: const Color(0xFFBE123C),
                  titleColor: const Color(0xFFBE123C),
                  iconBoxSize: 32,
                  iconSize: 14.5,
                  subtle: true,
                  onTap: () {
                    Navigator.pop(context);
                    _openRevokeSheet();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'tap@tan · Version 3.0',
              style: T.text(11.5, color: T.inkFaint),
            ),
          ),
        ],
      ),
    );
  }

  void _openBusinessProfileSheet() {
    final current = ref.read(generationalPrefsProvider).businessProfile;
    final bizCtrl = TextEditingController(text: current.businessName);
    final tinCtrl = TextEditingController(text: current.tin);
    showAppSheet(
      context,
      title: 'Business Profile & TIN',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Field(
            label: 'Registered business name',
            controller: bizCtrl,
            hint: 'e.g. Dela Cruz Trading / Sar-E Hub',
          ),
          Field(
            label: 'BIR TIN (optional)',
            mono: true,
            controller: tinCtrl,
            hint: '000-000-000-000',
          ),
          const SizedBox(height: 6),
          Btn.text(
            'Save Business Profile',
            width: double.infinity,
            onTap: () async {
              await ref
                  .read(generationalPrefsProvider.notifier)
                  .updateBusinessProfile(
                    businessName: bizCtrl.text.trim(),
                    tin: tinCtrl.text.trim(),
                  );
              if (!mounted) return;
              Navigator.pop(context);
              showToast(context, 'Business profile saved for e-OR');
            },
          ),
        ],
      ),
    );
  }

  void _openResyncCardSheet(UserState user) {
    var scanState = CardScanState.idle;
    var status = 'Hold your smart card against the back of your phone.';
    showAppSheet(
      context,
      title: 'Re-sync Smart Card',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardNfcScanStage(
              state: scanState,
              handle: user.displayHandle,
              holder: user.name.isNotEmpty ? user.name.toUpperCase() : null,
              compact: true,
              maxCardWidth: 244,
              statusLabel: status,
            ),
            const SizedBox(height: 14),
            Btn.text(
              scanState == CardScanState.scanning
                  ? 'Waiting for card...'
                  : 'Tap Card to Re-sync',
              width: double.infinity,
              disabled: scanState == CardScanState.scanning,
              onTap: () async {
                setModal(() {
                  scanState = CardScanState.scanning;
                  status = 'Hold your card steady against the phone…';
                });
                final targetId = user.cardId.isNotEmpty
                    ? user.cardId
                    : NfcService.generateCardId();
                final res = await NfcService.writeCardIdentity(
                  targetId,
                  user.email,
                  name: user.name,
                  handle: user.displayHandle,
                  balance: user.balance,
                  accountSlot: user.activeAccountSlot,
                  singleTapAutoLock: user.singleTapAutoLock,
                );
                if (!ctx.mounted) return;
                if (res['success'] == true) {
                  final uid = (res['uid'] as String?) ?? user.jcopCardUid;
                  ref.read(userProvider.notifier).updateJcopCardInfo(
                        uid: uid,
                        cardId: targetId,
                        pinRetriesLeft: 5,
                        lifecycleState: 'ENROLLED',
                      );
                  await ref.read(userProvider.notifier).setCardRevoked(false);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (mounted) {
                    showToast(context, 'Card synced successfully');
                  }
                } else {
                  setModal(() {
                    scanState = CardScanState.retry;
                    status = humanizeError(
                      (res['error'] as String?) ??
                          'Could not sync card. Hold closer and try again.',
                    );
                  });
                }
              },
            ),
            if (user.cardRevoked) ...[
              const SizedBox(height: 10),
              Btn.text(
                'Restore Card Access',
                variant: BtnVariant.glass,
                width: double.infinity,
                onTap: () async {
                  await ref.read(userProvider.notifier).setCardRevoked(false);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (mounted) {
                    showToast(context, 'Card restored & ready');
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openRevokeSheet() {
    showAppSheet(
      context,
      title: 'Revoke this card?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This card will no longer be able to authorize payments until you re-provision.',
            style: T.text(13, color: T.inkMuted, height: 1.45),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Btn.text(
                  'Cancel',
                  variant: BtnVariant.glass,
                  onTap: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HoldButton(
                  variant: BtnVariant.danger,
                  holdMs: 1100,
                  onConfirm: () async {
                    await ref.read(userProvider.notifier).setCardRevoked(true);
                    if (!mounted) return;
                    Navigator.pop(context);
                    showToast(context, 'Card revoked', isError: true);
                  },
                  onShortTap: () =>
                      showToast(context, 'Press & hold to confirm revoke'),
                  child: const Text('Hold to Revoke'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final leather = ref.watch(walletLeatherProvider);
    final isDark = themeMode == ThemeMode.dark;
    final displayName =
        user.name.trim().isNotEmpty ? user.name.trim() : 'Tapat Member';
    final displayEmail =
        user.email.trim().isNotEmpty ? user.email.trim() : 'member@tapat.ph';

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, T.navBottomPad),
      children: [
        Text('Profile', style: T.text(24, w: T.w800)),
        const SizedBox(height: 14),
        Glass(
          kind: GlassKind.tint,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: T.btnLiquidGradient,
                  boxShadow: T.pillShadow,
                ),
                alignment: Alignment.center,
                child: Text(
                  user.initials,
                  style: T.text(20, w: T.w800, color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.text(17, w: T.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.text(12, color: T.inkMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      user.displayHandle,
                      style: T.mono(11, w: T.w700, color: T.skyDeep),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GlassIconBtn(
                icon: LucideIcons.pencil,
                color: T.ink,
                onTap: () => _openEditNameSheet(user),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StaggerReveal(
          index: 1,
          placeholderHeight: 120,
          placeholderRadius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Glass(
                        radius: 22,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('CARD STATUS',
                                style: T.label.copyWith(color: T.inkSubtle)),
                            const SizedBox(height: 4),
                            Text(
                              user.cardRevoked
                                  ? 'Blocked'
                                  : user.cardArmed
                                      ? 'Armed & Ready'
                                      : 'Protected',
                              style: T.text(
                                14,
                                w: T.w800,
                                color: user.cardRevoked
                                    ? const Color(0xFFBE123C)
                                    : user.cardArmed
                                        ? T.teal
                                        : T.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PressScale(
                        onTap: () => widget.onNavigate?.call('cards'),
                        child: Glass(
                          radius: 22,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('WALLET',
                                  style: T.label.copyWith(color: T.inkSubtle)),
                              const SizedBox(height: 4),
                              Text(
                                '${user.virtualCards.length} ${user.virtualCards.length == 1 ? 'Card' : 'Cards'}',
                                style:
                                    T.text(14, w: T.w800, color: T.skyDeep),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (user.cardRevoked) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0x1AE11D48),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your card is blocked. Tap Restore to link or re-activate.',
                          style: T.text(12,
                              w: T.w600, color: const Color(0xFFBE123C)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      PressScale(
                        onTap: () => _openResyncCardSheet(user),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFBE123C),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Restore',
                            style: T.text(11, w: T.w700, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: T.trackBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    for (final item in [
                      (WorkspaceMode.personal, 'Personal', MonoIconName.user),
                      (WorkspaceMode.business, 'Business', MonoIconName.work),
                    ])
                      Expanded(
                        child: PressScale(
                          onTap: () => ref
                              .read(generationalPrefsProvider.notifier)
                              .setWorkspaceMode(item.$1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: genPrefs.workspaceMode == item.$1
                                  ? T.card
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                              boxShadow: genPrefs.workspaceMode == item.$1
                                  ? T.pillShadow
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ShipbitsMonoIcon(
                                  name: item.$3,
                                  size: 14,
                                  active: genPrefs.workspaceMode == item.$1,
                                  primaryColor:
                                      genPrefs.workspaceMode == item.$1
                                          ? (item.$1 == WorkspaceMode.business
                                              ? T.skyDeep
                                              : T.tealPressed)
                                          : T.inkMuted,
                                  accentColor: T.tealMint,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    item.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.text(
                                      12.5,
                                      w: T.w700,
                                      color: genPrefs.workspaceMode == item.$1
                                          ? T.ink
                                          : T.inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        StaggerReveal(
          index: 2,
          placeholderHeight: 136,
          placeholderRadius: 26,
          child: Glass(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _SettingsTile(
                  icon: LucideIcons.sparkles,
                  monoIcon: MonoIconName.compass,
                  title: 'Personalization',
                  subtitle:
                      '${isDark ? 'Dark' : 'Light'} mode · ${_finishLabel(leather)} wallet',
                  bg: T.trackBg,
                  fg: T.teal,
                  iconBoxSize: 28,
                  iconSize: 13.5,
                  subtle: true,
                  onTap: _openPersonalizationSheet,
                ),
                Divider(height: 1, thickness: 1, color: T.divider),
                _SettingsTile(
                  icon: LucideIcons.settings,
                  monoIcon: MonoIconName.settings,
                  title: 'Settings',
                  subtitle: 'Security, PIN, card controls & device sync',
                  bg: T.trackBg,
                  fg: T.inkMuted,
                  iconBoxSize: 28,
                  iconSize: 13.5,
                  subtle: true,
                  onTap: () => _openSettingsSheet(user),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StaggerReveal(
          index: 3,
          placeholderHeight: 48,
          placeholderRadius: 99,
          child: HoldButton(
            variant: BtnVariant.glass,
            holdMs: 800,
            width: double.infinity,
            onConfirm: () async {
              await ref.read(userProvider.notifier).signOut();
              if (mounted) widget.onSignOut?.call();
            },
            onShortTap: () => showToast(context, 'Press & hold to sign out'),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.logOut, size: 16),
                SizedBox(width: 8),
                Text('Hold to Sign Out'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final MonoIconName? monoIcon;
  final String title;
  final String subtitle;
  final Color bg;
  final Color fg;
  final Color? titleColor;
  final double iconBoxSize;
  final double iconSize;
  final bool subtle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    this.monoIcon,
    required this.title,
    required this.subtitle,
    required this.bg,
    required this.fg,
    this.titleColor,
    this.iconBoxSize = 36,
    this.iconSize = 16,
    this.subtle = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: iconBoxSize,
              height: iconBoxSize,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(subtle ? 9 : 12),
              ),
              child: monoIcon != null
                  ? Center(
                      child: ShipbitsMonoIcon(
                        name: monoIcon!,
                        size: iconSize,
                        active: !subtle,
                        primaryColor: fg,
                        accentColor: fg.withValues(alpha: subtle ? 0.55 : 0.45),
                      ),
                    )
                  : Icon(icon, color: fg, size: iconSize),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: T.text(14, w: T.w700, color: titleColor ?? T.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.text(11.5, color: T.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevronRight, size: 16, color: T.inkFaint),
          ],
        ),
      ),
    );
  }
}
