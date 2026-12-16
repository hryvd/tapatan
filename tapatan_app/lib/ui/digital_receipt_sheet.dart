import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_provider.dart';
import '../services/generational_features.dart';
import '../ui/tokens.dart';
import '../ui/widgets.dart';
import '../utils/lucide_icons.dart';

String _pesoReceipt(double amount) {
  final abs = amount.abs().toStringAsFixed(2);
  final parts = abs.split('.');
  final intPart = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (m) => ',',
  );
  return '₱$intPart.${parts[1]}';
}

/// Opens a frosted BIR-ready Digital e-OR modal sheet for any transaction,
/// letting the user inspect 12% VAT breakdown, switch Personal/Business tax
/// tagging, and copy the structured Official Receipt.
Future<void> showDigitalReceiptSheet(
  BuildContext context,
  WidgetRef ref,
  TransactionData tx,
  UserState user,
) {
  return showAppSheet<void>(
    context,
    title: 'Digital e-OR',
    child: Consumer(
      builder: (ctx, sheetRef, _) {
        final prefs = sheetRef.watch(generationalPrefsProvider);
        final workspace = prefs.effectiveWorkspaceFor(tx);
        final category = prefs.effectiveCategoryFor(tx);
        final receipt = DigitalReceiptBuilder.fromTransaction(
          tx,
          holderName: user.name,
          workspace: workspace,
          category: category,
          defaultCardName: user.activeCard?.provider ?? 'Tapat Smart Card',
          business: prefs.businessProfile,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'DIGITAL OFFICIAL RECEIPT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.mono(9.5, w: T.w700, color: T.skyDeep, ls: 1.0),
                  ),
                ),
                const SizedBox(width: 8),
                Badge2(
                  workspace == 'business' ? 'BUSINESS' : 'PERSONAL',
                  color: workspace == 'business' ? T.indigo500 : T.teal,
                  textColor: workspace == 'business' ? T.blueText : T.tealDark,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Glass(
              kind: GlassKind.tint,
              radius: 22,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    receipt.receiptNo,
                    style: T.mono(11, w: T.w700, color: T.inkMuted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${receipt.isIncome ? '+' : ''}${_pesoReceipt(receipt.grossAmount)}',
                    style: T.text(
                      28,
                      w: T.w800,
                      color: receipt.isIncome ? T.teal : T.ink,
                    ).copyWith(letterSpacing: -0.7),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    receipt.merchant,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.text(13.5, w: T.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${receipt.dateLabel} · ${receipt.cardUsed}',
                    textAlign: TextAlign.center,
                    style: T.text(11.5, color: T.inkSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Glass(
              radius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _ReceiptRow(label: 'Category', value: receipt.category),
                  const SizedBox(height: 8),
                  _ReceiptRow(label: 'Payer', value: receipt.payerName),
                  if (receipt.businessName.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _ReceiptRow(label: 'Business', value: receipt.businessName),
                  ],
                  if (receipt.tin.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _ReceiptRow(label: 'BIR TIN', value: receipt.tin, mono: true),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(height: 1, thickness: 1, color: T.divider),
                  ),
                  if (receipt.isVatable) ...[
                    _ReceiptRow(
                      label: 'VATable Sales',
                      value: _pesoReceipt(receipt.vatableSales),
                      mono: true,
                    ),
                    const SizedBox(height: 6),
                    _ReceiptRow(
                      label: '12% VAT',
                      value: _pesoReceipt(receipt.vatAmount),
                      mono: true,
                    ),
                    const SizedBox(height: 6),
                  ] else ...[
                    const _ReceiptRow(
                      label: 'Tax Status',
                      value: 'Non-VAT / Wallet Transfer',
                    ),
                    const SizedBox(height: 6),
                  ],
                  _ReceiptRow(
                    label: 'Gross Total',
                    value: _pesoReceipt(receipt.grossAmount),
                    bold: true,
                    mono: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: T.trackBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (final entry in [
                    ('personal', 'Tag: Personal'),
                    ('business', 'Tag: Business'),
                  ])
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          sheetRef
                              .read(generationalPrefsProvider.notifier)
                              .tagTransactionWorkspace(tx.id, entry.$1);
                        },
                        child: Container(
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: workspace == entry.$1
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow:
                                workspace == entry.$1 ? T.pillShadow : null,
                          ),
                          child: Text(
                            entry.$2,
                            style: T.text(
                              12,
                              w: T.w700,
                              color: workspace == entry.$1
                                  ? T.tealPressed
                                  : T.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Btn(
              width: double.infinity,
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: receipt.formattedText()),
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                showToast(context, 'Official Receipt ${receipt.receiptNo} copied');
              },
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.copy, size: 16),
                  SizedBox(width: 8),
                  Text('Copy Official Receipt'),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final bool mono;

  const _ReceiptRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: T.text(12, w: bold ? T.w700 : T.w500, color: T.inkSubtle),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: mono
                ? T.mono(12, w: bold ? T.w700 : T.w600, color: T.ink)
                : T.text(12, w: bold ? T.w800 : T.w600, color: T.ink),
          ),
        ),
      ],
    );
  }
}
