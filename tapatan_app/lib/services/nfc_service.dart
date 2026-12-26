import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'card_wallet_protocol.dart';
import 'jcop_apdu_service.dart';
import 'nfc_context_bridge.dart';
import 'offline_voucher_ledger.dart';

// ── Card Identity ──────────────────────────────────────────────────────────

/// The permanent identity record stored in the TapatMFAApplet EEPROM.
class CardIdentity {
  final String cardId;     // e.g. "CARD_..."
  final String owner;      // registered user email
  final String name;       // registered cardholder name
  final String registeredAt;

  CardIdentity({
    required this.cardId,
    required this.owner,
    this.name = '',
    required this.registeredAt,
  });

  factory CardIdentity.fromJson(Map<String, dynamic> json) => CardIdentity(
        cardId:
            (json['tapatan_id'] ?? json['cardId'] ?? '').toString().trim(),
        owner: (json['owner'] ?? '').toString().trim(),
        name: (json['name'] ?? '').toString().trim(),
        registeredAt: (json['registered_at'] ??
                DateTime.now().toIso8601String())
            .toString(),
      );

  Map<String, dynamic> toJson() => {
        'tapatan_id': cardId,
        'cardId': cardId,
        'owner': owner,
        if (name.isNotEmpty) 'name': name,
      };
}

// ── Payment Token ──────────────────────────────────────────────────────────

/// A short-lived payment token written to the card before a POS tap.
class TokenPayload {
  final String cardId;
  final double? amount;
  final String token;
  final DateTime timestamp;
  final int lastInputTime;

  TokenPayload({
    required this.cardId,
    this.amount,
    required this.token,
    required this.timestamp,
    required this.lastInputTime,
  });

  factory TokenPayload.fromJson(Map<String, dynamic> json) => TokenPayload(
        cardId: (json['cardId'] ??
                json['tapatan_id'] ??
                NfcService.kDefaultCardId)
            .toString(),
        amount: json['amount'] != null
            ? double.tryParse(json['amount'].toString())
            : null,
        token: (json['token'] ??
                'TOKEN_${DateTime.now().millisecondsSinceEpoch}')
            .toString(),
        timestamp: DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
            DateTime.now(),
        lastInputTime: json['lastInputTime'] is int
            ? json['lastInputTime'] as int
            : DateTime.now().millisecondsSinceEpoch,
      );

  Map<String, dynamic> toJson() => {
        'cardId': cardId,
        'tapatan_id': cardId,
        'amount': amount?.toString(),
        'token': token,
        'timestamp': timestamp.toIso8601String(),
        'lastInputTime': lastInputTime,
      };
}

// ── Strict TapatMFAApplet JCOP4 NFC Service (Turing Composition) ──────────

class NfcService {
  static const String kDefaultCardId = 'TAPAT_JCOP4_8821';
  static const String kDefaultUid = '04:7A:93:E2:10:88:01';

  /// Global single-action lock so a single physical tap is never processed
  /// twice as two separate actions (e.g., sign-in + another sign-in).
  static bool _isBusy = false;
  static DateTime? _lastSuccessTime;

  static Future<void> stopSession({
    String? alertMessage,
    String? errorMessage,
  }) async {
    _isBusy = false;
    try {
      await NfcManager.instance.stopSession(
        alertMessageIos: alertMessage,
        errorMessageIos: errorMessage,
      );
    } catch (_) {}
    if (!_isBusy) {
      await NfcContextBridge.endScan();
    }
  }

  static String get _holdCardInstruction => Platform.isIOS
      ? 'top of your iPhone'
      : 'back of the phone';

