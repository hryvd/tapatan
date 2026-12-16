import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/account_backend_service.dart';
import '../services/card_revocation_service.dart';
import '../services/offline_voucher_ledger.dart';
import '../utils/lucide_icons.dart';

// ── Models ──────────────────────────────────────────────────────────────────

class TransactionData {
  final String id;
  final String name;
  final double amount;
  final IconData icon;
  final Color color;
  final String time;
  final String type; // 'nfc', 'send', 'topup', 'receive'
  final String workspace; // 'personal' | 'business'
  final String category;
  final String cardUsed;

  TransactionData({
    required this.id,
    required this.name,
    required this.amount,
    required this.icon,
    required this.color,
    required this.time,
    this.type = 'send',
    this.workspace = 'personal',
    this.category = '',
    this.cardUsed = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'time': time,
        'type': type,
        'workspace': workspace,
        if (category.isNotEmpty) 'category': category,
        if (cardUsed.isNotEmpty) 'cardUsed': cardUsed,
      };

  factory TransactionData.fromJson(Map<String, dynamic> json) {
    final type = (json['type'] ?? 'send').toString();
    final amount = (json['amount'] as num?)?.toDouble() ?? 0.0;
    final isPositive = amount > 0;
    return TransactionData(
      id: (json['id'] ?? 'tx-${DateTime.now().millisecondsSinceEpoch}')
          .toString(),
      name: (json['name'] ?? 'Transaction').toString(),
      amount: amount,
      icon: isPositive
          ? LucideIcons.arrowDownLeft
          : (type == 'nfc' ? LucideIcons.wifi : LucideIcons.arrowUpRight),
      color: isPositive ? const Color(0xFF10B981) : const Color(0xFFF87171),
      time: (json['time'] ?? 'Recent').toString(),
      type: type,
      workspace: (json['workspace'] ?? 'personal').toString(),
      category: (json['category'] ?? '').toString(),
      cardUsed: (json['cardUsed'] ?? '').toString(),
    );
  }
}

class CardData {
  final String id;
  final String provider;
  final String cardNumber;
  final String holderName;
  final String expiry;
  final String cvv;
  final String type; // 'visa' or 'mastercard'
  final List<Color> colors;
  final double balance;

  CardData({
    required this.id,
    required this.provider,
    required this.cardNumber,
    required this.holderName,
    required this.expiry,
    required this.cvv,
    required this.type,
    required this.colors,
    this.balance = 0.0,
  });

