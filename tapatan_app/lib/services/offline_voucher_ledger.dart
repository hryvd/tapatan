import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Outgoing offline transfer currently loaded/escrowed on a physical JCOP4 card.
class EscrowedVoucher {
  final String tptxId;
  final String ownerEmail;
  final String ownerHandle;
  final String cardId;
  final String cardUid;
  final int amountCentavos;
  final String recipientLabel;
  final String? note;
  final int createdAtEpoch;
  final int expiresAtEpoch;
  final String status; // 'loaded' | 'reclaimed' | 'settled'

  const EscrowedVoucher({
    required this.tptxId,
    required this.ownerEmail,
    required this.ownerHandle,
    required this.cardId,
    required this.cardUid,
    required this.amountCentavos,
    required this.recipientLabel,
    this.note,
    required this.createdAtEpoch,
    required this.expiresAtEpoch,
    this.status = 'loaded',
  });

  double get amount => amountCentavos / 100.0;

  EscrowedVoucher copyWith({String? status}) => EscrowedVoucher(
        tptxId: tptxId,
        ownerEmail: ownerEmail,
        ownerHandle: ownerHandle,
        cardId: cardId,
        cardUid: cardUid,
        amountCentavos: amountCentavos,
        recipientLabel: recipientLabel,
        note: note,
        createdAtEpoch: createdAtEpoch,
        expiresAtEpoch: expiresAtEpoch,
        status: status ?? this.status,
      );

  Map<String, dynamic> toJson() => {
        'tptxId': tptxId,
        'ownerEmail': ownerEmail,
        'ownerHandle': ownerHandle,
        'cardId': cardId,
        'cardUid': cardUid,
        'amountCentavos': amountCentavos,
        'recipientLabel': recipientLabel,
        if (note != null) 'note': note,
        'createdAtEpoch': createdAtEpoch,
        'expiresAtEpoch': expiresAtEpoch,
        'status': status,
      };

  factory EscrowedVoucher.fromJson(Map<String, dynamic> json) =>
      EscrowedVoucher(
        tptxId: (json['tptxId'] ?? '').toString(),
        ownerEmail: (json['ownerEmail'] ?? '').toString().toLowerCase(),
        ownerHandle: (json['ownerHandle'] ?? '').toString(),
        cardId: (json['cardId'] ?? '').toString(),
        cardUid: (json['cardUid'] ?? '').toString(),
        amountCentavos: (json['amountCentavos'] as num?)?.toInt() ?? 0,
        recipientLabel: (json['recipientLabel'] ?? 'Nearby NFC').toString(),
        note: json['note']?.toString(),
        createdAtEpoch: (json['createdAtEpoch'] as num?)?.toInt() ?? 0,
        expiresAtEpoch: (json['expiresAtEpoch'] as num?)?.toInt() ?? 0,
        status: (json['status'] ?? 'loaded').toString(),
      );
}

/// Locally redeemed offline transfer token entry for anti-replay protection.
class RedeemedVoucherEntry {
  final String tptxId;
  final int amountCentavos;
  final String senderHandle;
  final String receiverEmail;
  final String cardId;
  final String cardUid;
  final int redeemedAtEpoch;
  final bool syncedRemote;

  const RedeemedVoucherEntry({
    required this.tptxId,
    required this.amountCentavos,
    required this.senderHandle,
    required this.receiverEmail,
    required this.cardId,
    required this.cardUid,
    required this.redeemedAtEpoch,
    this.syncedRemote = false,
  });

  RedeemedVoucherEntry copyWith({bool? syncedRemote}) => RedeemedVoucherEntry(
        tptxId: tptxId,
        amountCentavos: amountCentavos,
        senderHandle: senderHandle,
        receiverEmail: receiverEmail,
        cardId: cardId,
        cardUid: cardUid,
        redeemedAtEpoch: redeemedAtEpoch,
        syncedRemote: syncedRemote ?? this.syncedRemote,
      );

  Map<String, dynamic> toJson() => {
        'tptxId': tptxId,
        'amountCentavos': amountCentavos,
        'senderHandle': senderHandle,
        'receiverEmail': receiverEmail,
        'cardId': cardId,
        'cardUid': cardUid,
        'redeemedAtEpoch': redeemedAtEpoch,
        'syncedRemote': syncedRemote,
      };

  factory RedeemedVoucherEntry.fromJson(Map<String, dynamic> json) =>
      RedeemedVoucherEntry(
        tptxId: (json['tptxId'] ?? '').toString(),
        amountCentavos: (json['amountCentavos'] as num?)?.toInt() ?? 0,
        senderHandle: (json['senderHandle'] ?? '@tapat').toString(),
        receiverEmail: (json['receiverEmail'] ?? '').toString(),
        cardId: (json['cardId'] ?? '').toString(),
        cardUid: (json['cardUid'] ?? '').toString(),
        redeemedAtEpoch: (json['redeemedAtEpoch'] as num?)?.toInt() ?? 0,
        syncedRemote: json['syncedRemote'] == true,
      );
}

/// Snapshot of the last synced wallet state on a specific `cardId` so the phone
/// can detect & reconcile offline POS debits on the next physical tap.
class CardSyncSnapshot {
  final String cardId;
  final String cardUid;
  final String ownerEmail;
  final String handle;
  final int accountSlot;
  final int balanceCentavos;
  final int spendLimitCentavos;
  final int activeUntilEpoch;
  final int walletSeq;
  final int syncedAtEpoch;