  /// Generates a cryptographically-random unique card ID within the 25-char
  /// compact limit so `TCW2` envelopes stay under the 128-byte EEPROM ceiling.
  static String generateCardId() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rng = Random.secure();
    final suffix = String.fromCharCodes(
      Iterable.generate(
        6,
        (_) => chars.codeUnitAt(rng.nextInt(chars.length)),
      ),
    );
    final ts36 =
        DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    return 'CARD_${ts36}_$suffix';
  }

  /// Returns true if NFC is available and enabled.
  static Future<bool> _nfcAvailable() async {
    try {
      return await NfcManager.instance.checkAvailability() ==
          NfcAvailability.enabled;
    } catch (_) {
      return false;
    }
  }

  /// Runs a strict single-shot ISO-7816 NFC session (`SELECT 0xA4` + optional
  /// Turing mutual challenge-response `0x88`) so multi-step read-modify-write
  /// flows (`GET DATA 0xCA` -> `STORE DATA 0xE2`) complete within ONE tap.
  static Future<Map<String, dynamic>> _runCardSession({
    required String iosPrompt,
    int timeoutSeconds = 20,
    bool requireMutualAuth = true,
    required Future<Map<String, dynamic>> Function(NfcTag tag, String uid)
        onCardReady,
  }) async {
    if (!await _nfcAvailable()) {
      return {
        'success': false,
        'error':
            'NFC is disabled or unavailable on this device. Enable NFC in Settings to scan your Tapat JCOP4 card.',
      };
    }

    if (_isBusy) {
      try {
        await NfcManager.instance.stopSession();
      } catch (_) {}
    }
    _isBusy = true;

    final completer = Completer<Map<String, dynamic>>();
    bool tagHandled = false;

    try {
      final scanGen = await NfcContextBridge.beginScan();
      await NfcManager.instance.startSession(
        pollingOptions: {
          NfcPollingOption.iso14443,
        },
        alertMessageIos: iosPrompt,
        onSessionErrorIos: (NfcReaderSessionErrorIos err) {
          if (!tagHandled && !completer.isCompleted) {
            _isBusy = false;
            unawaited(NfcContextBridge.endScan(scanGen));
            completer.complete({
              'success': false,
              'cancelled': true,
              'error': err.message.isNotEmpty
                  ? err.message
                  : 'NFC operation cancelled.',
            });
          }
        },
        onDiscovered: (NfcTag tag) async {
          if (tagHandled || completer.isCompleted) return;
          tagHandled = true;

          try {
            if (!Platform.isAndroid && !Platform.isIOS) {
              await stopSession(
                errorMessage: 'NFC smart card requires Android or iOS.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'error':
                      'ISO-7816 TapatMFAApplet requires Android or iOS NFC.',
                });
              }
              return;
            }

            final uidRes = await JcopApduService.readCardUid(tag);
            final uid = (uidRes['uid'] as String?) ?? '';

            if (!JcopApduService.isIso7816SupportedTag(tag)) {
              await stopSession(
                errorMessage: 'Unauthorized card — Tapat JCOP4 required.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'unauthorizedCard': true,
                  'error':
                      'Unauthorized NFC Card: Only an authentic Tapat JCOP4 Smart Card with Turing Composition is supported.',
                });
              }
              return;
            }

            await JcopApduService.configureTagTimeout(tag, timeoutMs: 5000);

            final selectRes = await JcopApduService.selectApplet(tag);
            if (selectRes['success'] != true) {
              await stopSession(errorMessage: 'Unauthorized NFC card.');
              if (!completer.isCompleted) {
                completer.complete(selectRes);
              }
              return;
            }

            if (requireMutualAuth) {
              var nonce = selectRes['nonce'] as dynamic;
              if (nonce == null) {
                final chal = await JcopApduService.getChallenge(tag);
                if (chal['success'] == true) {
                  nonce = chal['nonce'];
                }
              }
              if (nonce != null) {
                final authRes =
                    await JcopApduService.sendChallengeResponse(tag, nonce);
                if (authRes['success'] != true) {
                  await stopSession(
                    errorMessage: 'Turing mutual authentication failed.',
                  );
                  if (!completer.isCompleted) {
                    completer.complete(authRes);
                  }
                  return;
                }
              }
            }

            final res = await onCardReady(tag, uid);
            if (res['success'] == true) {
              _lastSuccessTime = DateTime.now();
              await stopSession(
                alertMessage: (res['iosAlert'] as String?) ??
                    'Tapat JCOP4 Verified ✓',
              );
            } else {
              await stopSession(
                errorMessage:
                    (res['iosError'] as String?) ?? 'Card verification failed.',
              );
            }

            if (!completer.isCompleted) {
              completer.complete(res);
            }
          } catch (e) {
            await stopSession(
              errorMessage: 'NFC interrupted — hold card steady.',
            );
            if (!completer.isCompleted) {
              completer.complete({
                'success': false,
                'error':
                    'NFC interrupted — hold your Tapat JCOP4 card steady against the $_holdCardInstruction.',
              });
            }
          }
        },
      );

      Future.delayed(Duration(seconds: timeoutSeconds), () async {
        if (!completer.isCompleted) {
          await stopSession(errorMessage: 'No Tapat JCOP4 card detected.');
          if (!completer.isCompleted) {
            completer.complete({
              'success': false,
              'error':
                  'No Tapat JCOP4 Smart Card detected — hold your card steady against the $_holdCardInstruction.',
            });
          }
        }
      });
    } catch (e) {
      await stopSession();
      if (!completer.isCompleted) {
        completer.complete({
          'success': false,
          'error': 'Failed to start NFC session: $e',
        });
      }
    }

    return completer.future;
  }

  /// Strictly reads a Turing-composed JSON payload from `TapatMFAApplet`
  /// over ISO-DEP in a single fast round-trip (`SELECT 0xA4` -> `"TPT4"` handshake
  /// -> `GET DATA 0xCA` -> `'T','M'` Turing frame + 4-byte `TMAC` verification).
  /// Any non-Tapat NFC card (MIFARE, NTAG, EMV bank card, etc.) is immediately rejected.
  static Future<Map<String, dynamic>> _readCardPayload({
    int timeoutSeconds = 20,
    bool preferIdentity = false,
  }) async {
    if (!await _nfcAvailable()) {
      return {
        'success': false,
        'error':
            'NFC is disabled or unavailable on this device. Enable NFC in Settings to scan your Tapat JCOP4 card.',
      };
    }

    if (_isBusy) {
      try {
        await NfcManager.instance.stopSession();
      } catch (_) {}
    }
    _isBusy = true;

    final completer = Completer<Map<String, dynamic>>();
    bool tagHandled = false;

    try {
      final scanGen = await NfcContextBridge.beginScan();
      await NfcManager.instance.startSession(
        pollingOptions: {
          NfcPollingOption.iso14443,
        },
        alertMessageIos:
            'Hold the top of your iPhone near your Tapat JCOP4 Smart Card.',
        onSessionErrorIos: (NfcReaderSessionErrorIos err) {
          if (!tagHandled && !completer.isCompleted) {
            _isBusy = false;
            unawaited(NfcContextBridge.endScan(scanGen));
            completer.complete({
              'success': false,
              'cancelled': true,
              'error': err.message.isNotEmpty
                  ? err.message
                  : 'NFC scan cancelled.',
            });
          }
        },
        onDiscovered: (NfcTag tag) async {
          if (tagHandled || completer.isCompleted) return;
          tagHandled = true;

          try {
            final uidRes = await JcopApduService.readCardUid(tag);
            final uid = uidRes['uid'] as String? ?? '';

            if (!Platform.isAndroid && !Platform.isIOS) {
              await stopSession(
                errorMessage: 'NFC smart card requires Android or iOS.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'error':
                      'ISO-7816 TapatMFAApplet requires Android or iOS NFC.',
                });
              }
              return;
            }

            if (!JcopApduService.isIso7816SupportedTag(tag)) {
              await stopSession(
                errorMessage: 'Unauthorized card — Tapat JCOP4 required.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'unauthorizedCard': true,
                  'error':
                      'Unauthorized NFC Card: Only an authentic Tapat JCOP4 Smart Card with Turing Composition is supported.',
                });
              }
              return;
            }

            await JcopApduService.configureTagTimeout(tag, timeoutMs: 5000);

            if (preferIdentity) {
              final fastSelect = await JcopApduService.selectApplet(
                tag,
                fastReadIdentity: true,
              );
              if (fastSelect['success'] == true &&
                  (fastSelect['identityText'] as String?)?.isNotEmpty == true) {
                _lastSuccessTime = DateTime.now();
                await stopSession(
                  alertMessage: 'Tapat JCOP4 Verified ✓',
                );
                if (!completer.isCompleted) {
                  completer.complete({
                    'success': true,
                    'text': fastSelect['identityText'],
                    'uid': uid,
                  });
                }
                return;
              }
            }

            final selectRes = await JcopApduService.selectApplet(tag);
            if (selectRes['success'] != true) {
              await stopSession(
                errorMessage: 'Unauthorized NFC card.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'unauthorizedCard': true,
                  'error': selectRes['error'] ??
                      'Unauthorized NFC Card: TapatMFAApplet not found on this card.',
                });
              }
              return;
            }

            final dataRes = await JcopApduService.getDataFromCard(
              tag,
              p1: preferIdentity ? 0x01 : 0x00,
            );
            if (dataRes['success'] != true) {
              await stopSession(
                errorMessage: 'Card verification failed.',
              );
              if (!completer.isCompleted) {
                completer.complete(dataRes);
              }
              return;
            }

            await stopSession(
              alertMessage: 'Tapat JCOP4 Verified ✓',
            );

            _lastSuccessTime = DateTime.now();
            if (!completer.isCompleted) {
              completer.complete({
                'success': true,
                'text': dataRes['text'],
                'uid': uid,
              });
            }
          } catch (e) {
            await stopSession(
              errorMessage: 'NFC read interrupted — hold card steady.',
            );
            if (!completer.isCompleted) {
              completer.complete({
                'success': false,
                'error':
                    'NFC read interrupted — hold your Tapat JCOP4 card steady against the $_holdCardInstruction.',
              });
            }
          }
        },
      );

      Future.delayed(Duration(seconds: timeoutSeconds), () async {
        if (!completer.isCompleted) {
          await stopSession(
            errorMessage: 'No Tapat JCOP4 card detected.',
          );
          if (!completer.isCompleted) {
            completer.complete({
              'success': false,
              'error':
                  'No Tapat JCOP4 Smart Card detected — hold your card steady against the $_holdCardInstruction.',
            });
          }
        }
      });
    } catch (e) {
      await stopSession();
      if (!completer.isCompleted) {
        completer.complete({
          'success': false,
          'error': 'Failed to start NFC session: $e',
        });
      }
    }

    return completer.future;
  }

  /// Strictly writes a Turing-composed JSON frame to `TapatMFAApplet` (`STORE DATA 0xE2`).
  static Future<Map<String, dynamic>> _writeCardPayload(
    String text, {
    String successMsg = 'Written successfully.',
    int timeoutSeconds = 20,
    bool isIdentity = false,
  }) async {
    return _runCardSession(
      iosPrompt: isIdentity
          ? 'Hold the top of your iPhone near your Tapat JCOP4 Card to register.'
          : 'Hold the top of your iPhone near your Tapat JCOP4 Card to arm payment.',
      timeoutSeconds: timeoutSeconds,
      onCardReady: (tag, uid) async {
        final storeRes = await JcopApduService.storeDataOnCard(
          tag,
          text,
          p1: isIdentity ? 0x01 : 0x00,
        );
        if (storeRes['success'] != true) {
          return {
            ...storeRes,
            'iosError': 'Failed to write to card.',
          };
        }
        return {
          'success': true,
          'uid': uid,
          'iosAlert': successMsg,
        };
      },
    );
  }

  // ── Helper: POS offline spend reconciliation across taps ─────────────────

  static Future<({int reconciledCentavos, int baseSeq, int nextBalanceCentavos})>
      _checkAndComputeReconciliation({
    required CardWalletRecord? existing,
    required String cardId,
    required String email,
    required int phoneBalanceCentavos,
  }) async {
    final lastSnap = await OfflineVoucherLedger.getLastCardSnapshot(cardId);
    if (existing == null || existing.isLegacy || !existing.posTagValid) {
      final prevSeq = existing?.walletSeq ?? lastSnap?.walletSeq ?? 0;
      return (
        reconciledCentavos: 0,
        baseSeq: prevSeq,
        nextBalanceCentavos: phoneBalanceCentavos,
      );
    }

    final expectedHash = TapatanCardWalletCodec.accountHashForEmail(email);
    final sameAcct = existing.accountHash.length == 4 &&
        existing.accountHash[0] == expectedHash[0] &&
        existing.accountHash[1] == expectedHash[1] &&
        existing.accountHash[2] == expectedHash[2] &&
        existing.accountHash[3] == expectedHash[3];

    if (!sameAcct) {
      return (
        reconciledCentavos: 0,
        baseSeq: existing.walletSeq,
        nextBalanceCentavos: phoneBalanceCentavos,
      );
    }

    var deltaCentavos = 0;
    if (lastSnap != null &&
        lastSnap.ownerEmail.toLowerCase() == email.trim().toLowerCase() &&
        existing.walletSeq > lastSnap.walletSeq &&
        lastSnap.balanceCentavos > existing.balanceCentavos) {
      deltaCentavos = lastSnap.balanceCentavos - existing.balanceCentavos;
    }

    final effectiveBalanceCentavos =
        (phoneBalanceCentavos - deltaCentavos).clamp(0, 0xFFFFFFFF);
    return (
      reconciledCentavos: deltaCentavos,
      baseSeq: existing.walletSeq,
      nextBalanceCentavos: effectiveBalanceCentavos,
    );
  }

  static Future<CardWalletRecord?> _readExistingRecordOnTag(
    NfcTag tag,
    String uid,
  ) async {
    final dataRes = await JcopApduService.getDataFromCard(tag, p1: 0x00);
    if (dataRes['success'] != true) {
      if (dataRes['unauthorizedCard'] == true) {
        throw StateError(
          (dataRes['error'] as String?) ??
              'Unauthorized NFC Card: Failed Turing MAC check.',
        );
      }
      return null;
    }
    final raw = (dataRes['text'] as String?) ?? '';
    return TapatanCardWalletCodec.decodeEnvelope(raw, cardUid: uid);
  }

  static String _resolveHandle(String name, String email, String? explicit) {
    final raw = (explicit != null && explicit.trim().isNotEmpty)
        ? explicit.trim()
        : (name.trim().isNotEmpty
            ? name.trim().split(RegExp(r'\s+')).first
            : email.split('@').first);
    return TapatanCardWalletCodec.normalizeHandle(raw);
  }

  // ── Public API ────────────────────────────────────────────────────────────

  /// **Registration step**: writes a signed `TCW2` `IDLE` record (matching
  /// existing `cardId`, hardware `UID`, `@handle`, and initial balance) to
  /// `TapatMFAApplet` EEPROM inside a Turing Composition frame.
  static Future<Map<String, dynamic>> writeCardIdentity(
    String cardId,
    String email, {
    String? name,
    String? handle,
    double balance = 0.0,
    int accountSlot = 0,
    bool singleTapAutoLock = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final effectiveName = (name != null && name.trim().isNotEmpty)
        ? name.trim()
        : (prefs.getString('snfc_name') ?? '');
    final cleanHandle = _resolveHandle(effectiveName, email, handle);
    final compactId = TapatanCardWalletCodec.compactCardId(
      cardId.isNotEmpty ? cardId : kDefaultCardId,
    );
    final balanceCentavos = (balance * 100).round().clamp(0, 0xFFFFFFFF);

    final writeRes = await _runCardSession(
      iosPrompt:
          'Hold the top of your iPhone near your Tapat JCOP4 Card to register.',
      onCardReady: (tag, uid) async {
        final envelope = TapatanCardWalletCodec.encodeEnvelope(
          cardId: compactId,
          cardUid: uid,
          status: CardWalletStatus.idle,
          accountSlot: accountSlot,
          email: email,
          handle: cleanHandle,
          balanceCentavos: balanceCentavos,
          spendLimitCentavos: 0,
          activeUntilEpoch: 0,
          walletSeq: 1,
          singleTapAutoLock: singleTapAutoLock,
          pinVerified: true,
        );
        final storeRes =
            await JcopApduService.storeDataOnCard(tag, envelope, p1: 0x01);
        if (storeRes['success'] != true) {
          return {
            ...storeRes,
            'iosError': 'Failed to write identity record.',
          };
        }

        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
          cardId: compactId,
          cardUid: uid,
          ownerEmail: email.trim().toLowerCase(),
          handle: cleanHandle,
          accountSlot: accountSlot,
          balanceCentavos: balanceCentavos,
          spendLimitCentavos: 0,
          activeUntilEpoch: 0,
          walletSeq: 1,
          syncedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': compactId,
          'handle': cleanHandle,
          'iosAlert': 'Tapat JCOP4 card registered successfully!',
        };
      },
    );

    if (writeRes['success'] == true) {
      await prefs.setString('snfc_card_id', compactId);
      await prefs.setString('snfc_email', email);
      if (effectiveName.isNotEmpty) {
        await prefs.setString('snfc_name', effectiveName);
      }
      final uid = (writeRes['uid'] as String?) ?? '';
      if (uid.isNotEmpty) {
        await prefs.setString('snfc_jcop_uid', uid);
      }
    }
    return writeRes;
  }

  /// **Activate Card ("Card-as-Wallet" for POS & Tap-to-Pay)**:
  /// Authenticates via Turing mutual auth, checks/reconciles any offline POS
  /// spend on the card, preserves any unclaimed `TPTX` offline voucher bytes,
  /// and writes `status = ACTIVE`, active account (`@handle` & `accountSlot`),
  /// synced phone balance, spend cap, and countdown TTL onto the chip.
  static Future<Map<String, dynamic>> activateCardWallet({
    required String cardId,
    required String email,
    required String handle,
    required double balance,
    double? spendLimit,
    int accountSlot = 0,
    Duration ttl = const Duration(minutes: 5),
    bool singleTapAutoLock = false,
    bool pinVerified = true,
  }) async {
    final compactId = TapatanCardWalletCodec.compactCardId(
      cardId.isNotEmpty ? cardId : kDefaultCardId,
    );
    final cleanHandle = _resolveHandle('', email, handle);
    final phoneBalCentavos = (balance * 100).round().clamp(0, 0xFFFFFFFF);
    final capCentavos =
        ((spendLimit ?? balance) * 100).round().clamp(0, 0xFFFFFFFF);

    return _runCardSession(
      iosPrompt:
          'Hold the top of your iPhone near your Tapat JCOP4 Card to activate wallet.',
      onCardReady: (tag, uid) async {
        CardWalletRecord? existing;
        try {
          existing = await _readExistingRecordOnTag(tag, uid);
        } on StateError catch (e) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': e.message,
          };
        }

        if (existing != null && existing.isRevoked) {
          return {
            'success': false,
            'revoked': true,
            'error':
                'This JCOP4 card is REVOKED and cannot be activated for POS payments.',
          };
        }

        final rec = await _checkAndComputeReconciliation(
          existing: existing,
          cardId: compactId,
          email: email,
          phoneBalanceCentavos: phoneBalCentavos,
        );

        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final activeUntilEpoch = nowEpoch + ttl.inSeconds;
        final nextSeq = (rec.baseSeq + 1) & 0xFFFF;
        final effectiveCap = capCentavos > rec.nextBalanceCentavos
            ? rec.nextBalanceCentavos
            : capCentavos;

        // Preserve any valid unexpired app-only offline transfer voucher already on chip
        final keepVoucher = existing != null &&
            existing.voucher != null &&
            existing.appTxTagValid &&
            !existing.voucher!.isExpiredAt(nowEpoch);

        final envelope = TapatanCardWalletCodec.encodeEnvelope(
          cardId: compactId,
          cardUid: uid,
          status: CardWalletStatus.active,
          accountSlot: keepVoucher ? existing.accountSlot : accountSlot,
          email: email,
          handle: keepVoucher ? existing.handle : cleanHandle,
          balanceCentavos: rec.nextBalanceCentavos,
          spendLimitCentavos: effectiveCap,
          activeUntilEpoch: activeUntilEpoch,
          walletSeq: nextSeq,
          singleTapAutoLock: singleTapAutoLock,
          pinVerified: pinVerified,
          preservedRawVoucherAndTag24:
              keepVoucher ? existing.rawVoucherAndTag24 : null,
        );

        final storeRes =
            await JcopApduService.storeDataOnCard(tag, envelope, p1: 0x01);
        if (storeRes['success'] != true) {
          return {
            ...storeRes,
            'iosError': 'Failed to activate wallet on card.',
          };
        }

        final decoded = TapatanCardWalletCodec.decodeEnvelope(
          envelope,
          cardUid: uid,
        );
        await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
          cardId: compactId,
          cardUid: uid,
          ownerEmail: email.trim().toLowerCase(),
          handle: decoded?.handle ?? cleanHandle,
          accountSlot: decoded?.accountSlot ?? accountSlot,
          balanceCentavos: rec.nextBalanceCentavos,
          spendLimitCentavos: effectiveCap,
          activeUntilEpoch: activeUntilEpoch,
          walletSeq: nextSeq,
          syncedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': compactId,
          'handle': decoded?.displayHandle ?? '@$cleanHandle',
          'activeUntilEpoch': activeUntilEpoch,
          'walletSeq': nextSeq,
          'syncedBalanceCentavos': rec.nextBalanceCentavos,
          'reconciledPosSpendCentavos': rec.reconciledCentavos,
          'record': decoded,
          'iosAlert': 'JCOP4 Card Active — Ready for POS & Tap-to-Pay ✓',
        };
      },
    );
  }

  /// **Disarm / Tuck Card**: writes `IDLE` (or `OFFLINE_XFER` if an unclaimed
  /// voucher remains) back to the JCOP4 chip while reconciling any offline POS spend.
  static Future<Map<String, dynamic>> disarmCardWallet({
    required String cardId,
    required String email,
    required String handle,
    required double balance,
    int accountSlot = 0,
    bool singleTapAutoLock = false,
  }) async {
    final compactId = TapatanCardWalletCodec.compactCardId(
      cardId.isNotEmpty ? cardId : kDefaultCardId,
    );
    final cleanHandle = _resolveHandle('', email, handle);
    final phoneBalCentavos = (balance * 100).round().clamp(0, 0xFFFFFFFF);

    return _runCardSession(
      iosPrompt:
          'Hold the top of your iPhone near your Tapat JCOP4 Card to tuck & disarm.',
      onCardReady: (tag, uid) async {
        CardWalletRecord? existing;
        try {
          existing = await _readExistingRecordOnTag(tag, uid);
        } on StateError catch (e) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': e.message,
          };
        }

        final rec = await _checkAndComputeReconciliation(
          existing: existing,
          cardId: compactId,
          email: email,
          phoneBalanceCentavos: phoneBalCentavos,
        );
        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final nextSeq = (rec.baseSeq + 1) & 0xFFFF;
        final keepVoucher = existing != null &&
            existing.voucher != null &&
            existing.appTxTagValid &&
            !existing.voucher!.isExpiredAt(nowEpoch);

        final envelope = TapatanCardWalletCodec.encodeEnvelope(
          cardId: compactId,
          cardUid: uid,
          status: CardWalletStatus.idle,
          accountSlot: keepVoucher ? existing.accountSlot : accountSlot,
          email: email,
          handle: keepVoucher ? existing.handle : cleanHandle,
          balanceCentavos: rec.nextBalanceCentavos,
          spendLimitCentavos: 0,
          activeUntilEpoch: 0,
          walletSeq: nextSeq,
          singleTapAutoLock: singleTapAutoLock,
          pinVerified: true,
          preservedRawVoucherAndTag24:
              keepVoucher ? existing.rawVoucherAndTag24 : null,
        );

        final storeRes =
            await JcopApduService.storeDataOnCard(tag, envelope, p1: 0x01);
        if (storeRes['success'] != true) {
          return storeRes;
        }

        await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
          cardId: compactId,
          cardUid: uid,
          ownerEmail: email.trim().toLowerCase(),
          handle: keepVoucher ? existing.handle : cleanHandle,
          accountSlot: keepVoucher ? existing.accountSlot : accountSlot,
          balanceCentavos: rec.nextBalanceCentavos,
          spendLimitCentavos: 0,
          activeUntilEpoch: 0,
          walletSeq: nextSeq,
          syncedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': compactId,
          'walletSeq': nextSeq,
          'reconciledPosSpendCentavos': rec.reconciledCentavos,
          'syncedBalanceCentavos': rec.nextBalanceCentavos,
          'iosAlert': 'Card successfully disarmed & tucked.',
        };
      },
    );
  }

  /// **Load Offline Transfer Voucher onto JCOP4 Card (Sender Offline)**:
  /// Encodes an app-exclusive masked `TPTX` transaction token + transfer amount
  /// directly onto the JCOP4 EEPROM (`STORE DATA 0xE2`).
  static Future<Map<String, dynamic>> loadOfflineTransferToCard({
    required String cardId,
    required String email,
    required String handle,
    required double balanceAfterEscrow,
    required double transferAmount,
    int accountSlot = 0,
    bool singleTapAutoLock = false,
    Duration voucherTtl = const Duration(hours: 24),
  }) async {
    final xferCentavos = (transferAmount * 100).round();
    if (xferCentavos <= 0) {
      return {'success': false, 'error': 'Enter a transfer amount above ₱0.'};
    }

    final compactId = TapatanCardWalletCodec.compactCardId(
      cardId.isNotEmpty ? cardId : kDefaultCardId,
    );
    final cleanHandle = _resolveHandle('', email, handle);
    final postEscrowCentavos =
        (balanceAfterEscrow * 100).round().clamp(0, 0xFFFFFFFF);

    return _runCardSession(
      iosPrompt:
          'Hold your Tapat JCOP4 Card near iPhone to load offline transfer.',
      onCardReady: (tag, uid) async {
        CardWalletRecord? existing;
        try {
          existing = await _readExistingRecordOnTag(tag, uid);
        } on StateError catch (e) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': e.message,
          };
        }

        if (existing != null && existing.isRevoked) {
          return {
            'success': false,
            'revoked': true,
            'error': 'Revoked card cannot carry offline transfers.',
          };
        }

        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        if (existing != null &&
            existing.voucher != null &&
            existing.appTxTagValid &&
            !existing.voucher!.isExpiredAt(nowEpoch)) {
          return {
            'success': false,
            'voucherAlreadyPresent': true,
            'tptxId': existing.voucher!.tptxId,
            'error':
                'This card already holds an unclaimed transfer (${existing.voucher!.tptxId} · ₱${existing.voucher!.amount.toStringAsFixed(2)}). Claim or reclaim it first.',
          };
        }

        final txIdBytes = TapatanCardWalletCodec.generateRandomTxId();
        final tptxId = TapatanCardWalletCodec.encodeTptxId(txIdBytes);
        final expiresAtEpoch = nowEpoch + voucherTtl.inSeconds;
        final prevSeq = existing?.walletSeq ?? 1;
        final nextSeq = (prevSeq + 1) & 0xFFFF;
        final keepActive = existing != null && existing.isActiveNow(nowEpoch);

        final envelope = TapatanCardWalletCodec.encodeEnvelope(
          cardId: compactId,
          cardUid: uid,
          status: keepActive
              ? CardWalletStatus.activeAndXfer
              : CardWalletStatus.offlineXfer,
          accountSlot: accountSlot,
          email: email,
          handle: cleanHandle,
          balanceCentavos: postEscrowCentavos,
          spendLimitCentavos:
              keepActive ? existing.spendLimitCentavos : 0,
          activeUntilEpoch: keepActive ? existing.activeUntilEpoch : 0,
          walletSeq: nextSeq,
          singleTapAutoLock: singleTapAutoLock,
          pinVerified: true,
          voucherTxId: txIdBytes,
          voucherAmountCentavos: xferCentavos,
          voucherExpiresAtEpoch: expiresAtEpoch,
        );

        final storeRes =
            await JcopApduService.storeDataOnCard(tag, envelope, p1: 0x01);
        if (storeRes['success'] != true) {
          return {
            ...storeRes,
            'iosError': 'Failed to write offline transfer voucher.',
          };
        }

        final decoded = TapatanCardWalletCodec.decodeEnvelope(
          envelope,
          cardUid: uid,
        );
        await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
          cardId: compactId,
          cardUid: uid,
          ownerEmail: email.trim().toLowerCase(),
          handle: cleanHandle,
          accountSlot: accountSlot,
          balanceCentavos: postEscrowCentavos,
          spendLimitCentavos: keepActive ? existing.spendLimitCentavos : 0,
          activeUntilEpoch: keepActive ? existing.activeUntilEpoch : 0,
          walletSeq: nextSeq,
          syncedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': compactId,
          'tptxId': tptxId,
          'amountCentavos': xferCentavos,
          'amount': transferAmount,
          'expiresAtEpoch': expiresAtEpoch,
          'walletSeq': nextSeq,
          'record': decoded,
          'iosAlert': 'Offline transfer $tptxId loaded on card ✓',
        };
      },
    );
  }

  /// **Claim Offline Transfer from Sender's Card (Receiver 100% Offline)**:
  /// Authenticates sender card, verifies the app-exclusive `appTxTag` seal and
  /// anti-replay ledger, immediately burns the voucher slot back on silicon inside
  /// the SAME NFC tap (`STORE DATA 0xE2`), and returns verified transfer details.
  static Future<Map<String, dynamic>> claimOfflineTransferFromCard({
    required String receiverEmail,
    required String receiverHandle,
  }) async {
    return _runCardSession(
      iosPrompt:
          'Hold the sender\'s Tapat JCOP4 Card near iPhone to receive.',
      onCardReady: (tag, uid) async {
        CardWalletRecord? record;
        try {
          record = await _readExistingRecordOnTag(tag, uid);
        } on StateError catch (e) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': e.message,
          };
        }

        if (record == null || record.isLegacy) {
          return {
            'success': false,
            'error':
                'This card does not contain a TCW2 offline transfer packet.',
          };
        }
        if (record.isRevoked) {
          return {
            'success': false,
            'revoked': true,
            'error': 'Sender card is revoked and cannot transfer funds.',
          };
        }

        final voucher = record.voucher;
        if (voucher == null || voucher.amountCentavos <= 0) {
          return {
            'success': false,
            'error':
                'No offline money transfer found on this card. Ask sender to load the transfer first.',
          };
        }

        if (!record.appTxTagValid) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error':
                'Invalid or forged app transfer seal (TPTX verification failed).',
          };
        }

        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        if (voucher.isExpiredAt(nowEpoch)) {
          return {
            'success': false,
            'expired': true,
            'tptxId': voucher.tptxId,
            'error':
                'Offline transfer (${voucher.tptxId}) has expired. Ask sender to reclaim and resend.',
          };
        }

        final receiverHash =
            TapatanCardWalletCodec.accountHashForEmail(receiverEmail);
        if (receiverEmail.trim().isNotEmpty &&
            record.accountHash.length == 4 &&
            record.accountHash[0] == receiverHash[0] &&
            record.accountHash[1] == receiverHash[1] &&
            record.accountHash[2] == receiverHash[2] &&
            record.accountHash[3] == receiverHash[3]) {
          return {
            'success': false,
            'selfVoucher': true,
            'tptxId': voucher.tptxId,
            'error':
                'This is your own card voucher (${voucher.tptxId}). Use "Reclaim" from the Home screen to cancel & refund.',
          };
        }

        if (await OfflineVoucherLedger.isRedeemed(voucher.tptxId)) {
          return {
            'success': false,
            'replayBlocked': true,
            'tptxId': voucher.tptxId,
            'error':
                'Replay blocked: Transfer ${voucher.tptxId} was already redeemed.',
          };
        }

        // Burn voucher on sender card BEFORE releasing funds
        final clearedEnvelope = TapatanCardWalletCodec.clearOfflineVoucher(
          record,
          cardUid: uid,
          nowEpoch: nowEpoch,
        );
        final clearRes = await JcopApduService.storeDataOnCard(
          tag,
          clearedEnvelope,
          p1: 0x01,
        );
        if (clearRes['success'] != true) {
          return {
            'success': false,
            'error':
                'Hold sender\'s card steady until transfer clears from chip.',
            'iosError': 'Keep card steady to finalize receive.',
          };
        }

        await OfflineVoucherLedger.markRedeemed(RedeemedVoucherEntry(
          tptxId: voucher.tptxId,
          amountCentavos: voucher.amountCentavos,
          senderHandle: voucher.senderHandle,
          receiverEmail: receiverEmail.trim().toLowerCase(),
          cardId: record.cardId,
          cardUid: uid,
          redeemedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': record.cardId,
          'tptxId': voucher.tptxId,
          'amountCentavos': voucher.amountCentavos,
          'amount': voucher.amount,
          'senderHandle': voucher.senderHandle,
          'receiverHandle': receiverHandle,
          'record': TapatanCardWalletCodec.decodeEnvelope(
            clearedEnvelope,
            cardUid: uid,
          ),
          'iosAlert': 'Received ₱${voucher.amount.toStringAsFixed(2)} ✓',
        };
      },
    );
  }

  /// **Sender Reclaim / Cancel Offline Transfer**:
  /// Taps the sender's own card, validates the unclaimed `TPTX` voucher belongs
  /// to the sender account, clears it from silicon, and returns the amount so the
  /// phone restores the escrowed balance.
  static Future<Map<String, dynamic>> reclaimOfflineTransferFromCard({
    required String ownerEmail,
    required String ownerHandle,
    required double currentBalance,
    String? expectedTptxId,
  }) async {
    return _runCardSession(
      iosPrompt: 'Hold your Tapat JCOP4 Card near iPhone to reclaim transfer.',
      onCardReady: (tag, uid) async {
        CardWalletRecord? record;
        try {
          record = await _readExistingRecordOnTag(tag, uid);
        } on StateError catch (e) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': e.message,
          };
        }

        if (record == null || record.voucher == null || !record.appTxTagValid) {
          return {
            'success': false,
            'alreadyClaimedOrMissing': true,
            'error':
                'No valid unclaimed voucher found on this card (it may have already been claimed by the receiver).',
          };
        }

        final voucher = record.voucher!;
        if (expectedTptxId != null &&
            expectedTptxId.isNotEmpty &&
            voucher.tptxId.toUpperCase() != expectedTptxId.toUpperCase()) {
          return {
            'success': false,
            'error':
                'Card holds a different voucher (${voucher.tptxId}) than selected ($expectedTptxId).',
          };
        }

        final expectedHash =
            TapatanCardWalletCodec.accountHashForEmail(ownerEmail);
        final sameAcct = record.accountHash.length == 4 &&
            record.accountHash[0] == expectedHash[0] &&
            record.accountHash[1] == expectedHash[1] &&
            record.accountHash[2] == expectedHash[2] &&
            record.accountHash[3] == expectedHash[3];
        if (!sameAcct) {
          return {
            'success': false,
            'unauthorizedCard': true,
            'error': 'Only the original sender account can reclaim this voucher.',
          };
        }

        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final restoredCentavos =
            ((currentBalance * 100).round() + voucher.amountCentavos)
                .clamp(0, 0xFFFFFFFF);
        final clearedEnvelope = TapatanCardWalletCodec.clearOfflineVoucher(
          record,
          cardUid: uid,
          nowEpoch: nowEpoch,
          updatedBalanceCentavos: restoredCentavos,
        );
        final storeRes = await JcopApduService.storeDataOnCard(
          tag,
          clearedEnvelope,
          p1: 0x01,
        );
        if (storeRes['success'] != true) {
          return storeRes;
        }

        await OfflineVoucherLedger.updateEscrowStatus(
            voucher.tptxId, 'reclaimed');
        await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
          cardId: record.cardId,
          cardUid: uid,
          ownerEmail: ownerEmail.trim().toLowerCase(),
          handle: record.handle.isNotEmpty
              ? record.handle
              : _resolveHandle('', ownerEmail, ownerHandle),
          accountSlot: record.accountSlot,
          balanceCentavos: restoredCentavos,
          spendLimitCentavos: record.spendLimitCentavos,
          activeUntilEpoch: record.activeUntilEpoch,
          walletSeq: (record.walletSeq + 1) & 0xFFFF,
          syncedAtEpoch: nowEpoch,
        ));

        return {
          'success': true,
          'uid': uid,
          'cardId': record.cardId,
          'tptxId': voucher.tptxId,
          'amountCentavos': voucher.amountCentavos,
          'amount': voucher.amount,
          'iosAlert': 'Reclaimed ₱${voucher.amount.toStringAsFixed(2)} ✓',
        };
      },
    );
  }

  /// **Inspect Chip Wallet (Read-Only)**: reads the live `TCW2` state from
  /// `TapatMFAApplet` (`GET DATA P1=0x00`) so the user can inspect status,
  /// active `@handle`, synced balance, TTL, `walletSeq`, and any `TPTX` voucher.
  static Future<Map<String, dynamic>> inspectCardWallet() async {
    return _runCardSession(
      iosPrompt: 'Hold your Tapat JCOP4 Card near iPhone to inspect chip state.',
      onCardReady: (tag, uid) async {
        final dataRes = await JcopApduService.getDataFromCard(tag, p1: 0x00);
        if (dataRes['success'] != true) {
          return dataRes;
        }
        final rawText = (dataRes['text'] as String?) ?? '';
        final record = TapatanCardWalletCodec.decodeEnvelope(
          rawText,
          cardUid: uid,
        );
        if (record == null) {
          return {
            'success': false,
            'error': 'Unable to parse wallet record on this card.',
          };
        }
        final hardwareTelemetry = await JcopApduService.getHardwareTelemetry(tag);
        return {
          'success': true,
          'uid': uid,
          'cardId': record.cardId,
          'rawText': rawText,
          'record': record,
          'hardwareTelemetry': hardwareTelemetry,
          'iosAlert': 'JCOP4 Chip Inspected ✓',
        };
      },
    );
  }

  /// Marks the physical JCOP4 chip status as `REVOKED` via `STORE DATA (0xE2)`.
  static Future<Map<String, dynamic>> revokeCardOnChip({
    required String cardId,
    required String email,
    required String handle,
  }) async {
    final compactId = TapatanCardWalletCodec.compactCardId(
      cardId.isNotEmpty ? cardId : kDefaultCardId,
    );
    final cleanHandle = _resolveHandle('', email, handle);
    return _runCardSession(
      iosPrompt: 'Hold your Tapat JCOP4 Card near iPhone to lock & revoke.',
      onCardReady: (tag, uid) async {
        final envelope = TapatanCardWalletCodec.encodeEnvelope(
          cardId: compactId,
          cardUid: uid,
          status: CardWalletStatus.revoked,
          email: email,
          handle: cleanHandle,
          balanceCentavos: 0,
          spendLimitCentavos: 0,
          activeUntilEpoch: 0,
          walletSeq: 0xFFFF,
        );
        final res =
            await JcopApduService.storeDataOnCard(tag, envelope, p1: 0x01);
        if (res['success'] != true) return res;
        return {
          'success': true,
          'uid': uid,
          'cardId': compactId,
          'iosAlert': 'Card revoked on silicon.',
        };
      },
    );
  }

  /// **Revert / Disarm**: overwrites any active token with a signed `IDLE` record.
  static Future<Map<String, dynamic>> revertCardIdentity(
    String cardId, {
    String? email,
    String? handle,
    double balance = 0.0,
    int accountSlot = 0,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final resolvedEmail = email ??
        prefs.getString('snfc_email') ??
        prefs.getString('snfc_user_email') ??
        'user@tapat.ph';
    final name = prefs.getString('snfc_name') ?? '';
    return disarmCardWallet(
      cardId: cardId.isNotEmpty ? cardId : kDefaultCardId,
      email: resolvedEmail,
      handle: handle ?? name,
      balance: balance,
      accountSlot: accountSlot,
    );
  }

  /// **Auth / Unlock step**: reads and Turing-decodes the card identity (either
  /// `TCW2` or legacy v1) from `TapatMFAApplet` without enabling tap-to-pay.
  static Future<Map<String, dynamic>> readCardIdentity() async {
    if (_lastSuccessTime != null &&
        DateTime.now().difference(_lastSuccessTime!).inMilliseconds < 1500) {
      final prefs = await SharedPreferences.getInstance();
      return {
        'success': true,
        'duplicateSuppressed': true,
        'cardId': prefs.getString('snfc_card_id') ?? kDefaultCardId,
        'owner': prefs.getString('snfc_email') ?? 'user@tapat.ph',
        'name': prefs.getString('snfc_name') ?? 'Cardholder',
        'uid': prefs.getString('snfc_jcop_uid') ?? kDefaultUid,
      };
    }

    final result = await _readCardPayload(preferIdentity: true);
    if (result['success'] != true) return result;

    final uid = result['uid'] as String? ?? '';
    final rawText = (result['text'] as String?) ?? '';

    final tcw2 = TapatanCardWalletCodec.decodeEnvelope(rawText, cardUid: uid);
    if (tcw2 != null && !tcw2.isLegacy) {
      if (tcw2.isRevoked) {
        return {
          'success': false,
          'revoked': true,
          'unauthorizedCard': true,
          'cardId': tcw2.cardId,
          'uid': uid,
          'error':
              'This Tapat JCOP4 card is REVOKED and cannot be used to sign in.',
        };
      }

      // Check for offline POS spend delta against local card snapshot
      var reconciledPosSpendCentavos = 0;
      final lastSnap =
          await OfflineVoucherLedger.getLastCardSnapshot(tcw2.cardId);
      if (lastSnap != null &&
          tcw2.posTagValid &&
          tcw2.walletSeq > lastSnap.walletSeq &&
          lastSnap.balanceCentavos > tcw2.balanceCentavos) {
        reconciledPosSpendCentavos =
            lastSnap.balanceCentavos - tcw2.balanceCentavos;
      }

      return {
        'success': true,
        'cardId': tcw2.cardId,
        'owner': '',
        'name': tcw2.handle,
        'handle': tcw2.displayHandle,
        'uid': uid,
        'isFactoryDefault': false,
        'walletRecord': tcw2,
        'reconciledPosSpendCentavos': reconciledPosSpendCentavos,
      };
    }

    try {
      final decoded = jsonDecode(rawText) as Map<String, dynamic>;
      final identity = CardIdentity.fromJson(decoded);
      if (identity.cardId.isEmpty) {
        return {
          'success': false,
          'unauthorizedCard': true,
          'error':
              'Unauthorized NFC Card: Decoded Turing frame does not contain a valid Tapat cardId.',
        };
      }
      final isFactoryPlaceholder = identity.cardId == kDefaultCardId &&
          (identity.owner.toLowerCase() == 'richard@tapat.ph' ||
              identity.name.toLowerCase() == 'richard');
      final cleanOwner = isFactoryPlaceholder ? '' : identity.owner;
      final cleanName = isFactoryPlaceholder ? '' : identity.name;

      return {
        'success': true,
        'cardId': identity.cardId,
        'owner': cleanOwner,
        'name': cleanName,
        'uid': uid,
        'isFactoryDefault': isFactoryPlaceholder,
      };
    } catch (e) {
      return {
        'success': false,
        'unauthorizedCard': true,
        'error':
            'Unauthorized NFC Card: Card payload is not a valid Tapat Turing identity record.',
      };
    }
  }

  // ── Payment Token API ─────────────────────────────────────────────────────

  static TokenPayload buildTokenPayload(String cardId, double? amount) =>
      TokenPayload(
        cardId: cardId.isNotEmpty ? cardId : kDefaultCardId,
        amount: amount,
        token: 'TOKEN_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        lastInputTime: DateTime.now().millisecondsSinceEpoch,
      );

  static bool isTokenValid(TokenPayload payload) =>
      DateTime.now().difference(payload.timestamp).inMinutes < 5;

  /// **Payment step**: writes a Turing-encoded payment token to `TapatMFAApplet` (`STORE DATA 0xE2`).
  static Future<Map<String, dynamic>> writeTokenToNfc(
    TokenPayload payload,
  ) async {
    return _writeCardPayload(
      jsonEncode(payload.toJson()),
      successMsg: 'Card armed — tap at POS terminal.',
      isIdentity: false,
    );
  }

  /// Reads a Turing-encoded payment token from the card.
  static Future<Map<String, dynamic>> readTagFromNfc() async {
    return _readCardPayload(preferIdentity: false);
  }

  // ── UID & Hardware Info (Strict Applet Check) ────────────────────────────

  static String uidToHex(List<int> bytes) => bytes
      .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(':');

  static Future<Map<String, dynamic>> readUidFromNfc({
    int timeoutSeconds = 20,
  }) async {
    if (!await _nfcAvailable()) {
      return {
        'success': false,
        'error':
            'NFC is disabled or unavailable on this device. Enable NFC in Settings to scan your Tapat JCOP4 card.',
      };
    }

    final completer = Completer<Map<String, dynamic>>();
    bool tagHandled = false;

    try {
      final scanGen = await NfcContextBridge.beginScan();
      await NfcManager.instance.startSession(
        pollingOptions: {
          NfcPollingOption.iso14443,
        },
        alertMessageIos:
            'Hold the top of your iPhone near your Tapat JCOP4 Smart Card.',
        onSessionErrorIos: (NfcReaderSessionErrorIos err) {
          if (!tagHandled && !completer.isCompleted) {
            unawaited(NfcContextBridge.endScan(scanGen));
            completer.complete({
              'success': false,
              'cancelled': true,
              'error': err.message.isNotEmpty
                  ? err.message
                  : 'NFC scan cancelled.',
            });
          }
        },
        onDiscovered: (NfcTag tag) async {
          if (tagHandled || completer.isCompleted) return;
          tagHandled = true;

          try {
            final uidRes = await JcopApduService.readCardUid(tag);
            final uid = uidRes['uid'] as String? ?? '';

            if (!JcopApduService.isIso7816SupportedTag(tag)) {
              await stopSession(
                errorMessage: 'Unauthorized card — Tapat JCOP4 required.',
              );
              if (!completer.isCompleted) {
                completer.complete({
                  'success': false,
                  'unauthorizedCard': true,
                  'error':
                      'Unauthorized NFC Card: Only an authentic Tapat JCOP4 Smart Card with Turing Composition is supported.',
                });
              }
              return;
            }

            await JcopApduService.configureTagTimeout(tag, timeoutMs: 4000);

            final selectRes = await JcopApduService.selectApplet(tag);
            if (selectRes['success'] != true) {
              await stopSession(
                errorMessage: 'Unauthorized NFC card.',
              );
              if (!completer.isCompleted) {
                completer.complete(selectRes);
              }
              return;
            }

            final retryRes = await JcopApduService.getPinRetryCount(tag);
            final retriesLeft = retryRes['retriesLeft'] as int? ?? 5;

            await stopSession(
              alertMessage: 'Tapat JCOP4 Verified ✓',
            );
            if (!completer.isCompleted) {
              completer.complete({
                'success': true,
                'uid': uid,
                'retriesLeft': retriesLeft,
              });
            }
          } catch (e) {
            await stopSession(
              errorMessage: 'NFC read interrupted — hold card steady.',
            );
            if (!completer.isCompleted) {
              completer.complete({
                'success': false,
                'error': 'NFC read interrupted — hold card steady ($e).',
              });
            }
          }
        },
      );

      Future.delayed(Duration(seconds: timeoutSeconds), () async {
        if (!completer.isCompleted) {
          await stopSession(
            errorMessage: 'No Tapat JCOP4 card detected.',
          );
          if (!completer.isCompleted) {
            completer.complete({
              'success': false,
              'error':
                  'No Tapat JCOP4 Smart Card detected — hold your card steady against the $_holdCardInstruction.',
            });
          }
        }
      });
    } catch (e) {
      await stopSession();
      if (!completer.isCompleted) {
        completer.complete({
          'success': false,
          'error': 'Failed to start NFC session: $e',
        });
      }
    }

    return completer.future;
  }

  static Future<Map<String, dynamic>> verifyCardForLogin(
    String storedUid,
  ) async {
    final result = await readUidFromNfc();
    if (result['success'] != true) return result;
    final tappedUid = result['uid'] as String;
    if (storedUid.isNotEmpty &&
        tappedUid.isNotEmpty &&
        storedUid.toUpperCase() != tappedUid.toUpperCase()) {
      return {
        'success': false,
        'unauthorizedCard': true,
        'error':
            'Card Mismatch: This card ($tappedUid) is not bound to this account ($storedUid).',
      };
    }
    return {'success': true, 'uid': tappedUid};
  }
}
