import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/card_face.dart' as ui_card;
import '../ui/shipbits_wallet.dart';
import 'user_provider.dart';

/// Persisted visual, network & smart-rule metadata for a card/pass stored in the wallet.
class WalletCardMeta {
  final String kind; // 'virtual' | 'pass' | 'bank'
  final String material; // 'obsidian' | 'cyber' | 'chrome' | 'emerald' | 'indigo' | 'amber'
  final String? format; // 'qr' | 'barcode'
  final String? code;
  final String? bank;
  final String? acct;
  final double limit;
  final String role; // 'personal' | 'business' | 'allowance' | 'fleet'
  final List<String> allowedCategories;
  final String scheduleWindow;

  const WalletCardMeta({
    this.kind = 'virtual',
    this.material = 'cyber',
    this.format,
    this.code,
    this.bank,
    this.acct,
    this.limit = 5000,
    this.role = 'personal',
    this.allowedCategories = const [],
    this.scheduleWindow = 'Always',
  });

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'material': material,
        if (format != null) 'format': format,
        if (code != null) 'code': code,
        if (bank != null) 'bank': bank,
        if (acct != null) 'acct': acct,
        'limit': limit,
        'role': role,
        if (allowedCategories.isNotEmpty) 'allowedCategories': allowedCategories,
        'scheduleWindow': scheduleWindow,
      };

  factory WalletCardMeta.fromJson(Map<String, dynamic> j) => WalletCardMeta(
        kind: (j['kind'] ?? 'virtual').toString(),
        material: (j['material'] ?? 'cyber').toString(),
        format: j['format']?.toString(),
        code: j['code']?.toString(),
        bank: j['bank']?.toString(),
        acct: j['acct']?.toString(),
        limit: (j['limit'] as num?)?.toDouble() ?? 5000,
        role: (j['role'] ?? 'personal').toString(),
        allowedCategories: (j['allowedCategories'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        scheduleWindow: (j['scheduleWindow'] ?? 'Always').toString(),
      );
}

/// Resolved wallet card pairing raw account [CardData] with visual [ui_card.CardData].
class ResolvedWalletCard {
  final CardData raw;
  final ui_card.CardData ui;
  final String tag;
  final double limit;
  final String? acct;
  final bool isSyntheticPrimary;
  final String role;
  final List<String> allowedCategories;
  final String scheduleWindow;

  const ResolvedWalletCard({
    required this.raw,
    required this.ui,
    required this.tag,
    required this.limit,
    this.acct,
    this.isSyntheticPrimary = false,
    this.role = 'personal',
    this.allowedCategories = const [],
    this.scheduleWindow = 'Always',
  });
}

/// Manages card visual metadata (`SharedPreferences` key `'tapatan_v2_card_meta_v1'`)
/// shared seamlessly between Home, Cards, and the Android OS tap popup.
class WalletCardMetaNotifier extends StateNotifier<Map<String, WalletCardMeta>> {
  static const prefsKey = 'tapatan_v2_card_meta_v1';

  WalletCardMetaNotifier() : super(const {}) {
    reload();
  }

  Future<void> reload() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      state = decoded.map(
        (k, v) => MapEntry(
          k,
          WalletCardMeta.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      );
    } catch (_) {}
  }

  Future<void> saveMeta(String id, WalletCardMeta meta) async {
    final next = Map<String, WalletCardMeta>.from(state)..[id] = meta;
    state = next;
    await _persist(next);
  }

  Future<void> removeMeta(String id) async {
    if (!state.containsKey(id)) return;
    final next = Map<String, WalletCardMeta>.from(state)..remove(id);
    state = next;
    await _persist(next);
  }

  Future<void> _persist(Map<String, WalletCardMeta> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        jsonEncode(data.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }
}

final walletCardMetaProvider =
    StateNotifierProvider<WalletCardMetaNotifier, Map<String, WalletCardMeta>>(
  (ref) => WalletCardMetaNotifier(),
);

/// Manages the chosen leather wallet finish synchronized across Home & Cards.
class WalletLeatherNotifier extends StateNotifier<WalletLeatherFinish> {
  static const prefsKey = 'tapatan_wallet_leather_v1';

  WalletLeatherNotifier() : super(WalletLeatherFinish.ocean) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || !mounted) return;
      for (final f in WalletLeatherFinish.values) {
        if (f.name == raw) {
          state = f;
          break;
        }
      }
    } catch (_) {}
  }

  Future<void> setFinish(WalletLeatherFinish finish) async {
    state = finish;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, finish.name);
    } catch (_) {}
  }
}

final walletLeatherProvider =
    StateNotifierProvider<WalletLeatherNotifier, WalletLeatherFinish>(
  (ref) => WalletLeatherNotifier(),
);

