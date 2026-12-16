import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/user_provider.dart';
import '../providers/wallet_cards_provider.dart';

enum WorkspaceMode { personal, business }

const List<String> kSpendCategories = [
  'Commute & Transit',
  'Food & Sar-E',
  'Groceries',
  'Utilities & Bills',
  'Fuel & Fleet',
  'Business Supplies',
];

const List<String> kScheduleWindows = [
  'Always',
  'Mon–Fri · 8AM–6PM',
  'Daily · 6AM–9PM',
  'Weekends Only',
];

/// Zone-1 Express Transit micro-slot configuration (Suica-speed capped taps)
/// paired alongside the default-locked main vault rails.
class ExpressTransitConfig {
  final bool enabled;
  final double capAmount;
  final double spentToday;

  const ExpressTransitConfig({
    this.enabled = false,
    this.capAmount = 150.0,
    this.spentToday = 0.0,
  });

  double get remaining =>
      enabled ? (capAmount - spentToday).clamp(0.0, capAmount) : 0.0;

  bool canAutoTap(double amount) =>
      enabled && amount > 0 && amount <= remaining + 0.0001;

  ExpressTransitConfig copyWith({
    bool? enabled,
    double? capAmount,
    double? spentToday,
  }) {
    return ExpressTransitConfig(
      enabled: enabled ?? this.enabled,
      capAmount: capAmount ?? this.capAmount,
      spentToday: spentToday ?? this.spentToday,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'capAmount': capAmount,
        'spentToday': spentToday,
      };

  factory ExpressTransitConfig.fromJson(Map<String, dynamic> j) =>
      ExpressTransitConfig(
        enabled: j['enabled'] == true,
        capAmount: (j['capAmount'] as num?)?.toDouble() ?? 150.0,
        spentToday: (j['spentToday'] as num?)?.toDouble() ?? 0.0,
      );
}

/// Maps a spend category onto a preferred wallet card with Smart Fallback.
class SmartRoutingRule {
  final String category;
  final String preferredCardId;
  final bool fallbackEnabled;

  const SmartRoutingRule({
    required this.category,
    this.preferredCardId = '',
    this.fallbackEnabled = true,
  });

  SmartRoutingRule copyWith({
    String? category,
    String? preferredCardId,
    bool? fallbackEnabled,
  }) {
    return SmartRoutingRule(
      category: category ?? this.category,
      preferredCardId: preferredCardId ?? this.preferredCardId,
      fallbackEnabled: fallbackEnabled ?? this.fallbackEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'category': category,
        'preferredCardId': preferredCardId,
        'fallbackEnabled': fallbackEnabled,
      };

  factory SmartRoutingRule.fromJson(Map<String, dynamic> j) =>
      SmartRoutingRule(
        category: (j['category'] ?? '').toString(),
        preferredCardId: (j['preferredCardId'] ?? '').toString(),
        fallbackEnabled: j['fallbackEnabled'] != false,
      );

  static List<SmartRoutingRule> defaults() => [
        for (final cat in kSpendCategories) SmartRoutingRule(category: cat),
      ];
}

class CardGuardEvaluation {
  final bool allowed;
  final String reason;

  const CardGuardEvaluation({
    required this.allowed,
    required this.reason,
  });
}

/// Evaluates programmable allowance, business, and fleet card guardrails.
class ProgrammableCardGuard {
  ProgrammableCardGuard._();

  static bool isWithinScheduleWindow(String window, DateTime now) {
    switch (window) {
      case 'Mon–Fri · 8AM–6PM':
        return now.weekday >= DateTime.monday &&
            now.weekday <= DateTime.friday &&
            now.hour >= 8 &&
            now.hour < 18;
      case 'Daily · 6AM–9PM':
        return now.hour >= 6 && now.hour < 21;
      case 'Weekends Only':
        return now.weekday == DateTime.saturday ||
            now.weekday == DateTime.sunday;
      case 'Always':
      default:
        return true;
    }
  }

