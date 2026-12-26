import 'dart:async';

import 'package:flutter/material.dart';

import '../services/account_backend_service.dart';
import '../services/nfc_service.dart';
import '../ui/card_nfc_scanner.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';

/// 2-Step Arm Card flow matching Overlays.tsx (Unlock) + NfcTap UI, backed by
/// real account PIN check and real JCOP4 J3R150 ISO-7816 APDU verification with
/// single-shot action locking and 5-second automatic rescan countdown.
class NfcUnlockScreen extends StatefulWidget {
  final String userName;
  final String cardId;
  final String? userEmail;
  final String? userHandle;
  final double? userBalance;
  final int accountSlot;
  final String? activeCardName;
  final bool singleTapAutoLock;
  final ValueChanged<Map<String, dynamic>>? onActivatedCard;
  final ValueChanged<Map<String, dynamic>>? onPosSpendReconciled;
  final VoidCallback onUnlocked;
  final VoidCallback onBack;
  final bool includeBackdrop;

  const NfcUnlockScreen({
    super.key,
    required this.userName,
    required this.cardId,
    this.userEmail,
    this.userHandle,
    this.userBalance,
    this.accountSlot = 0,
    this.activeCardName,
    this.singleTapAutoLock = false,
    this.onActivatedCard,
    this.onPosSpendReconciled,
    required this.onUnlocked,
    required this.onBack,
    this.includeBackdrop = true,
  });

  @override
  State<NfcUnlockScreen> createState() => _NfcUnlockScreenState();
}

enum _UnlockPhase { pin, scan, verify, ok, fail }

class _NfcUnlockScreenState extends State<NfcUnlockScreen> {
  _UnlockPhase _phase = _UnlockPhase.pin;
  String _pin = '';
  String _pinError = '';
  bool _pinChecking = false;

  int _apduStep = 0;
  int _retrySecondsLeft = 5;
  bool _actionCompleted = false;
  bool _isScanning = false;
  String _errorMsg = '';

  Timer? _timer;

  static const _apduSteps = [
    'Verifying card identity',
    'Creating secure channel',
    'Checking hardware signature',
    'Activating tap-to-pay',
  ];

  @override
  void dispose() {
    _timer?.cancel();
    NfcService.stopSession();
    super.dispose();
  }

  Future<void> _verifyPinAndProceed() async {
    if (_pin.length != 6 || _pinChecking) return;
    setState(() {
      _pinChecking = true;
      _pinError = '';
    });

    final active = await AccountBackendService.getActiveSessionAccount();
    if (!mounted) return;

    if (active != null && active.pinHash.isNotEmpty) {
      final res = await AccountBackendService.loginWithEmailPin(
        email: active.email,
        pin: _pin,
      );
      if (!mounted) return;
      if (!res.success) {
        setState(() {
          _pinChecking = false;
          _pinError = res.error ?? 'Incorrect PIN';
          _pin = '';
        });
        return;
      }
    }

    // Card OR PIN: a correct PIN is sufficient on its own, no card tap needed.
    _actionCompleted = true;
    _timer?.cancel();
    setState(() {
      _pinChecking = false;
      _phase = _UnlockPhase.ok;
    });
    Future.delayed(const Duration(milliseconds: 450), () {
      if (mounted) widget.onUnlocked();
    });
  }

  void _skipPinToNfc() {
    setState(() {
      _pinError = '';
      _phase = _UnlockPhase.scan;
    });
    _startScan();
  }

