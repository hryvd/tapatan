import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/account_backend_service.dart';
import '../services/card_wallet_protocol.dart';
import '../services/id_document_analyzer.dart';
import '../services/nfc_service.dart';
import '../ui/card_nfc_scanner.dart';
import '../ui/motion.dart';
import '../ui/tapatan_brand.dart';
import '../ui/tapat_card_3d.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/error_messages.dart';
import '../utils/lucide_icons.dart';
import 'camera_capture_overlay.dart';
import 'face_liveness_screen.dart';

enum AuthView { landing, quickUnlock, login, signup, registerCard }

class AuthScreen extends ConsumerStatefulWidget {
  final bool showSplash;

  const AuthScreen({
    super.key,
    this.showSplash = true,
  });

  @visibleForTesting
  static void resetSplashShownForTest() {
    _AuthScreenState._splashShownThisLaunch = false;
  }

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with TickerProviderStateMixin {
  static bool _splashShownThisLaunch = false;

  late bool _showingSplash;
  AuthView _view = AuthView.landing;
  int _authNavDir = 1;
  int _landingPage = 0;
  int _landingDir = 1;

  // 4-step Card Forge signup progress:
  // 1 = Identity & @handle, 2 = Silicon X-Ray, 3 = 6-digit PIN Contacts, 4 = KYC & Forge Seal
  int _signupStep = 1;
  int _signupStepDir = 1;
  bool _pinConfirmPhase = false;
  bool _showLoginNumpad = false;
  bool _xrayLayerInspect = true;

  late final ValueNotifier<double> _splashReveal;

  bool _isLoading = false;
  bool _nfcTapping = false;
  bool _nfcSessionActive = false;
  bool _nfcUserInitiated = false;
  bool _nfcCompleted = false;
  bool _isNavigating = false;
  bool _pinShake = false;
  String _cardStep = 'idle'; // idle | scanning | success | error

  // Real KYC Step 4 state
  String? _capturedIdPath;
  String? _capturedIdType;
  String? _capturedIdMask;
  bool _faceVerified = false;
  bool _handleManuallyEdited = false;

  int _retrySecondsLeft = 0;
  Timer? _retryTimer;
  Timer? _shakeTimer;
  String? _nfcErrorNote;
  int _nfcSessionGen = 0;

  List<AccountSummary> _savedAccounts = const [];
  AccountManagementConfig _accountConfig = const AccountManagementConfig();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _handleController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();

  late final AnimationController _pulseController;
  late final AnimationController _heroFloatController;

  bool get _isNfcSignInView =>
      _view == AuthView.login || _view == AuthView.quickUnlock;
  bool get _wantsHeroFloat =>
      !_showingSplash && _view == AuthView.landing && _landingPage < 2;
  bool get _wantsPulse =>
      !_showingSplash &&
      ((_view == AuthView.landing && _landingPage == 1) ||
          (_isNfcSignInView && _nfcTapping) ||
          (_view == AuthView.registerCard && _cardStep == 'scanning'));

  void _syncAnimations() {
    if (!mounted) return;
    if (_wantsHeroFloat) {
      if (!_heroFloatController.isAnimating) {
        _heroFloatController.repeat(reverse: true);
      }
    } else if (_heroFloatController.isAnimating) {
      _heroFloatController.stop();
    }
    if (_wantsPulse) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash && !_splashShownThisLaunch;
    _splashReveal = ValueNotifier<double>(_showingSplash ? 0.0 : 1.0);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _heroFloatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    _syncAnimations();
    _initializeAuthState();
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _shakeTimer?.cancel();
    NfcService.stopSession();
    _splashReveal.dispose();
    _pulseController.dispose();
    _heroFloatController.dispose();
    _nameController.dispose();
    _handleController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  String get _effectiveHandle => AccountRecord.deriveHandle(
        _nameController.text,
        _emailController.text,
        explicitHandle: _handleController.text,
      );

  AccountSummary? get _rememberedAccount {
    final targetEmail =
        AccountBackendService.normalizeEmail(_emailController.text);
    if (targetEmail.isNotEmpty) {
      for (final a in _savedAccounts) {
        if (a.email == targetEmail) return a;
      }
    }
    return _savedAccounts.isNotEmpty ? _savedAccounts.first : null;
  }

  bool get _hasRememberedAccount =>
      _savedAccounts.isNotEmpty || _emailController.text.trim().isNotEmpty;

  void _openPreferredSignIn() {
    if (_hasRememberedAccount) {
      if (_emailController.text.trim().isEmpty && _savedAccounts.isNotEmpty) {
        _emailController.text = _savedAccounts.first.email;
      }
      _switchView(AuthView.quickUnlock);
    } else {
      _switchView(AuthView.login);
    }
  }

  Future<void> _initializeAuthState() async {
    await AccountBackendService.initialize();
    final cfg = await AccountBackendService.getConfig();
    final saved = await AccountBackendService.listSavedAccounts();
    final lastEmail = await AccountBackendService.getLastSignedInEmail();
    final active = await AccountBackendService.getActiveSessionAccount();
    if (!mounted) return;
    final email = lastEmail.isNotEmpty
        ? lastEmail
        : (active?.email.isNotEmpty == true
            ? active!.email
            : (saved.isNotEmpty ? saved.first.email : ''));
    final shouldUnlock = saved.isNotEmpty || email.isNotEmpty;
    final autoStartNfc = !_nfcCompleted && !_isNavigating;
    setState(() {
      _accountConfig = cfg;
      _savedAccounts = saved;
      if (email.isNotEmpty) {
        _emailController.text = email;
      }
      if (shouldUnlock) {
        _authNavDir = _viewOrder(AuthView.quickUnlock) >= _viewOrder(_view) ? 1 : -1;
        _view = AuthView.quickUnlock;
        _cardStep = 'idle';
        _nfcTapping = autoStartNfc;
        _nfcUserInitiated = false;
        _retrySecondsLeft = 0;
        _nfcErrorNote = null;
        _pinShake = false;
        _pinController.clear();
      }
    });
    if (shouldUnlock && autoStartNfc && (!Platform.isIOS || !_showingSplash)) {
      unawaited(
        _handleNFCTapLogin(userInitiated: false, alreadyMarkedTapping: true),
      );
    }
  }

  int _viewOrder(AuthView v) => switch (v) {
        AuthView.landing => 0,
        AuthView.quickUnlock => 1,
        AuthView.login => 2,
        AuthView.signup => 3,
        AuthView.registerCard => 4,
      };

  void _switchView(AuthView view, {int? resetSignupStep}) {
    final nextIsNfcView =
        view == AuthView.quickUnlock || view == AuthView.login;
    final keepExistingNfc = _isNfcSignInView &&
        nextIsNfcView &&
        _nfcTapping &&
        !_nfcCompleted &&
        !_isNavigating;
    if (!keepExistingNfc) {
      _nfcSessionGen++;
      _nfcSessionActive = false;
      _retryTimer?.cancel();
      NfcService.stopSession();
    }
    final autoStartNfc =
        nextIsNfcView && !keepExistingNfc && !_nfcCompleted && !_isNavigating;
    setState(() {
      _authNavDir = _viewOrder(view) >= _viewOrder(_view) ? 1 : -1;
      _view = view;
      if (resetSignupStep != null) {
        _signupStepDir = resetSignupStep >= _signupStep ? 1 : -1;
        _signupStep = resetSignupStep;
        _pinConfirmPhase = false;
      }
      _cardStep = 'idle';
      _nfcTapping = keepExistingNfc || autoStartNfc;
      if (!keepExistingNfc) {
        _nfcUserInitiated = false;
        _retrySecondsLeft = 0;
        _nfcErrorNote = null;
      }
      _pinShake = false;
      if (view == AuthView.quickUnlock || view == AuthView.login) {
        _pinController.clear();
      }
    });

    if (autoStartNfc && (!Platform.isIOS || !_showingSplash)) {
      unawaited(
        _handleNFCTapLogin(userInitiated: false, alreadyMarkedTapping: true),
      );
    }
  }

  void _pauseBackgroundNfcForManualTyping() {
    if (_nfcTapping || _nfcSessionActive || _retrySecondsLeft > 0) {
      _nfcSessionGen++;
      _nfcSessionActive = false;
      _retryTimer?.cancel();
      NfcService.stopSession();
      setState(() {
        _nfcTapping = false;
        _nfcUserInitiated = false;
        _retrySecondsLeft = 0;
      });
    }
  }

  void _triggerPinErrorShake() {
    _shakeTimer?.cancel();
    HapticFeedback.heavyImpact();
    setState(() => _pinShake = true);
    _shakeTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _pinShake = false);
    });
  }

  void _start5SecRetryTimer(VoidCallback onRescan) {
    _retryTimer?.cancel();
    if (!mounted || _nfcCompleted || _isNavigating) return;
    setState(() => _retrySecondsLeft = 5);
    _retryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _nfcCompleted || _isNavigating) {
        timer.cancel();
        return;
      }
      if (_retrySecondsLeft <= 1) {
        timer.cancel();
        setState(() => _retrySecondsLeft = 0);
        onRescan();
      } else {
        setState(() => _retrySecondsLeft--);
      }
    });
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    showToast(
      context,
      msg,
      isError: isError,
      duration: Duration(milliseconds: isError ? 3400 : 2200),
    );
  }

  void _onSplashComplete() {
    _splashShownThisLaunch = true;
    if (!mounted) return;
    _splashReveal.value = 1.0;
    setState(() => _showingSplash = false);
    if (_isNfcSignInView &&
        !_nfcSessionActive &&
        !_nfcCompleted &&
        !_isNavigating &&
        _nfcErrorNote == null &&
        _retrySecondsLeft == 0) {
      unawaited(
        _handleNFCTapLogin(
          userInitiated: false,
          alreadyMarkedTapping: _nfcTapping,
        ),
      );
    }
  }

  // ── Email + PIN Login ─────────────────────────────────────────────────────

  Future<void> _handleLogin() async {
    if (_isNavigating || _isLoading) return;
    final emailInput = _emailController.text.trim();
    final pinInput = _pinController.text.trim();

    if (emailInput.isEmpty) {
      _showSnack('Please enter your registered email address.', isError: true);
      return;
    }
    if (_accountConfig.requirePinOnEmailLogin && pinInput.length != 6) {
      _showSnack('Please enter your 6-digit PIN.', isError: true);
      return;
    }

    _nfcSessionGen++;
    _nfcSessionActive = false;
    _retryTimer?.cancel();
    await NfcService.stopSession();
    setState(() {
      _nfcTapping = false;
      _retrySecondsLeft = 0;
      _isLoading = true;
    });

    final authRes = await AccountBackendService.loginWithEmailPin(
      email: emailInput,
      pin: pinInput,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!authRes.success || authRes.account == null) {
      _pinController.clear();
      _triggerPinErrorShake();
      _showSnack(
        authRes.error ?? 'Unable to sign in with those credentials.',
        isError: true,
      );
      return;
    }

    _nfcCompleted = true;
    await ref
        .read(userProvider.notifier)
        .applyAuthenticatedAccount(authRes.account!, armed: false);
    _navigateToMain();
  }

  void _onQuickOrLoginPinChanged(String val) {
    final clean = val.replaceAll(RegExp(r'\D'), '');
    final clamped = clean.length > 6 ? clean.substring(0, 6) : clean;
    _pinController.text = clamped;
    _pinController.selection = TextSelection.collapsed(offset: clamped.length);
    if (clamped.isNotEmpty) {
      _nfcUserInitiated = false;
    }
    setState(() {});
    if (clamped.length == 6 && !_isLoading && !_isNavigating) {
      _handleLogin();
    }
  }

  // ── NFC Tap Login ─────────────────────────────────────────────────────────

  Future<void> _handleNFCTapLogin({
    bool userInitiated = true,
    bool alreadyMarkedTapping = false,
  }) async {
    if ((!alreadyMarkedTapping && _nfcTapping) ||
        _nfcSessionActive ||
        _nfcCompleted ||
        _isNavigating) {
      return;
    }
    final sessionGen = ++_nfcSessionGen;
    _nfcSessionActive = true;
    _retryTimer?.cancel();
    if (!alreadyMarkedTapping ||
        !_nfcTapping ||
        _nfcUserInitiated != userInitiated ||
        _retrySecondsLeft != 0 ||
        _nfcErrorNote != null) {
      setState(() {
        _nfcTapping = true;
        _nfcUserInitiated = userInitiated;
        _retrySecondsLeft = 0;
        _nfcErrorNote = null;
      });
    }

    try {
      final res = await NfcService.readCardIdentity();
      if (!mounted ||
          sessionGen != _nfcSessionGen ||
          !_isNfcSignInView ||
          _isNavigating ||
          _nfcCompleted) {
        return;
      }

      if (res['revoked'] == true) {
        if (!mounted) return;
        setState(() {
          _nfcTapping = false;
          _nfcCompleted = false;
          _nfcErrorNote = humanizeError(
            (res['error'] as String?) ??
                'This card has been deactivated and cannot sign in.',
          );
        });
        showToast(context, _nfcErrorNote!, isError: true);
        return;
      }
      if (res['success'] == true) {
        final uid = (res['uid'] as String?) ?? '';
        final cardId = (res['cardId'] as String?) ?? '';
        final owner = (res['owner'] as String?) ?? '';
        final cardName = (res['name'] as String?) ?? '';

        final authRes = await AccountBackendService.loginWithCard(
          cardId: cardId,
          uid: uid,
          ownerEmail: owner,
          cardName: cardName,
        );

        if (!mounted ||
            sessionGen != _nfcSessionGen ||
            !_isNfcSignInView ||
            _isNavigating) {
          return;
        }

        if (!authRes.success || authRes.account == null) {
          final errMsg = humanizeError(
            authRes.error ?? 'Card is not linked to an account.',
          );
          setState(() {
            _nfcTapping = false;
            _nfcErrorNote = errMsg;
          });
          if (userInitiated) {
            _showSnack(errMsg, isError: true);
          }
          _start5SecRetryTimer(() {
            if (mounted &&
                sessionGen == _nfcSessionGen &&
                _isNfcSignInView &&
                !_nfcCompleted) {
              _handleNFCTapLogin(userInitiated: false);
            }
          });
          return;
        }

        _nfcCompleted = true;
        setState(() {
          _nfcTapping = false;
          _nfcErrorNote = null;
        });

        final walletRecord = res['walletRecord'] as CardWalletRecord?;
        if (walletRecord != null && walletRecord.isRevoked) {
          if (!mounted) return;
          setState(() {
            _nfcTapping = false;
            _nfcCompleted = false;
            _nfcErrorNote = 'This card has been deactivated.';
          });
          showToast(context, _nfcErrorNote!, isError: true);
          return;
        }
        // Physical card tap directly signs in AND activates the card immediately
        await ref
            .read(userProvider.notifier)
            .applyAuthenticatedAccount(authRes.account!, armed: true);
        ref.read(userProvider.notifier).armCard(
              syncedBalance: walletRecord?.balance,
              walletSeq: walletRecord?.walletSeq,
            );
        final reconciledSpend =
            (res['reconciledPosSpendCentavos'] as num?)?.toInt() ?? 0;
        if (reconciledSpend > 0 && walletRecord != null) {
          await ref.read(userProvider.notifier).reconcileOfflinePosSpend(
                spentCentavos: reconciledSpend,
                newWalletSeq: walletRecord.walletSeq,
                remainingCardCentavos: walletRecord.balanceCentavos,
                cardId: cardId,
                cardUid: uid,
              );
        }
        _navigateToMain();
      } else {
        final rawErr = (res['error'] as String?) ?? 'Could not read card.';
        final errMsg = humanizeError(rawErr);
        final lower = rawErr.toLowerCase();
        final hardwareUnavailable = lower.contains('unavailable') ||
            lower.contains('disabled') ||
            lower.contains('not supported');
        setState(() {
          _nfcTapping = false;
          _nfcErrorNote = hardwareUnavailable
              ? 'NFC is turned off · Use 6-digit PIN or tap to retry'
              : errMsg;
        });
        if (hardwareUnavailable) {
          if (userInitiated) {
            _showSnack(errMsg, isError: true);
          }
        } else {
          if (userInitiated) {
            _showSnack(errMsg, isError: true);
          }
          _start5SecRetryTimer(() {
            if (mounted &&
                sessionGen == _nfcSessionGen &&
                _isNfcSignInView &&
                !_nfcCompleted) {
              _handleNFCTapLogin(userInitiated: false);
            }
          });
        }
      }
    } catch (e) {
      if (!mounted || sessionGen != _nfcSessionGen || !_isNfcSignInView) {
        return;
      }
      final errMsg = humanizeError(e.toString());
      setState(() {
        _nfcTapping = false;
        _nfcErrorNote = errMsg;
      });
      if (userInitiated) {
        _showSnack(errMsg, isError: true);
      }
      _start5SecRetryTimer(() {
        if (mounted &&
            sessionGen == _nfcSessionGen &&
            _isNfcSignInView &&
            !_nfcCompleted) {
          _handleNFCTapLogin(userInitiated: false);
        }
      });
    } finally {
      if (sessionGen == _nfcSessionGen) {
        _nfcSessionActive = false;
      }
    }
  }

  // ── 4-Stage Card Forge & Signup Flow ──────────────────────────────────────

  void _syncHandleFromName(String nameVal) {
    if (_handleManuallyEdited) return;
    final derived = AccountRecord.deriveHandle(nameVal, _emailController.text);
    _handleController.text = derived;
  }

  void _goSignupStep(int nextStep) {
    final clamped = nextStep.clamp(1, 4);
    setState(() {
      _signupStepDir = clamped >= _signupStep ? 1 : -1;
      _signupStep = clamped;
      if (clamped == 3) {
        _pinConfirmPhase = false;
      }
    });
  }

  void _goLandingPage(int nextPage) {
    final clamped = nextPage.clamp(0, _landingSlides.length - 1);
    if (clamped == _landingPage) return;
    setState(() {
      _landingDir = clamped > _landingPage ? 1 : -1;
      _landingPage = clamped;
    });
  }

  void _validateStep1AndAdvance() {
    final name = _nameController.text.trim();
    final email = AccountBackendService.normalizeEmail(_emailController.text);

    if (name.length < 2) {
      _showSnack('Please enter your full name.', isError: true);
      return;
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      _showSnack('Please enter a valid email address.', isError: true);
      return;
    }
    if (_savedAccounts.any((a) => a.email == email)) {
      _showSnack(
        'An account with "$email" already exists. Please Sign In instead.',
        isError: true,
      );
      return;
    }
    if (!_handleManuallyEdited && _handleController.text.trim().isEmpty) {
      _handleController.text = AccountRecord.deriveHandle(name, email);
    }
    setState(() {
      _signupStepDir = 1;
      _signupStep = 2;
      _xrayLayerInspect = true;
    });
  }

  void _onForgePinPadChanged(String next) {
    if (_pinConfirmPhase) {
      _confirmPinController.text = next;
      setState(() {});
      if (next.length == 6) {
        if (next == _pinController.text.trim()) {
          HapticFeedback.mediumImpact();
          Future.delayed(const Duration(milliseconds: 220), () {
            if (mounted && _view == AuthView.signup && _signupStep == 3) {
              _goSignupStep(4);
            }
          });
        } else {
          _triggerPinErrorShake();
          _showSnack('PINs do not match — try again.', isError: true);
          Future.delayed(const Duration(milliseconds: 280), () {
            if (mounted) {
              setState(() => _confirmPinController.clear());
            }
          });
        }
      }
    } else {
      _pinController.text = next;
      setState(() {});
      if (next.length == 6) {
        HapticFeedback.selectionClick();
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && _view == AuthView.signup && _signupStep == 3) {
            setState(() => _pinConfirmPhase = true);
          }
        });
      }
    }
  }

  Future<void> _captureValidId() async {
    final result = await Navigator.of(context).push<dynamic>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const CameraCaptureOverlay(
          title: 'Scan Valid ID',
          subtitle: 'Auto-detects National ID, License, Passport & OR/CR',
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result is IdCaptureResult && result.path.isNotEmpty) {
      setState(() {
        _capturedIdPath = result.path;
        _capturedIdType = result.detectedIdType ?? 'Government Valid ID';
        _capturedIdMask = result.maskedIdNumber;
      });
      showToast(context, '${_capturedIdType!} verified via OCR');
    } else if (result is String && result.isNotEmpty) {
      setState(() {
        _capturedIdPath = result;
        _capturedIdType = 'Government Valid ID';
        _capturedIdMask = null;
      });
      showToast(context, 'ID document captured');
    }
  }

  Future<void> _startFaceLiveness() async {
    final verified = await Navigator.of(context).push<bool?>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const FaceLivenessScreen(),
      ),
    );
    if (!mounted) return;
    if (verified == true) {
      setState(() => _faceVerified = true);
      showToast(context, 'Face liveness confirmed');
    }
  }

  void _advanceToBindStep() {
    _switchView(AuthView.registerCard, resetSignupStep: 4);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _view == AuthView.registerCard &&
          _cardStep == 'idle' &&
          !_nfcCompleted) {
        _handleCardRegister(simulate: false);
      }
    });
  }

  Future<void> _handleCardRegister({bool simulate = false}) async {
    if (_cardStep == 'scanning' ||
        _cardStep == 'success' ||
        _nfcCompleted ||
        _isNavigating) {
      return;
    }

    _retryTimer?.cancel();
    setState(() {
      _cardStep = 'scanning';
      _retrySecondsLeft = 0;
    });

    try {
      final name = _nameController.text.trim();
      final email = AccountBackendService.normalizeEmail(_emailController.text);
      final phone = _phoneController.text.trim();
      final pin = _pinController.text.trim();
      final handle = _effectiveHandle;
      final generatedCardId = NfcService.generateCardId();

      if (simulate) {
        await NfcService.stopSession();
        final regRes = await AccountBackendService.registerAccount(
          name: name,
          email: email,
          phone: phone,
          pin: pin,
          cardId: generatedCardId,
          jcopCardUid: '',
          handle: handle,
        );

        if (!mounted) return;
        if (!regRes.success || regRes.account == null) {
          setState(() => _cardStep = 'error');
          _showSnack(
            regRes.error ?? 'Could not create account.',
            isError: true,
          );
          return;
        }

        _nfcCompleted = true;
        await ref
            .read(userProvider.notifier)
            .applyAuthenticatedAccount(regRes.account!, armed: false);
        setState(() => _cardStep = 'success');
        await Future.delayed(const Duration(milliseconds: 350));
        _navigateToMain();
        return;
      }

      final res = await NfcService.writeCardIdentity(
        generatedCardId,
        email,
        name: name,
        handle: handle,
        balance: 0.0,
      );

      if (!mounted ||
          _view != AuthView.registerCard ||
          _isNavigating ||
          _nfcCompleted) {
        return;
      }

      if (res['success'] == true) {
        final uid = (res['uid'] as String?) ?? '';
        final regRes = await AccountBackendService.registerAccount(
          name: name,
          email: email,
          phone: phone,
          pin: pin,
          cardId: generatedCardId,
          jcopCardUid: uid,
          handle: handle,
        );

        if (!mounted) return;
        if (!regRes.success || regRes.account == null) {
          setState(() => _cardStep = 'error');
          _showSnack(
            regRes.error ?? 'Account registration failed.',
            isError: true,
          );
          return;
        }

        _nfcCompleted = true;
        setState(() => _cardStep = 'success');
        await ref
            .read(userProvider.notifier)
            .applyAuthenticatedAccount(regRes.account!, armed: true);
        await Future.delayed(const Duration(milliseconds: 350));
        _navigateToMain();
      } else {
        final rawErr = (res['error'] as String?) ?? 'Card recognition failed.';
        final lower = rawErr.toLowerCase();
        final cleanErr = humanizeError(rawErr);
        final hardwareUnavailable = lower.contains('unavailable') ||
            lower.contains('disabled') ||
            lower.contains('not supported');
        setState(() => _cardStep = 'error');
        if (hardwareUnavailable) {
          _showSnack(cleanErr, isError: true);
        } else {
          _showSnack(cleanErr, isError: true);
          _start5SecRetryTimer(() {
            if (mounted &&
                _view == AuthView.registerCard &&
                !_nfcCompleted &&
                !_isNavigating) {
              _handleCardRegister(simulate: false);
            }
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _cardStep = 'error');
      _showSnack(humanizeError(e.toString()), isError: true);
      _start5SecRetryTimer(() {
        if (mounted &&
            _view == AuthView.registerCard &&
            !_nfcCompleted &&
            !_isNavigating) {
          _handleCardRegister(simulate: false);
        }
      });
    }
  }

  void _navigateToMain() {
    if (_isNavigating || !mounted) return;
    _isNavigating = true;
    _retryTimer?.cancel();
    NfcService.stopSession();
    Navigator.of(context).pushNamedAndRemoveUntil('/main', (route) => false);
  }

  // ── Shared Auth Chrome ────────────────────────────────────────────────────

  Widget _buildTopChrome({
    VoidCallback? onBack,
    Widget? trailing,
    bool showLogo = true,
    bool showWaves = false,
  }) {
    return Row(
      children: [
        if (onBack != null) ...[
          GlassIconBtn(
            icon: LucideIcons.arrowLeft,
            size: 36,
            iconSize: 17,
            onTap: onBack,
          ),
          const SizedBox(width: 10),
        ],
        if (showLogo)
          TapatanLogo(
            size: TapatanLogoSize.sm,
            withWaves: showWaves,
            wavesActive: _nfcTapping,
          ),
        const SizedBox(width: 8),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: trailing != null
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: trailing,
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }

  // ── Screen 1: Landing Carousel (LandingScreen.tsx 1:1) ────────────────────

  static const _landingSlides = [
    (
      eyebrow: 'TAPATAN WALLET',
      title: 'Your card is your password.\nYour wallet is your card.',
      desc:
          'Unlock with a single JCOP4 smart card tap or your 6-digit PIN — built on real hardware silicon.',
    ),
    (
      eyebrow: 'TAP TO PAY',
      title: 'One tap.\nProven twice.',
      desc:
          'Arm with PIN or card presence, tap at Sar-E stores, and sign every transfer in under a second.',
    ),
    (
      eyebrow: 'DUAL-LAYER AI',
      title: 'An AI that\nwatches your back.',
      desc:
          'Every NFC session is screened locally for anomaly risk before a single peso leaves your balance.',
    ),
  ];

  Widget _buildLandingVisual() {
    final slideCardWidget = switch (_landingPage) {
      0 || 1 => SizedBox(
          key: const ValueKey('landing-card-stage'),
          height: 230,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < 3; i++)
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 260),
                  opacity: _landingPage == 1 ? 1.0 : 0.0,
                  child: AnimatedBuilder(
                    animation: _pulseController,
                    builder: (_, _) {
                      final p = ((_pulseController.value + i * 0.33) % 1.0);
                      return Opacity(
                        opacity: (0.45 * (1 - p)).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.72 + p * 0.55,
                          child: Container(
                            width: 210,
                            height: 210,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: i.isEven ? T.sky : T.teal,
                                width: 1.6,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              AnimatedBuilder(
                animation: _heroFloatController,
                builder: (_, child) {
                  final dy = _landingPage == 0
                      ? math.sin(_heroFloatController.value * math.pi * 2) * 5.0
                      : 0.0;
                  return Transform.translate(offset: Offset(0, dy), child: child);
                },
                child: TapatCard3D(
                  handle: _rememberedAccount?.displayHandle ?? '@maria',
                  holder: _rememberedAccount?.name.toUpperCase(),
                  forgedPads: 6,
                  litPads: 6,
                  hardwareInteraction: _landingPage == 1,
                  gyro: _landingPage == 0,
                  floating: _landingPage == 0,
                  nfcActive: _landingPage == 1,
                  armed: _landingPage == 1,
                  badge: _landingPage == 1 ? 'TAPAT LIVE' : null,
                  cameraPose: _landingPage == 0
                      ? const CardCameraPose(rotateX: 10, rotateY: -10, scale: 1.0)
                      : const CardCameraPose(rotateX: 8, rotateY: 12, scale: 0.88),
                ),
              ),
            ],
          ),
        ),
      _ => ConstrainedBox(
          key: const ValueKey('landing-shield-stage'),
          constraints: const BoxConstraints(minHeight: 230),
          child: Center(
            child: Glass(
              kind: GlassKind.strong,
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: T.skyPale,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(LucideIcons.shield, color: T.skyDeep, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Dual-Layer Risk Shield', style: T.text(14, w: T.w700)),
                            Text(
                              'JCOP4 EAL6+ Element + Anomaly AI',
                              style: T.text(11.5, color: T.inkSubtle),
                            ),
                          ],
                        ),
                      ),
                      Badge2('99.1%', color: T.teal, textColor: T.tealDark),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Glass(
                          kind: GlassKind.tint,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(LucideIcons.nfc, size: 18, color: T.tealDark),
                              const SizedBox(height: 8),
                              Text('Layer 1 · Chip', style: T.text(12.5, w: T.w700)),
                              const SizedBox(height: 2),
                              Text(
                                'ISO-7816 MAC & OwnerPIN lock',
                                style: T.text(11, color: T.inkMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Glass(
                          kind: GlassKind.glass,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(LucideIcons.sparkles, size: 18, color: T.skyDeep),
                              const SizedBox(height: 8),
                              Text('Layer 2 · AI Score', style: T.text(12.5, w: T.w700)),
                              const SizedBox(height: 2),
                              Text(
                                'Random Forest velocity screening',
                                style: T.text(11, color: T.inkMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
    };

    return DirectionalSwitcher(
      duration: const Duration(milliseconds: 250),
      direction: _landingDir,
      slideOffset: 0.08,
      disableHeroOnExit: false,
      child: slideCardWidget,
    );
  }

  Widget _buildLandingView() {
    final slide = _landingSlides[_landingPage];
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v < -220 && _landingPage < _landingSlides.length - 1) {
          _goLandingPage(_landingPage + 1);
        } else if (v > 220 && _landingPage > 0) {
          _goLandingPage(_landingPage - 1);
        }
      },
      child: LayoutBuilder(
        builder: (_, constraints) => SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopChrome(
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_savedAccounts.isNotEmpty)
                          PressScale(
                            onTap: _openPreferredSignIn,
                            child: Glass(
                              kind: GlassKind.pill,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              child: Text(
                                'Sign In (${_savedAccounts.length})',
                                style: T.text(12, w: T.w700, color: T.ink),
                              ),
                            ),
                          ),
                        if (_landingPage < 2) ...[
                          const SizedBox(width: 8),
                          PressScale(
                            onTap: () => _goLandingPage(2),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 6),
                              child: Text(
                                'Skip',
                                style: T.text(13, w: T.w600, color: T.inkMuted),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildLandingVisual(),
                        const SizedBox(height: 22),
                        DirectionalSwitcher(
                          duration: const Duration(milliseconds: 240),
                          direction: _landingDir,
                          slideOffset: 0.06,
                          disableHeroOnExit: false,
                          child: Column(
                            key: ValueKey('landing-copy-$_landingPage'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Badge2(
                                slide.eyebrow,
                                color: T.sky,
                                textColor: T.skyText,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                slide.title,
                                textAlign: TextAlign.center,
                                style: T.text(
                                  26,
                                  w: T.w800,
                                  color: T.ink,
                                  ls: -0.8,
                                  height: 1.12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  slide.desc,
                                  textAlign: TextAlign.center,
                                  style: T.text(13.5,
                                      color: T.inkMuted, height: 1.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_landingSlides.length, (i) {
                          final active = i == _landingPage;
                          return GestureDetector(
                            onTap: () => _goLandingPage(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 24 : 8,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active ? T.teal : T.inkOp(.14),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 18),
                      if (_landingPage < 2)
                        Btn(
                          width: double.infinity,
                          onTap: () => _goLandingPage(_landingPage + 1),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Continue'),
                                SizedBox(width: 6),
                                Icon(LucideIcons.arrowRight, size: 17),
                              ],
                            ),
                          ),
                        )
                      else ...[
                        Btn.text(
                          'Forge Your Card · Create Account',
                          width: double.infinity,
                          onTap: () => _switchView(
                            AuthView.signup,
                            resetSignupStep: 1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Btn.text(
                          'Tap Card / Sign In',
                          variant: BtnVariant.glass,
                          width: double.infinity,
                          onTap: _openPreferredSignIn,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Screen 2: Returning User Quick Unlock (ReturningUserScreen.tsx 1:1) ───

  Widget _buildQuickUnlockView() {
    final acc = _rememberedAccount;
    final whoName = acc?.name ?? 'Tapat Member';
    final whoHandle = acc?.displayHandle ?? '@tapat';
    final whoEmail = acc?.email ?? _emailController.text.trim();
    final pinLen = _pinController.text.length;

    return LayoutBuilder(
      builder: (_, constraints) => SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTopChrome(
                      showWaves: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GlassIconBtn(
                          icon: LucideIcons.rotateCcw,
                          size: 36,
                          iconSize: 15,
                          onTap: () {
                            _splashReveal.value = 0.0;
                            setState(() => _showingSplash = true);
                          },
                        ),
                        const SizedBox(width: 8),
                        PressScale(
                          onTap: () => _switchView(AuthView.login),
                          child: Glass(
                            kind: GlassKind.pill,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 7),
                            child: Text(
                              'Switch',
                              style: T.text(12, w: T.w700, color: T.ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'Welcome back, ${whoName.split(' ').first}',
                          style: T.text(19, w: T.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          whoEmail,
                          style: T.text(12, color: T.inkSubtle),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TapatCard3D(
                    heroTag: kHeroCardTag,
                    compact: true,
                    handle: whoHandle,
                    holder: whoName.toUpperCase(),
                    forgedPads: 6,
                    litPads: (_nfcUserInitiated || _nfcCompleted) ? 6 : pinLen,
                    hardwareInteraction: _nfcUserInitiated || _nfcCompleted,
                    chipError: _pinShake,
                    nfcActive: _nfcTapping,
                    armed: _nfcTapping,
                    badge: acc?.cardId.isNotEmpty == true ? 'JCOP4 BOUND' : null,
                    onTap: () => _handleNFCTapLogin(userInitiated: true),
                  ),
                  if (_savedAccounts.length > 1) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _savedAccounts.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final item = _savedAccounts[i];
                          final selected = item.email == whoEmail;
                          return PressScale(
                            onTap: () {
                              setState(() {
                                _emailController.text = item.email;
                                _pinController.clear();
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: selected ? T.tealPale : Colors.white,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(
                                  color: selected ? T.teal : T.surfaceBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.displayHandle,
                                    style: T.text(
                                      12,
                                      w: T.w700,
                                      color:
                                          selected ? T.tealDark : T.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  PressScale(
                    onTap: () => _handleNFCTapLogin(userInitiated: true),
                    child: Glass(
                      kind: GlassKind.tint,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: T.op(T.teal, .14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _nfcTapping ? LucideIcons.wifi : LucideIcons.nfc,
                              size: 15,
                              color: T.tealDark,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _isLoading
                                  ? 'Unlocking wallet...'
                                  : _nfcTapping
                                      ? 'Hold your card near the phone...'
                                      : _retrySecondsLeft > 0
                                          ? 'Scanning again in ${_retrySecondsLeft}s · Tap to retry'
                                          : (_nfcErrorNote ?? 'Tap card or enter PIN to sign in'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.text(12.5, w: T.w600, color: T.ink),
                            ),
                          ),
                          Icon(LucideIcons.chevronRight,
                              size: 16, color: T.inkSubtle),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ],
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    Numpad(
                      value: _pinController.text,
                      max: 6,
                      onChanged: _onQuickOrLoginPinChanged,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        LinkText(
                          'Use another account',
                          onTap: () => _switchView(AuthView.login),
                        ),
                        Text(
                          '·',
                          style: T.text(12, color: T.inkSubtle),
                        ),
                        LinkText(
                          'Create account',
                          onTap: () => _switchView(
                            AuthView.signup,
                            resetSignupStep: 1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Screen 3: Hardware Sign In / Saved Accounts (AuthScreen.tsx 'in') ─────

  Widget _buildLoginView() {
    final acc = _rememberedAccount;
    final pinLen = _pinController.text.length;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        _buildTopChrome(
          showWaves: true,
          onBack: () => _switchView(
            _hasRememberedAccount ? AuthView.quickUnlock : AuthView.landing,
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Badge2('HARDWARE SIGN IN', color: T.teal, textColor: T.tealDark),
        ),
        const SizedBox(height: 8),
        Text('Sign in with card or PIN', style: T.h1),
        const SizedBox(height: 4),
        Text(
          'Hold your JCOP4 card against the NFC antenna or enter your 6-digit PIN.',
          style: T.text(13, color: T.inkMuted),
        ),
        const SizedBox(height: 16),
        TapatCard3D(
          heroTag: kHeroCardTag,
          compact: true,
          handle: acc?.displayHandle ?? '@tapat',
          holder: acc?.name.toUpperCase(),
          forgedPads: 6,
          litPads: (_nfcUserInitiated || _nfcCompleted) ? 6 : pinLen,
          hardwareInteraction: _nfcUserInitiated || _nfcCompleted,
          chipError: _pinShake,
          nfcActive: _nfcTapping,
          armed: _nfcTapping,
          onTap: () => _handleNFCTapLogin(userInitiated: true),
        ),
        const SizedBox(height: 14),
        PressScale(
          onTap: () => _handleNFCTapLogin(userInitiated: true),
          child: Glass(
            kind: GlassKind.tint,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: T.btnLiquidGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.nfc,
                      color: Colors.white, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tap to sign in', style: T.text(14, w: T.w700)),
                      const SizedBox(height: 2),
                      Text(
                        _nfcTapping
                            ? 'Scanning your card...'
                            : _retrySecondsLeft > 0
                                ? 'Scanning again in ${_retrySecondsLeft}s...'
                                : (_nfcErrorNote ??
                                    'Hold card near the back of your phone'),
                        style: T.text(11.5, color: T.inkSubtle),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight,
                    size: 16, color: T.inkSubtle),
              ],
            ),
          ),
        ),
        if (_savedAccounts.isNotEmpty) ...[
          const SizedBox(height: 18),
          const SectionHeader('Previous accounts'),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _savedAccounts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final item = _savedAccounts[i];
                final selected =
                    AccountBackendService.normalizeEmail(_emailController.text) ==
                        item.email;
                final initials = item.name.trim().isNotEmpty
                    ? item.name
                        .trim()
                        .split(RegExp(r'\s+'))
                        .take(2)
                        .map((w) => w[0].toUpperCase())
                        .join()
                    : 'TP';
                return PressScale(
                  onTap: () {
                    _pauseBackgroundNfcForManualTyping();
                    setState(() {
                      _emailController.text = item.email;
                      _pinController.clear();
                    });
                  },
                  child: Glass(
                    kind: selected ? GlassKind.tint : GlassKind.glass,
                    width: 224,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: T.btnLiquidGradient,
                          ),
                          child: Center(
                            child: Text(
                              initials,
                              style: T.text(12.5,
                                  w: T.w800, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(13, w: T.w700),
                              ),
                              Text(
                                '${item.displayHandle} · ₱${item.balance.toStringAsFixed(0)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(11, color: T.inkSubtle),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 18),
        Glass(
          kind: GlassKind.strong,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Field(
                label: 'Email address',
                controller: _emailController,
                hint: 'you@email.com',
                keyboardType: TextInputType.emailAddress,
                onChanged: (_) => _pauseBackgroundNfcForManualTyping(),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Auto-logs in on 6th PIN digit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.text(11.5, color: T.inkSubtle),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LinkText(
                    _showLoginNumpad ? 'Use keyboard' : 'Use numpad',
                    onTap: () =>
                        setState(() => _showLoginNumpad = !_showLoginNumpad),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_showLoginNumpad)
                Numpad(
                  value: _pinController.text,
                  max: 6,
                  onChanged: _onQuickOrLoginPinChanged,
                )
              else
                Field(
                  label: '6-digit PIN',
                  mono: true,
                  controller: _pinController,
                  hint: '••••••',
                  obscure: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 6,
                  onChanged: (v) {
                    _pauseBackgroundNfcForManualTyping();
                    _onQuickOrLoginPinChanged(v);
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('New to tap@tan? ',
                style: T.text(12.5, color: T.inkMuted)),
            LinkText(
              'Forge your card',
              onTap: () => _switchView(AuthView.signup, resetSignupStep: 1),
            ),
          ],
        ),
      ],
    );
  }

  // ── Screen 4: 4-Stage Card Forge Signup (AuthScreen.tsx 'up' 1:1) ─────────

  Widget _buildForgeStepBar() {
    const labels = ['Handle', 'X-Ray', 'Contacts', 'KYC & Seal'];
    final current = _view == AuthView.registerCard ? 4 : _signupStep;
    return Row(
      children: List.generate(4, (i) {
        final n = i + 1;
        final done = n <= current;
        final curr = n == current;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < 3 ? 6 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    gradient: done ? T.btnLiquidGradient : null,
                    color: done ? null : T.inkOp(.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.text(
                    10.5,
                    w: curr ? T.w700 : T.w600,
                    color: curr ? T.ink : T.inkSubtle,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildForgeHeroStage() {
    final activePin =
        _pinConfirmPhase ? _confirmPinController.text : _pinController.text;
    final pose = switch (_signupStep) {
      1 => const CardCameraPose(rotateX: 8, rotateY: -12, scale: 1.02),
      2 => const CardCameraPose(rotateX: 10, rotateY: 6, scale: 0.98),
      3 => const CardCameraPose(rotateX: 4, rotateY: 12, scale: 1.05),
      _ => const CardCameraPose(rotateX: 5, rotateY: -5, scale: 1.0),
    };
    final stageTelemetry = switch (_signupStep) {
      1 => '30° · HANDLE ENGRAVE',
      2 => _xrayLayerInspect ? 'SILICON X-RAY · 3 LAYERS' : 'ISO 14443-A · CARD VIEW',
      3 => 'CHIP WELD · ${activePin.length}/6 PADS',
      _ => 'JCOP4 · READY TO SEAL',
    };

    final stageBody = (_signupStep == 2 && _xrayLayerInspect)
        ? Glass(
            key: const ValueKey('forge-xray'),
            kind: GlassKind.strong,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'SILICON X-RAY · JCOP4',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.mono(10.5, w: T.w700, color: T.tealDark, ls: 0.8),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _xrayLayerInspect = false),
                      child: Badge2('3-Layer Die',
                          color: T.sky, textColor: T.skyText),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _xrayLayerTile(
                  layer: 'L1 · NFC Loop',
                  title: 'Copper Antenna · 13.56 MHz',
                  detail: 'ISO/IEC 14443-A Type 4 · Handle $_effectiveHandle',
                  color: T.sky,
                ),
                const SizedBox(height: 8),
                _xrayLayerTile(
                  layer: 'L2 · Element',
                  title: 'NXP JCOP4 J3R150 · CC EAL6+',
                  detail: 'Hardware OwnerPIN + Turing Composition MAC',
                  color: T.teal,
                ),
                const SizedBox(height: 8),
                _xrayLayerTile(
                  layer: 'L3 · Applet',
                  title: 'AID F07461706174616E0101',
                  detail:
                      'Bound email: ${_emailController.text.trim().isEmpty ? 'pending' : _emailController.text.trim()}',
                  color: T.skyDeep,
                ),
              ],
            ),
          )
        : Container(
            key: const ValueKey('forge-card-studio'),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  T.white(.72),
                  T.op(T.skyPale, .45),
                ],
              ),
              border: Border.all(color: T.op(T.skyDeep, .08)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: T.white(.86),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _signupStep == 4 ? T.tealBright : T.skyDeep,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                stageTelemetry,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.mono(9.5, w: T.w700, color: T.inkSub, ls: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_signupStep == 2) ...[
                      const SizedBox(width: 8),
                      LinkText(
                        'Show X-Ray',
                        onTap: () => setState(() => _xrayLayerInspect = true),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _signupStep == 2
                      ? () => setState(() => _xrayLayerInspect = true)
                      : null,
                  child: TapatCard3D(
                    handle: _effectiveHandle,
                    holder: _nameController.text.trim().isNotEmpty
                        ? _nameController.text.trim().toUpperCase()
                        : 'NEW CARDHOLDER',
                    forgedPads: 6,
                    litPads: _signupStep == 3 ? activePin.length : 6,
                    hardwareInteraction: _signupStep == 4,
                    chipError: _pinShake,
                    armed: _signupStep == 4,
                    badge: _signupStep == 4 ? 'FORGE READY' : null,
                    cameraPose: pose,
                  ),
                ),
              ],
            ),
          );

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: stageBody,
    );
  }

  Widget _xrayLayerTile({
    required String layer,
    required String title,
    required String detail,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: T.op(color, .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: T.op(color, .22)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(layer, style: T.mono(10, w: T.w700, color: color)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.text(12.5, w: T.w700)),
                Text(detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.text(10.5, color: T.inkSubtle)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignupView() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        _buildTopChrome(
          onBack: () {
            if (_signupStep > 1) {
              _goSignupStep(_signupStep - 1);
            } else {
              _switchView(
                _hasRememberedAccount
                    ? AuthView.quickUnlock
                    : AuthView.landing,
              );
            }
          },
        ),
        const SizedBox(height: 12),
        _buildForgeStepBar(),
        const SizedBox(height: 14),
        _buildForgeHeroStage(),
        const SizedBox(height: 16),
        DirectionalSwitcher(
          duration: const Duration(milliseconds: 250),
          direction: _signupStepDir,
          slideOffset: 0.06,
          disableHeroOnExit: false,
          child: KeyedSubtree(
            key: ValueKey('forge-step-$_signupStep'),
            child: switch (_signupStep) {
              1 => _buildForgeStep1Identity(),
              2 => _buildForgeStep2Xray(),
              3 => _buildForgeStep3Contacts(),
              _ => _buildForgeStep4Seal(),
            },
          ),
        ),
      ],
    );
  }

  Widget _buildForgeStep1Identity() {
    final ready = _nameController.text.trim().length >= 2 &&
        _emailController.text.trim().isNotEmpty;
    return Glass(
      kind: GlassKind.strong,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'STEP 1 OF 4 · CARD IDENTITY',
            style: T.mono(10, w: T.w700, color: T.skyDeep, ls: 1.4),
          ),
          const SizedBox(height: 4),
          Text('Engrave your identity.', style: T.text(20, w: T.w800, ls: -0.5)),
          const SizedBox(height: 4),
          Text(
            'Print your cardholder name and @handle onto the hardware card.',
            style: T.text(12.5, color: T.inkSubtle),
          ),
          const SizedBox(height: 14),
          Field(
            label: 'Full name',
            controller: _nameController,
            hint: 'e.g. Maria Clara Reyes',
            onChanged: (v) {
              _syncHandleFromName(v);
              setState(() {});
            },
          ),
          Field(
            label: 'Card @handle',
            mono: true,
            controller: _handleController,
            hint: '@maria',
            onChanged: (_) {
              _handleManuallyEdited = true;
              setState(() {});
            },
          ),
          Field(
            label: 'Email',
            controller: _emailController,
            hint: 'you@email.com',
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => setState(() {}),
          ),
          Field(
            label: 'Phone',
            controller: _phoneController,
            hint: '+63 9XX XXX XXXX',
            keyboardType: TextInputType.phone,
            onChanged: (_) => setState(() {}),
          ),
          Field(
            label: 'Home address',
            controller: _addressController,
            hint: 'City, Province',
            onChanged: (_) => setState(() {}),
          ),
          Btn(
            width: double.infinity,
            disabled: !ready,
            onTap: _validateStep1AndAdvance,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Next: Inspect Silicon X-Ray'),
                  SizedBox(width: 6),
                  Icon(LucideIcons.chevronRight, size: 17),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForgeStep2Xray() {
    return Glass(
      kind: GlassKind.strong,
      padding: const EdgeInsets.all(18),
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
                      'STEP 2 OF 4 · SILICON X-RAY',
                      style: T.mono(10, w: T.w700, color: T.skyDeep, ls: 1.4),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Provisioning Blueprint',
                      style: T.text(19, w: T.w800, ls: -0.5),
                    ),
                  ],
                ),
              ),
              LinkText(
                _xrayLayerInspect ? 'Show card' : 'Show X-Ray',
                onTap: () =>
                    setState(() => _xrayLayerInspect = !_xrayLayerInspect),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your JCOP4 applet stores the cryptographic MAC key locally — zero card secrets ever touch cloud storage.',
            style: T.text(12.5, color: T.inkMuted, height: 1.42),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Btn.text(
                '‹ Back',
                variant: BtnVariant.glass,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onTap: () => _goSignupStep(1),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Btn(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  onTap: () => _goSignupStep(3),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Next: Program 6-Digit PIN'),
                        SizedBox(width: 6),
                        Icon(LucideIcons.chevronRight, size: 17),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildForgeStep3Contacts() {
    final activePin =
        _pinConfirmPhase ? _confirmPinController.text : _pinController.text;
    return Glass(
      kind: GlassKind.strong,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STEP 3 OF 4 · 6-PIN GOLD CONTACTS',
                      style: T.mono(10, w: T.w700, color: T.skyDeep, ls: 1.4),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _pinConfirmPhase
                          ? 'Confirm 6-Digit PIN'
                          : 'Solder 6-Digit PIN',
                      style: T.text(19, w: T.w800, ls: -0.5),
                    ),
                  ],
                ),
              ),
              if (_pinConfirmPhase)
                LinkText(
                  'Re-enter',
                  onTap: () => setState(() {
                    _pinConfirmPhase = false;
                    _pinController.clear();
                    _confirmPinController.clear();
                  }),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _pinConfirmPhase
                ? 'Tap all 6 gold contacts on the card again to confirm.'
                : 'Each digit lights one gold contact pad on your card.',
            style: T.text(12, color: T.inkSubtle),
          ),
          const SizedBox(height: 10),
          Numpad(
            value: activePin,
            max: 6,
            onChanged: _onForgePinPadChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildForgeStep4Seal() {
    final hasId = _capturedIdPath != null;
    final kycDone = hasId && _faceVerified;
    final doneCount = (hasId ? 1 : 0) + (_faceVerified ? 1 : 0);
    final hasPreviewFile = hasId && File(_capturedIdPath!).existsSync();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STEP 4 OF 4 · BIOMETRIC SEAL',
                      style: T.mono(10, w: T.w700, color: T.skyDeep, ls: 1.4),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Verify ID & seal your card.',
                      style: T.text(20, w: T.w800, ls: -0.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kycDone ? T.tealPale : T.trackBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$doneCount / 2 Checks',
                  style: T.mono(
                    10.5,
                    w: T.w700,
                    color: kycDone ? T.tealPressed : T.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        PressScale(
          onTap: _captureValidId,
          child: Glass(
            kind: hasId ? GlassKind.tint : GlassKind.strong,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (hasPreviewFile)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(_capturedIdPath!),
                          width: 56,
                          height: 38,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: T.tealPale,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(LucideIcons.check,
                                color: T.tealDark, size: 22),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: hasId ? T.tealPale : T.skyPale,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          hasId ? LucideIcons.check : LucideIcons.scanLine,
                          color: hasId ? T.tealDark : T.skyDeep,
                          size: 21,
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasId
                                ? (_capturedIdType ?? 'Government Valid ID')
                                : 'Scan Valid ID · Auto-OCR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(14.5, w: T.w800),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hasId
                                ? (_capturedIdMask != null
                                    ? 'OCR verified · $_capturedIdMask'
                                    : 'OCR document check passed')
                                : 'Camera automatically identifies ID type',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(
                              11.5,
                              w: hasId ? T.w600 : T.w500,
                              color: hasId ? T.tealPressed : T.inkSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: hasId ? T.tealPale : T.inputFill,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        hasId ? 'Rescan' : 'Scan',
                        style: T.mono(
                          10.5,
                          w: T.w700,
                          color: hasId ? T.tealPressed : T.skyDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!hasId) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final docLabel in const [
                        'National ID',
                        "Driver's License",
                        'Passport',
                        'UMID',
                        'LTO OR/CR',
                      ])
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: T.trackBg,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            docLabel,
                            style: T.text(10.5, w: T.w600, color: T.inkSub),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        PressScale(
          onTap: _startFaceLiveness,
          child: Glass(
            kind: _faceVerified ? GlassKind.tint : GlassKind.strong,
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _faceVerified ? T.tealPale : T.skyPale,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _faceVerified ? LucideIcons.check : LucideIcons.scanFace,
                    color: _faceVerified ? T.tealDark : T.skyDeep,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Live face liveness',
                          style: T.text(14.5, w: T.w800)),
                      const SizedBox(height: 2),
                      Text(
                        _faceVerified
                            ? 'Liveness confirmed ✓'
                            : 'Center → Blink → Smile',
                        style: T.text(
                          11.5,
                          w: _faceVerified ? T.w600 : T.w500,
                          color: _faceVerified ? T.tealPressed : T.inkSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(LucideIcons.chevronRight,
                    size: 16, color: T.inkSubtle),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SlideToConfirm(
          label: kycDone
              ? 'Slide to Forge Card & Bind NFC'
              : 'Complete ID & Face Check First',
          disabled: !kycDone,
          onConfirm: _advanceToBindStep,
        ),
      ],
    );
  }

  // ── Register / Bind JCOP4 Card View ───────────────────────────────────────

  Widget _buildRegisterCardView() {
    final holderName = _nameController.text.trim();
    final scanState = switch (_cardStep) {
      'scanning' => CardScanState.scanning,
      'success' => CardScanState.success,
      'error' => CardScanState.retry,
      _ => CardScanState.idle,
    };
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        _buildTopChrome(
          onBack: () => _switchView(AuthView.signup, resetSignupStep: 4),
        ),
        const SizedBox(height: 12),
        _buildForgeStepBar(),
        const SizedBox(height: 16),
        Glass(
          kind: GlassKind.strong,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              CardNfcScanStage(
                state: scanState,
                handle: _effectiveHandle,
                holder: holderName.isNotEmpty
                    ? holderName.toUpperCase()
                    : 'NEW CARDHOLDER',
                litPads: 6,
                compact: true,
                maxCardWidth: 258,
                badge: _cardStep == 'success' ? 'CARD BOUND' : 'TAP TO BIND',
                retrySecondsLeft: _retrySecondsLeft,
                onTapCard: () => _handleCardRegister(simulate: false),
              ),
              const SizedBox(height: 12),
              Text(
                _cardStep == 'success'
                    ? 'Account Saved & Card Bound'
                    : _cardStep == 'scanning'
                        ? 'Hold Card Steady...'
                        : 'Link your tap@tan card',
                style: T.text(18, w: T.w800),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                _cardStep == 'success'
                    ? 'Your card is now linked to ${holderName.isEmpty ? 'your account' : holderName}. Entering tap@tan...'
                    : _retrySecondsLeft > 0
                        ? 'Hold your card flat against the back of your phone.'
                        : 'Secures ${holderName.isEmpty ? 'your' : '$holderName\'s'} identity directly inside the encrypted chip.',
                style: T.text(
                  12.5,
                  color: _cardStep == 'error'
                      ? const Color(0xFFBE123C)
                      : T.inkMuted,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              Btn.text(
                _cardStep == 'scanning'
                    ? 'Scanning Card...'
                    : _retrySecondsLeft > 0
                        ? 'Try Again (${_retrySecondsLeft}s)'
                        : 'Tap & Link Smart Card',
                width: double.infinity,
                disabled: _cardStep == 'scanning' || _cardStep == 'success',
                onTap: () => _handleCardRegister(simulate: false),
              ),
              const SizedBox(height: 10),
              Btn.text(
                'Set up card later',
                variant: BtnVariant.glass,
                width: double.infinity,
                disabled: _cardStep == 'scanning' || _cardStep == 'success',
                onTap: () => _handleCardRegister(simulate: true),
              ),
              const SizedBox(height: 12),
              LinkText(
                '‹ Back to KYC & Seal',
                onTap: () => _switchView(AuthView.signup, resetSignupStep: 4),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_heroFloatController.isAnimating != _wantsHeroFloat ||
        _pulseController.isAnimating != _wantsPulse) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncAnimations());
    }

    return Scaffold(
      backgroundColor: T.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AppBackground(
            child: SafeArea(
              child: HeroMode(
                enabled: !_showingSplash,
                child: ValueListenableBuilder<double>(
                  valueListenable: _splashReveal,
                  builder: (_, reveal, child) {
                    final t = Curves.easeOutCubic.transform(reveal.clamp(0.0, 1.0));
                    return Opacity(
                      opacity: (0.45 + 0.55 * t).clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 18.0 * (1.0 - t)),
                        child: Transform.scale(
                          scale: 0.945 + 0.055 * t,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: DirectionalSwitcher(
                    duration: const Duration(milliseconds: 250),
                    direction: _authNavDir,
                    slideOffset: 0.055,
                    child: KeyedSubtree(
                      key: ValueKey(_view),
                      child: switch (_view) {
                        AuthView.landing => _buildLandingView(),
                        AuthView.quickUnlock => _buildQuickUnlockView(),
                        AuthView.login => _buildLoginView(),
                        AuthView.signup => _buildSignupView(),
                        AuthView.registerCard => _buildRegisterCardView(),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_showingSplash)
            Positioned.fill(
              child: SplashIntro(
                onRevealProgress: (v) => _splashReveal.value = v,
                onDone: _onSplashComplete,
              ),
            ),
        ],
      ),
    );
  }
}