  static CardGuardEvaluation evaluateSpend({
    required ResolvedWalletCard card,
    required double amount,
    required String category,
    required DateTime now,
    bool frozen = false,
  }) {
    if (frozen) {
      return CardGuardEvaluation(
        allowed: false,
        reason: '${card.ui.name} is frozen.',
      );
    }
    if (card.limit > 0 && amount > card.limit) {
      return CardGuardEvaluation(
        allowed: false,
        reason: 'Exceeds ₱${card.limit.toStringAsFixed(0)} card limit.',
      );
    }
    if (card.allowedCategories.isNotEmpty) {
      final matched = card.allowedCategories.any(
        (c) => c.toLowerCase() == category.toLowerCase(),
      );
      if (!matched) {
        return CardGuardEvaluation(
          allowed: false,
          reason: '$category is blocked by card category lock.',
        );
      }
    }
    if (!isWithinScheduleWindow(card.scheduleWindow, now)) {
      return CardGuardEvaluation(
        allowed: false,
        reason: 'Outside active window (${card.scheduleWindow}).',
      );
    }
    return const CardGuardEvaluation(
      allowed: true,
      reason: 'Approved by card rules.',
    );
  }
}

class SmartRoutingResolution {
  final String resolvedCardId;
  final String resolvedCardName;
  final bool usedFallback;
  final String reason;

  const SmartRoutingResolution({
    required this.resolvedCardId,
    required this.resolvedCardName,
    required this.usedFallback,
    required this.reason,
  });
}

class SmartRoutingEngine {
  SmartRoutingEngine._();

  static SmartRoutingResolution resolve({
    required String category,
    required double amount,
    required List<SmartRoutingRule> rules,
    required List<ResolvedWalletCard> cards,
    required WorkspaceMode workspaceMode,
    Set<String> frozenCardIds = const {},
    DateTime? now,
  }) {
    if (cards.isEmpty) {
      return const SmartRoutingResolution(
        resolvedCardId: '',
        resolvedCardName: 'No Card',
        usedFallback: false,
        reason: 'No wallet cards available.',
      );
    }

    final checkTime = now ?? DateTime.now();
    SmartRoutingRule? matchingRule;
    for (final r in rules) {
      if (r.category.toLowerCase() == category.toLowerCase()) {
        matchingRule = r;
        break;
      }
    }

    ResolvedWalletCard candidate = cards.first;
    var hasExplicitRule = false;
    if (matchingRule != null && matchingRule.preferredCardId.isNotEmpty) {
      final hit = cards.where((c) => c.raw.id == matchingRule!.preferredCardId);
      if (hit.isNotEmpty) {
        candidate = hit.first;
        hasExplicitRule = true;
      }
    } else if (workspaceMode == WorkspaceMode.business) {
      final bizCards = cards.where((c) => c.role == 'business');
      if (bizCards.isNotEmpty) {
        candidate = bizCards.first;
      }
    }

    final eval = ProgrammableCardGuard.evaluateSpend(
      card: candidate,
      amount: amount,
      category: category,
      now: checkTime,
      frozen: frozenCardIds.contains(candidate.raw.id),
    );
    if (eval.allowed) {
      return SmartRoutingResolution(
        resolvedCardId: candidate.raw.id,
        resolvedCardName: candidate.ui.name,
        usedFallback: false,
        reason: hasExplicitRule
            ? 'Matched $category rule'
            : (workspaceMode == WorkspaceMode.business
                ? 'Business workspace card'
                : 'Primary active card'),
      );
    }

    if (matchingRule?.fallbackEnabled ?? true) {
      for (final fb in cards) {
        if (fb.raw.id == candidate.raw.id) continue;
        final fbEval = ProgrammableCardGuard.evaluateSpend(
          card: fb,
          amount: amount,
          category: category,
          now: checkTime,
          frozen: frozenCardIds.contains(fb.raw.id),
        );
        if (fbEval.allowed) {
          return SmartRoutingResolution(
            resolvedCardId: fb.raw.id,
            resolvedCardName: fb.ui.name,
            usedFallback: true,
            reason: 'Fallback from ${candidate.ui.name}: ${eval.reason}',
          );
        }
      }
    }

    return SmartRoutingResolution(
      resolvedCardId: '',
      resolvedCardName: candidate.ui.name,
      usedFallback: false,
      reason: eval.reason,
    );
  }
}

class BusinessProfile {
  final String businessName;
  final String tin;
  final double adaptiveRiskThreshold;