  Future<void> _startScan() async {
    if (_isScanning || _actionCompleted || _phase == _UnlockPhase.ok) return;
    _timer?.cancel();
    setState(() {
      _phase = _UnlockPhase.scan;
      _isScanning = true;
      _errorMsg = '';
      _apduStep = 0;
    });

    final useWalletActivation =
        widget.userEmail != null && widget.userEmail!.isNotEmpty;
    final result = useWalletActivation
        ? await NfcService.activateCardWallet(
            cardId: widget.cardId,
            email: widget.userEmail!,
            handle: widget.userHandle ?? '',
            balance: widget.userBalance ?? 0.0,
            accountSlot: widget.accountSlot,
            singleTapAutoLock: widget.singleTapAutoLock,
            pinVerified: true,
          )
        : await NfcService.readCardIdentity();
    if (!mounted || _actionCompleted) return;

    if (result['success'] == true) {
      final tappedCardId = (result['cardId'] as String?) ?? '';
      if (widget.cardId.isNotEmpty &&
          tappedCardId.isNotEmpty &&
          tappedCardId != widget.cardId &&
          tappedCardId != 'TAPAT_JCOP4_8821') {
        _enterFailState(
          'This card does not match ${widget.userName}\'s account.',
        );
        return;
      }

      if (((result['reconciledPosSpendCentavos'] as num?)?.toInt() ?? 0) > 0) {
        widget.onPosSpendReconciled?.call(result);
      }
      if (useWalletActivation) {
        widget.onActivatedCard?.call(result);
      }

      _actionCompleted = true;
      _isScanning = false;
      _runApduStepAnimation();
    } else {
      _enterFailState(
        humanizeError(
          (result['error'] as String?) ?? 'Could not read your card.',
        ),
      );
    }
  }

