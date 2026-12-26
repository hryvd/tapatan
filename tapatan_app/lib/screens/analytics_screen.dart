import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/generational_features.dart';
import '../ui/digital_receipt_sheet.dart';
import '../ui/motion.dart';
import '../ui/shipbits_icons.dart';
import '../ui/shipbits_ui.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/lucide_icons.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  String _timeframe = '7 Days';
  String _workspaceFilter = 'all'; // 'all' | 'personal' | 'business'
  static const _timeframes = ['7 Days', '30 Days', 'Year'];

  String _peso(double amount) {
    final abs = amount.abs().toStringAsFixed(2);
    final parts = abs.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ',',
    );
    return '${amount < 0 ? '-' : ''}₱$intPart.${parts[1]}';
  }

  DateTime _timeOf(TransactionData t, int index) {
    final now = DateTime.now();
    final match = RegExp(r'tx-(\d{10,})').firstMatch(t.id);
    if (match != null) {
      final ms = int.tryParse(match.group(1)!);
      if (ms != null) return DateTime.fromMillisecondsSinceEpoch(ms);
    }
    return now.subtract(Duration(minutes: index * 35));
  }

  DateTime _startDate(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    if (_timeframe == '7 Days') return day.subtract(const Duration(days: 6));
    if (_timeframe == '30 Days') return day.subtract(const Duration(days: 27));
    return DateTime(now.year, now.month - 7, 1);
  }

  int get _bucketCount => _timeframe == '7 Days' ? 7 : (_timeframe == '30 Days' ? 4 : 8);

  int _bucketOf(DateTime ts, DateTime start) {
    final day = DateTime(ts.year, ts.month, ts.day);
    if (_timeframe == '7 Days') return day.difference(start).inDays;
    if (_timeframe == '30 Days') return day.difference(start).inDays ~/ 7;
    return (ts.year - start.year) * 12 + (ts.month - start.month);
  }

  String _bucketLabel(int i, DateTime start) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    if (_timeframe == '7 Days') {
      final d = start.add(Duration(days: i));
      return weekdays[(d.weekday - 1) % 7];
    }
    if (_timeframe == '30 Days') return 'W${i + 1}';
    final m = DateTime(start.year, start.month + i, 1);
    return months[(m.month - 1) % 12];
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final genPrefs = ref.watch(generationalPrefsProvider);
    final now = DateTime.now();
    final start = _startDate(now);
    final n = _bucketCount;

    final filteredTxs = user.transactions.where((tx) {
      if (_workspaceFilter == 'all') return true;
      return genPrefs.effectiveWorkspaceFor(tx) == _workspaceFilter;
    }).toList();

    final incomeBuckets = List<double>.filled(n, 0);
    final spendBuckets = List<double>.filled(n, 0);
    final catMap = <String, double>{};

    var totalSpent = 0.0;
    var totalIncome = 0.0;
    var totalVat = 0.0;

    for (var i = 0; i < filteredTxs.length; i++) {
      final tx = filteredTxs[i];
      final ts = _timeOf(tx, i);
      final idx = _bucketOf(ts, start);
      if (idx < 0 || idx >= n) continue;

      if (tx.amount >= 0) {
        incomeBuckets[idx] += tx.amount;
        totalIncome += tx.amount;
      } else {
        final v = tx.amount.abs();
        spendBuckets[idx] += v;
        totalSpent += v;
        final cat = genPrefs.effectiveCategoryFor(tx);
        catMap[cat] = (catMap[cat] ?? 0) + v;
        final rec = DigitalReceiptBuilder.fromTransaction(
          tx,
          holderName: user.name,
          workspace: genPrefs.effectiveWorkspaceFor(tx),
          category: cat,
          defaultCardName: user.activeCard?.provider ?? 'Tapat Smart Card',
          business: genPrefs.businessProfile,
        );
        totalVat += rec.vatAmount;
      }
    }

    final hasData =
        filteredTxs.isNotEmpty && (totalIncome > 0 || totalSpent > 0);
    final net = totalIncome - totalSpent;

    var maxY = 0.0;
    for (var i = 0; i < n; i++) {
      maxY = math.max(maxY, math.max(incomeBuckets[i], spendBuckets[i]));
    }
    maxY = maxY <= 0 ? 100.0 : maxY * 1.2;

    final bentoStyles = [
      (bg: T.tealPale, fg: T.tealPressed, bar: T.teal),
      (bg: T.skyPale, fg: T.skyText, bar: T.skyDeep),
      (bg: T.cyanPale, fg: T.cyanText, bar: T.cyan500),
      (bg: T.inputFill, fg: T.inkMid, bar: T.skyLight),
    ];

    final sortedCats = catMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return SafeArea(
      bottom: false,
      child: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 10, 20, T.navBottomPad),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Insights', style: T.text(24, w: T.w800)),
                    Text(
                      'Cashflow & Sar-E allocation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.text(12, color: T.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Glass(
                kind: GlassKind.pill,
                width: 40,
                height: 40,
                child: const ShipbitsMonoIcon(
                  name: MonoIconName.layers,
                  size: 19,
                  active: true,
                  primaryColor: T.teal,
                  accentColor: T.tealMint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Workspace Mode Ledger Filter (All / Personal / Business)
          Row(
            children: [
              for (final entry in [
                ('all', 'All Activity'),
                ('personal', 'Personal'),
                ('business', 'Business'),
              ])
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                        right: entry.$1 == 'business' ? 0 : 8),
                    child: PressScale(
                      onTap: () => setState(() => _workspaceFilter = entry.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _workspaceFilter == entry.$1
                              ? T.tealPale
                              : T.card,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: T.pillShadow,
                        ),
                        child: Text(
                          entry.$2,
                          style: T.text(
                            11.5,
                            w: T.w700,
                            color: _workspaceFilter == entry.$1
                                ? T.tealPressed
                                : T.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Shipbits GooTabs Timeframe Switcher
          ShipbitsGooTabs(
            labels: _timeframes,
            selectedIndex: math.max(0, _timeframes.indexOf(_timeframe)),
            icons: const [
              MonoIconName.clock,
              MonoIconName.layers,
              MonoIconName.compass,
            ],
            onChanged: (i) => setState(() => _timeframe = _timeframes[i]),
          ),
          const SizedBox(height: 16),

          // Net Summary Hero Card (100% real account data)
          Glass(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Net Cashflow ($_timeframe)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.text(12, w: T.w600, color: T.inkMuted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: net >= 0 ? T.tealPale : T.skyPale,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${net >= 0 ? '+' : ''}${_peso(net)}',
                        style: T.text(
                          11,
                          w: T.w700,
                          color: net >= 0 ? T.tealPressed : T.skyText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: ShipbitsRollingNumber(
                    text: _peso(totalIncome),
                    style: T.text(28, w: T.w800).copyWith(letterSpacing: -0.8),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: T.op(T.tealPale, .65),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(LucideIcons.arrowDownLeft,
                                    size: 14, color: T.tealPressed),
                                const SizedBox(width: 4),
                                Text('Income',
                                    style: T.text(11,
                                        w: T.w600, color: T.tealPressed)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: ShipbitsRollingNumber(
                                text: _peso(totalIncome),
                                style: T.text(17, w: T.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: T.op(T.skyPale, .7),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(LucideIcons.arrowUpRight,
                                    size: 14, color: T.skyText),
                                const SizedBox(width: 4),
                                Text('Spent',
                                    style: T.text(11,
                                        w: T.w600, color: T.skyText)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: ShipbitsRollingNumber(
                                text: _peso(totalSpent),
                                style: T.text(17, w: T.w800),
                              ),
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
          const SizedBox(height: 14),

          if (!hasData)
            StaggerReveal(
              index: 1,
              placeholderHeight: 185,
              placeholderRadius: 26,
              child: Glass(
                padding:
                    const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: T.skyPale,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: ShipbitsMonoIcon(
                          name: MonoIconName.layers,
                          size: 22,
                          active: true,
                          primaryColor: T.skyDeep,
                          accentColor: T.skyLight,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('No activity yet', style: T.text(15.5, w: T.w800)),
                    const SizedBox(height: 4),
                    Text(
                      'Real transactions from Cash In, NFC payments, and Sar-E purchases will populate this chart automatically.',
                      textAlign: TextAlign.center,
                      style: T.text(12, color: T.inkSubtle, height: 1.4),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            // Income vs. Spend Paired Bar Chart
            StaggerReveal(
              index: 1,
              placeholderHeight: 235,
              placeholderRadius: 26,
              child: Glass(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Income vs. spend',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.text(14, w: T.w800),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _legendDot(T.tealBright, 'Income'),
                            const SizedBox(width: 10),
                            _legendDot(T.skyDeep, 'Spend'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 180,
                      child: BarChart(
                        BarChartData(
                          maxY: maxY,
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: maxY / 3,
                            getDrawingHorizontalLine: (_) =>
                                FlLine(color: T.divider, strokeWidth: 1),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            leftTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 24,
                                getTitlesWidget: (v, _) {
                                  final i = v.toInt();
                                  if (i < 0 || i >= n) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      _bucketLabel(i, start),
                                      style: T.text(11, color: T.inkSubtle),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < n; i++)
                              BarChartGroupData(
                                x: i,
                                barsSpace: 3,
                                barRods: [
                                  BarChartRodData(
                                    toY: incomeBuckets[i],
                                    color: T.tealBright,
                                    width: 10,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  BarChartRodData(
                                    toY: spendBuckets[i],
                                    color: T.skyDeep,
                                    width: 10,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (sortedCats.isNotEmpty) ...[
              const SizedBox(height: 14),
              StaggerReveal(
                index: 2,
                placeholderHeight: 180,
                placeholderRadius: 26,
                child: Glass(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Category allocation', style: T.text(14, w: T.w800)),
                      Text('Where your wallet balance goes',
                          style: T.text(11.5, color: T.inkMuted)),
                      const SizedBox(height: 12),
                      ShipbitsStorageMeter(
                        caption: 'Total allocated spend',
                        capacity: totalSpent,
                        formatValue: _peso,
                        segments: [
                          for (var i = 0; i < sortedCats.length; i++)
                            MeterSegment(
                              label: sortedCats[i].key,
                              value: sortedCats[i].value,
                              color: bentoStyles[i % bentoStyles.length].bar,
                              detail:
                                  '${totalSpent > 0 ? (sortedCats[i].value / totalSpent * 100).round() : 0}% of $_timeframe spending',
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          for (var i = 0; i < sortedCats.length; i++)
                            Builder(builder: (context) {
                              final st = bentoStyles[i % bentoStyles.length];
                              final e = sortedCats[i];
                              final pct = totalSpent > 0
                                  ? (e.value / totalSpent * 100).round()
                                  : 0;
                              final wide = i.isEven;
                              final avail =
                                  MediaQuery.of(context).size.width - 72 - 10;
                              final boxW = sortedCats.length == 1
                                  ? avail + 10
                                  : (wide ? avail * 0.56 : avail * 0.44);
                              return Container(
                                width: math.max(110.0, boxW),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: T.op(st.bg, .85),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.key, style: T.text(12, w: T.w700)),
                                    Text(_peso(e.value),
                                        style: T.text(10.5, color: T.inkMuted)),
                                    const SizedBox(height: 10),
                                    Text(
                                      '$pct%',
                                      style: T.text(24, w: T.w800, color: st.fg)
                                          .copyWith(height: 1.0),
                                    ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                      const SizedBox(height: 14),
                      for (var i = 0; i < sortedCats.length; i++) ...[
                        Builder(builder: (_) {
                          final st = bentoStyles[i % bentoStyles.length];
                          final e = sortedCats[i];
                          final pct = totalSpent > 0
                              ? (e.value / totalSpent * 100).round()
                              : 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        e.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: T.text(11.5,
                                            w: T.w600, color: T.inkSub),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text('$pct%',
                                        style: T.text(11.5,
                                            w: T.w700, color: T.ink)),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: (pct / 100.0).clamp(0.0, 1.0),
                                    backgroundColor: T.trackBg,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(st.bar),
                                    minHeight: 6,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
            ],

            // BIR Digital e-OR & CSV Tax Export Summary
            const SizedBox(height: 14),
            StaggerReveal(
              index: 3,
              placeholderHeight: 140,
              placeholderRadius: 26,
              child: Glass(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('BIR Digital e-OR Ledger',
                                  style: T.text(14, w: T.w800)),
                              Text(
                                genPrefs.businessProfile.businessName.isNotEmpty
                                    ? '${genPrefs.businessProfile.businessName} · ${filteredTxs.length} records'
                                    : '${filteredTxs.length} e-OR records · Est. 12% VAT ${_peso(totalVat)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.text(11.5, color: T.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Btn.text(
                          'Export BIR CSV',
                          variant: BtnVariant.glass,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          onTap: () async {
                            final csv = DigitalReceiptBuilder.exportBirCsv(
                              filteredTxs,
                              workspaceOf: genPrefs.effectiveWorkspaceFor,
                              categoryOf: genPrefs.effectiveCategoryFor,
                              defaultCardName: user.activeCard?.provider ??
                                  'Tapat Smart Card',
                              holderName: user.name,
                              business: genPrefs.businessProfile,
                            );
                            await Clipboard.setData(ClipboardData(text: csv));
                            if (!context.mounted) return;
                            showToast(
                              context,
                              'BIR CSV copied (${filteredTxs.length} records)',
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final tx in filteredTxs.take(4))
                      InkWell(
                        onTap: () =>
                            showDigitalReceiptSheet(context, ref, tx, user),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tx.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: T.text(12.5, w: T.w700),
                                    ),
                                    Text(
                                      '${genPrefs.effectiveWorkspaceFor(tx).toUpperCase()} · ${genPrefs.effectiveCategoryFor(tx)}',
                                      style: T.mono(9.5, color: T.inkSubtle),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                _peso(tx.amount),
                                style: T.mono(
                                  12,
                                  w: T.w700,
                                  color: tx.amount >= 0 ? T.teal : T.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _legendDot(Color c, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(label, style: T.text(11, w: T.w600, color: T.inkMuted)),
        ],
      );
}
