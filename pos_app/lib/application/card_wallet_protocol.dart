import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// POS-side view of `TCW2` card wallet status bits (byte 0 low nibble).
enum PosCardWalletStatus {
  idle(0x0),
  active(0x1),
  offlineXfer(0x2),
  activeAndXfer(0x3),
  revoked(0xF);

  final int code;
  const PosCardWalletStatus(this.code);

  static PosCardWalletStatus fromCode(int code) {
    for (final v in values) {
      if (v.code == (code & 0x0F)) return v;
    }
    return PosCardWalletStatus.idle;
  }

  bool get isActiveForPos =>
      this == PosCardWalletStatus.active ||
      this == PosCardWalletStatus.activeAndXfer;

  bool get hasOfflineVoucher =>
      this == PosCardWalletStatus.offlineXfer ||
      this == PosCardWalletStatus.activeAndXfer;

  bool get isRevoked => this == PosCardWalletStatus.revoked;
}

class PosCardWalletFlags {
  PosCardWalletFlags._();

  static const int posAllowed = 0x10;
  static const int tapToPay = 0x20;
  static const int singleTapAutoLock = 0x40;
  static const int pinVerified = 0x80;
}

/// Decoded `TCW2` wallet state verified by the POS terminal.
/// Contains NO app-only transfer key (`K_APP_XFER`), keeping bytes `32..55` opaque.
class PosCardWalletState {
  final String cardId;
  final int version;
  final PosCardWalletStatus status;
  final int accountSlot;
  final bool posAllowed;
  final bool tapToPay;
  final bool singleTapAutoLock;
  final bool pinVerified;
  final Uint8List accountHash;
  final String handle;
  final int balanceCentavos;
  final int spendLimitCentavos;
  final int activeUntilEpoch;
  final int walletSeq;
  final Uint8List rawBytes;
  final bool posTagValid;
  final bool isLegacy;

  const PosCardWalletState({
    required this.cardId,
    required this.version,
    required this.status,
    required this.accountSlot,
    required this.posAllowed,
    required this.tapToPay,
    required this.singleTapAutoLock,
    required this.pinVerified,
    required this.accountHash,
    required this.handle,
    required this.balanceCentavos,
    required this.spendLimitCentavos,
    required this.activeUntilEpoch,
    required this.walletSeq,
    required this.rawBytes,
    required this.posTagValid,
    this.isLegacy = false,
  });

  double get balance => balanceCentavos / 100.0;
  double get spendLimit => spendLimitCentavos / 100.0;
  String get displayHandle => handle.isEmpty ? '@tapat' : '@$handle';

  Uint8List get rawVoucherAndTag24 => rawBytes.length >= 56
      ? Uint8List.fromList(rawBytes.sublist(32, 56))
      : Uint8List(24);
}

class PosCheckoutValidation {
  final bool approved;
  final String code;
  final String reason;

  const PosCheckoutValidation({
    required this.approved,
    required this.code,
    required this.reason,
  });
}

/// POS-side verifier & balance write-back encoder for `TCW2` cards.
/// Holds ONLY `K_POS_WALLET`; never has access to app-only offline transfer keys.
class PosCardWalletCodec {
  PosCardWalletCodec._();

  static const int protocolVersion = 2;
  static const int recordByteLength = 64;
  static const int maxPlaintextBytes = 128;
  static const int maxCardIdBytes = 25;

  static final List<int> _posWalletKey =
      sha256.convert(utf8.encode('TAPAT_POS_WALLET_DOMAIN_KEY_V2_2026')).bytes;

  static String normalizeUid(String uid) {
    final cleaned = uid.trim().toUpperCase();
    return cleaned.isEmpty ? '00:00:00:00:00:00:00' : cleaned;
  }

  static String compactCardId(String cardId) {
    final trimmed = cardId.trim();
    if (trimmed.isEmpty) return 'TAPAT_JCOP4_8821';
    final bytes = utf8.encode(trimmed);
    if (bytes.length <= maxCardIdBytes) return trimmed;
    final prefix =
        utf8.decode(bytes.sublist(0, maxCardIdBytes - 5), allowMalformed: true);
    final hash = sha256.convert(bytes).bytes;
    final tag = hash
        .sublist(0, 2)
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    return '${prefix}_$tag';
  }

  static PosCardWalletState? decodeAndVerifyPosState(
    String rawJson, {
    required String cardUid,
  }) {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) return null;

    Map<String, dynamic> map;
    try {
      final parsed = jsonDecode(trimmed);
      if (parsed is! Map<String, dynamic>) return null;
      map = parsed;
    } catch (_) {
      return null;
    }