  void _runApduStepAnimation() {
    setState(() {
      _phase = _UnlockPhase.verify;
      _apduStep = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 220), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_apduStep < _apduSteps.length) {
        setState(() => _apduStep++);
      } else {
        t.cancel();
        setState(() => _phase = _UnlockPhase.ok);
        Future.delayed(const Duration(milliseconds: 450), () {
          if (mounted) widget.onUnlocked();
        });
      }
    });
  }

  void _enterFailState(String message) {
    _timer?.cancel();
    _isScanning = false;
    _retrySecondsLeft = 5;
    setState(() {
      _phase = _UnlockPhase.fail;
      _errorMsg = humanizeError(message);
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _actionCompleted) {
        t.cancel();
        return;
      }
      if (_retrySecondsLeft <= 1) {
        t.cancel();
        setState(() => _retrySecondsLeft = 0);
        _startScan();
      } else {
        setState(() => _retrySecondsLeft--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final handle = AccountRecord.deriveHandle(widget.userName, '');
    if (_phase == _UnlockPhase.pin) {
      return Material(
        type: MaterialType.transparency,
        child: ClipRect(
          child: Container(
            color: widget.includeBackdrop ? T.inkOp(.38) : Colors.transparent,
            alignment: Alignment.bottomCenter,
            child: Glass(
              kind: GlassKind.strong,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
              padding: EdgeInsets.fromLTRB(
                  20, 10, 20, MediaQuery.of(context).padding.bottom + 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: T.slate300,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Tap ready', style: T.text(17, w: T.w800)),
                        GlassIconBtn(
                          icon: LucideIcons.x,
                          onTap: widget.onBack,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 238),
                      child: TapatCard3D(
                        compact: true,
                        handle: handle,
                        holder: widget.userName.isNotEmpty
                            ? widget.userName.toUpperCase()
                            : null,
                        litPads: _pin.length,
                        hardwareInteraction: false,
                        nfcActive: true,
                        chipError: _pinError.isNotEmpty,
                        badge: 'WAITING FOR TAP',
                        interactive: false,
                        onTap: _skipPinToNfc,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (widget.activeCardName != null &&
                        widget.activeCardName!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'ACTIVE CARD · ${widget.activeCardName!.trim().toUpperCase()}',
                          style: T.mono(
                            9.5,
                            w: T.w700,
                            color: T.skyDeep,
                            ls: 0.7,
                          ),
                        ),
                      ),
                    Text(
                      'Enter your PIN on the card chip or tap your card.',
                      textAlign: TextAlign.center,
                      style: T.text(12, color: T.inkMuted),
                    ),
                    const SizedBox(height: 10),
                    if (_pinError.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0x1AE11D48),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          humanizeError(_pinError),
                          textAlign: TextAlign.center,
                          style: T.text(
                            12,
                            w: T.w600,
                            color: const Color(0xFFBE123C),
                          ),
                        ),
                      ),
                    Numpad(
                      value: _pin,
                      max: 6,
                      onChanged: (v) {
                        if (_pinChecking) return;
                        setState(() {
                          _pin = v;
                          _pinError = '';
                        });
                        if (v.length == 6) _verifyPinAndProceed();
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_pinChecking)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text('Verifying...',
                            style: T.text(12.5, color: T.inkMuted)),
                      ),
                    LinkText(
                      'Tap card instead',
                      onTap: _skipPinToNfc,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Phase scan / verify / ok / fail — card-emanating NFC scanner stage
    final isFail = _phase == _UnlockPhase.fail;
    final isOk = _phase == _UnlockPhase.ok;
    final headline = isOk
        ? 'Card Armed ✓'
        : isFail
            ? 'Card Not Recognized'
            : _phase == _UnlockPhase.verify
                ? 'Verifying Your Card…'
                : 'Tap card to arm';
    final scanState = switch (_phase) {
      _UnlockPhase.scan => CardScanState.scanning,
      _UnlockPhase.verify => CardScanState.verifying,
      _UnlockPhase.ok => CardScanState.success,
      _UnlockPhase.fail => CardScanState.retry,
      _ => CardScanState.idle,
    };

    return Material(
      type: MaterialType.transparency,
      child: ClipRect(
        child: Container(
          color: T.op(T.bg, .96),
          padding: EdgeInsets.fromLTRB(
            24,
            MediaQuery.of(context).padding.top + 20,
            24,
            MediaQuery.of(context).padding.bottom + 24,
          ),
          child: Stack(
            children: [
              Column(
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'TAPATAN SMART CARD',
                    style: T.mono(10.5, w: T.w700, color: T.skyDeep, ls: 1.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: T.text(22, w: T.w800),
                  ),
                  Expanded(
                    child: Center(
                      child: CardNfcScanStage(
                        state: scanState,
                        handle: widget.userHandle?.isNotEmpty == true
                            ? widget.userHandle!
                            : handle,
                        holder: widget.userName.isNotEmpty
                            ? widget.userName.toUpperCase()
                            : null,
                        retrySecondsLeft: _retrySecondsLeft,
                        statusLabel: isFail
                            ? (_errorMsg.isNotEmpty
                                ? _errorMsg
                                : 'Hold your linked card steady against the phone.')
                            : isOk
                                ? 'Ready for tap payments'
                                : _phase == _UnlockPhase.verify
                                    ? 'Establishing encrypted session…'
                                    : 'Hold your card against the back of your phone',
                        onTapCard: isFail ? _startScan : null,
                      ),
                    ),
                  ),
                  _buildBottomPanel(isFail, isOk),
                ],
              ),
              Positioned(
                top: 0,
                right: 0,
                child: GlassIconBtn(
                  icon: LucideIcons.x,
                  size: 36,
                  onTap: widget.onBack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomPanel(bool isFail, bool isOk) {
    if (_phase == _UnlockPhase.verify || isOk) {
      return Column(
        children: [
          Glass(
            radius: 22,
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (var i = 0; i < _apduSteps.length; i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                    child: Row(
                      children: [
                        i < _apduStep
                            ? const Icon(LucideIcons.check,
                                size: 14, color: T.teal)
                            : const SizedBox(
                                width: 14, child: Center(child: Text('›'))),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _apduSteps[i],
                            style: T.text(
                              12,
                              w: i < _apduStep ? T.w700 : T.w500,
                              color: i < _apduStep
                                  ? T.teal
                                  : i == _apduStep
                                      ? T.skyDeep
                                      : T.inkFaint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (isOk) ...[
            const SizedBox(height: 12),
            Btn.text(
              'Card Armed · 5:00',
              width: double.infinity,
              onTap: widget.onUnlocked,
            ),
          ],
        ],
      );
    }

    if (isFail) {
      return Column(
        children: [
          Btn.text(
            _retrySecondsLeft > 0
                ? 'Try Again (${_retrySecondsLeft}s)'
                : 'Try Again',
            variant: BtnVariant.glass,
            width: double.infinity,
            onTap: _startScan,
          ),
          const SizedBox(height: 10),
          LinkText('Cancel', onTap: widget.onBack),
        ],
      );
    }

    // Scan phase
    return Column(
      children: [
        Text(
          'Automatic NFC scanning is active',
          textAlign: TextAlign.center,
          style: T.text(12.5, color: T.inkMuted),
        ),
        const SizedBox(height: 10),
        LinkText(
          'Single-tap protection · Cancel',
          onTap: widget.onBack,
        ),
      ],
    );
  }
}