  const BusinessProfile({
    this.businessName = '',
    this.tin = '',
    this.adaptiveRiskThreshold = 1000.0,
  });

  BusinessProfile copyWith({
    String? businessName,
    String? tin,
    double? adaptiveRiskThreshold,
  }) {
    return BusinessProfile(
      businessName: businessName ?? this.businessName,
      tin: tin ?? this.tin,
      adaptiveRiskThreshold:
          adaptiveRiskThreshold ?? this.adaptiveRiskThreshold,
    );
  }

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'tin': tin,
        'adaptiveRiskThreshold': adaptiveRiskThreshold,
      };

  factory BusinessProfile.fromJson(Map<String, dynamic> j) => BusinessProfile(
        businessName: (j['businessName'] ?? '').toString(),
        tin: (j['tin'] ?? '').toString(),
        adaptiveRiskThreshold:
            (j['adaptiveRiskThreshold'] as num?)?.toDouble() ?? 1000.0,
      );
}

class DigitalReceipt {
  final String receiptNo;
  final String dateLabel;
  final String merchant;
  final String workspace;
  final String category;
  final String cardUsed;
  final String payerName;
  final String businessName;
  final String tin;
  final double grossAmount;
  final double vatableSales;
  final double vatAmount;
  final bool isIncome;
  final bool isVatable;

  const DigitalReceipt({
    required this.receiptNo,
    required this.dateLabel,
    required this.merchant,
    required this.workspace,
    required this.category,
    required this.cardUsed,
    required this.payerName,
    required this.businessName,
    required this.tin,
    required this.grossAmount,
    required this.vatableSales,
    required this.vatAmount,
    required this.isIncome,
    required this.isVatable,
  });

  String formattedText() {
    final buf = StringBuffer()
      ..writeln('TAP@TAN DIGITAL OFFICIAL RECEIPT (e-OR)')
      ..writeln('Receipt No.: $receiptNo')
      ..writeln('Date/Status: $dateLabel')
      ..writeln('Workspace: ${workspace.toUpperCase()}')
      ..writeln('Merchant: $merchant')
      ..writeln('Category: $category')
      ..writeln('Rail / Card: $cardUsed')
      ..writeln('Customer: $payerName');
    if (businessName.isNotEmpty) {
      buf.writeln('Business: $businessName');
    }
    if (tin.isNotEmpty) {
      buf.writeln('BIR TIN: $tin');
    }
    buf.writeln('----------------------------------------');
    if (isVatable) {
      buf.writeln('VATable Sales: PHP ${vatableSales.toStringAsFixed(2)}');
      buf.writeln('12% VAT:       PHP ${vatAmount.toStringAsFixed(2)}');
    } else {
      buf.writeln('Non-VAT / Transfer Amount');
    }
    buf.writeln('TOTAL AMOUNT:  PHP ${grossAmount.toStringAsFixed(2)}');
    return buf.toString();
  }
}

class DigitalReceiptBuilder {
  DigitalReceiptBuilder._();

  static String inferCategory(TransactionData tx) {
    if (tx.category.trim().isNotEmpty) return tx.category.trim();
    final lower = tx.name.toLowerCase();
    if (lower.contains('sar-e') || lower.contains('sari')) {
      return 'Food & Sar-E';
    }
    if (lower.contains('express') ||
        lower.contains('mrt') ||
        lower.contains('lrt') ||
        lower.contains('bus') ||
        lower.contains('transit')) {
      return 'Commute & Transit';
    }
    if (lower.contains('meralco') ||
        lower.contains('water') ||
        lower.contains('load') ||
        lower.contains('bill')) {
      return 'Utilities & Bills';
    }
    if (lower.contains('split')) return 'Tap-to-Split';
    if (tx.amount > 0) return 'Cash In & Receipts';
    if (tx.type == 'nfc') return 'NFC Tap';
    return 'Transfers';
  }

