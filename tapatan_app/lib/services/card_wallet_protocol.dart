import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Card-as-Wallet lifecycle states encoded in byte 0 low nibble of `TCW2`.
enum CardWalletStatus {
  idle(0x0),
  active(0x1),
  offlineXfer(0x2),
  activeAndXfer(0x3),
  revoked(0xF);

  final int code;
  const CardWalletStatus(this.code);

  static CardWalletStatus fromCode(int code) {
    for (final value in values) {
      if (value.code == (code & 0x0F)) return value;
    }
    return CardWalletStatus.idle;
  }

  bool get isActiveForPos =>
      this == CardWalletStatus.active ||
      this == CardWalletStatus.activeAndXfer;

  bool get hasOfflineVoucher =>
      this == CardWalletStatus.offlineXfer ||
      this == CardWalletStatus.activeAndXfer;

  bool get isRevoked => this == CardWalletStatus.revoked;

  String get label {
    switch (this) {
      case CardWalletStatus.idle:
        return 'IDLE';
      case CardWalletStatus.active:
        return 'ACTIVE';
      case CardWalletStatus.offlineXfer:
        return 'OFFLINE_XFER';
      case CardWalletStatus.activeAndXfer:
        return 'ACTIVE + OFFLINE_XFER';
      case CardWalletStatus.revoked:
        return 'REVOKED';
    }
  }
}

/// Capability & policy bitflags stored in upper nibble of byte 1 (`acctFlags`).
class CardWalletFlags {
  CardWalletFlags._();

  static const int posAllowed = 0x10;
  static const int tapToPay = 0x20;
  static const int singleTapAutoLock = 0x40;
  static const int pinVerified = 0x80;
}

/// App-exclusive offline money transfer voucher embedded in `TCW2` bytes 32..55.
class OfflineTransferVoucher {
  final Uint8List txIdBytes;
  final String tptxId;
  final int amountCentavos;
  final int expiresAtEpoch;
  final String senderHandle;
  final String senderAccountHashHex;

  const OfflineTransferVoucher({
    required this.txIdBytes,
    required this.tptxId,
    required this.amountCentavos,
    required this.expiresAtEpoch,
    required this.senderHandle,
    required this.senderAccountHashHex,
  });

  double get amount => amountCentavos / 100.0;

  bool isExpiredAt(int nowEpoch) =>
      expiresAtEpoch > 0 && nowEpoch > expiresAtEpoch;
}

/// Complete decoded 64-byte `TCW2` card-wallet state read from the JCOP4 chip.
class CardWalletRecord {
  final String cardId;
  final int version;
  final CardWalletStatus status;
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
  final OfflineTransferVoucher? voucher;
  final Uint8List rawBytes;
  final bool posTagValid;
  final bool appTxTagValid;
  final bool isLegacy;
  final String legacyOwner;
  final String legacyName;

  const CardWalletRecord({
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
    required this.voucher,
    required this.rawBytes,
    required this.posTagValid,
    required this.appTxTagValid,
    this.isLegacy = false,
    this.legacyOwner = '',
    this.legacyName = '',
  });

  double get balance => balanceCentavos / 100.0;
  double get spendLimit => spendLimitCentavos / 100.0;

  String get displayHandle => handle.isEmpty ? '@tapat' : '@$handle';

  String get accountHashHex => accountHash
      .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join();

  bool isActiveNow([int? nowEpoch]) {
    final now = nowEpoch ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    return !isLegacy &&
        posTagValid &&
        status.isActiveForPos &&
        activeUntilEpoch >= now;
  }

  bool get isRevoked => status.isRevoked;

  /// Raw 24-byte slice containing `[32..47]` masked voucher + `[48..55]` appTxTag.
  Uint8List get rawVoucherAndTag24 => rawBytes.length >= 56
      ? Uint8List.fromList(rawBytes.sublist(32, 56))
      : Uint8List(24);
}

/// Zero-reflash `TCW2` Smart Card Wallet & App-Only Offline Transfer Protocol.
///
/// Always encodes to a compact JSON envelope `{"t":"<cardId>","w":"<base64url>"}`
/// of `<= 128` bytes with ASCII `'t'` at byte index 2 so existing flashed
/// `TapatMFAApplet` cards support fast `SELECT P2=0x01` / `GET DATA P1=0x01`
/// identity reads AND full `P1=0x00` wallet + offline transfer reads/writes.
class TapatanCardWalletCodec {
  TapatanCardWalletCodec._();

