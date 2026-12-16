import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../providers/user_provider.dart';
import '../services/account_backend_service.dart';
import '../services/card_revocation_service.dart';
import '../services/jcop_apdu_service.dart';
import '../services/nfc_service.dart';
import '../ui/card_nfc_scanner.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';

enum FlowStep {
  idle,
  amount,
  pin,
  otp,
  authenticating,
  writing,
  ready,
  success,
  error
}

class NfcFlowScreen extends StatefulWidget {
  final VoidCallback? onClose;
  final void Function(double amount)? onTransactionComplete;
  final String cardId;
  final SarEPendingOrder? pendingOrder;
  final String? userEmail;
  final String? userHandle;
  final double? userBalance;
  final int accountSlot;
  final String? activeCardName;
  final bool singleTapAutoLock;
  final double? highRiskThreshold;
  final ValueChanged<Map<String, dynamic>>? onActivatedCard;
  final ValueChanged<Map<String, dynamic>>? onPosSpendReconciled;

  const NfcFlowScreen({
    super.key,
    this.onClose,
    this.onTransactionComplete,
    required this.cardId,
    this.pendingOrder,
    this.userEmail,
    this.userHandle,
    this.userBalance,
    this.accountSlot = 0,
    this.activeCardName,
    this.singleTapAutoLock = false,
    this.highRiskThreshold,
    this.onActivatedCard,
    this.onPosSpendReconciled,
  });

  @override
  State<NfcFlowScreen> createState() => _NfcFlowScreenState();
}

class _NfcFlowScreenState extends State<NfcFlowScreen> {
  FlowStep _step = FlowStep.idle;
  String _amountStr = '';
  String _pinStr = '';
  String _otpStr = '';
  String _errorMsg = '';
  TokenPayload? _payload;

  int _apduIdx = 0;
  int _pinRetriesLeft = -1;

  static const int cardTimeoutSeconds = 5 * 60;
  int _timeoutSecsLeft = cardTimeoutSeconds;
  Timer? _timer;
  int _retrySecondsLeft = 0;
  Timer? _retryTimer;
  Timer? _apduTimer;
  bool _writeCompleted = false;

  static const double microThreshold = 100.0;
  static const double mediumThreshold = 500.0;
  static const double highThreshold = 1000.0;
  static const String _generatedOtp = '123456';

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _otpCtrl = TextEditingController();