  const CardSyncSnapshot({
    required this.cardId,
    required this.cardUid,
    required this.ownerEmail,
    required this.handle,
    required this.accountSlot,
    required this.balanceCentavos,
    required this.spendLimitCentavos,
    required this.activeUntilEpoch,
    required this.walletSeq,
    required this.syncedAtEpoch,
  });

  double get balance => balanceCentavos / 100.0;

  Map<String, dynamic> toJson() => {
        'cardId': cardId,
        'cardUid': cardUid,
        'ownerEmail': ownerEmail,
        'handle': handle,
        'accountSlot': accountSlot,
        'balanceCentavos': balanceCentavos,
        'spendLimitCentavos': spendLimitCentavos,
        'activeUntilEpoch': activeUntilEpoch,
        'walletSeq': walletSeq,
        'syncedAtEpoch': syncedAtEpoch,
      };

  factory CardSyncSnapshot.fromJson(Map<String, dynamic> json) =>
      CardSyncSnapshot(
        cardId: (json['cardId'] ?? '').toString(),
        cardUid: (json['cardUid'] ?? '').toString(),
        ownerEmail: (json['ownerEmail'] ?? '').toString().toLowerCase(),
        handle: (json['handle'] ?? '').toString(),
        accountSlot: (json['accountSlot'] as num?)?.toInt() ?? 0,
        balanceCentavos: (json['balanceCentavos'] as num?)?.toInt() ?? 0,
        spendLimitCentavos: (json['spendLimitCentavos'] as num?)?.toInt() ?? 0,
        activeUntilEpoch: (json['activeUntilEpoch'] as num?)?.toInt() ?? 0,
        walletSeq: (json['walletSeq'] as num?)?.toInt() ?? 0,
        syncedAtEpoch: (json['syncedAtEpoch'] as num?)?.toInt() ?? 0,
      );
}

/// Persistent offline anti-replay voucher ledger & card sync snapshot store.
class OfflineVoucherLedger {
  OfflineVoucherLedger._();

  static const _kRedeemedKey = 'snfc_tcw2_redeemed_v1';
  static const _kEscrowedKey = 'snfc_tcw2_escrowed_v1';
  static const _kSnapshotsKey = 'snfc_tcw2_snapshots_v1';
  static const _kSingleTapAutoLockKey = 'snfc_tcw2_single_tap_lock';

  static Future<bool> isRedeemed(String tptxId) async {
    final entries = await getRedeemedEntries();
    final target = tptxId.trim().toUpperCase();
    return entries.any((e) => e.tptxId.toUpperCase() == target);
  }

  static Future<List<RedeemedVoucherEntry>> getRedeemedEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kRedeemedKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => RedeemedVoucherEntry.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> markRedeemed(RedeemedVoucherEntry entry) async {
    final entries = await getRedeemedEntries();
    final upper = entry.tptxId.trim().toUpperCase();
    if (entries.any((e) => e.tptxId.toUpperCase() == upper)) return;
    final updated = [entry, ...entries];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kRedeemedKey,
      jsonEncode(updated.take(250).map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> markRedeemedSettled(String tptxId) async {
    final entries = await getRedeemedEntries();
    final upper = tptxId.trim().toUpperCase();
    final updated = entries
        .map((e) => e.tptxId.toUpperCase() == upper
            ? e.copyWith(syncedRemote: true)
            : e)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kRedeemedKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  static Future<List<EscrowedVoucher>> getEscrowedVouchers({
    String? ownerEmail,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kEscrowedKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = (jsonDecode(raw) as List)
          .map((e) =>
              EscrowedVoucher.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (ownerEmail == null || ownerEmail.trim().isEmpty) return list;
      final clean = ownerEmail.trim().toLowerCase();
      return list.where((v) => v.ownerEmail.toLowerCase() == clean).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<EscrowedVoucher>> getActiveEscrowedVouchers({
    String? ownerEmail,
  }) async {
    final all = await getEscrowedVouchers(ownerEmail: ownerEmail);
    return all.where((v) => v.status == 'loaded').toList();
  }

  static Future<void> saveEscrowedVoucher(EscrowedVoucher voucher) async {
    final all = await getEscrowedVouchers();
    final upper = voucher.tptxId.trim().toUpperCase();
    final filtered =
        all.where((e) => e.tptxId.toUpperCase() != upper).toList();
    final updated = [voucher, ...filtered];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kEscrowedKey,
      jsonEncode(updated.take(100).map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> updateEscrowStatus(String tptxId, String status) async {
    final all = await getEscrowedVouchers();
    final upper = tptxId.trim().toUpperCase();
    final updated = all
        .map((e) => e.tptxId.toUpperCase() == upper
            ? e.copyWith(status: status)
            : e)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kEscrowedKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  static Future<Map<String, CardSyncSnapshot>> _loadSnapshots() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kSnapshotsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(
          k,
          CardSyncSnapshot.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<CardSyncSnapshot?> getLastCardSnapshot(String cardId) async {
    final clean = cardId.trim();
    if (clean.isEmpty) return null;
    final snaps = await _loadSnapshots();
    return snaps[clean];
  }

  static Future<void> saveCardSnapshot(CardSyncSnapshot snapshot) async {
    final clean = snapshot.cardId.trim();
    if (clean.isEmpty) return;
    final snaps = await _loadSnapshots();
    snaps[clean] = snapshot;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kSnapshotsKey,
      jsonEncode(snaps.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  static Future<bool> getSingleTapAutoLock() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSingleTapAutoLockKey) ?? false;
  }

  static Future<void> setSingleTapAutoLock(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSingleTapAutoLockKey, enabled);
  }
}