    final tField = (map['t'] ?? '').toString().trim();
    final wField = (map['w'] ?? '').toString().trim();
    if (tField.isNotEmpty && wField.isNotEmpty) {
      Uint8List bytes;
      try {
        bytes =
            Uint8List.fromList(base64Url.decode(base64Url.normalize(wField)));
      } catch (_) {
        return null;
      }
      if (bytes.length != recordByteLength) return null;

      final version = (bytes[0] >> 4) & 0x0F;
      if (version != protocolVersion) return null;

      final status = PosCardWalletStatus.fromCode(bytes[0] & 0x0F);
      final acctFlags = bytes[1] & 0xFF;
      final accountSlot = acctFlags & 0x0F;
      final posAllowed = (acctFlags & PosCardWalletFlags.posAllowed) != 0;
      final tapToPay = (acctFlags & PosCardWalletFlags.tapToPay) != 0;
      final singleTapAutoLock =
          (acctFlags & PosCardWalletFlags.singleTapAutoLock) != 0;
      final pinVerified = (acctFlags & PosCardWalletFlags.pinVerified) != 0;

      final accountHash = Uint8List.fromList(bytes.sublist(2, 6));
      final handleSlice = bytes.sublist(6, 18);
      final zeroIdx = handleSlice.indexOf(0);
      final handleTrimmed =
          zeroIdx >= 0 ? handleSlice.sublist(0, zeroIdx) : handleSlice;
      final handle = utf8.decode(handleTrimmed, allowMalformed: true).trim();

      final balanceCentavos = _readUint32(bytes, 18);
      final spendLimitCentavos = _readUint32(bytes, 22);
      final activeUntilEpoch = _readUint32(bytes, 26);
      final walletSeq = _readUint16(bytes, 30);

      final expectedPosTag = _computePosStateTag(
        normUid: normalizeUid(cardUid),
        cardId: tField,
        state32: bytes.sublist(0, 32),
      );
      final posTagValid = _constantTimeEquals(
        bytes.sublist(56, 64),
        expectedPosTag,
      );

      return PosCardWalletState(
        cardId: tField,
        version: version,
        status: status,
        accountSlot: accountSlot,
        posAllowed: posAllowed,
        tapToPay: tapToPay,
        singleTapAutoLock: singleTapAutoLock,
        pinVerified: pinVerified,
        accountHash: accountHash,
        handle: handle,
        balanceCentavos: balanceCentavos,
        spendLimitCentavos: spendLimitCentavos,
        activeUntilEpoch: activeUntilEpoch,
        walletSeq: walletSeq,
        rawBytes: bytes,
        posTagValid: posTagValid,
        isLegacy: false,
      );
    }

