import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/card_wallet_protocol.dart';
import '../services/nfc_service.dart';
import '../services/offline_voucher_ledger.dart';
import '../ui/card_face.dart' as ui_card;
import '../ui/motion.dart';
import '../ui/tapatan_brand.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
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
          setState(() => _armedSecsLeft = left);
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
    final ctrl = TextEditingController(text: '500');
    double amt = 500;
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
                ref
                    .read(userProvider.notifier)
                    .topUp(amt, source: 'Cash In · Partner Outlet');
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
    final toCtrl = TextEditingController(text: 'Nearby NFC');
    final amtCtrl = TextEditingController(text: '250');
    final noteCtrl = TextEditingController(text: 'Lunch');
    const presets = [100, 250, 500, 1000];
    const recipients = ['Nearby NFC', '@andres', '@juan'];
    const notes = ['Lunch', 'Pamasahe', 'Split bill'];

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
                hint: '@andres or juan@email.com',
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
                hint: 'Pamasahe',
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
                    await ref
                        .read(userProvider.notifier)
                        .recordOfflineTransferLoaded(
                          voucher: voucher,
                          recipientLabel: dest,
                        );
                    if (mounted) {
                      showToast(
                        context,
                        'Loaded ${_peso(n)} ($tptxId) onto JCOP4 card',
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
    final amtCtrl = TextEditingController(text: '250');
    final noteCtrl = TextEditingController(text: 'Coffee');
    const presets = [100, 250, 500, 1000];

    showAppSheet(
      context,
      title: 'Receive via NFC Card',
      child: StatefulBuilder(
        builder: (ctx, setModal) {
          final parsedAmt = double.tryParse(amtCtrl.text.trim()) ?? 0;
          final effectiveAmt = mode == 'open' ? 350.0 : parsedAmt;
          final effectiveNote =
              mode == 'open' ? 'Dinner split' : noteCtrl.text.trim();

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
                  hint: 'Coffee',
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
                      const SizedBox(height: 4),
                      Text(
                        'Your phone acts as an NFC reader. When the sender taps their JCOP4 card, their card transmits the handle, amount, note, and signed Turing MAC.',
                        style: T.text(12, color: T.inkSub, height: 1.45),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.only(top: 10),
                        decoration: const BoxDecoration(
                          border: Border(top: BorderSide(color: T.divider)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Demo incoming packet',
                                style: T.text(11.5, color: T.inkMuted)),
                            Text('@andres · ₱350.00',
                                style:
                                    T.mono(11.5, w: T.w700, color: T.teal)),
                          ],
                        ),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Receiving to',
                        style: T.text(11.5, color: T.inkMuted)),
                    Text(
                      '${user.displayHandle} · HCE Listener',
                      style: T.mono(11.5, w: T.w700, color: T.ink),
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
                    await ref
                        .read(userProvider.notifier)
                        .recordOfflineTransferClaimed(
                          tptxId: tptxId,
                          amount: claimedAmt,
                          senderHandle: senderHandle,
                          cardId: res['cardId'] as String?,
                          cardUid: res['uid'] as String?,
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
                          'Align the QR inside the frame',
                          style: T.text(12, color: T.skyPale),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Btn.text(
                'Simulate scan',
                variant: BtnVariant.glass,
                width: double.infinity,
                onTap: () {
                  Navigator.pop(ctx);
                  showToast(
                    context,
                    'Merchant QR detected · Aling Nena\'s',
                  );
                },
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final firstName =
        user.name.trim().isNotEmpty ? user.name.trim().split(' ').first : 'Maria';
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
                  color: T.skyText,
                  onTap: widget.onLockSession ??
                      () => showToast(context, 'Tap lock on main shell'),
                ),
                const SizedBox(width: 6),
                Stack(
                  children: [
                    GlassIconBtn(
                      icon: LucideIcons.bell,
                      color: T.ink,
                      onTap: () => showToast(
                        context,
                        'CNN-LSTM shield active · 0 threats',
                      ),
                    ),
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: T.tealBright,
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
        const SizedBox(height: 14),

        // Wallet Pocket Hero (stitched U-notch sleeve + sliding TapatCard3D)
        _WalletPocketHero(
          handle: user.displayHandle,
          holder: user.name.trim().isNotEmpty ? user.name.toUpperCase() : null,
          cardNumber: user.activeCard?.cardNumber ?? '4532 •••• •••• 8821',
          balance: _hideBalance ? null : user.balance,
          armed: armed,
          armedText: _mmss(displayArmedSecs),
          onToggleHide: () => setState(() => _hideBalance = !_hideBalance),
          onCardTap: () {
            if (armed) {
              widget.onOpenOverlay?.call('nfc');
            } else {
              widget.onArmCard?.call();
            }
          },
          onPlusTap: () {
            if (armed) {
              widget.onOpenOverlay?.call('nfc');
            } else {
              _openCashInSheet();
            }
          },
          onOpenCards: () => widget.onNavigateTab?.call('cards'),
        ),
        const SizedBox(height: 12),

        // Arm / Tap to Pay Primary Action Strip
        if (!armed)
          Btn(
            width: double.infinity,
            onTap: widget.onArmCard,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.nfc, size: 17),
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
                        Icon(LucideIcons.nfc, size: 17),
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
              label: 'Receive',
              bg: T.tealPale,
              fg: T.teal,
              onTap: () => _openReceiveSheet(user),
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.send,
              label: 'Send',
              bg: T.skyPale,
              fg: T.skyDeep,
              onTap: () => _openSendSheet(user),
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.banknote,
              label: 'Cash In',
              bg: T.cyanPale,
              fg: T.cyan600,
              onTap: _openCashInSheet,
            ),
            const SizedBox(width: 10),
            _QuickActionTile(
              icon: LucideIcons.scanLine,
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
                            const Icon(LucideIcons.shieldCheckAlt,
                                size: 18, color: T.teal),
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
                            const Icon(LucideIcons.trendingUp,
                                size: 18, color: T.skyDeep),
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
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in [
                ('all', 'All'),
                ('nfc', 'NFC Tap'),
                ('sare', 'Sar-E'),
                ('cashin', 'Cash In'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 12),
                  child: PressScale(
                    onTap: () => setState(() => _filter = f.$1),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _filter == f.$1 ? T.ink : Colors.white,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: _filter == f.$1 ? T.ink : T.surfaceBorder,
                        ),
                      ),
                      child: Text(
                        f.$2,
                        style: T.text(
                          12,
                          w: T.w600,
                          color: _filter == f.$1 ? Colors.white : T.inkMuted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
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
                      _TransactionTile(tx: filtered[i], peso: _peso),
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
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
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
                child: Icon(icon, color: fg, size: 20),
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

  const _TransactionTile({required this.tx, required this.peso});

  @override
  Widget build(BuildContext context) {
    final pos = tx.amount > 0;
    final isSare = tx.name.toLowerCase().contains('sar-e');
    final tileBg = pos ? T.tealPale : (isSare ? T.skyPale : T.inputFill);
    final tileFg = pos ? T.teal : (isSare ? T.skyDeep : T.inkMid);
    final icon = isSare
        ? LucideIcons.store
        : (pos ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight);

    return Padding(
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
            child: Icon(icon, size: 18, color: tileFg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.text(13, w: T.w700),
                ),
                const SizedBox(height: 2),
                Text(tx.time, style: T.text(11, color: T.inkSubtle)),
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
    );
  }
}

/// Interactive Stitched Ocean-Teal Wallet Pocket Hero (`HomeScreen.tsx` 1:1).
class _WalletPocketHero extends StatelessWidget {
  final String handle;
  final String? holder;
  final String cardNumber;
  final double? balance;
  final bool armed;
  final String armedText;
  final VoidCallback onToggleHide;
  final VoidCallback onCardTap;
  final VoidCallback onPlusTap;
  final VoidCallback onOpenCards;

  const _WalletPocketHero({
    required this.handle,
    required this.holder,
    required this.cardNumber,
    required this.balance,
    required this.armed,
    required this.armedText,
    required this.onToggleHide,
    required this.onCardTap,
    required this.onPlusTap,
    required this.onOpenCards,
  });

  String _formatBalance(double b) {
    final abs = b.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '${b < 0 ? '-' : ''}₱$intPart.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final stackStrips = [
      (
        const [Color(0xFF0284C7), Color(0xFF38BDF8)],
        armed ? 42.0 : 6.0,
        24.0,
      ),
      (
        const [Color(0xFF0891B2), Color(0xFF22D3EE)],
        armed ? 51.0 : 15.0,
        19.0,
      ),
      (
        const [Color(0xFF0D9488), Color(0xFF2DD4BF)],
        armed ? 60.0 : 24.0,
        14.0,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: armed ? T.tealPale : T.op(T.skyPale, .9),
                  borderRadius: BorderRadius.circular(99),
                  border: armed
                      ? Border.all(color: T.op(T.tealBright, .3))
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: armed ? T.tealBright : T.skyDeep,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      armed
                          ? 'TAPAT LIVE · $armedText'
                          : 'JCOP4 IN WALLET',
                      style: T.mono(
                        10.5,
                        w: T.w700,
                        color: armed ? T.tealPressed : T.skyText,
                      ).copyWith(letterSpacing: 0.6),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: onOpenCards,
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
            ],
          ),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 350.0;
          final cardW = math.max(200.0, w - 28.0);
          final cardH = cardW / 1.586;
          final sleeveH = w * (184.0 / 353.0);
          final cardBottom = armed ? (sleeveH - 18.0) : (sleeveH - cardH * 0.44);
          final stageH = math.max(
            sleeveH + 92.0,
            cardBottom + cardH + (armed ? 10.0 : 26.0),
          );

          return AnimatedContainer(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            height: stageH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Back interior pocket wall
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: sleeveH + (armed ? 34.0 : 48.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF0E4F65), Color(0xFF093548)],
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x5C0A384E),
                          blurRadius: 36,
                          spreadRadius: -14,
                          offset: Offset(0, 18),
                        ),
                      ],
                    ),
                  ),
                ),

                // Peeking stacked gradient strips behind JCOP4 card
                for (final strip in stackStrips)
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    left: strip.$3,
                    right: strip.$3,
                    bottom: sleeveH + (armed ? 10.0 : 28.0) - strip.$2,
                    height: 54,
                    child: GestureDetector(
                      onTap: onOpenCards,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(20)),
                          gradient: LinearGradient(colors: strip.$1),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1F071E2C),
                              blurRadius: 8,
                              offset: Offset(0, -2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Sliding 3D Obsidian JCOP4 Card
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 440),
                  curve: Curves.easeOutBack,
                  left: 14,
                  right: 14,
                  bottom: cardBottom,
                  child: TapatCard3D(
                    heroTag: kHeroCardTag,
                    handle: handle,
                    holder: holder,
                    cardNumber: cardNumber,
                    forgedPads: 6,
                    litPads: armed ? 6 : 0,
                    nfcActive: armed,
                    armed: armed,
                    badge: armed ? 'READY · TAPAT LIVE' : null,
                    onTap: onCardTap,
                  ),
                ),

                // Front Stitched Ocean-Teal Pocket Sleeve
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: sleeveH,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(painter: _WalletSleevePainter()),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 36, 22, 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GestureDetector(
                                        onTap: onToggleHide,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'Wallet balance',
                                              style: T.text(
                                                12,
                                                w: T.w500,
                                                color: T.white(.85),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Icon(
                                              balance == null
                                                  ? LucideIcons.eyeOff
                                                  : LucideIcons.eye,
                                              size: 14,
                                              color: T.white(.85),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          balance == null
                                              ? '₱ ••••••'
                                              : _formatBalance(balance!),
                                          style: T.text(
                                            30,
                                            w: T.w800,
                                            color: Colors.white,
                                          ).copyWith(
                                            letterSpacing: -0.9,
                                            height: 1.02,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        armed
                                            ? 'TAP LIFTED CARD TO PAY'
                                            : 'TAP CARD TO PULL OUT & ARM',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.mono(
                                          9.5,
                                          w: T.w600,
                                          color: T.white(.72),
                                        ).copyWith(letterSpacing: 0.7),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                PressScale(
                                  scale: .90,
                                  onTap: onPlusTap,
                                  child: Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: T.white(.22),
                                      border: Border.all(
                                          color: T.white(.42), width: 1),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x2E072230),
                                          blurRadius: 16,
                                          offset: Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      armed
                                          ? LucideIcons.nfc
                                          : LucideIcons.plus,
                                      color: Colors.white,
                                      size: 21,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _WalletSleevePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 353.0;
    final sy = size.height / 184.0;
    canvas.save();
    canvas.scale(sx, sy);

    final body = Path()
      ..moveTo(28, 0)
      ..lineTo(136.5, 0)
      ..arcToPoint(const Offset(147.7, 5.6),
          radius: const Radius.circular(14), clockwise: true)
      ..arcToPoint(const Offset(205.3, 5.6),
          radius: const Radius.circular(36), clockwise: false)
      ..arcToPoint(const Offset(216.5, 0),
          radius: const Radius.circular(14), clockwise: true)
      ..lineTo(325, 0)
      ..arcToPoint(const Offset(353, 28),
          radius: const Radius.circular(28), clockwise: true)
      ..lineTo(353, 156)
      ..arcToPoint(const Offset(325, 184),
          radius: const Radius.circular(28), clockwise: true)
      ..lineTo(28, 184)
      ..arcToPoint(const Offset(0, 156),
          radius: const Radius.circular(28), clockwise: true)
      ..lineTo(0, 28)
      ..arcToPoint(const Offset(28, 0),
          radius: const Radius.circular(28), clockwise: true)
      ..close();

    // Upward soft elevation shadow
    canvas.drawShadow(body, const Color(0x55072230), 10, true);

    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          const Offset(353, 184),
          const [
            Color(0xF70E8AA0),
            Color(0xFA0D9488),
            Color(0xFC0C6B82),
          ],
          const [0.0, 0.52, 1.0],
        ),
    );

    canvas.drawPath(
      body,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(176, 0),
          const Offset(176, 184),
          const [
            Color(0x47FFFFFF),
            Color(0x0AFFFFFF),
            Color(0x2E072230),
          ],
          const [0.0, 0.32, 1.0],
        ),
    );

    // Top specular edge highlight
    final spec = Path()
      ..moveTo(28, 0.6)
      ..lineTo(136.5, 0.6)
      ..arcToPoint(const Offset(147.22, 5.96),
          radius: const Radius.circular(13.4), clockwise: true)
      ..arcToPoint(const Offset(205.78, 5.96),
          radius: const Radius.circular(36.6), clockwise: false)
      ..arcToPoint(const Offset(216.5, 0.6),
          radius: const Radius.circular(13.4), clockwise: true)
      ..lineTo(325, 0.6);
    canvas.drawPath(
      spec,
      Paint()
        ..color = const Color(0x73FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Parallel inner 8px dashed stitch line
    final stitch = Path()
      ..moveTo(28, 8)
      ..lineTo(136.5, 8)
      ..arcToPoint(const Offset(141.3, 10.4),
          radius: const Radius.circular(6), clockwise: true)
      ..arcToPoint(const Offset(211.7, 10.4),
          radius: const Radius.circular(44), clockwise: false)
      ..arcToPoint(const Offset(216.5, 8),
          radius: const Radius.circular(6), clockwise: true)
      ..lineTo(325, 8)
      ..arcToPoint(const Offset(345, 28),
          radius: const Radius.circular(20), clockwise: true)
      ..lineTo(345, 156)
      ..arcToPoint(const Offset(325, 176),
          radius: const Radius.circular(20), clockwise: true)
      ..lineTo(28, 176)
      ..arcToPoint(const Offset(8, 156),
          radius: const Radius.circular(20), clockwise: true)
      ..lineTo(8, 28)
      ..arcToPoint(const Offset(28, 8),
          radius: const Radius.circular(20), clockwise: true)
      ..close();

    final stitchPaint = Paint()
      ..color = const Color(0x57FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    for (final metric in stitch.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final next = math.min(dist + 4.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, next), stitchPaint);
        dist += 8.5;
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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

  Future<void> _triggerTransfer({bool demoFallback = false}) async {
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

    if (demoFallback || !hasAccountContext) {
      _runDemoAnimation();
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
      res = {'success': false, 'error': 'NFC transfer error: $e'};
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
        _errorMsg =
            (res['error'] as String?) ?? 'JCOP4 offline card transfer failed.';
      });
    }
  }

  void _runDemoAnimation() {
    _stepTimer?.cancel();
    _stepTimer = Timer(const Duration(milliseconds: 420), () {
      if (!mounted || _phase != 'transferring') return;
      if (_packetIdx < 3) {
        setState(() => _packetIdx++);
        _runDemoAnimation();
      } else {
        final demoTptx = widget.expectedTptxId ??
            TapatanCardWalletCodec.encodeTptxId(
              TapatanCardWalletCodec.generateRandomTxId(),
            );
        setState(() {
          _resultMap = {
            'success': true,
            'tptxId': demoTptx,
            'amount': widget.amount,
            'senderHandle': widget.cardHandle,
            'uid': widget.cardUid,
            'cardId': widget.cardId ?? NfcService.kDefaultCardId,
            'simulated': true,
          };
          _phase = 'done';
        });
      }
    });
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
        'TPTX-SEALED';
    final packets = [
      ('Card Identity', '${widget.cardHandle} · ${widget.cardUid}'),
      (
        'Transfer Payload',
        '${_peso(activeAmt)}${widget.note != null ? ' · ${widget.note}' : ''}'
      ),
      ('App Seal (TPTX)', '$activeTptx · Turing Signed'),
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
                            'ISO 14443-4 · TCW2 OFFLINE',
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
                                    ? T.redPale
                                    : T.skyPale,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _phase == 'done'
                                ? LucideIcons.check
                                : _phase == 'error'
                                    ? LucideIcons.shieldAlert
                                    : LucideIcons.nfcPhone,
                            color: _phase == 'done'
                                ? T.teal
                                : _phase == 'error'
                                    ? T.red500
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
                                        : 'YOUR NFC READER',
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
                                        ? 'Slide or tap your card to seal offline voucher'
                                        : _isReclaim
                                            ? 'Tap your JCOP4 card to reclaim funds'
                                            : 'Tap sender\'s card to verify & claim')
                                    : _phase == 'transferring'
                                        ? 'Hold JCOP4 card steady · Turing 0x88 + 0xE2…'
                                        : _phase == 'error'
                                            ? 'Transfer not completed'
                                            : 'Transfer verified · 0x9000',
                                style: T.text(
                                  11.5,
                                  w: T.w600,
                                  color: _phase == 'error' ? T.red500 : T.teal,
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
                                      _peso(widget.amount),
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
                              const SizedBox(height: 12),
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
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 294),
                                    child: TapatCard3D(
                                      handle: widget.cardHandle,
                                      litPads: _dragDy < -12 ? 6 : 3,
                                      nfcActive: _dragDy < -12,
                                      badge: _isSend
                                          ? 'OUTGOING VOUCHER'
                                          : _isReclaim
                                              ? 'RECLAIM VOUCHER'
                                              : 'SENDER CARD',
                                      interactive: false,
                                      onTap: _triggerTransfer,
                                    ),
                                  ),
                                ),
                              ),
                            ] else if (_phase == 'transferring') ...[
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 264),
                                child: TapatCard3D(
                                  handle: widget.cardHandle,
                                  litPads: 6,
                                  nfcActive: true,
                                  armed: true,
                                  compact: true,
                                  badge: 'NFC APDU ACTIVE',
                                  interactive: false,
                                ),
                              ),
                              const SizedBox(height: 16),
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
                              Glass(
                                radius: 26,
                                padding: const EdgeInsets.all(22),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 56,
                                      height: 56,
                                      decoration: const BoxDecoration(
                                        color: T.redPale,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        LucideIcons.shieldAlert,
                                        color: T.red500,
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'JCOP4 Offline Transfer Failed',
                                      style: T.text(16, w: T.w800),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _errorMsg,
                                      textAlign: TextAlign.center,
                                      style: T.text(
                                        12.5,
                                        color: T.inkSub,
                                        height: 1.45,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    LinkText(
                                      'Use Demo Packet (No NFC Hardware)',
                                      onTap: () =>
                                          _triggerTransfer(demoFallback: true),
                                    ),
                                  ],
                                ),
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