  static const int protocolVersion = 2;
  static const int recordByteLength = 64;
  static const int maxPlaintextBytes = 128;
  static const int maxCardIdBytes = 25;
  static const String _crockford = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  /// Ecosystem POS verification key (must match `pos_app` byte-for-byte).
  static final List<int> _posWalletKey =
      sha256.convert(utf8.encode('TAPAT_POS_WALLET_DOMAIN_KEY_V2_2026')).bytes;

  /// App-exclusive offline transfer key (present ONLY in `tapatan_app`, NEVER in `pos_app`).
  static final List<int> _appXferKey = sha256
      .convert(utf8.encode('TAPAT_APP_EXCLUSIVE_XFER_KEY_V2_2026'))
      .bytes;

  static String normalizeUid(String uid) {
    final cleaned = uid.trim().toUpperCase();
    return cleaned.isEmpty ? '00:00:00:00:00:00:00' : cleaned;
  }

  /// Ensures `cardId` preserves UTF-8 byte ceiling (6 + cardId + 7 + 86 + 2 <= 128).
  static String compactCardId(String cardId) {
    final trimmed = cardId.trim();
    if (trimmed.isEmpty) return 'TAPAT_JCOP4_8821';
    final bytes = utf8.encode(trimmed);
    if (bytes.length <= maxCardIdBytes) return trimmed;
    final prefix = utf8.decode(bytes.sublist(0, maxCardIdBytes - 5), allowMalformed: true);
    final hash = sha256.convert(bytes).bytes;
    final tag = hash
        .sublist(0, 2)
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    return '${prefix}_$tag';
  }

  /// Strips leading `@`, lowercases, and restricts handle to 12 UTF-8 bytes.
  static String normalizeHandle(String handle) {
    var clean = handle.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    clean = clean.replaceAll(RegExp(r'[^a-z0-9._-]'), '');
    final bytes = utf8.encode(clean);
    if (bytes.length <= 12) return clean;
    return clean.substring(0, 12);
  }