  static String _receiptNoFor(TransactionData tx) {
    final match = RegExp(r'tx-(\d{10,})').firstMatch(tx.id);
    var year = DateTime.now().year;
    var hash = 0;
    if (match != null) {
      final ms = int.tryParse(match.group(1)!);
      if (ms != null) {
        year = DateTime.fromMillisecondsSinceEpoch(ms).year;
      }
    }
    for (final unit in tx.id.codeUnits) {
      hash = (hash * 31 + unit) & 0x7FFFFFFF;
    }
    final seq = (hash % 900000) + 100000;
    return 'OR-$year-$seq';
  }

  static double _round2(double value) => (value * 100).round() / 100.0;

  static DigitalReceipt fromTransaction(
    TransactionData tx, {
    required String holderName,
    required String workspace,
    required String category,
    required String defaultCardName,
    BusinessProfile? business,
  }) {
    final isIncome = tx.amount > 0;
    final gross = _round2(tx.amount.abs());
    final isTransferOnly =
        tx.name.toLowerCase().contains('card transfer') || tx.type == 'receive';
    final isVatable = !isIncome && !isTransferOnly && gross > 0;
    final vatableSales = isVatable ? _round2(gross / 1.12) : 0.0;
    final vatAmount = isVatable ? _round2(gross - vatableSales) : 0.0;

    return DigitalReceipt(
      receiptNo: _receiptNoFor(tx),
      dateLabel: tx.time,
      merchant: tx.name,
      workspace: workspace,
      category: category,
      cardUsed: tx.cardUsed.isNotEmpty ? tx.cardUsed : defaultCardName,
      payerName: holderName.trim().isNotEmpty ? holderName.trim() : 'Tapat Member',
      businessName: business?.businessName ?? '',
      tin: business?.tin ?? '',
      grossAmount: gross,
      vatableSales: vatableSales,
      vatAmount: vatAmount,
      isIncome: isIncome,
      isVatable: isVatable,
    );
  }

  static String _csvEscape(String raw) {
    if (raw.contains(',') || raw.contains('"') || raw.contains('\n')) {
      return '"${raw.replaceAll('"', '""')}"';
    }
    return raw;
  }

  static String exportBirCsv(
    List<TransactionData> txs, {
    required String Function(TransactionData) workspaceOf,
    required String Function(TransactionData) categoryOf,
    required String defaultCardName,
    String holderName = 'Tapat Member',
    BusinessProfile? business,
  }) {
    final buf = StringBuffer()
      ..writeln(
        'ReceiptNo,Date,Workspace,Category,Merchant,Type,GrossPHP,VatableSalesPHP,VAT12PHP,CardUsed',
      );
    for (final tx in txs) {
      final rec = fromTransaction(
        tx,
        holderName: holderName,
        workspace: workspaceOf(tx),
        category: categoryOf(tx),
        defaultCardName: defaultCardName,
        business: business,
      );
      final signedGross =
          rec.isIncome ? rec.grossAmount : -rec.grossAmount;
      final row = [
        _csvEscape(rec.receiptNo),
        _csvEscape(rec.dateLabel),
        _csvEscape(rec.workspace),
        _csvEscape(rec.category),
        _csvEscape(rec.merchant),
        _csvEscape(tx.type),
        signedGross.toStringAsFixed(2),
        rec.vatableSales.toStringAsFixed(2),
        rec.vatAmount.toStringAsFixed(2),
        _csvEscape(rec.cardUsed),
      ].join(',');
      buf.writeln(row);
    }
    return buf.toString();
  }
}

class SplitParticipant {
  final String handle;
  final double amount;
  final String tptxId;

  const SplitParticipant({
    required this.handle,
    required this.amount,
    required this.tptxId,
  });
}

class TapToSplitCalculator {
  TapToSplitCalculator._();

  static double perPersonShare(double totalAmount, int participantCount) {
    if (totalAmount <= 0 || participantCount <= 0) return 0.0;
    return ((totalAmount * 100) / participantCount).round() / 100.0;
  }

