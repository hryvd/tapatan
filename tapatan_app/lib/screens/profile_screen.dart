import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/account_backend_service.dart';
import '../services/nfc_service.dart';
import '../ui/chip_wallet_sheet.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/lucide_icons.dart';
import '../widgets/account_backend_settings_sheet.dart';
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
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  err!,
                  textAlign: TextAlign.center,
                  style: T.text(12, color: T.red500),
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

  void _openCardSecuritySheet(UserState user) {
    const rows = [
      ('SELECT', '0xA4', 'Select applet by AID'),
      ('VERIFY', '0x20', 'Card PIN check'),
      ('GET CHALLENGE', '0x84', '8-byte nonce'),
      ('INTERNAL AUTH', '0x88', 'Turing MAC response'),
      ('STORE DATA', '0xE2', 'Write identity / token'),
    ];
    showAppSheet(
      context,
      title: 'JCOP4 Applet Security',
      tall: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('APPLET AID', style: T.label.copyWith(color: T.inkSubtle)),
          const SizedBox(height: 2),
          Text(
            'F07461706174616E0101',
            style: T.mono(15, w: T.w700, color: T.skyDeep),
          ),
          const SizedBox(height: 14),
          Text('TURING 2-TAPE CIPHER',
              style: T.label.copyWith(color: T.inkSubtle)),
          const SizedBox(height: 6),
          Glass(
            kind: GlassKind.tint,
            radius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TAPE A (key)   ▒▓░▒█▓░░▒▓█', style: T.mono(11)),
                const SizedBox(height: 2),
                Text('TAPE B (data)  ░▒█▓▒░▓█░▒▓', style: T.mono(11)),
                const SizedBox(height: 4),
                Text(
                  'HEAD ► δ(q,a,b) → MAC[8]',
                  style: T.mono(11, w: T.w700, color: T.teal),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('ISO-7816 APDU TABLE',
              style: T.label.copyWith(color: T.inkSubtle)),
          const SizedBox(height: 6),
          Glass(
            radius: 20,
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, thickness: 1, color: T.divider),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 48,
                          child: Text(
                            rows[i].$2,
                            style: T.mono(12, w: T.w700, color: T.teal),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            rows[i].$1,
                            style: T.text(12, w: T.w700),
                          ),
                        ),
                        Text(
                          rows[i].$3,
                          style: T.text(11, color: T.inkMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Consumer(
            builder: (ctx, sheetRef, _) {
              final current = sheetRef.watch(userProvider);
              return Glass(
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
                            'Lock card back to IDLE immediately after 1 POS tap',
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
              );
            },
          ),
          const SizedBox(height: 10),
          Btn(
            variant: BtnVariant.glass,
            width: double.infinity,
            onTap: () async {
              showToast(context, 'Hold JCOP4 card to inspect chip wallet…');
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
                      'Could not read JCOP4 chip wallet',
                );
              }
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.cpu, size: 16, color: T.teal),
                SizedBox(width: 8),
                Text('Inspect Chip Wallet'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Btn.text(
            'Change 6-digit PIN',
            width: double.infinity,
            onTap: () {
              Navigator.pop(context);
              _openPinModal(user);
            },
          ),
          const SizedBox(height: 10),
          Btn.text(
            'Open thesis security metrics →',
            variant: BtnVariant.glass,
            width: double.infinity,
            onTap: () {
              Navigator.pop(context);
              if (widget.onOpenSecurity != null) {
                widget.onOpenSecurity!();
              } else {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SecurityInfoScreen(),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _openResyncCardSheet(UserState user) {
    var scanning = false;
    var status = 'Hold your JCOP4 card steady against the NFC antenna.';
    showAppSheet(
      context,
      title: 'Re-sync JCOP4 Card',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Glass(
              kind: GlassKind.tint,
              radius: 20,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: T.skyPale,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(LucideIcons.nfc,
                        color: T.skyDeep, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Provision & Unlock',
                            style: T.text(14, w: T.w800)),
                        const SizedBox(height: 2),
                        Text(status,
                            style: T.text(12, color: T.inkSub)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Btn.text(
              scanning ? 'Waiting for card...' : 'Tap Card to Re-sync',
              width: double.infinity,
              disabled: scanning,
              onTap: () async {
                setModal(() {
                  scanning = true;
                  status = 'Scanning ISO 14443-A field...';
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
                    showToast(context, 'Card provisioned & synced');
                  }
                } else {
                  setModal(() {
                    scanning = false;
                    status = (res['error'] as String?) ??
                        'NFC tap failed — hold closer or try again.';
                  });
                }
              },
            ),
            if (user.cardRevoked) ...[
              const SizedBox(height: 10),
              Btn.text(
                'Clear Revocation (Software Restore)',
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
    final displayName =
        user.name.trim().isNotEmpty ? user.name.trim() : 'Tapat Member';
    final displayEmail =
        user.email.trim().isNotEmpty ? user.email.trim() : 'member@tapat.ph';

    final rows = [
      (
        icon: LucideIcons.shieldCheckAlt,
        label: 'Card security',
        bg: T.tealPale,
        fg: T.teal,
        onTap: () => _openCardSecuritySheet(user),
      ),
      (
        icon: LucideIcons.sparkles,
        label: 'Thesis security metrics',
        bg: T.skyPale,
        fg: T.skyDeep,
        onTap: () {
          if (widget.onOpenSecurity != null) {
            widget.onOpenSecurity!();
          } else {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const SecurityInfoScreen(),
              ),
            );
          }
        },
      ),
      (
        icon: LucideIcons.server,
        label: 'Account settings',
        bg: T.cyanPale,
        fg: T.cyan600,
        onTap: () => AccountBackendSettingsSheet.show(context),
      ),
      (
        icon: LucideIcons.refreshCw,
        label: 'Re-sync card',
        bg: T.bluePale,
        fg: T.blueText,
        onTap: () => _openResyncCardSheet(user),
      ),
    ];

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
        if (user.cardRevoked) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: T.redPale,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: T.redBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'This card is revoked. Payments are blocked until you re-provision.',
                    style: T.text(12, w: T.w600, color: T.red500),
                  ),
                ),
                const SizedBox(width: 10),
                PressScale(
                  onTap: () => _openResyncCardSheet(user),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: T.red500,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Re-provision',
                      style: T.text(11, w: T.w700, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text('SECURITY', style: T.label.copyWith(color: T.inkSubtle)),
        ),
        Glass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final r in rows) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: r.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: r.bg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(r.icon, color: r.fg, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(r.label, style: T.text(13.5, w: T.w700)),
                        ),
                        const Icon(LucideIcons.chevronRight,
                            size: 16, color: T.inkFaint),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: T.divider),
              ],
              InkWell(
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(26)),
                onTap: _openRevokeSheet,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: T.redPale,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(LucideIcons.shieldAlert,
                            color: T.red500, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Report lost card',
                          style: T.text(13.5, w: T.w700, color: T.red500),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HoldButton(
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
      ],
    );
  }
}