  /// Computes deterministic 4-byte account hash bound to email.
  static Uint8List accountHashForEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return Uint8List(4);
    final digest =
        sha256.convert(utf8.encode('TAPAT_ACCT|$normalized')).bytes;
    return Uint8List.fromList(digest.sublist(0, 4));
  }

  static Uint8List generateRandomTxId() {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(8, (_) => rng.nextInt(256)),
    );
  }

  /// Encodes an 8-byte `txId` + 1-byte checksum into `TPTX-XXXXX-XXXXX-XXXXX`.
  static String encodeTptxId(List<int> txId8) {
    if (txId8.length != 8) {
      throw ArgumentError.value(txId8.length, 'txId8', 'Must be 8 bytes');
    }
    final chk = sha256
        .convert(<int>[...txId8, ...utf8.encode('TPTX_CHK')]).bytes[0];
    final all9 = <int>[...txId8, chk];
    int buffer = 0;
    int bitsLeft = 0;
    final sb = StringBuffer();
    for (final b in all9) {
      buffer = (buffer << 8) | (b & 0xFF);
      bitsLeft += 8;
      while (bitsLeft >= 5) {
        bitsLeft -= 5;
        sb.write(_crockford[(buffer >> bitsLeft) & 0x1F]);
      }
    }
    if (bitsLeft > 0) {
      sb.write(_crockford[(buffer << (5 - bitsLeft)) & 0x1F]);
    }
    final code = sb.toString(); // 15 chars (72 bits + 3 pad bits)
    return 'TPTX-${code.substring(0, 5)}-${code.substring(5, 10)}-${code.substring(10, 15)}';
  }

  /// Decodes and validates a `TPTX-XXXXX-XXXXX-XXXXX` token back to 8 bytes.
  static Uint8List? decodeTptxId(String tptxId) {
    var body = tptxId.trim().toUpperCase();
    if (body.startsWith('TPTX-')) {
      body = body.substring(5);
    }
    body = body
        .replaceAll('-', '')
        .replaceAll(' ', '')
        .replaceAll('O', '0')
        .replaceAll('I', '1')
        .replaceAll('L', '1');
    if (body.length != 15) return null;

    int buffer = 0;
    int bitsLeft = 0;
    final out = <int>[];
    for (var i = 0; i < body.length; i++) {
      final idx = _crockford.indexOf(body[i]);
      if (idx < 0) return null;
      buffer = (buffer << 5) | idx;
      bitsLeft += 5;
      if (bitsLeft >= 8) {
        bitsLeft -= 8;
        out.add((buffer >> bitsLeft) & 0xFF);
      }
    }
    // 15*5 = 75 bits -> 9 bytes + 3 trailing pad bits that must be zero.
    if (out.length != 9 || (buffer & ((1 << bitsLeft) - 1)) != 0) {
      return null;
    }
    final txId8 = out.sublist(0, 8);
    final expectedChk = sha256
        .convert(<int>[...txId8, ...utf8.encode('TPTX_CHK')]).bytes[0];
    if (out[8] != expectedChk) return null;
    return Uint8List.fromList(txId8);
  }

  /// Encodes a signed `TCW2` JSON envelope (`<= 128` bytes, index 2 == `'t'`).
  static String encodeEnvelope({
    required String cardId,
    required String cardUid,
    required CardWalletStatus status,
    int accountSlot = 0,
    String email = '',
    Uint8List? accountHashOverride,
    String handle = '',
    int balanceCentavos = 0,
    int spendLimitCentavos = 0,
    int activeUntilEpoch = 0,
    int walletSeq = 1,
    bool posAllowed = true,
    bool tapToPay = true,
    bool singleTapAutoLock = false,
    bool pinVerified = true,
    Uint8List? voucherTxId,
    int voucherAmountCentavos = 0,
    int voucherExpiresAtEpoch = 0,
    Uint8List? preservedRawVoucherAndTag24,
  }) {
    final safeCardId = compactCardId(cardId);
    final normUid = normalizeUid(cardUid);
    final bytes = Uint8List(recordByteLength);

    final acctHash = accountHashOverride != null && accountHashOverride.length == 4
        ? accountHashOverride
        : accountHashForEmail(email);

    final hasNewVoucher = voucherTxId != null &&
        voucherTxId.length == 8 &&
        voucherAmountCentavos > 0;
    final hasPreservedVoucher = preservedRawVoucherAndTag24 != null &&
        preservedRawVoucherAndTag24.length == 24 &&
        preservedRawVoucherAndTag24.any((b) => b != 0);

    var effectiveStatus = status;
    if (hasNewVoucher || hasPreservedVoucher) {
      if (status == CardWalletStatus.active) {
        effectiveStatus = CardWalletStatus.activeAndXfer;
      } else if (status == CardWalletStatus.idle) {
        effectiveStatus = CardWalletStatus.offlineXfer;
      }
    } else if (status == CardWalletStatus.activeAndXfer) {
      effectiveStatus = CardWalletStatus.active;
    } else if (status == CardWalletStatus.offlineXfer) {
      effectiveStatus = CardWalletStatus.idle;
    }

    bytes[0] = ((protocolVersion & 0x0F) << 4) | (effectiveStatus.code & 0x0F);

    int flags = accountSlot & 0x0F;
    if (posAllowed) flags |= CardWalletFlags.posAllowed;
    if (tapToPay) flags |= CardWalletFlags.tapToPay;
    if (singleTapAutoLock) flags |= CardWalletFlags.singleTapAutoLock;
    if (pinVerified) flags |= CardWalletFlags.pinVerified;
    bytes[1] = flags & 0xFF;

    bytes.setRange(2, 6, acctHash);

    final handleBytes = utf8.encode(normalizeHandle(handle));
    final hLen = handleBytes.length > 12 ? 12 : handleBytes.length;
    bytes.setRange(6, 6 + hLen, handleBytes.sublist(0, hLen));

    _writeUint32(bytes, 18, balanceCentavos.clamp(0, 0xFFFFFFFF));
    _writeUint32(bytes, 22, spendLimitCentavos.clamp(0, 0xFFFFFFFF));
    _writeUint32(bytes, 26, activeUntilEpoch.clamp(0, 0xFFFFFFFF));
    _writeUint16(bytes, 30, walletSeq & 0xFFFF);

    if (hasNewVoucher) {
      final plainVoucher = Uint8List(16);
      plainVoucher.setRange(0, 8, voucherTxId);
      _writeUint32(
          plainVoucher, 8, voucherAmountCentavos.clamp(0, 0xFFFFFFFF));
      _writeUint32(
          plainVoucher, 12, voucherExpiresAtEpoch.clamp(0, 0xFFFFFFFF));

      final mask = _computeXferMask(
        normUid: normUid,
        cardId: safeCardId,
        accountHash4: acctHash,
      );
      for (var i = 0; i < 16; i++) {
        bytes[32 + i] = plainVoucher[i] ^ mask[i];
      }

      final appTag = _computeAppTxTag(
        normUid: normUid,
        cardId: safeCardId,
        acctAndHandle16: bytes.sublist(2, 18),
        plainVoucher16: plainVoucher,
      );
      bytes.setRange(48, 56, appTag);
    } else if (hasPreservedVoucher) {
      bytes.setRange(32, 56, preservedRawVoucherAndTag24);
    }

    final posTag = _computePosStateTag(
      normUid: normUid,
      cardId: safeCardId,
      state32: bytes.sublist(0, 32),
    );
    bytes.setRange(56, 64, posTag);

    final encodedW = base64Url.encode(bytes).replaceAll('=', '');
    final envelope = '{"t":${jsonEncode(safeCardId)},"w":"$encodedW"}';
    assert(utf8.encode(envelope).length <= maxPlaintextBytes);
    assert(envelope.codeUnitAt(2) == 0x74); // 't'
    return envelope;
  }

  /// Decodes either a `TCW2` envelope or a legacy v1 identity/token JSON payload.
  static CardWalletRecord? decodeEnvelope(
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
        bytes = Uint8List.fromList(base64Url.decode(base64Url.normalize(wField)));
      } catch (_) {
        return null;
      }
      if (bytes.length != recordByteLength) return null;

      final version = (bytes[0] >> 4) & 0x0F;
      if (version != protocolVersion) return null;

      final status = CardWalletStatus.fromCode(bytes[0] & 0x0F);
      final acctFlags = bytes[1] & 0xFF;
      final accountSlot = acctFlags & 0x0F;
      final posAllowed = (acctFlags & CardWalletFlags.posAllowed) != 0;
      final tapToPay = (acctFlags & CardWalletFlags.tapToPay) != 0;
      final singleTapAutoLock =
          (acctFlags & CardWalletFlags.singleTapAutoLock) != 0;
      final pinVerified = (acctFlags & CardWalletFlags.pinVerified) != 0;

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

      final normUid = normalizeUid(cardUid);
      final expectedPosTag = _computePosStateTag(
        normUid: normUid,
        cardId: tField,
        state32: bytes.sublist(0, 32),
      );
      final posTagValid = _constantTimeEquals(
        bytes.sublist(56, 64),
        expectedPosTag,
      );

      OfflineTransferVoucher? voucher;
      bool appTxTagValid = false;
      final maskedVoucher = bytes.sublist(32, 48);
      final actualAppTag = bytes.sublist(48, 56);
      final hasNonZeroVoucher =
          maskedVoucher.any((b) => b != 0) || actualAppTag.any((b) => b != 0);

      if (hasNonZeroVoucher) {
        final mask = _computeXferMask(
          normUid: normUid,
          cardId: tField,
          accountHash4: accountHash,
        );
        final plainVoucher = Uint8List(16);
        for (var i = 0; i < 16; i++) {
          plainVoucher[i] = maskedVoucher[i] ^ mask[i];
        }
        final expectedAppTag = _computeAppTxTag(
          normUid: normUid,
          cardId: tField,
          acctAndHandle16: bytes.sublist(2, 18),
          plainVoucher16: plainVoucher,
        );
        appTxTagValid = _constantTimeEquals(actualAppTag, expectedAppTag);

        final txIdBytes = Uint8List.fromList(plainVoucher.sublist(0, 8));
        final xferAmount = _readUint32(plainVoucher, 8);
        final xferExp = _readUint32(plainVoucher, 12);
        voucher = OfflineTransferVoucher(
          txIdBytes: txIdBytes,
          tptxId: encodeTptxId(txIdBytes),
          amountCentavos: xferAmount,
          expiresAtEpoch: xferExp,
          senderHandle: handle.isEmpty ? '@tapat' : '@$handle',
          senderAccountHashHex: accountHash
              .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
              .join(),
        );
      }

      return CardWalletRecord(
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
        voucher: voucher,
        rawBytes: bytes,
        posTagValid: posTagValid,
        appTxTagValid: appTxTagValid,
        isLegacy: false,
      );
    }

    // Fallback: legacy v1 identity / payment token JSON payload
    final legacyCardId =
        (map['tapatan_id'] ?? map['cardId'] ?? '').toString().trim();
    if (legacyCardId.isEmpty) return null;
    final legacyOwner = (map['owner'] ?? '').toString().trim();
    final legacyName = (map['name'] ?? '').toString().trim();
    return CardWalletRecord(
      cardId: legacyCardId,
      version: 1,
      status: CardWalletStatus.idle,
      accountSlot: 0,
      posAllowed: false,
      tapToPay: false,
      singleTapAutoLock: false,
      pinVerified: false,
      accountHash: accountHashForEmail(legacyOwner),
      handle: normalizeHandle(legacyName.isNotEmpty ? legacyName : legacyOwner),
      balanceCentavos: 0,
      spendLimitCentavos: 0,
      activeUntilEpoch: 0,
      walletSeq: 0,
      voucher: null,
      rawBytes: Uint8List(recordByteLength),
      posTagValid: false,
      appTxTagValid: false,
      isLegacy: true,
      legacyOwner: legacyOwner,
      legacyName: legacyName,
    );
  }

  /// Applies an offline/online POS debit while preserving orthogonal offline voucher bytes `[32..55]`.
  static String? applyPosDebit(
    CardWalletRecord existing, {
    required String cardUid,
    required int debitCentavos,
    int? nowEpoch,
  }) {
    final now = nowEpoch ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    if (existing.isLegacy ||
        !existing.posTagValid ||
        existing.isRevoked ||
        !existing.status.isActiveForPos ||
        existing.activeUntilEpoch < now ||
        debitCentavos < 0 ||
        existing.balanceCentavos < debitCentavos ||
        (existing.spendLimitCentavos > 0 &&
            existing.spendLimitCentavos < debitCentavos)) {
      return null;
    }

    final remainingCentavos = existing.balanceCentavos - debitCentavos;
    final nextSeq = (existing.walletSeq + 1) & 0xFFFF;
    final preserved24 = existing.rawVoucherAndTag24;
    final hasVoucher = preserved24.any((b) => b != 0);

    final CardWalletStatus nextStatus;
    if (existing.singleTapAutoLock) {
      nextStatus =
          hasVoucher ? CardWalletStatus.offlineXfer : CardWalletStatus.idle;
    } else {
      nextStatus =
          hasVoucher ? CardWalletStatus.activeAndXfer : CardWalletStatus.active;
    }

    return encodeEnvelope(
      cardId: existing.cardId,
      cardUid: cardUid,
      status: nextStatus,
      accountSlot: existing.accountSlot,
      accountHashOverride: existing.accountHash,
      handle: existing.handle,
      balanceCentavos: remainingCentavos,
      spendLimitCentavos: existing.spendLimitCentavos,
      activeUntilEpoch: existing.singleTapAutoLock ? 0 : existing.activeUntilEpoch,
      walletSeq: nextSeq,
      posAllowed: existing.posAllowed,
      tapToPay: existing.tapToPay,
      singleTapAutoLock: existing.singleTapAutoLock,
      pinVerified: existing.pinVerified,
      preservedRawVoucherAndTag24: preserved24,
    );
  }

  /// Atomically clears the offline transfer voucher `[32..55]` and increments `walletSeq`.
  static String clearOfflineVoucher(
    CardWalletRecord existing, {
    required String cardUid,
    int? nowEpoch,
    int? updatedBalanceCentavos,
  }) {
    final now = nowEpoch ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final keepActive = !existing.isRevoked &&
        existing.status.isActiveForPos &&
        existing.activeUntilEpoch >= now;
    final nextStatus = existing.isRevoked
        ? CardWalletStatus.revoked
        : (keepActive ? CardWalletStatus.active : CardWalletStatus.idle);

    return encodeEnvelope(
      cardId: existing.cardId,
      cardUid: cardUid,
      status: nextStatus,
      accountSlot: existing.accountSlot,
      accountHashOverride: existing.accountHash,
      handle: existing.handle,
      balanceCentavos: updatedBalanceCentavos ?? existing.balanceCentavos,
      spendLimitCentavos: existing.spendLimitCentavos,
      activeUntilEpoch: keepActive ? existing.activeUntilEpoch : 0,
      walletSeq: (existing.walletSeq + 1) & 0xFFFF,
      posAllowed: existing.posAllowed,
      tapToPay: existing.tapToPay,
      singleTapAutoLock: existing.singleTapAutoLock,
      pinVerified: existing.pinVerified,
    );
  }

  static Uint8List _computeXferMask({
    required String normUid,
    required String cardId,
    required List<int> accountHash4,
  }) {
    final input = <int>[
      ..._appXferKey,
      ...utf8.encode('TAPAT_XFER_MASK_V2'),
      ...utf8.encode(normUid),
      ...utf8.encode(cardId),
      ...accountHash4,
    ];
    final digest = sha256.convert(input).bytes;
    return Uint8List.fromList(digest.sublist(0, 16));
  }

  static Uint8List _computeAppTxTag({
    required String normUid,
    required String cardId,
    required List<int> acctAndHandle16,
    required List<int> plainVoucher16,
  }) {
    final msg = <int>[
      ...utf8.encode('TAPAT_OFFLINE_V2'),
      ...utf8.encode(normUid),
      ...utf8.encode(cardId),
      ...acctAndHandle16,
      ...plainVoucher16,
    ];
    final mac = Hmac(sha256, _appXferKey).convert(msg).bytes;
    return Uint8List.fromList(mac.sublist(0, 8));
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