  CardData copyWith({
    String? id,
    String? provider,
    String? cardNumber,
    String? holderName,
    String? expiry,
    String? cvv,
    String? type,
    List<Color>? colors,
    double? balance,
  }) {
    return CardData(
      id: id ?? this.id,
      provider: provider ?? this.provider,
      cardNumber: cardNumber ?? this.cardNumber,
      holderName: holderName ?? this.holderName,
      expiry: expiry ?? this.expiry,
      cvv: cvv ?? this.cvv,
      type: type ?? this.type,
      colors: colors ?? this.colors,
      balance: balance ?? this.balance,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'provider': provider,
        'cardNumber': cardNumber,
        'holderName': holderName,
        'expiry': expiry,
        'cvv': cvv,
        'type': type,
        'colors': colors.map((c) => c.toARGB32()).toList(),
        'balance': balance,
      };

  factory CardData.fromJson(Map<String, dynamic> json) {
    final rawColors = (json['colors'] as List?)
            ?.map((v) => Color((v as num).toInt()))
            .toList() ??
        const [Color(0xFF0369A1), Color(0xFF0891B2)];
    final rawHolder = (json['holderName'] ?? '').toString().trim();
    final safeHolder =
        (rawHolder.isEmpty || rawHolder.toLowerCase() == 'richard')
            ? 'TAPAT MEMBER'
            : rawHolder;
    return CardData(
      id: (json['id'] ?? 'card-1').toString(),
      provider: (json['provider'] ?? 'Tapat JCOP4').toString(),
      cardNumber: (json['cardNumber'] ?? '4532 •••• •••• 8821').toString(),
      holderName: safeHolder,
      expiry: (json['expiry'] ?? '12/28').toString(),
      cvv: (json['cvv'] ?? '882').toString(),
      type: (json['type'] ?? 'visa').toString(),
      colors: rawColors.length >= 2
          ? rawColors
          : const [Color(0xFF0369A1), Color(0xFF0891B2)],
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

// ── Sar-E Models ─────────────────────────────────────────────────────────────

class SarECartItem {
  final String name;
  final double price;
  final int qty;

  SarECartItem({required this.name, required this.price, required this.qty});
}

class SarEPendingOrder {
  final String orderId;
  final String merchant;
  final List<SarECartItem> items;
  final double totalAmount;

  SarEPendingOrder({
    required this.orderId,
    required this.merchant,
    required this.items,
    required this.totalAmount,
  });
}

// ── User State ──────────────────────────────────────────────────────────────

class UserState {
  final String name;
  final String email;
  final double balance;
  final List<TransactionData> transactions;
  final List<CardData> virtualCards;
  final String activeCardId;
  final bool cardArmed;
  final bool sessionTxnDone;

  /// The unique tap@tan card ID written to the NFC smart card during registration.
  final String cardId;

  // ── JCOP hardware state ─────────────────────────────────────────────────

  /// Remaining PIN attempts as last reported by the on-card OwnerPIN.
  /// -1 = unknown, 0 = blocked. Synced after each VERIFY APDU.
  final int pinRetriesLeft;

  /// Current card lifecycle state as last known.
  final String cardLifecycleState;

  /// Hardware UID of the physical JCOP4 J3R150 card, read via ISO 14443 layer.
  final String jcopCardUid;

  /// Optional custom `@handle` (e.g. `@maria`).
  final String handle;

  /// Whether the physical JCOP4 card is currently reported lost / revoked.
  final bool cardRevoked;

  // ── TCW2 Card-as-Wallet & Offline Transfer Sync State ────────────────────

  /// Last known monotonic wallet sequence number synced with the JCOP4 chip.
  final int lastCardWalletSeq;

  /// Last wallet balance synced onto the JCOP4 chip (`null` if never synced).
  final double? cardSyncedBalance;

  /// Unix epoch seconds until the on-card `ACTIVE` tap-to-pay window expires.
  final int cardActiveUntilEpoch;

  /// Whether POS terminals should automatically lock the card back to `IDLE`
  /// after a single tap purchase instead of keeping the 5-minute active window.
  final bool singleTapAutoLock;

  /// Unclaimed offline transfers currently escrowed on the user's JCOP4 card.
  final List<EscrowedVoucher> escrowedVouchers;

  // ── Sar-E integration ────────────────────────────────────────────────────

  /// Pending payment order from the Sar-E store. null when no pending payment.
  final SarEPendingOrder? sarePendingOrder;

  UserState({
    this.name = '',
    this.email = '',
    this.balance = 0.0,
    this.transactions = const [],
    this.virtualCards = const [],
    this.activeCardId = '',
    this.cardArmed = false,
    this.sessionTxnDone = false,
    this.cardId = '',
    this.pinRetriesLeft = -1,
    this.cardLifecycleState = 'unknown',
    this.jcopCardUid = '',
    this.handle = '',
    this.cardRevoked = false,
    this.lastCardWalletSeq = 0,
    this.cardSyncedBalance,
    this.cardActiveUntilEpoch = 0,
    this.singleTapAutoLock = false,
    this.escrowedVouchers = const [],
    this.sarePendingOrder,
  });

  /// Returns the selected card slot index (`0..15`) represented by the chip.
  int get activeAccountSlot {
    if (virtualCards.isEmpty || activeCardId.isEmpty) return 0;
    final idx = virtualCards.indexWhere((c) => c.id == activeCardId);
    return idx >= 0 ? idx.clamp(0, 15) : 0;
  }

  String get displayHandle =>
      AccountRecord.deriveHandle(name, email, explicitHandle: handle);

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
    }
    if (parts.length == 1 && parts.first.isNotEmpty) {
      return parts.first.length >= 2
          ? parts.first.substring(0, 2).toUpperCase()
          : parts.first[0].toUpperCase();
    }
    final cleanEmail = email.trim();
    if (cleanEmail.isNotEmpty) {
      return cleanEmail[0].toUpperCase();
    }
    return 'TP';
  }

  CardData? get activeCard {
    if (virtualCards.isEmpty) return null;
    CardData chosen;
    try {
      chosen = virtualCards.firstWhere((c) => c.id == activeCardId);
    } catch (_) {
      chosen = virtualCards.first;
    }
    if (name.trim().isNotEmpty) {
      return chosen.copyWith(holderName: name.trim().toUpperCase());
    }
    return chosen;
  }

  double get totalIncome => transactions
      .where((t) => t.amount > 0)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get totalExpenses => transactions
      .where((t) => t.amount < 0)
      .fold(0.0, (sum, t) => sum + t.amount.abs());

  int get nfcPayCount => transactions.where((t) => t.type == 'nfc').length;

  /// Returns true if a valid NFC card ID has been registered for this account.
  bool get hasNfcCard => cardId.isNotEmpty;

  UserState copyWith({
    String? name,
    String? email,
    double? balance,
    List<TransactionData>? transactions,
    List<CardData>? virtualCards,
    String? activeCardId,
    bool? cardArmed,
    bool? sessionTxnDone,
    String? cardId,
    int? pinRetriesLeft,
    String? cardLifecycleState,
    String? jcopCardUid,
    String? handle,
    bool? cardRevoked,
    int? lastCardWalletSeq,
    double? Function()? cardSyncedBalance,
    int? cardActiveUntilEpoch,
    bool? singleTapAutoLock,
    List<EscrowedVoucher>? escrowedVouchers,
    SarEPendingOrder? Function()? sarePendingOrder,
  }) {
    return UserState(
      name: name ?? this.name,
      email: email ?? this.email,
      balance: balance ?? this.balance,
      transactions: transactions ?? this.transactions,
      virtualCards: virtualCards ?? this.virtualCards,
      activeCardId: activeCardId ?? this.activeCardId,
      cardArmed: cardArmed ?? this.cardArmed,
      sessionTxnDone: sessionTxnDone ?? this.sessionTxnDone,
      cardId: cardId ?? this.cardId,
      pinRetriesLeft: pinRetriesLeft ?? this.pinRetriesLeft,
      cardLifecycleState: cardLifecycleState ?? this.cardLifecycleState,
      jcopCardUid: jcopCardUid ?? this.jcopCardUid,
      handle: handle ?? this.handle,
      cardRevoked: cardRevoked ?? this.cardRevoked,
      lastCardWalletSeq: lastCardWalletSeq ?? this.lastCardWalletSeq,
      cardSyncedBalance: cardSyncedBalance != null
          ? cardSyncedBalance()
          : this.cardSyncedBalance,
      cardActiveUntilEpoch: cardActiveUntilEpoch ?? this.cardActiveUntilEpoch,
      singleTapAutoLock: singleTapAutoLock ?? this.singleTapAutoLock,
      escrowedVouchers: escrowedVouchers ?? this.escrowedVouchers,
      sarePendingOrder: sarePendingOrder != null
          ? sarePendingOrder()
          : this.sarePendingOrder,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────

class UserNotifier extends StateNotifier<UserState> {
  static const String kPrefsArmedUntil = 'snfc_armed_until_epoch';
  static const String kPrefsArmedCardId = 'snfc_armed_card_id';
  static const String kPrefsArmedWalletSeq = 'snfc_armed_wallet_seq';
  static const String kPrefsActiveCardId = 'snfc_active_card_id';

  bool _hasManualMutation = false;

  UserNotifier() : super(UserState()) {
    _loadActiveSession();
  }

  Future<void> reloadFromPrefs() => _loadActiveSession(force: true);

  Future<void> _loadActiveSession({bool force = false}) async {
    if (_hasManualMutation && !force) return;
    final activeAccount = await AccountBackendService.getActiveSessionAccount();
    if (activeAccount == null) {
      if (!_hasManualMutation || force) {
        state = UserState();
      }
      return;
    }
    await applyAuthenticatedAccount(activeAccount, armed: state.cardArmed);
  }

  /// Syncs active-card and armed-window state from [SharedPreferences]
  /// (used when resuming after an Android OS home-screen NFC tap popup).
  Future<void> syncArmedStateFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final armedUntil = prefs.getInt(kPrefsArmedUntil) ?? 0;
      final armedCardId = prefs.getString(kPrefsArmedCardId) ?? '';
      final storedActiveCardId = prefs.getString(kPrefsActiveCardId) ?? '';
      final armedSeq = prefs.getInt(kPrefsArmedWalletSeq) ?? state.lastCardWalletSeq;

      final isArmedNow = armedUntil > nowEpoch;
      final preferredId = armedCardId.isNotEmpty
          ? armedCardId
          : (storedActiveCardId.isNotEmpty ? storedActiveCardId : state.activeCardId);
      final validPreferredId = preferredId.isNotEmpty &&
              (state.virtualCards.isEmpty ||
                  state.virtualCards.any((c) => c.id == preferredId))
          ? preferredId
          : state.activeCardId;

      if (!mounted) return;
      if (isArmedNow != state.cardArmed ||
          (isArmedNow && armedUntil != state.cardActiveUntilEpoch) ||
          validPreferredId != state.activeCardId) {
        state = state.copyWith(
          cardArmed: isArmedNow,
          cardActiveUntilEpoch: isArmedNow ? armedUntil : 0,
          activeCardId: validPreferredId,
          lastCardWalletSeq: armedSeq,
          virtualCards: _syncCardsWithBalance(
            state.virtualCards,
            state.balance,
            holderName: state.name,
            activeCardOverride: validPreferredId,
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _persistArmedWindow({
    required int untilEpoch,
    required String cardId,
    int? walletSeq,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kPrefsArmedUntil, untilEpoch);
      await prefs.setString(kPrefsArmedCardId, cardId);
      if (walletSeq != null) {
        await prefs.setInt(kPrefsArmedWalletSeq, walletSeq);
      }
    } catch (_) {}
  }

  Future<void> _clearArmedWindow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(kPrefsArmedUntil, 0);
      await prefs.setString(kPrefsArmedCardId, '');
    } catch (_) {}
  }

  /// Hydrates [UserState] from an authenticated [AccountRecord] in the
  /// persistent account database, guaranteeing real cardholder names and
  /// complete transaction history.
  Future<void> applyAuthenticatedAccount(
    AccountRecord account, {
    bool armed = false,
  }) async {
    _hasManualMutation = true;
    final cfg = await AccountBackendService.getConfig();
    final syncedCards =
        AccountBackendService.sanitizeAndSyncCards(account, cfg);
    final revokeLookup = account.jcopCardUid.isNotEmpty
        ? account.jcopCardUid
        : account.cardId;
    final prefsRevoked = revokeLookup.isNotEmpty
        ? await CardRevocationService.isRevoked(revokeLookup)
        : false;
    final escrowed = await OfflineVoucherLedger.getActiveEscrowedVouchers(
      ownerEmail: account.email,
    );
    final singleTapAutoLock = await OfflineVoucherLedger.getSingleTapAutoLock();
    final snap = account.cardId.isNotEmpty
        ? await OfflineVoucherLedger.getLastCardSnapshot(account.cardId)
        : null;

    int prefsArmedUntil = 0;
    String prefsArmedCardId = '';
    String prefsActiveCardId = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      prefsArmedUntil = prefs.getInt(kPrefsArmedUntil) ?? 0;
      prefsArmedCardId = prefs.getString(kPrefsArmedCardId) ?? '';
      prefsActiveCardId = prefs.getString(kPrefsActiveCardId) ?? '';
    } catch (_) {}

    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final effectiveArmed = armed || prefsArmedUntil > nowEpoch;
    final resolvedActiveCard = (() {
      for (final candidate in [
        prefsArmedCardId,
        account.activeCardId,
        prefsActiveCardId,
      ]) {
        if (candidate.isNotEmpty &&
            (syncedCards.isEmpty || syncedCards.any((c) => c.id == candidate))) {
          return candidate;
        }
      }
      return syncedCards.isNotEmpty ? syncedCards.first.id : '';
    })();

    state = UserState(
      name: account.name,
      email: account.email,
      balance: account.balance,
      transactions: account.transactions,
      virtualCards: syncedCards,
      activeCardId: resolvedActiveCard,
      cardArmed: effectiveArmed,
      sessionTxnDone: false,
      cardId: account.cardId,
      pinRetriesLeft: account.pinRetriesLeft,
      cardLifecycleState: account.cardLifecycleState,
      jcopCardUid: account.jcopCardUid,
      handle: account.handle,
      cardRevoked: account.cardRevoked || prefsRevoked,
      lastCardWalletSeq: snap?.walletSeq ?? 0,
      cardSyncedBalance: snap?.balance,
      cardActiveUntilEpoch: effectiveArmed
          ? (prefsArmedUntil > nowEpoch
              ? prefsArmedUntil
              : (snap?.activeUntilEpoch ?? (nowEpoch + 300)))
          : 0,
      singleTapAutoLock: singleTapAutoLock,
      escrowedVouchers: escrowed,
    );
  }

  List<CardData> _syncCardsWithBalance(
    List<CardData> cards,
    double newBalance, {
    String? holderName,
    String? activeCardOverride,
  }) {
    final cleanUpper = (holderName ?? state.name).trim().toUpperCase();
    if (cards.isEmpty && cleanUpper.isNotEmpty) {
      return [
        AccountBackendService.buildDefaultCardForAccount(
          name: holderName ?? state.name,
          cardId: state.cardId,
          balance: newBalance,
        ),
      ];
    }
    if (cards.isEmpty) return cards;

    final candidateActive = activeCardOverride ?? state.activeCardId;
    final activeId = candidateActive.isNotEmpty
        ? candidateActive
        : cards.first.id;
    return cards.map((c) {
      final resolvedHolder = cleanUpper.isNotEmpty ? cleanUpper : c.holderName;
      if (c.id == activeId || cards.length == 1) {
        return c.copyWith(balance: newBalance, holderName: resolvedHolder);
      }
      return c.copyWith(holderName: resolvedHolder);
    }).toList();
  }

  Future<void> _persistState() async {
    await AccountBackendService.syncAccountFromUserState(state);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.activeCardId.isNotEmpty) {
        await prefs.setString(kPrefsActiveCardId, state.activeCardId);
      }
      if (state.email.isNotEmpty) {
        await prefs.setString('snfc_name', state.name);
        await prefs.setString('snfc_email', state.email);
        if (state.cardId.isNotEmpty) {
          await prefs.setString('snfc_card_id', state.cardId);
        }
        if (state.jcopCardUid.isNotEmpty) {
          await prefs.setString('snfc_jcop_uid', state.jcopCardUid);
        }
      }
    } catch (_) {}
  }

  /// Verifies if the given cardId matches the registered card.
  bool verifyCardId(String cardId) {
    return state.cardId.isNotEmpty && state.cardId == cardId;
  }

  void topUp(
    double amount, {
    String source = 'Cash In',
    String workspace = 'personal',
    String category = '',
    String cardUsed = '',
  }) {
    if (amount <= 0) return;
    _hasManualMutation = true;
    final newBalance = state.balance + amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: source,
      amount: amount,
      icon: LucideIcons.arrowDownLeft,
      color: const Color(0xFF0D9488),
      time: 'Just now',
      type: 'receive',
      workspace: workspace,
      category: category,
      cardUsed: cardUsed,
    );
    state = state.copyWith(
      balance: newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
    );
    _persistState();
  }

  void sendMoney(
    double amount, {
    String recipient = 'Transfer',
    String type = 'send',
    String workspace = 'personal',
    String category = '',
    String cardUsed = '',
  }) {
    if (amount <= 0 || state.balance < amount) return;
    _hasManualMutation = true;
    final newBalance = state.balance - amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: recipient,
      amount: -amount,
      icon: type == 'nfc' ? LucideIcons.wifi : LucideIcons.arrowUpRight,
      color: const Color(0xFFF87171),
      time: 'Just now',
      type: type,
      workspace: workspace,
      category: category,
      cardUsed: cardUsed,
    );
    state = state.copyWith(
      balance: newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
      sessionTxnDone: type == 'nfc' ? true : state.sessionTxnDone,
      cardArmed: type == 'nfc' ? false : state.cardArmed,
    );
    _persistState();
  }