/// Strips hardware model codes (`JCOP4`) from customer-facing card labels.
String sanitizeCardDisplayName(String raw, {bool isPhysical = false}) {
  final cleaned = raw
      .replaceAll(RegExp(r'\bJCOP4\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty || cleaned.toLowerCase() == 'tapat') {
    return isPhysical ? 'Tapat Card' : 'Tapat Virtual Card';
  }
  return cleaned;
}

/// Resolves all real registered cards (plus a clean primary fallback when empty)
/// so Home, Cards, and Android tap activation stay visually and logically identical.
List<ResolvedWalletCard> resolveWalletCards(
  UserState user,
  Map<String, WalletCardMeta> metaMap,
) {
  final stored = user.virtualCards;
  final list = <ResolvedWalletCard>[];

  for (final c in stored) {
    final m = metaMap[c.id];
    final isPhysical = c.id == 'card-tapat-primary' ||
        c.provider.toLowerCase().contains('jcop4') ||
        c.provider.toLowerCase().contains('tapat physical') ||
        c.provider.toLowerCase().contains('tapat smart card');
    final kind = isPhysical
        ? 'virtual'
        : (m?.kind ??
            (c.type == 'qr' || c.type == 'barcode'
                ? 'pass'
                : c.type == 'bank'
                    ? 'bank'
                    : 'virtual'));
    final material = isPhysical
        ? 'obsidian'
        : (m?.material ??
            (c.type.toLowerCase() == 'mastercard'
                ? 'indigo'
                : kind == 'bank'
                    ? 'indigo'
                    : 'cyber'));
    final network = isPhysical
        ? 'ISO 14443-4'
        : kind == 'bank'
            ? 'Debit'
            : kind == 'pass'
                ? ''
                : (c.type.toLowerCase().contains('master')
                    ? 'Mastercard Tokenized'
                    : 'Visa Tokenized');
    final role = isPhysical ? 'personal' : (m?.role ?? 'personal');
    final allowedCategories =
        isPhysical ? const <String>[] : (m?.allowedCategories ?? const <String>[]);
    final scheduleWindow =
        isPhysical ? 'Always' : (m?.scheduleWindow ?? 'Always');
    final baseTag = isPhysical
        ? 'Physical · Smart Card'
        : kind == 'pass'
            ? 'Pass · ${(m?.format ?? c.type) == 'barcode' ? 'Barcode' : 'QR'}'
            : kind == 'bank'
                ? 'Bank · ATM account'
                : 'Virtual · Tokenized';
    final tag = role == 'business'
        ? 'Business · Expense Card'
        : role == 'allowance'
            ? 'Allowance · Smart Rules'
            : role == 'fleet'
                ? 'Fleet · Controlled'
                : baseTag;

    final displayName = sanitizeCardDisplayName(
      c.provider.isNotEmpty ? c.provider : 'Tapat Card',
      isPhysical: isPhysical,
    );

    list.add(
      ResolvedWalletCard(
        raw: c,
        ui: ui_card.CardData(
          id: c.id,
          name: displayName,
          material: material,
          network: network,
          num: c.cardNumber.isNotEmpty ? c.cardNumber : '•••• •••• •••• ••••',
          kind: kind,
          physical: isPhysical,
          format: m?.format ?? (c.type == 'barcode' ? 'barcode' : 'qr'),
          code: m?.code ?? (kind == 'pass' ? c.cardNumber : null),
          bank: m?.bank ?? (kind == 'bank' ? c.provider : null),
        ),
        tag: tag,
        limit: m?.limit ?? (isPhysical ? 50000 : 5000),
        acct: m?.acct,
        role: role,
        allowedCategories: allowedCategories,
        scheduleWindow: scheduleWindow,
      ),
    );
  }

  if (list.isEmpty) {
    final tail = user.cardId.length >= 4
        ? user.cardId.substring(user.cardId.length - 4)
        : '••••';
    final holder = user.name.trim().isNotEmpty
        ? user.name.trim().toUpperCase()
        : 'TAPAT MEMBER';
    list.add(
      ResolvedWalletCard(
        raw: CardData(
          id: 'card-tapat-primary',
          provider: 'Tapat Smart Card',
          cardNumber: '•••• •••• •••• $tail',
          holderName: holder,
          expiry: '12/29',
          cvv: '•••',
          type: 'visa',
          colors: const [Color(0xFF0369A1), Color(0xFF0891B2)],
          balance: user.balance,
        ),
        ui: ui_card.CardData(
          id: 'card-tapat-primary',
          name: 'Tapat Card',
          material: 'obsidian',
          network: 'NFC CARD',
          num: '•••• •••• •••• $tail',
          kind: 'virtual',
          physical: true,
        ),
        tag: 'Physical · Smart Card',
        limit: 50000,
        isSyntheticPrimary: true,
      ),
    );
  }

  return list;
}

/// Returns the index in [cards] matching [activeCardId], defaulting to `0`.
int resolveActiveCardIndex(
  List<ResolvedWalletCard> cards,
  String activeCardId,
) {
  if (cards.isEmpty) return 0;
  if (activeCardId.isNotEmpty) {
    final idx = cards.indexWhere((c) => c.raw.id == activeCardId);
    if (idx >= 0) return idx;
  }
  return 0;
}
