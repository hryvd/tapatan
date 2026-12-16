import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../providers/wallet_cards_provider.dart';
import '../services/card_wallet_protocol.dart';
import '../services/generational_features.dart';
import '../services/nfc_service.dart';
import '../services/offline_voucher_ledger.dart';
import '../ui/card_face.dart' as ui_card;
import '../ui/card_nfc_scanner.dart';
import '../ui/digital_receipt_sheet.dart';
import '../ui/motion.dart';
import '../ui/shipbits_icons.dart';
import '../ui/shipbits_ui.dart';
import '../ui/shipbits_wallet.dart';
import '../ui/tapatan_brand.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';
import 'security_info_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final VoidCallback? onArmCard;
  final ValueChanged<String>? onOpenOverlay;
  final ValueChanged<String>? onNavigateTab;
  final VoidCallback? onLockSession;
  final VoidCallback? onOpenSecurity;

  const HomeScreen({
    super.key,
    this.onArmCard,
    this.onOpenOverlay,
    this.onNavigateTab,
    this.onLockSession,
    this.onOpenSecurity,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _hideBalance = false;
  String _filter = 'all'; // all | nfc | sare | cashin
  int _bellTrigger = 0;

  Timer? _armedTick;
  int _armedSecsLeft = 300;

  @override
  void initState() {
    super.initState();
    _armedTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final state = ref.read(userProvider);
      if (state.cardArmed) {
        if (state.cardActiveUntilEpoch > 0) {
          final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          final left = (state.cardActiveUntilEpoch - nowEpoch).clamp(0, 300);
          if (left != _armedSecsLeft) {
            setState(() => _armedSecsLeft = left);
          }
        } else if (_armedSecsLeft > 0) {
          setState(() => _armedSecsLeft--);
        }
      } else if (_armedSecsLeft != 300) {
        setState(() => _armedSecsLeft = 300);
      }
    });
  }

  @override
  void dispose() {
    _armedTick?.cancel();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _peso(double amount) {
    final abs = amount.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '${amount < 0 ? '-' : ''}₱$intPart.${parts[1]}';
  }

  String _mmss(int secs) {
    final s = secs.clamp(0, 3599);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  void _openSecurityScreen() {
    if (widget.onOpenSecurity != null) {
      widget.onOpenSecurity!();
    } else {
      Navigator.of(context).push(
        SlideRevealPageRoute(builder: (_) => const SecurityInfoScreen()),
      );
    }
  }

  // ── Quick Action Sheets ───────────────────────────────────────────────────

  void _openCashInSheet() {
    final ctrl = TextEditingController();
    double amt = 0;
    showAppSheet(
      context,
      title: 'Cash In',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [100, 500, 1000].map((v) {
                final selected = amt == v.toDouble();
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: v == 1000 ? 0 : 8),
                    child: PressScale(
                      onTap: () => setModal(() {
                        amt = v.toDouble();
                        ctrl.text = v.toString();
                      }),
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected ? T.tealPale : T.inputFill,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? T.op(T.tealBright, .45)
                                : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          '₱${v == 1000 ? '1,000' : v}',
                          style: T.text(
                            14,
                            w: T.w700,
                            color: selected ? T.tealDark : T.inkSub,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            Field(
              label: 'Custom amount (₱)',
              mono: true,
              controller: ctrl,
              hint: '0.00',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (v) =>
                  setModal(() => amt = double.tryParse(v.trim()) ?? 0),
            ),
            const SizedBox(height: 6),
            SlideToConfirm(
              label: amt > 0
                  ? 'Slide to Cash In ${_peso(amt)}'
                  : 'Enter amount to Cash In',
              disabled: amt <= 0,
              onConfirm: () {
                final gen = ref.read(generationalPrefsProvider);
                final activeCard = ref.read(userProvider).activeCard;
                ref.read(userProvider.notifier).topUp(
                      amt,
                      source: 'Cash In · Partner Outlet',
                      workspace: gen.workspaceMode.name,
                      category: 'Cash In & Receipts',
                      cardUsed: activeCard?.provider ?? 'Tapat Smart Card',
                    );
                Navigator.pop(ctx);
                showToast(context, '${_peso(amt)} added');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openSendSheet(UserState user) {
    final toCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    const presets = [100, 250, 500, 1000];
    final recentHandles = user.transactions
        .map((t) => t.name.trim())
        .where((n) => n.startsWith('@') && n != user.displayHandle)
        .toSet()
        .take(2)
        .toList();
    final recipients = ['Nearby NFC', ...recentHandles];
    const notes = ['Lunch', 'Fare', 'Split bill'];

    showAppSheet(
      context,
      title: 'Send via NFC Card',
      tall: true,
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final n = double.tryParse(amtCtrl.text.trim()) ?? 0;
          final exceeds = n > user.balance;
          final dest = toCtrl.text.trim().isEmpty
              ? 'Nearby NFC'
              : toCtrl.text.trim();
          final note = noteCtrl.text.trim();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Text('TRANSFER AMOUNT',
                        style: T.label.copyWith(color: T.inkMuted)),
                    const SizedBox(height: 2),
                    Text(
                      n > 0 ? _peso(n) : '₱0.00',
                      style: T.text(32, w: T.w800).copyWith(
                        letterSpacing: -0.9,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: presets.map((p) {
                  final sel = n == p.toDouble();
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: p == 1000 ? 0 : 8),
                      child: PressScale(
                        onTap: () => setModal(() => amtCtrl.text = '$p'),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sel ? T.skyPale : T.inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: sel ? T.skyBorder : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            '₱$p',
                            style: T.text(
                              13,
                              w: T.w700,
                              color: sel ? T.skyText : T.inkSub,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Field(
                label: 'Custom amount (₱)',
                mono: true,
                controller: amtCtrl,
                hint: '0.00',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setModal(() {}),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text('Receiver', style: T.label),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: recipients.map((r) {
                    final sel = toCtrl.text.trim() == r;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: PressScale(
                        onTap: () => setModal(() => toCtrl.text = r),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sel ? T.ink : Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: sel ? T.ink : T.surfaceBorder,
                            ),
                          ),
                          child: Text(
                            r,
                            style: T.text(
                              12,
                              w: T.w600,
                              color: sel ? Colors.white : T.inkSub,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              Field(
                label: 'Or enter @handle / email',
                controller: toCtrl,
                hint: 'Recipient @handle or email',
                onChanged: (_) => setModal(() {}),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: notes.map((lbl) {
                    final sel = noteCtrl.text.trim() == lbl;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: PressScale(
                        onTap: () => setModal(() => noteCtrl.text = lbl),
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sel ? T.tealPale : T.inputFill,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            lbl,
                            style: T.text(
                              11,
                              w: T.w600,
                              color: sel ? T.tealDark : T.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 10),
              Field(
                label: 'Note (optional)',
                controller: noteCtrl,
                hint: 'Add a note',
                onChanged: (_) => setModal(() {}),
              ),
              Glass(
                kind: GlassKind.tint,
                radius: 18,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Packet: ${user.displayHandle} → $dest',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.text(11.5, w: T.w600, color: T.inkSub),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      n > 0 ? _peso(n) : '₱0.00',
                      style: T.mono(12, w: T.w700, color: T.skyDeep),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Btn(
                width: double.infinity,
                disabled: n <= 0 || exceeds,
                onTap: () async {
                  Navigator.pop(ctx);
                  final res = await Navigator.of(context, rootNavigator: true)
                      .push<Map<String, dynamic>>(
                    PageRouteBuilder(
                      opaque: false,
                      pageBuilder: (_, a, _) => FadeTransition(
                        opacity: a,
                        child: _NfcCardTransferStage(
                          mode: 'send',
                          cardHandle: user.displayHandle,
                          cardUid: user.jcopCardUid.isNotEmpty
                              ? user.jcopCardUid
                              : NfcService.kDefaultUid,
                          counterparty: dest,
                          amount: n,
                          note: note.isEmpty ? null : note,
                          userEmail: user.email,
                          cardId: user.cardId,
                          accountSlot: user.activeAccountSlot,
                          currentBalance: user.balance,
                          singleTapAutoLock: user.singleTapAutoLock,
                        ),
                      ),
                    ),
                  );
                  if (res != null && res['success'] == true && mounted) {
                    final tptxId = (res['tptxId'] as String?) ??
                        TapatanCardWalletCodec.encodeTptxId(
                          TapatanCardWalletCodec.generateRandomTxId(),
                        );
                    final nowEpoch =
                        DateTime.now().millisecondsSinceEpoch ~/ 1000;
                    final expEpoch =
                        (res['expiresAtEpoch'] as int?) ?? (nowEpoch + 86400);
                    final voucher = EscrowedVoucher(
                      tptxId: tptxId,
                      ownerEmail: user.email.toLowerCase(),
                      ownerHandle: user.displayHandle,
                      cardId: (res['cardId'] as String?) ?? user.cardId,
                      cardUid: (res['uid'] as String?) ?? user.jcopCardUid,
                      amountCentavos: (n * 100).round(),
                      recipientLabel: dest,
                      note: note.isEmpty ? null : note,
                      createdAtEpoch: nowEpoch,
                      expiresAtEpoch: expEpoch,
                    );
                    final gen = ref.read(generationalPrefsProvider);
                    final activeCard = ref.read(userProvider).activeCard;
                    await ref
                        .read(userProvider.notifier)
                        .recordOfflineTransferLoaded(
                          voucher: voucher,
                          recipientLabel: dest,
                          workspace: gen.workspaceMode.name,
                          category: 'Transfers',
                          cardUsed: activeCard?.provider ?? 'Tapat Smart Card',
                        );
                    if (mounted) {
                      showToast(
                        context,
                        'Transfer ready · ${_peso(n)} loaded onto card',
                      );
                    }
                  }
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.nfc, size: 17),
                    SizedBox(width: 8),
                    Text('Prepare Card to Send'),
                  ],
                ),
              ),
              if (exceeds)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Amount exceeds balance (${_peso(user.balance)})',
                    textAlign: TextAlign.center,
                    style: T.text(12, color: T.red500),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _openReceiveSheet(UserState user) {
    var mode = 'set'; // set | open
    final amtCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    const presets = [100, 250, 500, 1000];

    showAppSheet(
      context,
      title: 'Receive via NFC Card',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final parsedAmt = double.tryParse(amtCtrl.text.trim()) ?? 0;
          final effectiveAmt = mode == 'open' ? 0.0 : parsedAmt;
          final effectiveNote =
              mode == 'open' ? '' : noteCtrl.text.trim();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: T.trackBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    for (final item in [('set', 'Set Amount'), ('open', 'Open Amount')])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setModal(() => mode = item.$1),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: mode == item.$1
                                  ? Colors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(11),
                              boxShadow: mode == item.$1 ? T.pillShadow : null,
                            ),
                            child: Text(
                              item.$2,
                              style: T.text(
                                12.5,
                                w: T.w700,
                                color: mode == item.$1
                                    ? T.teal
                                    : T.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (mode == 'set') ...[
                Center(
                  child: Column(
                    children: [
                      Text('REQUESTED AMOUNT',
                          style: T.label.copyWith(color: T.inkMuted)),
                      const SizedBox(height: 2),
                      Text(
                        parsedAmt > 0 ? _peso(parsedAmt) : '₱0.00',
                        style: T.text(32, w: T.w800, color: T.teal).copyWith(
                          letterSpacing: -0.9,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: presets.map((p) {
                    final sel = parsedAmt == p.toDouble();
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: p == 1000 ? 0 : 8),
                        child: PressScale(
                          onTap: () => setModal(() => amtCtrl.text = '$p'),
                          child: Container(
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: sel ? T.tealPale : T.inputFill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: sel
                                    ? T.op(T.tealBright, .45)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              '₱$p',
                              style: T.text(
                                13,
                                w: T.w700,
                                color: sel ? T.tealDark : T.inkSub,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Field(
                  label: 'Custom amount (₱)',
                  mono: true,
                  controller: amtCtrl,
                  hint: '0.00',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setModal(() {}),
                ),
                Field(
                  label: 'Note (optional)',
                  controller: noteCtrl,
                  hint: 'Add a note',
                  onChanged: (_) => setModal(() {}),
                ),
              ] else ...[
                Glass(
                  kind: GlassKind.tint,
                  radius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sender chooses amount',
                          style: T.text(14, w: T.w800)),
                      const SizedBox(height: 6),
                      Text(
                        'Your phone is ready to read the sender\'s card. Amount and details will populate automatically once the sender taps.',
                        style: T.text(12, color: T.inkSub, height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: T.inputFill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Text('Receiving to',
                        style: T.text(11.5, color: T.inkMuted)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${user.displayHandle} · NFC Wallet',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.mono(11.5, w: T.w700, color: T.ink),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Btn(
                width: double.infinity,
                disabled: mode == 'set' && effectiveAmt <= 0,
                onTap: () async {
                  Navigator.pop(ctx);
                  final res = await Navigator.of(context, rootNavigator: true)
                      .push<Map<String, dynamic>>(
                    PageRouteBuilder(
                      opaque: false,
                      pageBuilder: (_, a, _) => FadeTransition(
                        opacity: a,
                        child: _NfcCardTransferStage(
                          mode: 'receive',
                          cardHandle: '@sender',
                          cardUid: '04:5C:19:A0:02',
                          counterparty: '${user.displayHandle} · Wallet Reader',
                          amount: effectiveAmt,
                          note: effectiveNote.isEmpty ? null : effectiveNote,
                          mac: 'TM•9C14•9000',
                          userEmail: user.email,
                          cardId: user.cardId,
                          accountSlot: user.activeAccountSlot,
                          currentBalance: user.balance,
                          singleTapAutoLock: user.singleTapAutoLock,
                        ),
                      ),
                    ),
                  );
                  if (res != null && res['success'] == true && mounted) {
                    final claimedAmt =
                        (res['amount'] as num?)?.toDouble() ?? effectiveAmt;
                    final senderHandle =
                        (res['senderHandle'] as String?) ?? '@sender';
                    final tptxId = (res['tptxId'] as String?) ??
                        TapatanCardWalletCodec.encodeTptxId(
                          TapatanCardWalletCodec.generateRandomTxId(),
                        );
                    final gen = ref.read(generationalPrefsProvider);
                    final activeCard = ref.read(userProvider).activeCard;
                    await ref
                        .read(userProvider.notifier)
                        .recordOfflineTransferClaimed(
                          tptxId: tptxId,
                          amount: claimedAmt,
                          senderHandle: senderHandle,
                          cardId: res['cardId'] as String?,
                          cardUid: res['uid'] as String?,
                          workspace: gen.workspaceMode.name,
                          category: 'Offline NFC',
                          cardUsed: activeCard?.provider ?? 'Tapat Smart Card',
                        );
                    if (mounted) {
                      showToast(
                        context,
                        'Claimed ${_peso(claimedAmt)} from $senderHandle ($tptxId)',
                      );
                    }
                  }
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.nfc, size: 17),
                    SizedBox(width: 8),
                    Text('Ready to Receive via NFC'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openQrSheet(UserState user) {
    int mode = 0; // 0 = Scan Merchant QR, 1 = My Receive QR
    showAppSheet(
      context,
      title: 'Scan QR',
      child: StatefulBuilder(
        builder: (ctx, setModal) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: T.trackBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (final entry in [
                    (0, 'Scan Merchant QR'),
                    (1, 'My Receive QR'),
                  ])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setModal(() => mode = entry.$1),
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: mode == entry.$1
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow:
                                mode == entry.$1 ? T.pillShadow : null,
                          ),
                          child: Text(
                            entry.$2,
                            style: T.text(
                              12,
                              w: T.w700,
                              color:
                                  mode == entry.$1 ? T.teal : T.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (mode == 0) ...[
              Container(
                height: 230,
                decoration: BoxDecoration(
                  color: T.ink,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    for (final align in [
                      Alignment.topLeft,
                      Alignment.topRight,
                      Alignment.bottomLeft,
                      Alignment.bottomRight,
                    ])
                      Align(
                        alignment: align,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              border: Border(
                                top: (align == Alignment.topLeft ||
                                        align == Alignment.topRight)
                                    ? const BorderSide(
                                        color: T.tealMint, width: 2.5)
                                    : BorderSide.none,
                                bottom: (align == Alignment.bottomLeft ||
                                        align == Alignment.bottomRight)
                                    ? const BorderSide(
                                        color: T.tealMint, width: 2.5)
                                    : BorderSide.none,
                                left: (align == Alignment.topLeft ||
                                        align == Alignment.bottomLeft)
                                    ? const BorderSide(
                                        color: T.tealMint, width: 2.5)
                                    : BorderSide.none,
                                right: (align == Alignment.topRight ||
                                        align == Alignment.bottomRight)
                                    ? const BorderSide(
                                        color: T.tealMint, width: 2.5)
                                    : BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 170,
                          height: 2,
                          color: T.skyLight,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Point your camera at a merchant QR code',
                          style: T.text(12, color: T.skyPale),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Scan a supported store QR code or switch tabs to show your receive QR.',
                textAlign: TextAlign.center,
                style: T.text(11.5, color: T.inkSubtle, height: 1.35),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: T.surfaceBorder),
                  boxShadow: T.glassShadow,
                ),
                child: Column(
                  children: [
                    SizedBox(
                      width: 150,
                      height: 150,
                      child: ui_card.CodeMark(
                        qr: true,
                        value:
                            'TAPAT:${user.email.isEmpty ? user.displayHandle : user.email}:${user.cardId}',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      user.displayHandle,
                      style: T.mono(13, w: T.w700, color: T.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.name.isEmpty ? 'Tapat Member' : user.name,
                      style: T.text(12, color: T.inkSubtle),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openReclaimStage(
    UserState user,
    EscrowedVoucher voucher,
  ) async {
    final res = await Navigator.of(context, rootNavigator: true)
        .push<Map<String, dynamic>>(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, a, _) => FadeTransition(
          opacity: a,
          child: _NfcCardTransferStage(
            mode: 'reclaim',
            cardHandle: user.displayHandle,
            cardUid: user.jcopCardUid.isNotEmpty
                ? user.jcopCardUid
                : NfcService.kDefaultUid,
            counterparty: voucher.recipientLabel,
            amount: voucher.amount,
            note: voucher.note,
            userEmail: user.email,
            cardId: voucher.cardId.isNotEmpty ? voucher.cardId : user.cardId,
            accountSlot: user.activeAccountSlot,
            currentBalance: user.balance,
            singleTapAutoLock: user.singleTapAutoLock,
            expectedTptxId: voucher.tptxId,
          ),
        ),
      ),
    );
    if (res != null && res['success'] == true && mounted) {
      await ref.read(userProvider.notifier).recordOfflineTransferReclaimed(
            tptxId: (res['tptxId'] as String?) ?? voucher.tptxId,
            amount: (res['amount'] as num?)?.toDouble() ?? voucher.amount,
          );
      if (mounted) {
        showToast(
          context,
          'Reclaimed ${_peso(voucher.amount)} (${voucher.tptxId})',
        );
      }
    }
  }

  void _openExpressTransitSheet(UserState user) {
    showAppSheet<void>(
      context,
      title: 'Express Micro-Slot',
      child: Consumer(
        builder: (ctx, sheetRef, _) {
          final prefs = sheetRef.watch(generationalPrefsProvider);
          final express = prefs.expressTransit;
          final pct = express.capAmount > 0
              ? (express.spentToday / express.capAmount).clamp(0.0, 1.0)
              : 0.0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Glass(
                kind: GlassKind.tint,
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'DUAL-ZONE HARDWARE CARD',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.mono(9.5, w: T.w700, color: T.skyDeep, ls: 0.8),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Badge2(
                          express.enabled ? 'EXPRESS ON' : 'VAULT ONLY',
                          color: express.enabled ? T.teal : T.skyDeep,
                          textColor: express.enabled ? T.tealDark : T.skyText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Zone 1 allows capped Suica-speed transit taps without unlocking your phone, while Zone 2 main rails stay locked behind PIN.',
                      style: T.text(12, color: T.inkSub, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Glass(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enable Express Transit Gate',
                            style: T.text(13, w: T.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            express.enabled
                                ? 'Up to ₱${express.capAmount.toStringAsFixed(0)} daily cap'
                                : 'Currently requires phone unlock for all taps',
                            style: T.text(11, color: T.inkSub),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: express.enabled,
                      activeTrackColor: T.teal,
                      onChanged: (v) async {
                        await sheetRef
                            .read(generationalPrefsProvider.notifier)
                            .toggleExpressTransit(v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Text('EXPRESS DAILY CAP', style: T.label),
              ),
              Row(
                children: [50, 150, 300].map((cap) {
                  final sel = express.capAmount.round() == cap;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: cap == 300 ? 0 : 8),
                      child: PressScale(
                        onTap: () => sheetRef
                            .read(generationalPrefsProvider.notifier)
                            .setExpressCap(cap.toDouble()),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: sel ? T.tealPale : T.inputFill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: sel
                                  ? T.op(T.tealBright, .45)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Text(
                            '₱$cap',
                            style: T.text(
                              13,
                              w: T.w700,
                              color: sel ? T.tealDark : T.inkSub,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Glass(
                radius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Remaining Express Allowance',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(12, w: T.w600, color: T.inkMuted),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _peso(express.remaining),
                          style: T.mono(12.5, w: T.w700, color: T.tealPressed),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: pct,
                        minHeight: 7,
                        backgroundColor: T.trackBg,
                        valueColor: const AlwaysStoppedAnimation<Color>(T.teal),
                      ),
                    ),
                    if (express.spentToday > 0) ...[
                      const SizedBox(height: 10),
                      LinkText(
                        'Reset today\'s Express usage (${_peso(express.spentToday)})',
                        onTap: () => sheetRef
                            .read(generationalPrefsProvider.notifier)
                            .resetExpressDailySpend(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openTapToSplitSheet(UserState user) {
    final totalCtrl = TextEditingController();
    var people = 4;
    var includeHost = true;
    final collected = <SplitParticipant>[];

    showAppSheet<void>(
      context,
      title: 'Tap-to-Split',
      tall: true,
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final totalAmt = double.tryParse(totalCtrl.text.trim()) ?? 0.0;
          final perPerson = TapToSplitCalculator.perPersonShare(totalAmt, people);
          final targetCount = TapToSplitCalculator.expectedCollectibleCount(
            people,
            includeHost: includeHost,
          );
          final targetTotal = TapToSplitCalculator.expectedCollectibleTotal(
            totalAmt,
            people,
            includeHost: includeHost,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Glass(
                kind: GlassKind.tint,
                radius: 22,
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PER-PERSON SHARE',
                            style: T.label.copyWith(color: T.inkMuted),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              perPerson > 0 ? _peso(perPerson) : '₱0.00',
                              style: T.text(26, w: T.w800, color: T.teal)
                                  .copyWith(letterSpacing: -0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('COLLECTED', style: T.label),
                        const SizedBox(height: 2),
                        Text(
                          '${collected.length} / $targetCount taps',
                          style: T.mono(12.5, w: T.w700, color: T.skyDeep),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Field(
                label: 'Total bill amount (₱)',
                mono: true,
                controller: totalCtrl,
                hint: '1200.00',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setModal(() {}),
              ),
              Row(
                children: [
                  Expanded(
                    child: Glass(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'People',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.text(12.5, w: T.w700),
                            ),
                          ),
                          Row(
                            children: [
                              PressScale(
                                onTap: people > 2
                                    ? () => setModal(() => people--)
                                    : null,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: const BoxDecoration(
                                    color: T.trackBg,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(LucideIcons.minus, size: 14),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text('$people',
                                    style: T.mono(14, w: T.w700)),
                              ),
                              PressScale(
                                onTap: people < 8
                                    ? () => setModal(() => people++)
                                    : null,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: const BoxDecoration(
                                    color: T.tealPale,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(LucideIcons.plus,
                                      size: 14, color: T.tealPressed),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Toggle(
                label: 'Include my own share',
                hint:
                    'Collect ${_peso(targetTotal)} across $targetCount friend taps',
                on: includeHost,
                onChanged: (v) => setModal(() => includeHost = v),
              ),
              if (collected.isNotEmpty) ...[
                const SizedBox(height: 8),
                Glass(
                  radius: 18,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('COLLECTED OFF-GRID TAPS', style: T.label),
                      const SizedBox(height: 6),
                      for (final p in collected)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${p.handle} · ${p.tptxId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.mono(11, w: T.w600),
                                ),
                              ),
                              Text(
                                '+${_peso(p.amount)}',
                                style: T.mono(11.5,
                                    w: T.w700, color: T.tealPressed),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Btn(
                width: double.infinity,
                disabled: perPerson <= 0 || collected.length >= targetCount,
                onTap: () async {
                  final res = await Navigator.of(context, rootNavigator: true)
                      .push<Map<String, dynamic>>(
                    PageRouteBuilder(
                      opaque: false,
                      pageBuilder: (_, a, _) => FadeTransition(
                        opacity: a,
                        child: _NfcCardTransferStage(
                          mode: 'receive',
                          cardHandle: '@friend',
                          cardUid: NfcService.kDefaultUid,
                          counterparty: '${user.displayHandle} · Tap-to-Split',
                          amount: perPerson,
                          note: 'Split $people ways',
                          userEmail: user.email,
                          cardId: user.cardId,
                          accountSlot: user.activeAccountSlot,
                          currentBalance: user.balance,
                          singleTapAutoLock: user.singleTapAutoLock,
                        ),
                      ),
                    ),
                  );
                  if (res != null && res['success'] == true && mounted) {
                    final claimedAmt =
                        (res['amount'] as num?)?.toDouble() ?? perPerson;
                    final senderHandle =
                        (res['senderHandle'] as String?) ?? '@friend';
                    final tptxId = (res['tptxId'] as String?) ??
                        TapatanCardWalletCodec.encodeTptxId(
                          TapatanCardWalletCodec.generateRandomTxId(),
                        );
                    final gen = ref.read(generationalPrefsProvider);
                    final activeCard = ref.read(userProvider).activeCard;
                    await ref
                        .read(userProvider.notifier)
                        .recordOfflineTransferClaimed(
                          tptxId: tptxId,
                          amount: claimedAmt,
                          senderHandle: senderHandle,
                          cardId: res['cardId'] as String?,
                          cardUid: res['uid'] as String?,
                          workspace: gen.workspaceMode.name,
                          category: 'Tap-to-Split',
                          cardUsed: activeCard?.provider ?? 'Tapat Smart Card',
                        );
                    if (ctx.mounted) {
                      setModal(() {
                        collected.add(
                          SplitParticipant(
                            handle: senderHandle,
                            amount: claimedAmt,
                            tptxId: tptxId,
                          ),
                        );
                      });
                    }
                    if (mounted) {
                      showToast(
                        context,
                        'Split collected · ${_peso(claimedAmt)} from $senderHandle',
                      );
                    }
                  }
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.nfc, size: 17),
                    SizedBox(width: 8),
                    Text('Tap Friend\'s Card to Collect'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openWorkspaceToolsSheet(UserState user) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (sheetCtx, modalRef, _) {
          final genPrefs = modalRef.watch(generationalPrefsProvider);
          final express = genPrefs.expressTransit;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
            ),
            child: Glass(
              kind: GlassKind.strong,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(sheetCtx).padding.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: T.slate300,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Workspace & Tools',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(17, w: T.w800)),
                            Text(
                              'Mode, express slot & offline split kept off Home',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.text(11.5, color: T.inkSubtle),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassIconBtn(
                        icon: LucideIcons.x,
                        onTap: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ],
                  ),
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
                              onTap: () => modalRef
                                  .read(generationalPrefsProvider.notifier)
                                  .setWorkspaceMode(item.$1),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 9),
                                decoration: BoxDecoration(
                                  color: genPrefs.workspaceMode == item.$1
                                      ? Colors.white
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
                                              ? (item.$1 ==
                                                      WorkspaceMode.business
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
                                          color:
                                              genPrefs.workspaceMode == item.$1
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
                  const SizedBox(height: 12),
                  PressScale(
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _openExpressTransitSheet(user);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: express.enabled ? T.tealPale : T.trackBg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: ShipbitsMonoIcon(
                                name: MonoIconName.touch,
                                size: 17,
                                active: express.enabled,
                                primaryColor: express.enabled
                                    ? T.tealPressed
                                    : T.inkMuted,
                                accentColor: T.tealMint,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Express Gate',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(13, w: T.w700),
                                ),
                                Text(
                                  express.enabled
                                      ? '${_peso(express.remaining)} left · Cap ${_peso(express.capAmount)}'
                                      : 'Configure zero-PIN micro transit slot',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(11, color: T.inkSubtle),
                                ),
                              ],
                            ),
                          ),
                          const Icon(LucideIcons.chevronRight,
                              size: 16, color: T.inkSubtle),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  PressScale(
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      _openTapToSplitSheet(user);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: T.skyPale,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: ShipbitsMonoIcon(
                                name: MonoIconName.send,
                                size: 17,
                                active: true,
                                primaryColor: T.skyDeep,
                                accentColor: T.skyLight,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tap-to-Split',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(13, w: T.w700),
                                ),
                                Text(
                                  'Collect shares via offline card tokens',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(11, color: T.inkSubtle),
                                ),
                              ],
                            ),
                          ),
                          const Icon(LucideIcons.chevronRight,
                              size: 16, color: T.inkSubtle),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final cardMeta = ref.watch(walletCardMetaProvider);
    final leather = ref.watch(walletLeatherProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final isBusiness = genPrefs.workspaceMode == WorkspaceMode.business;
    final express = genPrefs.expressTransit;
    final walletCards = resolveWalletCards(user, cardMeta);
    final activeIdx = resolveActiveCardIndex(walletCards, user.activeCardId);
    final activeCard = walletCards[activeIdx];
    final holderUpper = user.name.trim().isNotEmpty
        ? user.name.trim().toUpperCase()
        : (activeCard.raw.holderName.trim().isNotEmpty &&
                activeCard.raw.holderName.trim().toLowerCase() != 'richard'
            ? activeCard.raw.holderName.trim().toUpperCase()
            : 'TAPAT MEMBER');
    final firstName =
        user.name.trim().isNotEmpty ? user.name.trim().split(' ').first : 'Member';
    final armed = user.cardArmed;
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final displayArmedSecs = armed
        ? (user.cardActiveUntilEpoch > 0
            ? (user.cardActiveUntilEpoch - nowEpoch).clamp(0, 300)
            : _armedSecsLeft)
        : 300;
    final pendingOrder = user.sarePendingOrder;

    final filtered = user.transactions.where((t) {
      if (_filter == 'all') return true;
      if (_filter == 'cashin') return t.amount > 0;
      if (_filter == 'sare') return t.name.toLowerCase().contains('sar-e');
      if (_filter == 'nfc') return t.type == 'nfc';
      return true;
    }).toList();

    final weeklySpend = user.totalExpenses;
    final limitPct = (weeklySpend / 5000.0).clamp(0.0, 1.0);

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, T.navBottomPad),
      children: [
        // Header matching HomeScreen.tsx
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TapatanLogo(
                    size: TapatanLogoSize.sm,
                    color: T.ink,
                    accent: T.teal,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_greeting()}, $firstName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.text(11.5, color: T.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                GlassIconBtn(
                  icon: LucideIcons.lockKeyhole,
                  monoIcon: MonoIconName.lock,
                  size: 30,
                  iconSize: 13.5,
                  color: T.inkMuted,
                  onTap: widget.onLockSession ??
                      () => showToast(context, 'Tap lock on main shell'),
                ),
                const SizedBox(width: 6),
                Stack(
                  children: [
                    GlassIconBtn(
                      icon: LucideIcons.bell,
                      monoIcon: MonoIconName.bell,
                      monoTrigger: _bellTrigger,
                      size: 30,
                      iconSize: 13.5,
                      color: T.inkMuted,
                      onTap: () {
                        setState(() => _bellTrigger++);
                        showToast(
                          context,
                          user.cardRevoked
                              ? 'Smart card is currently blocked'
                              : 'Account protection active · No alerts',
                        );
                      },
                    ),
                    if (user.cardRevoked)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 4.5,
                          height: 4.5,
                          decoration: const BoxDecoration(
                            color: T.amber500,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 6),
                PressScale(
                  onTap: () => widget.onNavigateTab?.call('profile'),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: T.btnLiquidGradient,
                      boxShadow: T.pillShadow,
                    ),
                    child: Text(
                      user.initials,
                      style: T.text(12, w: T.w800, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Calm Status & Workspace Strip + MagSafe Single-Card Hero Wallet
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: PressScale(
                  onTap: () => _openWorkspaceToolsSheet(user),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                      color: armed
                          ? T.tealPale
                          : Colors.white.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: armed
                            ? T.op(T.tealBright, .35)
                            : Colors.white.withValues(alpha: 0.9),
                      ),
                      boxShadow: T.pillShadow,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: armed ? T.tealBright : T.skyDeep,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: ShipbitsWordRoll(
                            text: armed
                                ? '${isBusiness ? 'Business' : 'Personal'} · Active ${_mmss(displayArmedSecs)}'
                                : '${isBusiness ? 'Business' : 'Personal'} · Ready${express.enabled ? ' · Express' : ''}',
                            style: T.mono(
                              10.2,
                              w: T.w700,
                              color: armed ? T.tealPressed : T.ink,
                            ).copyWith(letterSpacing: 0.35),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          LucideIcons.chevronDown,
                          size: 13,
                          color: armed ? T.tealPressed : T.inkSub,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => widget.onNavigateTab?.call('cards'),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'All cards',
                        style: T.text(11.5, w: T.w700, color: T.skyDeep),
                      ),
                      const SizedBox(width: 2),
                      const Icon(LucideIcons.chevronRight,
                          size: 14, color: T.skyDeep),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ShipbitsWallet(
          selectedIndex: 0,
          armed: armed,
          leather: leather,
          showLeatherPicker: false,
          singleCardHero: true,
          animateFromHero: true,
          onLeatherChanged: (f) =>
              ref.read(walletLeatherProvider.notifier).setFinish(f),
          onSelectCard: (_) {},
          onTapSelected: () {
            if (armed) {
              widget.onOpenOverlay?.call('nfc');
            } else {
              widget.onArmCard?.call();
            }
          },
          cards: [
            ShipbitsWalletItem(
              id: activeCard.ui.id,
              label: activeCard.ui.name,
              last4: activeCard.ui.num.length >= 4
                  ? activeCard.ui.num.substring(activeCard.ui.num.length - 4)
                  : activeCard.ui.num,
              builder: (_) {
                if (activeCard.ui.physical) {
                  return TapatCard3D(
                    heroTag: kHeroCardTag,
                    handle: user.displayHandle,
                    holder: holderUpper,
                    cardNumber: activeCard.ui.num,
                    forgedPads: 6,
                    litPads: 6,
                    hardwareInteraction: armed,
                    nfcActive: armed,
                    armed: armed,
                    badge: armed ? 'READY · TAPAT LIVE' : null,
                    interactive: false,
                  );
                }
                return Hero(
                  tag: kHeroCardTag,
                  child: ui_card.CardFace(
                    card: activeCard.ui,
                    holder: holderUpper,
                  ),
                );
              },
            ),
          ],
          pocketOverlay: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _hideBalance = !_hideBalance),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Wallet balance',
                            style: T.text(
                              11.5,
                              w: T.w600,
                              color: T.inkSub,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            _hideBalance ? LucideIcons.eyeOff : LucideIcons.eye,
                            size: 13.5,
                            color: T.inkSub,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: _hideBalance
                          ? Text(
                              '₱ ••••••',
                              style: T.text(
                                26,
                                w: T.w800,
                                color: T.ink,
                              ).copyWith(
                                letterSpacing: -0.8,
                                height: 1.05,
                              ),
                            )
                          : ShipbitsRollingNumber(
                              text: _peso(user.balance),
                              style: T.text(
                                26,
                                w: T.w800,
                                color: T.ink,
                              ).copyWith(
                                letterSpacing: -0.8,
                                height: 1.05,
                              ),
                            ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      armed
                          ? 'TAP ACTIVE CARD TO PAY'
                          : '${isBusiness ? 'BIZ · ' : ''}${activeCard.ui.name.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.mono(
                        9.2,
                        w: T.w700,
                        color: armed ? T.tealPressed : T.inkSub,
                      ).copyWith(letterSpacing: 0.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PressScale(
                scale: .90,
                onTap: () {
                  if (armed) {
                    widget.onOpenOverlay?.call('nfc');
                  } else {
                    _openCashInSheet();
                  }
                },
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.72),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.92),
                      width: 1.2,
                    ),
                    boxShadow: T.pillShadow,
                  ),
                  child: Icon(
                    armed ? LucideIcons.nfc : LucideIcons.plus,
                    color: armed ? T.tealPressed : T.ink,
                    size: 19,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Arm / Tap to Pay Primary Action Strip
        if (!armed)
          Btn(
            width: double.infinity,
            onTap: widget.onArmCard,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShipbitsMonoIcon(
                  name: MonoIconName.touch,
                  size: 18,
                  active: false,
                  primaryColor: Colors.white,
                  accentColor: T.tealMint,
                ),
                SizedBox(width: 6),
                Text('Tap to Activate Card'),
              ],
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: Btn(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onTap: () => widget.onOpenOverlay?.call('nfc'),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ShipbitsMonoIcon(
                          name: MonoIconName.touch,
                          size: 18,
                          active: true,
                          primaryColor: Colors.white,
                          accentColor: T.tealMint,
                        ),
                        SizedBox(width: 6),
                        Text('Tap to Pay'),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              HoldButton(
                variant: BtnVariant.glass,
                holdMs: 750,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onConfirm: () {
                  ref.read(userProvider.notifier).disarmCard();
                  showToast(context, 'Tapat tucked into wallet');
                },
                onShortTap: () =>
                    showToast(context, 'Hold to tuck card into wallet'),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Hold · Tuck'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),

        // 4 Quick Actions
        Row(
          children: [
            _QuickActionTile(
              icon: LucideIcons.receive,
              monoIcon: MonoIconName.archive,
              label: 'Receive',
              bg: T.tealPale,
              fg: T.teal,
              onTap: () => _openReceiveSheet(user),
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.send,
              monoIcon: MonoIconName.send,
              label: 'Send',
              bg: T.skyPale,
              fg: T.skyDeep,
              onTap: () => _openSendSheet(user),
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.banknote,
              monoIcon: MonoIconName.wallet,
              label: 'Cash In',
              bg: T.cyanPale,
              fg: T.cyan600,
              onTap: _openCashInSheet,
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.scanLine,
              monoIcon: MonoIconName.camera,
              label: 'Scan QR',
              bg: T.bluePale,
              fg: T.blueText,
              onTap: () => _openQrSheet(user),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Two-Up Summary Cards (Dual Shield + Spent · Recent)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PressScale(
                  onTap: _openSecurityScreen,
                  child: Glass(
                    radius: 24,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text('Dual Shield',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(11,
                                      w: T.w600, color: T.inkMuted)),
                            ),
                            const SizedBox(width: 4),
                            const ShipbitsMonoIcon(
                              name: MonoIconName.key,
                              size: 17,
                              active: true,
                              primaryColor: T.teal,
                              accentColor: T.tealMint,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('99.1%', style: T.text(19, w: T.w800)),
                        const SizedBox(height: 2),
                        Text('JCOP4 + CNN-LSTM',
                            style: T.text(10.5, color: T.inkSubtle)),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            height: 6,
                            color: T.trackBg,
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 52,
                                  child: ColoredBox(color: T.teal),
                                ),
                                SizedBox(width: 2),
                                Expanded(
                                  flex: 44,
                                  child: ColoredBox(color: T.skyDeep),
                                ),
                                Spacer(flex: 4),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PressScale(
                  onTap: () => widget.onNavigateTab?.call('analytics'),
                  child: Glass(
                    radius: 24,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text('Spent · Recent',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.text(11,
                                      w: T.w600, color: T.inkMuted)),
                            ),
                            const SizedBox(width: 4),
                            const ShipbitsMonoIcon(
                              name: MonoIconName.layers,
                              size: 17,
                              active: true,
                              primaryColor: T.skyDeep,
                              accentColor: T.skyLight,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _peso(weeklySpend),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.text(19, w: T.w800),
                        ),
                        const SizedBox(height: 2),
                        Text('of ₱5,000 limit',
                            style: T.text(10.5, color: T.inkSubtle)),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            height: 6,
                            color: T.trackBg,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: limitPct.clamp(0.06, 1.0),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: T.btnLiquidGradient,
                                  ),
                                ),
                              ),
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

        // Pending Sar-E Order
        if (pendingOrder != null) ...[
          const SizedBox(height: 16),
          Glass(
            kind: GlassKind.tint,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: T.pillShadow,
                  ),
                  child: const Icon(LucideIcons.shoppingBasket,
                      color: T.teal, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Pending Sar-E order',
                          style: T.text(11, w: T.w600, color: T.inkSub)),
                      Text(
                        _peso(pendingOrder.totalAmount),
                        style: T.text(17, w: T.w800),
                      ),
                    ],
                  ),
                ),
                Btn.text(
                  'Pay with Card',
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onTap: () => widget.onOpenOverlay?.call('nfc'),
                ),
              ],
            ),
          ),
        ],

        // Unclaimed Offline Card Transfers (Escrow + Reclaim)
        for (final escrowed in user.escrowedVouchers) ...[
          const SizedBox(height: 12),
          Glass(
            kind: GlassKind.tint,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: T.amberPale,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    LucideIcons.nfc,
                    color: T.amberText,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Card Escrow · ${_peso(escrowed.amount)}',
                        style: T.text(13, w: T.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${escrowed.tptxId} · For ${escrowed.recipientLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.mono(10.5, color: T.inkSub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Btn.text(
                  'Reclaim',
                  variant: BtnVariant.glass,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  onTap: () => _openReclaimStage(user, escrowed),
                ),
              ],
            ),
          ),
        ],

        // Recent Activity Ledger
        const SizedBox(height: 20),
        SectionHeader(
          'Recent activity',
          trailing: Text(
            '${filtered.length} items',
            style: T.text(11, w: T.w600, color: T.inkSubtle),
          ),
        ),
        Builder(builder: (_) {
          const filterKeys = ['all', 'nfc', 'sare', 'cashin'];
          const filterLabels = ['All', 'NFC Tap', 'Sar-E', 'Cash In'];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ShipbitsGooTabs(
              labels: filterLabels,
              selectedIndex: math.max(0, filterKeys.indexOf(_filter)),
              onChanged: (i) => setState(() => _filter = filterKeys[i]),
            ),
          );
        }),
        Glass(
          padding: EdgeInsets.zero,
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'No transactions yet',
                      style: T.text(12.5, color: T.inkFaint),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      if (i > 0)
                        const Divider(height: 1, thickness: 1, color: T.divider),
                      _TransactionTile(
                        tx: filtered[i],
                        peso: _peso,
                        workspace: genPrefs.effectiveWorkspaceFor(filtered[i]),
                        onTap: () => showDigitalReceiptSheet(
                          context,
                          ref,
                          filtered[i],
                          user,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final MonoIconName? monoIcon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    this.monoIcon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PressScale(
        scale: .94,
        onTap: onTap,
        child: Glass(
          radius: 22,
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: monoIcon != null
                    ? Center(
                        child: ShipbitsMonoIcon(
                          name: monoIcon!,
                          size: 20,
                          active: true,
                          primaryColor: fg,
                          accentColor: fg.withValues(alpha: 0.48),
                        ),
                      )
                    : Icon(icon, color: fg, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.text(10.5, w: T.w700, color: T.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final TransactionData tx;
  final String Function(double) peso;
  final String workspace;
  final VoidCallback? onTap;

  const _TransactionTile({
    required this.tx,
    required this.peso,
    this.workspace = 'personal',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pos = tx.amount > 0;
    final isSare = tx.name.toLowerCase().contains('sar-e');
    final tileBg = pos ? T.tealPale : (isSare ? T.skyPale : T.inputFill);
    final tileFg = pos ? T.teal : (isSare ? T.skyDeep : T.inkMid);
    final monoIcon = isSare
        ? MonoIconName.package
        : (pos ? MonoIconName.archive : MonoIconName.send);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: ShipbitsMonoIcon(
                  name: monoIcon,
                  size: 18,
                  active: true,
                  primaryColor: tileFg,
                  accentColor: tileFg.withValues(alpha: 0.45),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tx.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.text(13, w: T.w700),
                        ),
                      ),
                      if (workspace == 'business') ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: T.skyPale,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'BIZ',
                            style: T.mono(8.5, w: T.w700, color: T.skyText),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${tx.time} · Tap for e-OR',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.text(11, color: T.inkSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${pos ? '+' : ''}${peso(tx.amount)}',
              style: T.text(13, w: T.w800, color: pos ? T.teal : T.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive NFC Send / Receive / Reclaim card transfer stage.
class _NfcCardTransferStage extends StatefulWidget {
  final String mode; // 'send' | 'receive' | 'reclaim'
  final String cardHandle;
  final String cardUid;
  final String counterparty;
  final double amount;
  final String? note;
  final String mac;
  final String? userEmail;
  final String? cardId;
  final int accountSlot;
  final double currentBalance;
  final bool singleTapAutoLock;
  final String? expectedTptxId;

  const _NfcCardTransferStage({
    required this.mode,
    required this.cardHandle,
    required this.cardUid,
    required this.counterparty,
    required this.amount,
    this.note,
    this.mac = 'TM•8F2A•9000',
    this.userEmail,
    this.cardId,
    this.accountSlot = 0,
    this.currentBalance = 0.0,
    this.singleTapAutoLock = false,
    this.expectedTptxId,
  });

  @override
  State<_NfcCardTransferStage> createState() => _NfcCardTransferStageState();
}

class _NfcCardTransferStageState extends State<_NfcCardTransferStage> {
  String _phase = 'ready'; // ready | transferring | error | done
  int _packetIdx = 0;
  double _dragDy = 0;
  Timer? _stepTimer;
  String _errorMsg = '';
  Map<String, dynamic>? _resultMap;

  bool get _isSend => widget.mode == 'send';
  bool get _isReceive => widget.mode == 'receive';
  bool get _isReclaim => widget.mode == 'reclaim';

  @override
  void dispose() {
    _stepTimer?.cancel();
    NfcService.stopSession();
    super.dispose();
  }

  Future<void> _triggerTransfer() async {
    if (_phase == 'transferring' || _phase == 'done') return;
    _stepTimer?.cancel();
    setState(() {
      _phase = 'transferring';
      _packetIdx = 0;
      _dragDy = 0;
      _errorMsg = '';
    });

    final hasAccountContext =
        widget.userEmail != null && widget.userEmail!.trim().isNotEmpty;

    if (!hasAccountContext) {
      setState(() {
        _phase = 'error';
        _errorMsg = 'Sign in to your account to transfer with NFC.';
      });
      return;
    }

    _stepTimer = Timer.periodic(const Duration(milliseconds: 520), (t) {
      if (!mounted || _phase != 'transferring') {
        t.cancel();
        return;
      }
      if (_packetIdx < 2) {
        setState(() => _packetIdx++);
      }
    });

    Map<String, dynamic> res;
    try {
      if (_isSend) {
        res = await NfcService.loadOfflineTransferToCard(
          cardId: (widget.cardId != null && widget.cardId!.isNotEmpty)
              ? widget.cardId!
              : NfcService.kDefaultCardId,
          email: widget.userEmail!,
          handle: widget.cardHandle,
          balanceAfterEscrow:
              (widget.currentBalance - widget.amount).clamp(0.0, double.infinity),
          transferAmount: widget.amount,
          accountSlot: widget.accountSlot,
          singleTapAutoLock: widget.singleTapAutoLock,
        );
      } else if (_isReceive) {
        res = await NfcService.claimOfflineTransferFromCard(
          receiverEmail: widget.userEmail!,
          receiverHandle: widget.counterparty,
        );
      } else {
        res = await NfcService.reclaimOfflineTransferFromCard(
          ownerEmail: widget.userEmail!,
          ownerHandle: widget.cardHandle,
          currentBalance: widget.currentBalance,
          expectedTptxId: widget.expectedTptxId,
        );
      }
    } catch (e) {
      res = {'success': false, 'error': humanizeError(e.toString())};
    }

    _stepTimer?.cancel();
    if (!mounted) return;

    if (res['success'] == true) {
      setState(() {
        _packetIdx = 3;
        _resultMap = res;
        _phase = 'done';
      });
    } else {
      setState(() {
        _phase = 'error';
        _errorMsg = humanizeError(
          (res['error'] as String?) ?? 'Could not complete card transfer.',
        );
      });
    }
  }

  String _peso(double amount) {
    final abs = amount.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '₱$intPart.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final activeAmt =
        (_resultMap?['amount'] as num?)?.toDouble() ?? widget.amount;
    final activeSenderHandle =
        (_resultMap?['senderHandle'] as String?) ?? widget.cardHandle;
    final activeTptx = (_resultMap?['tptxId'] as String?) ??
        widget.expectedTptxId ??
        'SEALED';
    final amountDisplay = (_isReceive && activeAmt <= 0)
        ? 'Open amount'
        : _peso(activeAmt);
    final packets = [
      ('Card Identity', widget.cardHandle),
      (
        'Transfer Details',
        '$amountDisplay${widget.note != null ? ' · ${widget.note}' : ''}'
      ),
      ('Card Seal', 'Signed offline token · $activeTptx'),
    ];

    final title = _isSend
        ? 'NFC Card Send'
        : _isReclaim
            ? 'Reclaim Card Escrow'
            : 'NFC Card Receive';

    return Material(
      type: MaterialType.transparency,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: ColoredBox(
          color: const Color(0xF5F2F7F9),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OFFLINE CARD TRANSFER',
                            style: T.mono(10, w: T.w700, color: T.skyDeep)
                                .copyWith(letterSpacing: 1.5),
                          ),
                          const SizedBox(height: 2),
                          Text(title, style: T.text(20, w: T.w800)),
                        ],
                      ),
                      GlassIconBtn(
                        icon: LucideIcons.x,
                        onTap: () {
                          NfcService.stopSession();
                          Navigator.of(context).pop(null);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Glass(
                    radius: 24,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: _phase == 'done'
                                ? T.tealPale
                                : _phase == 'error'
                                    ? const Color(0x1AE11D48)
                                    : T.skyPale,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _phase == 'done'
                                ? LucideIcons.check
                                : _phase == 'error'
                                    ? LucideIcons.alertCircle
                                    : LucideIcons.nfcPhone,
                            color: _phase == 'done'
                                ? T.teal
                                : _phase == 'error'
                                    ? const Color(0xFFBE123C)
                                    : T.skyDeep,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isSend
                                    ? 'RECEIVER TARGET'
                                    : _isReclaim
                                        ? 'ESCROWED ON CARD'
                                        : 'YOUR NFC WALLET',
                                style: T.mono(
                                  9.5,
                                  w: T.w700,
                                  color: T.inkMuted,
                                ).copyWith(letterSpacing: 0.7),
                              ),
                              Text(
                                widget.counterparty,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(15, w: T.w800),
                              ),
                              Text(
                                _phase == 'ready'
                                    ? (_isSend
                                        ? 'Slide or tap your card to seal offline transfer'
                                        : _isReclaim
                                            ? 'Tap your card to reclaim funds'
                                            : 'Tap sender\'s card to verify & claim')
                                    : _phase == 'transferring'
                                        ? 'Hold card steady against the back of your phone…'
                                        : _phase == 'error'
                                            ? 'Transfer not completed'
                                            : 'Transfer verified',
                                style: T.text(
                                  11.5,
                                  w: T.w600,
                                  color: _phase == 'error'
                                      ? const Color(0xFFBE123C)
                                      : T.teal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_phase == 'ready') ...[
                              const Icon(LucideIcons.chevronUp,
                                  color: T.skyDeep, size: 22),
                              Text(
                                'SLIDE CARD UP OR TAP',
                                style: T.mono(10, w: T.w700, color: T.skyDeep)
                                    .copyWith(letterSpacing: 1.4),
                              ),
                              const SizedBox(height: 12),
                              Glass(
                                kind: GlassKind.pill,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isSend
                                          ? LucideIcons.send
                                          : LucideIcons.receive,
                                      size: 14,
                                      color: _isSend ? T.skyDeep : T.teal,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      amountDisplay,
                                      style: T.text(12.5, w: T.w700),
                                    ),
                                    if (widget.note != null)
                                      Text(
                                        ' · ${widget.note}',
                                        style: T.text(12, color: T.inkSubtle),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onVerticalDragUpdate: (d) {
                                  setState(() {
                                    _dragDy =
                                        (_dragDy + d.delta.dy).clamp(-90.0, 12.0);
                                  });
                                },
                                onVerticalDragEnd: (d) {
                                  if (_dragDy < -36 ||
                                      (d.primaryVelocity ?? 0) < -240) {
                                    _triggerTransfer();
                                  } else {
                                    setState(() => _dragDy = 0);
                                  }
                                },
                                onTap: _triggerTransfer,
                                child: Transform.translate(
                                  offset: Offset(0, _dragDy),
                                  child: CardNfcScanStage(
                                    state: _dragDy < -12
                                        ? CardScanState.scanning
                                        : CardScanState.idle,
                                    handle: widget.cardHandle,
                                    litPads: 6,
                                    maxCardWidth: 280,
                                    badge: _isSend
                                        ? 'OUTGOING TRANSFER'
                                        : _isReclaim
                                            ? 'RECLAIM FUNDS'
                                            : 'READY TO RECEIVE',
                                    onTapCard: _triggerTransfer,
                                  ),
                                ),
                              ),
                            ] else if (_phase == 'transferring') ...[
                              CardNfcScanStage(
                                state: CardScanState.scanning,
                                handle: widget.cardHandle,
                                compact: true,
                                maxCardWidth: 256,
                                badge: 'SCANNING CARD',
                              ),
                              const SizedBox(height: 10),
                              Glass(
                                radius: 22,
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < packets.length; i++) ...[
                                      if (i > 0)
                                        const Divider(
                                            height: 1,
                                            thickness: 1,
                                            color: T.divider),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16, vertical: 11),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    packets[i].$1,
                                                    style: T.text(10.5,
                                                        w: T.w600,
                                                        color: T.inkSubtle),
                                                  ),
                                                  Text(
                                                    packets[i].$2,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: T.mono(11.5,
                                                        w: T.w700),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              LucideIcons.checkCircle,
                                              size: 20,
                                              color: _packetIdx > i
                                                  ? T.teal
                                                  : T.slate300,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ] else if (_phase == 'error') ...[
                              CardNfcScanStage(
                                state: CardScanState.retry,
                                handle: widget.cardHandle,
                                compact: true,
                                maxCardWidth: 250,
                                statusLabel: _errorMsg.isNotEmpty
                                    ? _errorMsg
                                    : 'Hold your card flat against the phone and try again.',
                              ),
                            ] else ...[
                              Glass(
                                radius: 26,
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: const BoxDecoration(
                                        color: T.tealPale,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.checkCircle,
                                        color: T.teal,
                                        size: 32,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _isSend
                                          ? 'Loaded for ${widget.counterparty}'
                                          : _isReclaim
                                              ? 'Reclaimed from Card'
                                              : 'Claimed from $activeSenderHandle',
                                      style: T.text(12,
                                          w: T.w600, color: T.inkMuted),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${_isSend ? '-' : '+'}${_peso(activeAmt)}',
                                      style: T.text(
                                        32,
                                        w: T.w800,
                                        color: _isSend ? T.ink : T.teal,
                                      ).copyWith(letterSpacing: -0.9),
                                    ),
                                    if (widget.note != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          '"${widget.note}"',
                                          style: T.text(12, color: T.inkSub),
                                        ),
                                      ),
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.only(top: 12),
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          top: BorderSide(color: T.divider),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('Offline Token',
                                              style: T.text(11,
                                                  w: T.w600,
                                                  color: T.inkSubtle)),
                                          Text(activeTptx,
                                              style: T.mono(11,
                                                  w: T.w700, color: T.teal)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_phase == 'ready')
                    Btn(
                      width: double.infinity,
                      onTap: _triggerTransfer,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(LucideIcons.nfc, size: 17),
                          const SizedBox(width: 8),
                          Text(_isSend
                              ? 'Tap Card to Load Transfer'
                              : _isReclaim
                                  ? 'Tap Card to Reclaim'
                                  : 'Tap Sender Card to Receive'),
                        ],
                      ),
                    )
                  else if (_phase == 'error')
                    Btn.text(
                      'Retry NFC Tap',
                      width: double.infinity,
                      onTap: _triggerTransfer,
                    )
                  else if (_phase == 'done')
                    Btn.text(
                      'Done',
                      width: double.infinity,
                      onTap: () => Navigator.of(context).pop(_resultMap),
                    )
                  else
                    Btn.text(
                      'Cancel',
                      variant: BtnVariant.glass,
                      width: double.infinity,
                      onTap: () {
                        NfcService.stopSession();
                        Navigator.of(context).pop(null);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