  void receiveAmount(
    double amount, {
    String sender = 'Transfer',
    String type = 'receive',
    String workspace = 'personal',
    String category = '',
    String cardUsed = '',
  }) {
    if (amount <= 0) return;
    _hasManualMutation = true;
    final newBalance = state.balance + amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: sender,
      amount: amount,
      icon: type == 'nfc' ? LucideIcons.wifi : LucideIcons.arrowDownLeft,
      color: const Color(0xFF0D9488),
      time: 'Just now',
      type: type,
      workspace: workspace,
      category: category,
      cardUsed: cardUsed,
    );
    state = state.copyWith(
      balance: newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
    );
    _persistState();
  }

  void receiveMoney(
    double amount, {
    String sender = 'NFC Card',
    String type = 'nfc',
  }) =>
      receiveAmount(amount, sender: sender, type: type);

  void addVirtualCard(CardData card) {
    _hasManualMutation = true;
    final cleanInputHolder = card.holderName.trim();
    final effectiveHolder = (cleanInputHolder.isNotEmpty &&
            cleanInputHolder.toLowerCase() != 'richard' &&
            cleanInputHolder.toLowerCase() != 'cardholder')
        ? cleanInputHolder.toUpperCase()
        : (state.name.isNotEmpty ? state.name.toUpperCase() : 'TAPAT MEMBER');
    final syncedCard = card.copyWith(
      holderName: effectiveHolder,
      balance: state.balance,
    );
    final updatedCards = [...state.virtualCards, syncedCard];
    state = state.copyWith(
      virtualCards: updatedCards,
      activeCardId:
          state.activeCardId.isNotEmpty ? state.activeCardId : syncedCard.id,
    );
    _persistState();
  }