    final legacyCardId =
        (map['tapatan_id'] ?? map['cardId'] ?? '').toString().trim();
    if (legacyCardId.isEmpty) return null;
    final legacyName = (map['name'] ?? '').toString().trim();
    return PosCardWalletState(
      cardId: legacyCardId,
      version: 1,
      status: PosCardWalletStatus.idle,
      accountSlot: 0,
      posAllowed: false,
      tapToPay: false,
      singleTapAutoLock: false,
      pinVerified: false,
      accountHash: Uint8List(4),
      handle: legacyName.toLowerCase(),
      balanceCentavos: 0,
      spendLimitCentavos: 0,
      activeUntilEpoch: 0,
      walletSeq: 0,
      rawBytes: Uint8List(recordByteLength),
      posTagValid: false,
      isLegacy: true,
    );
  }

  static PosCheckoutValidation validateForCheckout(
    PosCardWalletState state, {
    required int amountCentavos,
    int? nowEpoch,
  }) {
    if (state.isLegacy) {
      return const PosCheckoutValidation(
        approved: false,
        code: 'legacy_card',
        reason:
            'Card wallet not synced — open tap@tan app and tap "Tap to Activate Card" first.',
      );
    }
    if (!state.posTagValid) {
      return const PosCheckoutValidation(
        approved: false,
        code: 'tampered_state',
        reason:
            'Security verification failed: Card POS wallet signature mismatch.',
      );
    }
    if (state.status.isRevoked) {
      return const PosCheckoutValidation(
        approved: false,
        code: 'card_revoked',
        reason: 'Declined: This Tapat JCOP4 card has been revoked.',
      );
    }
    if (!state.status.isActiveForPos || !state.posAllowed) {
      return const PosCheckoutValidation(
        approved: false,
        code: 'card_inactive',
        reason:
            'Card is inactive — tap "Activate Card" in the tap@tan app before paying at POS.',
      );
    }
    final now = nowEpoch ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    if (state.activeUntilEpoch < now) {
      return const PosCheckoutValidation(
        approved: false,
        code: 'activation_expired',
        reason:
            'Card activation window expired — re-activate in tap@tan app and tap again.',
      );
    }
    if (amountCentavos > 0 && state.balanceCentavos < amountCentavos) {
      return PosCheckoutValidation(
        approved: false,
        code: 'insufficient_balance',
        reason:
            'Insufficient card balance for ${state.displayHandle} (Available ₱${state.balance.toStringAsFixed(2)}, Required ₱${(amountCentavos / 100.0).toStringAsFixed(2)}).',
      );
    }
    if (amountCentavos > 0 &&
        state.spendLimitCentavos > 0 &&
        state.spendLimitCentavos < amountCentavos) {
      return PosCheckoutValidation(
        approved: false,
        code: 'spend_limit_exceeded',
        reason:
            'Order exceeds active card spend limit (Max ₱${state.spendLimit.toStringAsFixed(2)}).',
      );
    }
    return PosCheckoutValidation(
      approved: true,
      code: 'approved',
      reason: 'Active card verified for ${state.displayHandle}.',
    );
  }

  /// Builds an updated `TCW2` JSON envelope deducting [debitCentavos], bumping
  /// `walletSeq`, keeping opaque voucher bytes `[32..55]` intact, and re-signing `posStateTag`.
  static String buildDebitedEnvelope(
    PosCardWalletState state, {
    required String cardUid,
    required int debitCentavos,
  }) {
    final safeCardId = compactCardId(state.cardId);
    final bytes = Uint8List.fromList(state.rawBytes);
    final remaining = (state.balanceCentavos - debitCentavos).clamp(0, 0xFFFFFFFF);
    final nextSeq = (state.walletSeq + 1) & 0xFFFF;

    final preserved24 = state.rawVoucherAndTag24;
    final hasVoucher = preserved24.any((b) => b != 0);
    final PosCardWalletStatus nextStatus;
    if (state.singleTapAutoLock) {
      nextStatus = hasVoucher
          ? PosCardWalletStatus.offlineXfer
          : PosCardWalletStatus.idle;
    } else {
      nextStatus = hasVoucher
          ? PosCardWalletStatus.activeAndXfer
          : PosCardWalletStatus.active;
    }

    bytes[0] = ((protocolVersion & 0x0F) << 4) | (nextStatus.code & 0x0F);
    _writeUint32(bytes, 18, remaining);
    if (state.singleTapAutoLock) {
      _writeUint32(bytes, 26, 0);
    }
    _writeUint16(bytes, 30, nextSeq);

    final posTag = _computePosStateTag(
      normUid: normalizeUid(cardUid),
      cardId: safeCardId,
      state32: bytes.sublist(0, 32),
    );
    bytes.setRange(56, 64, posTag);

    final encodedW = base64Url.encode(bytes).replaceAll('=', '');
    final envelope = '{"t":${jsonEncode(safeCardId)},"w":"$encodedW"}';
    assert(utf8.encode(envelope).length <= maxPlaintextBytes);
    assert(envelope.codeUnitAt(2) == 0x74);
    return envelope;
  }

  static Uint8List _computePosStateTag({
    required String normUid,
    required String cardId,
    required List<int> state32,
  }) {
    final msg = <int>[
      ...utf8.encode('TAPAT_POS_STATE_V2'),
      ...utf8.encode(normUid),
      ...utf8.encode(cardId),
      ...state32,
    ];
    final mac = Hmac(sha256, _posWalletKey).convert(msg).bytes;
    return Uint8List.fromList(mac.sublist(0, 8));
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= (a[i] ^ b[i]);
    }
    return diff == 0;
  }

  static void _writeUint32(Uint8List buf, int offset, int val) {
    buf[offset] = (val >> 24) & 0xFF;
    buf[offset + 1] = (val >> 16) & 0xFF;
    buf[offset + 2] = (val >> 8) & 0xFF;
    buf[offset + 3] = val & 0xFF;
  }

  static int _readUint32(Uint8List buf, int offset) {
    return ((buf[offset] & 0xFF) << 24) |
        ((buf[offset + 1] & 0xFF) << 16) |
        ((buf[offset + 2] & 0xFF) << 8) |
        (buf[offset + 3] & 0xFF);
  }

  static void _writeUint16(Uint8List buf, int offset, int val) {
    buf[offset] = (val >> 8) & 0xFF;
    buf[offset + 1] = val & 0xFF;
  }

  static int _readUint16(Uint8List buf, int offset) {
    return ((buf[offset] & 0xFF) << 8) | (buf[offset + 1] & 0xFF);
  }
}