  static int expectedCollectibleCount(
    int participantCount, {
    required bool includeHost,
  }) {
    if (participantCount <= 0) return 0;
    return (includeHost ? participantCount - 1 : participantCount).clamp(0, 99);
  }

  static double expectedCollectibleTotal(
    double totalAmount,
    int participantCount, {
    required bool includeHost,
  }) {
    final count = expectedCollectibleCount(
      participantCount,
      includeHost: includeHost,
    );
    final share = perPersonShare(totalAmount, participantCount);
    return (share * count * 100).round() / 100.0;
  }
}

class GenerationalPrefsState {
  final WorkspaceMode workspaceMode;
  final ExpressTransitConfig expressTransit;
  final List<SmartRoutingRule> routingRules;
  final BusinessProfile businessProfile;
  final Map<String, String> txWorkspaces;
  final Map<String, String> txCategories;

  const GenerationalPrefsState({
    this.workspaceMode = WorkspaceMode.personal,
    this.expressTransit = const ExpressTransitConfig(),
    this.routingRules = const [],
    this.businessProfile = const BusinessProfile(),
    this.txWorkspaces = const {},
    this.txCategories = const {},
  });

  List<SmartRoutingRule> get effectiveRoutingRules =>
      routingRules.isNotEmpty ? routingRules : SmartRoutingRule.defaults();

  String effectiveWorkspaceFor(TransactionData tx) {
    final override = txWorkspaces[tx.id];
    if (override == 'business' || override == 'personal') return override!;
    return tx.workspace == 'business' ? 'business' : 'personal';
  }

  String effectiveCategoryFor(TransactionData tx) {
    final override = txCategories[tx.id];
    if (override != null && override.isNotEmpty) return override;
    return DigitalReceiptBuilder.inferCategory(tx);
  }

  GenerationalPrefsState copyWith({
    WorkspaceMode? workspaceMode,
    ExpressTransitConfig? expressTransit,
    List<SmartRoutingRule>? routingRules,
    BusinessProfile? businessProfile,
    Map<String, String>? txWorkspaces,
    Map<String, String>? txCategories,
  }) {
    return GenerationalPrefsState(
      workspaceMode: workspaceMode ?? this.workspaceMode,
      expressTransit: expressTransit ?? this.expressTransit,
      routingRules: routingRules ?? this.routingRules,
      businessProfile: businessProfile ?? this.businessProfile,
      txWorkspaces: txWorkspaces ?? this.txWorkspaces,
      txCategories: txCategories ?? this.txCategories,
    );
  }

  Map<String, dynamic> toJson() => {
        'workspaceMode': workspaceMode.name,
        'expressTransit': expressTransit.toJson(),
        'routingRules': effectiveRoutingRules.map((r) => r.toJson()).toList(),
        'businessProfile': businessProfile.toJson(),
        if (txWorkspaces.isNotEmpty) 'txWorkspaces': txWorkspaces,
        if (txCategories.isNotEmpty) 'txCategories': txCategories,
      };

  factory GenerationalPrefsState.fromJson(Map<String, dynamic> j) {
    final rawMode = (j['workspaceMode'] ?? 'personal').toString();
    final mode = rawMode == 'business'
        ? WorkspaceMode.business
        : WorkspaceMode.personal;
    final expressRaw = j['expressTransit'];
    final express = expressRaw is Map
        ? ExpressTransitConfig.fromJson(Map<String, dynamic>.from(expressRaw))
        : const ExpressTransitConfig();
    final rulesRaw = (j['routingRules'] as List?)
            ?.whereType<Map>()
            .map((m) => SmartRoutingRule.fromJson(Map<String, dynamic>.from(m)))
            .where((r) => r.category.isNotEmpty)
            .toList() ??
        SmartRoutingRule.defaults();
    final bizRaw = j['businessProfile'];
    final biz = bizRaw is Map
        ? BusinessProfile.fromJson(Map<String, dynamic>.from(bizRaw))
        : const BusinessProfile();
    final txWs = (j['txWorkspaces'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        ) ??
        const <String, String>{};
    final txCats = (j['txCategories'] as Map?)?.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        ) ??
        const <String, String>{};

    return GenerationalPrefsState(
      workspaceMode: mode,
      expressTransit: express,
      routingRules: rulesRaw.isNotEmpty ? rulesRaw : SmartRoutingRule.defaults(),
      businessProfile: biz,
      txWorkspaces: txWs,
      txCategories: txCats,
    );
  }
}

class GenerationalPrefsNotifier extends StateNotifier<GenerationalPrefsState> {
  static const prefsKey = 'tapatan_generational_v1';