  void deleteCard(String id) {
    _hasManualMutation = true;
    final newCards = state.virtualCards.where((c) => c.id != id).toList();
    String newActiveId = state.activeCardId;
    if (newActiveId == id && newCards.isNotEmpty) {
      newActiveId = newCards.first.id;
    } else if (newCards.isEmpty) {
      newActiveId = '';
    }
    state = state.copyWith(virtualCards: newCards, activeCardId: newActiveId);
    _persistState();
  }

  void setActiveCard(String id) {
    _hasManualMutation = true;
    state = state.copyWith(
      activeCardId: id,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        state.balance,
        holderName: state.name,
        activeCardOverride: id,
      ),
    );
    _persistState();
    if (state.cardArmed && state.cardActiveUntilEpoch > 0) {
      _persistArmedWindow(
        untilEpoch: state.cardActiveUntilEpoch,
        cardId: id,
      );
    }
  }

  void armCard({
    int? activeUntilEpoch,
    double? syncedBalance,
    int? walletSeq,
  }) {
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final resolvedUntil = activeUntilEpoch ?? (nowEpoch + 300);
    final resolvedCardId = state.activeCardId.isNotEmpty
        ? state.activeCardId
        : (state.virtualCards.isNotEmpty
            ? state.virtualCards.first.id
            : 'card-tapat-primary');
    state = state.copyWith(
      cardArmed: true,
      sessionTxnDone: false,
      activeCardId: state.activeCardId.isNotEmpty ? state.activeCardId : resolvedCardId,
      cardActiveUntilEpoch: resolvedUntil,
      cardSyncedBalance: () => syncedBalance ?? state.cardSyncedBalance,
      lastCardWalletSeq: walletSeq ?? state.lastCardWalletSeq,
    );
    _persistArmedWindow(
      untilEpoch: resolvedUntil,
      cardId: resolvedCardId,
      walletSeq: walletSeq,
    );
  }

  void disarmCard() {
    state = state.copyWith(
      cardArmed: false,
      cardActiveUntilEpoch: 0,
    );
    _clearArmedWindow();
  }

  void completeTransaction() {
    state = state.copyWith(
      cardArmed: false,
      sessionTxnDone: true,
      cardActiveUntilEpoch: 0,
    );
    _clearArmedWindow();
  }

  Future<void> setSingleTapAutoLock(bool enabled) async {
    await OfflineVoucherLedger.setSingleTapAutoLock(enabled);
    state = state.copyWith(singleTapAutoLock: enabled);
  }

  /// Escrows an outgoing offline card transfer loaded onto the sender's chip.
  Future<void> recordOfflineTransferLoaded({
    required EscrowedVoucher voucher,
    required String recipientLabel,
    String workspace = 'personal',
    String category = '',
    String cardUsed = '',
  }) async {
    final amount = voucher.amount;
    if (amount <= 0 || state.balance < amount) return;
    _hasManualMutation = true;
    final newBalance = state.balance - amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: 'Card Transfer (${voucher.tptxId}) · $recipientLabel',
      amount: -amount,
      icon: LucideIcons.wifi,
      color: const Color(0xFFF59E0B),
      time: 'Loaded on Card',
      type: 'send',
      workspace: workspace,
      category: category,
      cardUsed: cardUsed,
    );
    await OfflineVoucherLedger.saveEscrowedVoucher(voucher);
    final filteredEscrow = state.escrowedVouchers
        .where((v) => v.tptxId.toUpperCase() != voucher.tptxId.toUpperCase())
        .toList();
    state = state.copyWith(
      balance: newBalance,
      cardSyncedBalance: () => newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
      escrowedVouchers: [voucher, ...filteredEscrow],
    );
    await _persistState();
  }

  /// Credits the receiver immediately upon claiming a verified offline `TPTX`
  /// voucher from the sender's card, and queues best-effort remote settlement.
  Future<void> recordOfflineTransferClaimed({
    required String tptxId,
    required double amount,
    required String senderHandle,
    String? cardId,
    String? cardUid,
    String workspace = 'personal',
    String category = '',
    String cardUsed = '',
  }) async {
    if (amount <= 0) return;
    _hasManualMutation = true;
    final cleanHandle =
        senderHandle.startsWith('@') ? senderHandle : '@$senderHandle';
    final newBalance = state.balance + amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: 'From $cleanHandle · $tptxId',
      amount: amount,
      icon: LucideIcons.wifi,
      color: const Color(0xFF0D9488),
      time: 'Offline NFC',
      type: 'nfc',
      workspace: workspace,
      category: category,
      cardUsed: cardUsed,
    );
    state = state.copyWith(
      balance: newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
    );
    await _persistState();

    unawaited(AccountBackendService.settleOfflineVoucher(
      tptxId: tptxId,
      amount: amount,
      senderHandle: cleanHandle,
      receiverEmail: state.email,
      cardId: cardId,
      cardUid: cardUid,
    ).then((ok) {
      if (ok) OfflineVoucherLedger.markRedeemedSettled(tptxId);
    }));
  }

  /// Restores escrowed funds when sender reclaims an unclaimed voucher off chip.
  Future<void> recordOfflineTransferReclaimed({
    required String tptxId,
    required double amount,
  }) async {
    if (amount <= 0) return;
    _hasManualMutation = true;
    await OfflineVoucherLedger.updateEscrowStatus(tptxId, 'reclaimed');
    final newBalance = state.balance + amount;
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: 'Reclaimed Card Voucher · $tptxId',
      amount: amount,
      icon: LucideIcons.arrowDownLeft,
      color: const Color(0xFF0D9488),
      time: 'Just now',
      type: 'receive',
    );
    final remaining = state.escrowedVouchers
        .where((v) => v.tptxId.toUpperCase() != tptxId.toUpperCase())
        .toList();
    state = state.copyWith(
      balance: newBalance,
      cardSyncedBalance: () => newBalance,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        newBalance,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
      escrowedVouchers: remaining,
    );
    await _persistState();
  }

  /// Automatically deducts an offline POS card spend discovered via `walletSeq`
  /// increment when tapping the JCOP4 card on the user's phone.
  Future<void> reconcileOfflinePosSpend({
    required int spentCentavos,
    required int newWalletSeq,
    required int remainingCardCentavos,
    String? cardId,
    String? cardUid,
  }) async {
    if (spentCentavos <= 0) return;
    if (state.lastCardWalletSeq > 0 &&
        newWalletSeq <= state.lastCardWalletSeq) {
      return;
    }
    _hasManualMutation = true;
    final spent = spentCentavos / 100.0;
    final remaining = (state.balance - spent).clamp(0.0, double.infinity);
    final newTx = TransactionData(
      id: 'tx-${DateTime.now().millisecondsSinceEpoch}',
      name: 'POS Card Spend (Synced from Card)',
      amount: -spent,
      icon: LucideIcons.wifi,
      color: const Color(0xFFF87171),
      time: 'POS Sync',
      type: 'nfc',
    );

    final effectiveCardId =
        (cardId != null && cardId.isNotEmpty) ? cardId : state.cardId;
    final effectiveUid =
        (cardUid != null && cardUid.isNotEmpty) ? cardUid : state.jcopCardUid;
    final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    if (effectiveCardId.isNotEmpty) {
      await OfflineVoucherLedger.saveCardSnapshot(CardSyncSnapshot(
        cardId: effectiveCardId,
        cardUid: effectiveUid,
        ownerEmail: state.email.toLowerCase(),
        handle: state.displayHandle,
        accountSlot: state.activeAccountSlot,
        balanceCentavos: remainingCardCentavos,
        spendLimitCentavos: 0,
        activeUntilEpoch: 0,
        walletSeq: newWalletSeq,
        syncedAtEpoch: nowEpoch,
      ));
    }

    state = state.copyWith(
      balance: remaining,
      lastCardWalletSeq: newWalletSeq,
      cardSyncedBalance: () => remainingCardCentavos / 100.0,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        remaining,
        holderName: state.name,
      ),
      transactions: [newTx, ...state.transactions],
    );
    await _persistState();

    unawaited(AccountBackendService.settlePosDebit(
      cardId: effectiveCardId,
      cardUid: effectiveUid,
      walletSeq: newWalletSeq,
      amount: spent,
      handle: state.displayHandle,
    ));
  }

  void setHandle(String newHandle) {
    final cleaned = AccountRecord.deriveHandle(
      state.name,
      state.email,
      explicitHandle: newHandle,
    );
    _hasManualMutation = true;
    state = state.copyWith(handle: cleaned);
    _persistState();
  }

  Future<void> setCardRevoked(bool revoked) async {
    _hasManualMutation = true;
    state = state.copyWith(
      cardRevoked: revoked,
      cardArmed: revoked ? false : state.cardArmed,
    );
    final revokeKey =
        state.jcopCardUid.isNotEmpty ? state.jcopCardUid : state.cardId;
    if (revokeKey.isNotEmpty) {
      if (revoked) {
        await CardRevocationService.revokeCard(revokeKey);
      } else {
        await CardRevocationService.unRevokeCard(revokeKey);
      }
    }
    await _persistState();
  }

  /// Signs out of the active session while keeping 100% of the account's
  /// profile, balance, cards, and transaction history stored in the database.
  Future<void> signOut() async {
    _hasManualMutation = true;
    await _clearArmedWindow();
    await AccountBackendService.syncAccountFromUserState(state);
    await AccountBackendService.signOut();
    state = UserState();
  }

  /// Preserved for caller compatibility — signs out safely without deleting
  /// stored database records.
  Future<void> clearUser() => signOut();

  /// Updates the cardholder's profile name and persists it across virtual
  /// cards and the account database.
  void updateProfileName(String newName) {
    final trimmed = newName.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'richard') return;
    _hasManualMutation = true;
    state = state.copyWith(
      name: trimmed,
      virtualCards: _syncCardsWithBalance(
        state.virtualCards,
        state.balance,
        holderName: trimmed,
      ),
    );
    _persistState();
  }

  /// Updates the in-memory JCOP hardware state after a successful NFC tap.
  void updateJcopCardInfo({
    required String uid,
    String? cardId,
    int pinRetriesLeft = -1,
    String lifecycleState = 'op_ready',
  }) {
    _hasManualMutation = true;
    state = state.copyWith(
      jcopCardUid: uid,
      cardId: (cardId != null && cardId.isNotEmpty) ? cardId : state.cardId,
      pinRetriesLeft: pinRetriesLeft,
      cardLifecycleState: lifecycleState,
    );
    _persistState();
  }

  // ── Sar-E order management ──────────────────────────────────────────────

  void setSarEOrder(SarEPendingOrder? order) {
    state = state.copyWith(sarePendingOrder: () => order);
  }

  void clearSarEOrder() {
    state = state.copyWith(sarePendingOrder: () => null);
  }
}

final userProvider = StateNotifierProvider<UserNotifier, UserState>((ref) {
  return UserNotifier();
});