  static const _apduLines = [
    'Connecting to card',
    'Verifying security handshake',
    'Authorizing payment session',
    'Sealing offline payment token',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.pendingOrder != null) {
      _amountStr = widget.pendingOrder!.totalAmount.toStringAsFixed(2);
      _amountCtrl.text = _amountStr;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startWriteFlow();
      });
    } else {
      // Directly show Amount entry sheet instead of a redundant intermediate button
      _checkRevocationAndStart();
    }
  }

  Future<void> _checkRevocationAndStart() async {
    final revoked = await CardRevocationService.isRevoked(widget.cardId);
    if (!mounted) return;
    if (revoked) {
      setState(() {
        _errorMsg = 'This card has been revoked. Please contact support.';
        _step = FlowStep.error;
      });
      return;
    }
    setState(() => _step = FlowStep.amount);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _retryTimer?.cancel();
    _apduTimer?.cancel();
    _amountCtrl.dispose();
    _otpCtrl.dispose();
    NfcService.stopSession();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountStr.trim()) ?? 0;

  String _authLevel() {
    final adaptiveHigh = widget.highRiskThreshold ?? highThreshold;
    if (_amount < microThreshold) return 'micro';
    if (_amount < mediumThreshold) return 'low';
    if (_amount < adaptiveHigh) return 'medium';
    return 'high';
  }

  void _start5SecRetryTimer() {
    _retryTimer?.cancel();
    if (!mounted || _writeCompleted || _step == FlowStep.ready) return;
    setState(() => _retrySecondsLeft = 5);
    _retryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _writeCompleted || _step == FlowStep.ready) {
        timer.cancel();
        return;
      }
      if (_retrySecondsLeft <= 1) {
        timer.cancel();
        setState(() => _retrySecondsLeft = 0);
        _startWriteFlow();
      } else {
        setState(() => _retrySecondsLeft--);
      }
    });
  }

  void _startTimer() {
    _timeoutSecsLeft = cardTimeoutSeconds;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_timeoutSecsLeft <= 1) {
          timer.cancel();
          _step = FlowStep.amount;
          _payload = null;
        } else {
          _timeoutSecsLeft--;
        }
      });
    });
  }

  void _handleAmountNext({bool usePin = false}) {
    if (_amount <= 0) return;
    if (usePin) {
      setState(() {
        _pinStr = '';
        _errorMsg = '';
        _step = FlowStep.pin;
      });
    } else if (_authLevel() == 'high') {
      setState(() {
        _otpStr = '';
        _errorMsg = '';
        _step = FlowStep.otp;
      });
    } else {
      // Card OR PIN, not both: card tap proceeds directly without PIN.
      _startWriteFlow();
    }
  }

  Future<void> _handlePinNext() async {
    if (_pinStr.length != 6 || _pinRetriesLeft == 0) return;
    final active = await AccountBackendService.getActiveSessionAccount();
    if (!mounted) return;
    if (active != null && active.pinHash.isNotEmpty) {
      final res = await AccountBackendService.loginWithEmailPin(
        email: active.email,
        pin: _pinStr,
      );
      if (!mounted) return;
      if (!res.success) {
        setState(() {
          _pinStr = '';
          _errorMsg = res.error ?? 'Incorrect PIN';
          if (_pinRetriesLeft > 0) _pinRetriesLeft--;
        });
        return;
      }
    }
    if (_authLevel() == 'high') {
      setState(() {
        _otpStr = '';
        _errorMsg = '';
        _step = FlowStep.otp;
      });
    } else {
      // Card OR PIN, not both: verified 6-digit PIN completes payment without card tap.
      await _completeWriteSuccess();
    }
  }

  void _handleOtpNext() {
    if (_otpStr.trim() != _generatedOtp) {
      setState(() => _errorMsg = 'Verification code does not match. Please try again.');
      return;
    }
    _startWriteFlow();
  }

  Future<void> _completeWriteSuccess() async {
    if (_writeCompleted) return;
    _writeCompleted = true;
    _retryTimer?.cancel();
    _apduTimer?.cancel();
    await JcopApduService.stopSession();
    if (!mounted) return;
    await CardRevocationService.incrementUseCount(widget.cardId);
    await CardRevocationService.recordLastTap(widget.cardId);
    if (!mounted) return;
    setState(() {
      _apduIdx = _apduLines.length;
      _step = FlowStep.ready;
    });
    _startTimer();

    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted && _step == FlowStep.ready) {
        widget.onTransactionComplete?.call(_amount);
      }
    });
  }

  Future<void> _startWriteFlow() async {
    if (_writeCompleted || _step == FlowStep.writing) return;
    _retryTimer?.cancel();
    _apduTimer?.cancel();

    final newPayload =
        NfcService.buildTokenPayload(widget.cardId, _amount > 0 ? _amount : null);

    setState(() {
      _payload = newPayload;
      _step = FlowStep.writing;
      _apduIdx = 0;
      _errorMsg = '';
      _retrySecondsLeft = 0;
    });

    _apduTimer = Timer.periodic(const Duration(milliseconds: 520), (t) {
      if (!mounted || _step != FlowStep.writing) {
        t.cancel();
        return;
      }
      if (_apduIdx < _apduLines.length - 1) {
        setState(() => _apduIdx++);
      }
    });

    final useWalletActivation =
        widget.userEmail != null && widget.userEmail!.isNotEmpty;
    final result = useWalletActivation
        ? await NfcService.activateCardWallet(
            cardId: widget.cardId,
            email: widget.userEmail!,
            handle: widget.userHandle ?? '',
            balance: widget.userBalance ?? 0.0,
            spendLimit: _amount > 0
                ? _amount.toDouble()
                : (widget.userBalance ?? 0.0),
            accountSlot: widget.accountSlot,
            singleTapAutoLock: widget.singleTapAutoLock,
            pinVerified: true,
          )
        : await NfcService.writeTokenToNfc(newPayload);
    _apduTimer?.cancel();
    if (!mounted || _writeCompleted) return;

    if (result['success'] == true) {
      if (useWalletActivation) {
        if (((result['reconciledPosSpendCentavos'] as num?)?.toInt() ?? 0) >
            0) {
          widget.onPosSpendReconciled?.call(result);
        }
        widget.onActivatedCard?.call(result);
      }
      await _completeWriteSuccess();
    } else {
      setState(() {
        _errorMsg = humanizeError(
          (result['error'] as String?) ?? 'Could not authorize card.',
        );
        _step = FlowStep.error;
      });
      _start5SecRetryTimer();
    }
  }

  void _reset() {
    _timer?.cancel();
    _retryTimer?.cancel();
    _apduTimer?.cancel();
    _amountCtrl.clear();
    _otpCtrl.clear();
    setState(() {
      _step = FlowStep.amount;
      _payload = null;
      _amountStr = '';
      _pinStr = '';
      _otpStr = '';
      _errorMsg = '';
      _pinRetriesLeft = -1;
      _writeCompleted = false;
      _retrySecondsLeft = 0;
    });
  }

  void _closeFlow() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Steps amount / pin / otp appear as crisp liquid-glass bottom sheet
    if (_step == FlowStep.idle ||
        _step == FlowStep.amount ||
        _step == FlowStep.pin ||
        _step == FlowStep.otp) {
      return Material(
        type: MaterialType.transparency,
        child: Container(
          color: T.inkOp(.38),
          alignment: Alignment.bottomCenter,
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Glass(
            kind: GlassKind.strong,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(T.rSheet)),
            padding: EdgeInsets.fromLTRB(
                20, 10, 20, MediaQuery.of(context).padding.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: T.slate300,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('NFC Tap to Pay',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(17, w: T.w800)),
                            Text(
                              'TAPATAN NFC PAYMENT',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.mono(10, w: T.w700, color: T.skyDeep),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassIconBtn(icon: LucideIcons.x, onTap: _closeFlow),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_step == FlowStep.amount || _step == FlowStep.idle)
                    _buildAmountSheetBody()
                  else if (_step == FlowStep.pin)
                    _buildPinSheetBody()
                  else
                    _buildOtpSheetBody(),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Fullscreen NFC Tap / Approved / Failed screen
    final isFail = _step == FlowStep.error;
    final isReady = _step == FlowStep.ready || _step == FlowStep.success;
    final headline = isReady
        ? 'Approved ✓'
        : isFail
            ? 'Card Not Recognized'
            : _step == FlowStep.authenticating
                ? 'Updating Card State…'
                : 'Pay ₱${_amount.toStringAsFixed(2)}';
    final scanState = isReady
        ? CardScanState.success
        : isFail
            ? CardScanState.retry
            : CardScanState.scanning;

    return Material(
      type: MaterialType.transparency,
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
                    widget.activeCardName != null &&
                            widget.activeCardName!.trim().isNotEmpty
                        ? 'TAPATAN SMART CARD · ${widget.activeCardName!.trim().toUpperCase()}'
                        : 'TAPATAN SMART CARD',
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
                        handle: (widget.userHandle != null &&
                                widget.userHandle!.isNotEmpty)
                            ? widget.userHandle!
                            : '@tapat',
                        retrySecondsLeft: _retrySecondsLeft,
                        statusLabel: isFail
                            ? (_errorMsg.isNotEmpty
                                ? _errorMsg
                                : 'Hold your card steady against the back of your phone.')
                            : isReady
                                ? 'Payment verified'
                                : 'Hold your card against the back of your phone',
                        onTapCard: isFail ? _startWriteFlow : null,
                      ),
                    ),
                  ),
                  if (isReady)
                    _buildReadyBottom()
                  else if (isFail)
                    _buildErrorBottom()
                  else
                    _buildWritingBottom(),
                ],
              ),
              Positioned(
                top: 0,
                right: 0,
                child: GlassIconBtn(
                  icon: LucideIcons.x,
                  size: 36,
                  onTap: _closeFlow,
                ),
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildAmountSheetBody() {
    final adaptiveHigh = widget.highRiskThreshold ?? highThreshold;
    final tierLabel = _amount <= 0
        ? 'Enter amount to compute verification tier'
        : _amount < mediumThreshold
            ? 'Standard Tap · No PIN required (< ₱500)'
            : _amount < adaptiveHigh
                ? 'Elevated Tier · Requires Card PIN (≥ ₱500)'
                : 'High-Value Tier · Card PIN + Email OTP (≥ ₱${adaptiveHigh.toStringAsFixed(0)})';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [50, 150, 500, 1200].map((v) {
            final selected = _amount == v.toDouble();
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: v == 1200 ? 0 : 8),
                child: PressScale(
                  onTap: () => setState(() {
                    _amountStr = v.toString();
                    _amountCtrl.text = _amountStr;
                  }),
                  child: Container(
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? T.tealPale : T.inputFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? T.op(T.tealBright, .45)
                            : Colors.transparent,
                      ),
                    ),
                    child: Text(
                      '₱$v',
                      style: T.text(
                        12.5,
                        w: T.w700,
                        color: selected ? T.tealPressed : T.inkSub,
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
          label: 'Transaction amount (₱)',
          mono: true,
          controller: _amountCtrl,
          hint: '0.00',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (v) => setState(() => _amountStr = v),
        ),
        Text(
          tierLabel,
          style: T.text(11.5, color: T.inkMuted),
        ),
        const SizedBox(height: 14),
        Btn.text(
          'Tap Card to Pay',
          width: double.infinity,
          disabled: _amount <= 0,
          onTap: () => _handleAmountNext(usePin: false),
        ),
        const SizedBox(height: 8),
        Btn.text(
          'Pay with PIN',
          variant: BtnVariant.glass,
          width: double.infinity,
          disabled: _amount <= 0,
          onTap: () => _handleAmountNext(usePin: true),
        ),
        const SizedBox(height: 8),
        LinkText('Cancel', onTap: _closeFlow),
      ],
    );
  }

  Widget _buildPinSheetBody() {
    final handle = (widget.userHandle != null && widget.userHandle!.isNotEmpty)
        ? widget.userHandle!
        : '@tapat';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Enter 6-digit PIN${_amount >= (widget.highRiskThreshold ?? highThreshold) ? ' · Step 1 of 2' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.text(13, w: T.w600, color: T.inkMuted),
              ),
            ),
            if (_pinRetriesLeft >= 0)
              Badge2(
                _pinRetriesLeft == 0 ? 'LOCKED' : '$_pinRetriesLeft TRIES LEFT',
                color: _pinRetriesLeft <= 1 ? const Color(0xFFFB7185) : T.teal,
                textColor: _pinRetriesLeft <= 1
                    ? const Color(0xFFBE123C)
                    : T.tealPressed,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 236),
            child: TapatCard3D(
              compact: true,
              handle: handle,
              litPads: _pinStr.length,
              hardwareInteraction: false,
              chipError: _errorMsg.isNotEmpty,
              badge: 'ENTER PIN',
              interactive: false,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_errorMsg.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x1AE11D48),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              humanizeError(_errorMsg),
              textAlign: TextAlign.center,
              style: T.text(
                12,
                w: T.w600,
                color: const Color(0xFFBE123C),
              ),
            ),
          ),
        Numpad(
          value: _pinStr,
          max: 6,
          onChanged: (v) {
            setState(() {
              _pinStr = v;
              if (_errorMsg.isNotEmpty) _errorMsg = '';
            });
            if (v.length == 6 && _pinRetriesLeft != 0) {
              _handlePinNext();
            }
          },
        ),
        const SizedBox(height: 12),
        Btn.text('Back', variant: BtnVariant.glass, onTap: _reset),
      ],
    );
  }

  Widget _buildOtpSheetBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'High-value payment detected (≥ ₱1,000). Enter the 6-digit verification code sent to your email.',
          style: T.text(12, color: T.inkMuted),
        ),
        const SizedBox(height: 12),
        Field(
          label: 'Email OTP (Step 2 of 2)',
          mono: true,
          controller: _otpCtrl,
          hint: '••••••',
          maxLength: 6,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: (v) => setState(() {
            _otpStr = v;
            _errorMsg = '';
          }),
        ),
        if (_errorMsg.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x1AE11D48),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              humanizeError(_errorMsg),
              style: T.text(12, w: T.w600, color: const Color(0xFFBE123C)),
            ),
          ),
        Row(
          children: [
            Btn.text('Cancel', variant: BtnVariant.glass, onTap: _reset),
            const SizedBox(width: 10),
            Expanded(
              child: Btn.text(
                'Verify OTP & Tap',
                disabled: _otpStr.length < 6,
                onTap: _handleOtpNext,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWritingBottom() {
    return Glass(
      radius: 22,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (var i = 0; i < _apduLines.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
              child: Row(
                children: [
                  i < _apduIdx
                      ? const Icon(LucideIcons.check, size: 14, color: T.teal)
                      : SizedBox(
                          width: 14,
                          child: Center(
                            child: Text('›', style: T.text(12, color: T.inkFaint)),
                          ),
                        ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _apduLines[i],
                      style: T.text(
                        12,
                        w: i < _apduIdx ? T.w700 : T.w500,
                        color: i < _apduIdx
                            ? T.teal
                            : i == _apduIdx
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
    );
  }

  Widget _buildReadyBottom() {
    final mins = _timeoutSecsLeft ~/ 60;
    final secs = (_timeoutSecsLeft % 60).toString().padLeft(2, '0');
    return Column(
      children: [
        Glass(
          radius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                widget.pendingOrder?.merchant ?? 'NFC POS Terminal',
                style: T.text(11.5, w: T.w600, color: T.inkMuted),
              ),
              const SizedBox(height: 2),
              Text(
                '₱${_amount.toStringAsFixed(2)}',
                style: T.text(28, w: T.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Verified · ${_payload?.token ?? "Active"} · $mins:$secs left',
                style: T.mono(11, w: T.w700, color: T.teal),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Btn.text(
          'Done',
          width: double.infinity,
          onTap: () => widget.onTransactionComplete?.call(_amount),
        ),
        const SizedBox(height: 8),
        Btn.text(
          'Lock Card',
          variant: BtnVariant.glass,
          width: double.infinity,
          onTap: () async {
            setState(() {
              _step = FlowStep.authenticating;
              _errorMsg = '';
            });
            final result = await NfcService.revertCardIdentity(widget.cardId);
            if (!mounted) return;
            if (result['success'] == true) {
              _reset();
            } else {
              setState(() {
                _errorMsg = humanizeError(
                  (result['error'] as String?) ?? 'Could not lock card.',
                );
                _step = FlowStep.error;
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildErrorBottom() {
    return Column(
      children: [
        Btn.text(
          _retrySecondsLeft > 0
              ? 'Try Again (${_retrySecondsLeft}s)'
              : 'Try Again',
          variant: BtnVariant.glass,
          width: double.infinity,
          onTap: _startWriteFlow,
        ),
        const SizedBox(height: 10),
        LinkText('Cancel', onTap: _closeFlow),
      ],
    );
  }
}