  bool _mutated = false;

  GenerationalPrefsNotifier()
      : super(
          GenerationalPrefsState(routingRules: SmartRoutingRule.defaults()),
        ) {
    reload();
  }

  Future<void> reload({bool force = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      if (_mutated && !force) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> && mounted) {
        state = GenerationalPrefsState.fromJson(decoded);
      }
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  Future<void> setWorkspaceMode(WorkspaceMode mode) async {
    _mutated = true;
    state = state.copyWith(workspaceMode: mode);
    await _persist();
  }

  Future<void> toggleExpressTransit(bool enabled) async {
    _mutated = true;
    state = state.copyWith(
      expressTransit: state.expressTransit.copyWith(enabled: enabled),
    );
    await _persist();
  }

  Future<void> setExpressCap(double cap) async {
    _mutated = true;
    final cleanCap = cap.clamp(50.0, 500.0);
    state = state.copyWith(
      expressTransit: state.expressTransit.copyWith(capAmount: cleanCap),
    );
    await _persist();
  }

  Future<bool> recordExpressTapSpend(double amount) async {
    if (!state.expressTransit.canAutoTap(amount)) return false;
    _mutated = true;
    state = state.copyWith(
      expressTransit: state.expressTransit.copyWith(
        spentToday: state.expressTransit.spentToday + amount,
      ),
    );
    await _persist();
    return true;
  }

  Future<void> resetExpressDailySpend() async {
    _mutated = true;
    state = state.copyWith(
      expressTransit: state.expressTransit.copyWith(spentToday: 0.0),
    );
    await _persist();
  }

  Future<void> setRoutingRule(
    String category,
    String preferredCardId, {
    bool? fallbackEnabled,
  }) async {
    _mutated = true;
    final current = List<SmartRoutingRule>.from(state.effectiveRoutingRules);
    final idx = current.indexWhere(
      (r) => r.category.toLowerCase() == category.toLowerCase(),
    );
    if (idx >= 0) {
      current[idx] = current[idx].copyWith(
        preferredCardId: preferredCardId,
        fallbackEnabled: fallbackEnabled,
      );
    } else {
      current.add(
        SmartRoutingRule(
          category: category,
          preferredCardId: preferredCardId,
          fallbackEnabled: fallbackEnabled ?? true,
        ),
      );
    }
    state = state.copyWith(routingRules: current);
    await _persist();
  }

  Future<void> updateBusinessProfile({
    String? businessName,
    String? tin,
    double? adaptiveRiskThreshold,
  }) async {
    _mutated = true;
    state = state.copyWith(
      businessProfile: state.businessProfile.copyWith(
        businessName: businessName,
        tin: tin,
        adaptiveRiskThreshold: adaptiveRiskThreshold,
      ),
    );
    await _persist();
  }

  Future<void> tagTransactionWorkspace(String txId, String workspace) async {
    _mutated = true;
    final cleanWs = workspace == 'business' ? 'business' : 'personal';
    final nextMap = Map<String, String>.from(state.txWorkspaces)
      ..[txId] = cleanWs;
    state = state.copyWith(txWorkspaces: nextMap);
    await _persist();
  }

  Future<void> tagTransactionCategory(String txId, String category) async {
    _mutated = true;
    final nextMap = Map<String, String>.from(state.txCategories)
      ..[txId] = category;
    state = state.copyWith(txCategories: nextMap);
    await _persist();
  }
}

final generationalPrefsProvider =
    StateNotifierProvider<GenerationalPrefsNotifier, GenerationalPrefsState>(
  (ref) => GenerationalPrefsNotifier(),
);
