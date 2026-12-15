import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:secure_nfc_pay/providers/user_provider.dart';
import 'package:secure_nfc_pay/services/account_backend_service.dart';
import 'package:secure_nfc_pay/services/card_wallet_protocol.dart';
import 'package:secure_nfc_pay/services/offline_voucher_ledger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TapatanCardWalletCodec TCW2 protocol', () {
    const testUid = '04:A1:B2:C3:D4:E5:80';
    const testCardId = 'TAPAT_JCOP4_8821';
    const testEmail = 'maria@tapat.ph';
    const testHandle = '@maria.cruz';
    const fixedNow = 1790000000;

    test('encodes <=128 bytes with index 2 == "t" and compacts long cardId', () {
      final env = TapatanCardWalletCodec.encodeEnvelope(
        cardId: 'VERY_LONG_CARD_IDENTIFIER_EXCEEDING_25_CHARS_XYZ',
        cardUid: testUid,
        status: CardWalletStatus.active,
        accountSlot: 2,
        email: testEmail,
        handle: testHandle,
        balanceCentavos: 250050,
        spendLimitCentavos: 100000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 7,
      );

      final rawBytes = utf8.encode(env);
      expect(rawBytes.length, lessThanOrEqualTo(128));
      expect(env.codeUnitAt(2), 0x74); // 't'

      final decoded = TapatanCardWalletCodec.decodeEnvelope(
        env,
        cardUid: testUid,
      );
      expect(decoded, isNotNull);
      expect(decoded!.isLegacy, isFalse);
      expect(decoded.cardId.length, lessThanOrEqualTo(25));
      expect(decoded.status, CardWalletStatus.active);
      expect(decoded.accountSlot, 2);
      expect(decoded.handle, 'maria.cruz');
      expect(decoded.displayHandle, '@maria.cruz');
      expect(decoded.balanceCentavos, 250050);
      expect(decoded.spendLimitCentavos, 100000);
      expect(decoded.activeUntilEpoch, fixedNow + 300);
      expect(decoded.walletSeq, 7);
      expect(decoded.posTagValid, isTrue);
      expect(decoded.isActiveNow(fixedNow), isTrue);
      expect(decoded.isActiveNow(fixedNow + 301), isFalse);

      // Cross-app golden vector shared with pos_app
      final golden = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        accountSlot: 1,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 250000,
        spendLimitCentavos: 100000,
        activeUntilEpoch: 1893456000,
        walletSeq: 7,
      );
      expect(
        golden,
        '{"t":"TAPAT_JCOP4_8821","w":"IbF-bDzObWFyaWEAAAAAAAAAAAPQkAABhqBw29iAAAcAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABP7oCkcDl9Vw"}',
      );
    });

    test('TPTX Crockford Base32 encodes, decodes with typo normalization, and rejects bad checksum', () {
      final txId = Uint8List.fromList([0x12, 0x34, 0x56, 0x78, 0x9A, 0xBC, 0xDE, 0xF0]);
      final tptx = TapatanCardWalletCodec.encodeTptxId(txId);
      expect(tptx, startsWith('TPTX-'));
      expect(tptx.length, 22);

      // Exact round-trip
      expect(TapatanCardWalletCodec.decodeTptxId(tptx), equals(txId));

      // Crockford normalization (lowercase, inner spaces, O->0, I/L->1)
      final body = tptx.substring(5).toLowerCase().replaceAll('0', 'o').replaceAll('1', 'i');
      expect(
        TapatanCardWalletCodec.decodeTptxId('tptx-${body.replaceAll('-', ' ')}'),
        equals(txId),
      );

      // Corrupted character rejected by checksum
      final lastChar = tptx.substring(tptx.length - 1);
      final altChar = lastChar == 'A' ? 'B' : 'A';
      final corrupted = '${tptx.substring(0, tptx.length - 1)}$altChar';
      expect(TapatanCardWalletCodec.decodeTptxId(corrupted), isNull);

      // Wrong length rejected
      expect(TapatanCardWalletCodec.decodeTptxId('TPTX-1234'), isNull);
    });

    test('detects tampered state bytes and mismatched UID via posTagValid', () {
      final env = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 500000,
        spendLimitCentavos: 200000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 1,
      );

      // Wrong UID
      final wrongUidRecord = TapatanCardWalletCodec.decodeEnvelope(
        env,
        cardUid: '04:FF:FF:FF:FF:FF:FF',
      );
      expect(wrongUidRecord, isNotNull);
      expect(wrongUidRecord!.posTagValid, isFalse);
      expect(wrongUidRecord.isActiveNow(fixedNow), isFalse);

      // Tamper balance byte in payload
      final parsed = jsonDecode(env) as Map<String, dynamic>;
      final bytes = Uint8List.fromList(
        base64Url.decode(base64Url.normalize(parsed['w'] as String)),
      );
      bytes[19] ^= 0xFF;
      parsed['w'] = base64Url.encode(bytes).replaceAll('=', '');
      final tamperedEnv = jsonEncode(parsed);

      final tamperedRecord = TapatanCardWalletCodec.decodeEnvelope(
        tamperedEnv,
        cardUid: testUid,
      );
      expect(tamperedRecord, isNotNull);
      expect(tamperedRecord!.posTagValid, isFalse);
    });

    test('embeds app-exclusive offline voucher and detects voucher tampering', () {
      final txId = Uint8List.fromList([0xAA, 0xBB, 0xCC, 0xDD, 0x11, 0x22, 0x33, 0x44]);
      final expectedTptx = TapatanCardWalletCodec.encodeTptxId(txId);

      // idle + voucher -> offlineXfer; active + voucher -> activeAndXfer
      final idleXferEnv = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.idle,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 100000,
        walletSeq: 2,
        voucherTxId: txId,
        voucherAmountCentavos: 45000,
        voucherExpiresAtEpoch: fixedNow + 86400,
      );
      final idleRec = TapatanCardWalletCodec.decodeEnvelope(
        idleXferEnv,
        cardUid: testUid,
      )!;
      expect(idleRec.status, CardWalletStatus.offlineXfer);
      expect(idleRec.voucher, isNotNull);
      expect(idleRec.voucher!.tptxId, expectedTptx);
      expect(idleRec.voucher!.amountCentavos, 45000);
      expect(idleRec.appTxTagValid, isTrue);

      final activeXferEnv = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 100000,
        spendLimitCentavos: 50000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 3,
        voucherTxId: txId,
        voucherAmountCentavos: 25000,
        voucherExpiresAtEpoch: fixedNow + 86400,
      );
      final activeRec = TapatanCardWalletCodec.decodeEnvelope(
        activeXferEnv,
        cardUid: testUid,
      )!;
      expect(activeRec.status, CardWalletStatus.activeAndXfer);
      expect(activeRec.posTagValid, isTrue);
      expect(activeRec.appTxTagValid, isTrue);

      // Wrong UID fails appTxTagValid
      final wrongUid = TapatanCardWalletCodec.decodeEnvelope(
        activeXferEnv,
        cardUid: '04:00:00:00:00:00:01',
      )!;
      expect(wrongUid.appTxTagValid, isFalse);

      // Tampering byte inside [32..55] invalidates appTxTagValid
      final map = jsonDecode(activeXferEnv) as Map<String, dynamic>;
      final bytes = Uint8List.fromList(
        base64Url.decode(base64Url.normalize(map['w'] as String)),
      );
      bytes[40] ^= 0x0F;
      map['w'] = base64Url.encode(bytes).replaceAll('=', '');
      final tampered = TapatanCardWalletCodec.decodeEnvelope(
        jsonEncode(map),
        cardUid: testUid,
      )!;
      expect(tampered.appTxTagValid, isFalse);
    });

    test('applyPosDebit preserves orthogonal voucher bytes, honors singleTapAutoLock, and enforces guards', () {
      final txId = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
      final env = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 120000,
        spendLimitCentavos: 60000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 10,
        singleTapAutoLock: false,
        voucherTxId: txId,
        voucherAmountCentavos: 30000,
        voucherExpiresAtEpoch: fixedNow + 3600,
      );
      final record = TapatanCardWalletCodec.decodeEnvelope(env, cardUid: testUid)!;
      expect(record.status, CardWalletStatus.activeAndXfer);

      // Invalid debits rejected
      expect(
        TapatanCardWalletCodec.applyPosDebit(
          record,
          cardUid: testUid,
          debitCentavos: 70000, // exceeds spendLimitCentavos 60000
          nowEpoch: fixedNow,
        ),
        isNull,
      );
      expect(
        TapatanCardWalletCodec.applyPosDebit(
          record,
          cardUid: testUid,
          debitCentavos: 10000,
          nowEpoch: fixedNow + 400, // expired
        ),
        isNull,
      );

      // Valid debit
      final debitedEnv = TapatanCardWalletCodec.applyPosDebit(
        record,
        cardUid: testUid,
        debitCentavos: 25000,
        nowEpoch: fixedNow,
      );
      expect(debitedEnv, isNotNull);
      final afterDebit = TapatanCardWalletCodec.decodeEnvelope(
        debitedEnv!,
        cardUid: testUid,
      )!;
      expect(afterDebit.balanceCentavos, 95000);
      expect(afterDebit.walletSeq, 11);
      expect(afterDebit.status, CardWalletStatus.activeAndXfer);
      expect(afterDebit.posTagValid, isTrue);
      expect(afterDebit.appTxTagValid, isTrue);
      expect(afterDebit.voucher!.amountCentavos, 30000);
      expect(afterDebit.rawVoucherAndTag24, equals(record.rawVoucherAndTag24));

      // Single-tap auto-lock transitions activeAndXfer -> offlineXfer and activeUntilEpoch -> 0
      final autoLockEnv = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 80000,
        spendLimitCentavos: 50000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 20,
        singleTapAutoLock: true,
        voucherTxId: txId,
        voucherAmountCentavos: 15000,
        voucherExpiresAtEpoch: fixedNow + 3600,
      );
      final autoLockRec =
          TapatanCardWalletCodec.decodeEnvelope(autoLockEnv, cardUid: testUid)!;
      final afterAutoLockEnv = TapatanCardWalletCodec.applyPosDebit(
        autoLockRec,
        cardUid: testUid,
        debitCentavos: 10000,
        nowEpoch: fixedNow,
      )!;
      final afterAutoLock = TapatanCardWalletCodec.decodeEnvelope(
        afterAutoLockEnv,
        cardUid: testUid,
      )!;
      expect(afterAutoLock.status, CardWalletStatus.offlineXfer);
      expect(afterAutoLock.activeUntilEpoch, 0);
      expect(afterAutoLock.appTxTagValid, isTrue);
      expect(afterAutoLock.posTagValid, isTrue);
    });

    test('clearOfflineVoucher zeroes voucher bytes and preserves active window if unexpired', () {
      final txId = Uint8List.fromList([9, 8, 7, 6, 5, 4, 3, 2]);
      final env = TapatanCardWalletCodec.encodeEnvelope(
        cardId: testCardId,
        cardUid: testUid,
        status: CardWalletStatus.active,
        email: testEmail,
        handle: '@maria',
        balanceCentavos: 90000,
        spendLimitCentavos: 90000,
        activeUntilEpoch: fixedNow + 300,
        walletSeq: 5,
        voucherTxId: txId,
        voucherAmountCentavos: 20000,
        voucherExpiresAtEpoch: fixedNow + 3600,
      );
      final rec = TapatanCardWalletCodec.decodeEnvelope(env, cardUid: testUid)!;
      final clearedEnv = TapatanCardWalletCodec.clearOfflineVoucher(
        rec,
        cardUid: testUid,
        nowEpoch: fixedNow,
        updatedBalanceCentavos: 110000,
      );
      final cleared = TapatanCardWalletCodec.decodeEnvelope(
        clearedEnv,
        cardUid: testUid,
      )!;
      expect(cleared.status, CardWalletStatus.active);
      expect(cleared.balanceCentavos, 110000);
      expect(cleared.walletSeq, 6);
      expect(cleared.voucher, isNull);
      expect(cleared.rawVoucherAndTag24.every((b) => b == 0), isTrue);
      expect(cleared.posTagValid, isTrue);
    });

    test('decodes legacy v1 JSON with isLegacy == true and isActiveNow() == false', () {
      final legacy = TapatanCardWalletCodec.decodeEnvelope(
        '{"tapatan_id":"TAPAT_JCOP4_8821","owner":"a@b.com","name":"Ana"}',
        cardUid: testUid,
      );
      expect(legacy, isNotNull);
      expect(legacy!.isLegacy, isTrue);
      expect(legacy.cardId, 'TAPAT_JCOP4_8821');
      expect(legacy.legacyOwner, 'a@b.com');
      expect(legacy.legacyName, 'Ana');
      expect(legacy.isActiveNow(fixedNow), isFalse);
    });
  });

  group('OfflineVoucherLedger & UserNotifier Card-as-Wallet state', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AccountBackendService.initialize();
    });

    test('anti-replay redeemed ledger, escrow tracking, snapshots, and auto-lock pref', () async {
      const tptx = 'TPTX-01234-56789-ABCDE';
      expect(await OfflineVoucherLedger.isRedeemed(tptx), isFalse);

      await OfflineVoucherLedger.markRedeemed(const RedeemedVoucherEntry(
        tptxId: tptx,
        amountCentavos: 50000,
        senderHandle: '@sender',
        receiverEmail: 'recv@tapat.ph',
        cardId: 'CARD_1',
        cardUid: '04:01:02:03',
        redeemedAtEpoch: 1790000100,
      ));
      expect(await OfflineVoucherLedger.isRedeemed(tptx.toLowerCase()), isTrue);

      await OfflineVoucherLedger.markRedeemedSettled(tptx);
      final redeemed = await OfflineVoucherLedger.getRedeemedEntries();
      expect(redeemed.first.syncedRemote, isTrue);

      await OfflineVoucherLedger.saveEscrowedVoucher(const EscrowedVoucher(
        tptxId: 'TPTX-ESCRO-W1234-56789',
        ownerEmail: 'sender@tapat.ph',
        ownerHandle: '@sender',
        cardId: 'CARD_1',
        cardUid: '04:01:02:03',
        amountCentavos: 25000,
        recipientLabel: '@juan',
        createdAtEpoch: 1790000000,
        expiresAtEpoch: 1790086400,
      ));
      final activeEscrows = await OfflineVoucherLedger.getActiveEscrowedVouchers(
        ownerEmail: 'sender@tapat.ph',
      );
      expect(activeEscrows, hasLength(1));

      await OfflineVoucherLedger.updateEscrowStatus(
        'TPTX-ESCRO-W1234-56789',
        'reclaimed',
      );
      expect(
        await OfflineVoucherLedger.getActiveEscrowedVouchers(
          ownerEmail: 'sender@tapat.ph',
        ),
        isEmpty,
      );

      await OfflineVoucherLedger.saveCardSnapshot(const CardSyncSnapshot(
        cardId: 'CARD_1',
        cardUid: '04:01:02:03',
        ownerEmail: 'sender@tapat.ph',
        handle: '@sender',
        accountSlot: 0,
        balanceCentavos: 475000,
        spendLimitCentavos: 100000,
        activeUntilEpoch: 1790000300,
        walletSeq: 4,
        syncedAtEpoch: 1790000000,
      ));
      final snap = await OfflineVoucherLedger.getLastCardSnapshot('CARD_1');
      expect(snap, isNotNull);
      expect(snap!.walletSeq, 4);
      expect(snap.balanceCentavos, 475000);

      expect(await OfflineVoucherLedger.getSingleTapAutoLock(), isFalse);
      await OfflineVoucherLedger.setSingleTapAutoLock(true);
      expect(await OfflineVoucherLedger.getSingleTapAutoLock(), isTrue);
    });

    test('UserNotifier handles escrow load, reclaim, claim, and idempotent POS reconciliation', () async {
      final reg = await AccountBackendService.registerAccount(
        name: 'Carlos Mendoza',
        email: 'carlos.tcw2@tapat.ph',
        pin: '112233',
        cardId: 'CARD_CARLOS_1',
      );
      expect(reg.success, isTrue);

      final notifier = UserNotifier();
      await notifier.applyAuthenticatedAccount(reg.account!);
      expect(notifier.state.balance, 0.0);
      notifier.topUp(1000.0, source: 'Test top-up');
      final startBal = notifier.state.balance;

      // Load outgoing offline transfer escrow
      const escrow = EscrowedVoucher(
        tptxId: 'TPTX-CARLS-00001-AAAAA',
        ownerEmail: 'carlos.tcw2@tapat.ph',
        ownerHandle: '@carlos',
        cardId: 'CARD_CARLOS_1',
        cardUid: '04:11:22:33',
        amountCentavos: 50000,
        recipientLabel: '@ana',
        createdAtEpoch: 1790000000,
        expiresAtEpoch: 1790086400,
      );
      await notifier.recordOfflineTransferLoaded(
        voucher: escrow,
        recipientLabel: '@ana',
      );
      expect(notifier.state.balance, closeTo(startBal - 500.0, 0.01));
      expect(notifier.state.escrowedVouchers, hasLength(1));

      // Reclaim escrowed transfer back into wallet balance
      await notifier.recordOfflineTransferReclaimed(
        tptxId: escrow.tptxId,
        amount: 500.0,
      );
      expect(notifier.state.balance, closeTo(startBal, 0.01));
      expect(notifier.state.escrowedVouchers, isEmpty);

      // Claim incoming offline voucher
      await notifier.recordOfflineTransferClaimed(
        tptxId: 'TPTX-INCOM-99999-BBBBB',
        amount: 250.0,
        senderHandle: '@ana',
        cardId: 'CARD_ANA',
        cardUid: '04:44:55:66',
      );
      expect(notifier.state.balance, closeTo(startBal + 250.0, 0.01));

      // Reconcile offline POS spend (seq 12, ₱150.00 spent)
      await notifier.reconcileOfflinePosSpend(
        spentCentavos: 15000,
        newWalletSeq: 12,
        remainingCardCentavos: 485000,
        cardId: 'CARD_CARLOS_1',
        cardUid: '04:11:22:33',
      );
      expect(notifier.state.balance, closeTo(startBal + 100.0, 0.01));
      expect(notifier.state.lastCardWalletSeq, 12);

      // Duplicate reconciliation for same/lower seq is ignored idempotently
      await notifier.reconcileOfflinePosSpend(
        spentCentavos: 15000,
        newWalletSeq: 12,
        remainingCardCentavos: 485000,
        cardId: 'CARD_CARLOS_1',
        cardUid: '04:11:22:33',
      );
      expect(notifier.state.balance, closeTo(startBal + 100.0, 0.01));
    });
  });
}
