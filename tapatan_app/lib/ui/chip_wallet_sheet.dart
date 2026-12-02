import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/card_wallet_protocol.dart';
import '../utils/lucide_icons.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Displays decoded `TCW2` wallet state and JCOP4 hardware v2.0 telemetry.
Future<void> showChipWalletInspectorSheet(
  BuildContext context,
  Map<String, dynamic> inspectResult,
) {
  final record = inspectResult['record'] as CardWalletRecord?;
  final hw = inspectResult['hardwareTelemetry'] as Map<String, dynamic>?;
  final uid = (inspectResult['uid'] as String?) ?? '';
  final cardId = (inspectResult['cardId'] as String?) ?? record?.cardId ?? '';
  final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final bottomInset = MediaQuery.of(ctx).padding.bottom;
      return Container(
        decoration: const BoxDecoration(
          color: T.bg,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: T.op(T.inkSubtle, .35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: T.tealPale,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      LucideIcons.cpu,
                      color: T.teal,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'JCOP4 Chip Wallet Inspector',
                          style: T.text(17, w: T.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cardId.isNotEmpty ? cardId : 'ISO 14443-4 Smart Card',
                          style: T.mono(12, color: T.inkSubtle),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 18,
                      color: T.inkSub,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (record == null || record.isLegacy) ...[
                Glass(
                  radius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InspectorRow(
                        label: 'Format',
                        value: 'Legacy JSON Identity (v1)',
                        valueColor: T.skyText,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Card UID',
                        value: uid.isNotEmpty ? uid : 'Unknown',
                        mono: true,
                      ),
                      if (record != null && record.legacyOwner.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _InspectorRow(
                          label: 'Owner',
                          value: record.legacyOwner,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        'Tap "Verify & Sync Card" or arm the card to upgrade its EEPROM payload to TCW2 Wallet v2.',
                        style: T.text(12, color: T.inkSub),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Glass(
                  radius: 22,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InspectorRow(
                        label: 'Wallet Status',
                        value: record.status.label,
                        valueColor: record.isRevoked
                            ? const Color(0xFFDC2626)
                            : record.isActiveNow(nowEpoch)
                            ? T.teal
                            : T.skyText,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Active Account',
                        value:
                            '${record.displayHandle} · Slot #${record.accountSlot}',
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Chip Balance',
                        value: '₱${record.balance.toStringAsFixed(2)}',
                        valueColor: T.tealPressed,
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Tap Spend Limit',
                        value: '₱${record.spendLimit.toStringAsFixed(2)}',
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Active Window',
                        value: _formatWindow(record, nowEpoch),
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Wallet Seq & Auto-Lock',
                        value:
                            '#${record.walletSeq} · ${record.singleTapAutoLock ? 'Single-Tap' : '5m Window'}',
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'POS Auth Tag',
                        value: record.posTagValid ? 'VERIFIED' : 'INVALID',
                        valueColor: record.posTagValid
                            ? T.teal
                            : const Color(0xFFDC2626),
                        mono: true,
                      ),
                      const SizedBox(height: 10),
                      _InspectorRow(
                        label: 'Card UID',
                        value: uid.isNotEmpty ? uid : 'Unknown',
                        mono: true,
                        onCopy: uid.isNotEmpty
                            ? () {
                                Clipboard.setData(ClipboardData(text: uid));
                                showToast(ctx, 'Hardware UID copied');
                              }
                            : null,
                      ),
                    ],
                  ),
                ),
                if (record.voucher != null) ...[
                  const SizedBox(height: 12),
                  Glass(
                    radius: 22,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.zap,
                              size: 15,
                              color: T.teal,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Embedded Offline Transfer Voucher',
                              style: T.text(13, w: T.w700),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _InspectorRow(
                          label: 'Voucher Token',
                          value: record.voucher!.tptxId,
                          mono: true,
                          valueColor: T.tealPressed,
                          onCopy: () {
                            Clipboard.setData(
                              ClipboardData(text: record.voucher!.tptxId),
                            );
                            showToast(ctx, 'TPTX token copied');
                          },
                        ),
                        const SizedBox(height: 8),
                        _InspectorRow(
                          label: 'Voucher Amount',
                          value:
                              '₱${record.voucher!.amount.toStringAsFixed(2)}',
                          mono: true,
                        ),
                        const SizedBox(height: 8),
                        _InspectorRow(
                          label: 'Sender & Verify Tag',
                          value:
                              '@${record.voucher!.senderHandle} · ${record.appTxTagValid ? 'APP VERIFIED' : 'INVALID'}',
                          mono: true,
                          valueColor: record.appTxTagValid
                              ? T.teal
                              : const Color(0xFFDC2626),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              Glass(
                radius: 22,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.shieldCheck,
                          size: 15,
                          color: T.skyText,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'JCOP4 Applet Telemetry',
                          style: T.text(13, w: T.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (hw != null && hw['supported'] == true) ...[
                      _InspectorRow(
                        label: 'Applet Version',
                        value: 'v${hw['version'] ?? '2.0'}',
                        mono: true,
                      ),
                      const SizedBox(height: 8),
                      _InspectorRow(
                        label: 'NVM Writes / Mutual Auths',
                        value:
                            '${hw['writeCounter'] ?? 0} writes · ${hw['authCounter'] ?? 0} auths',
                        mono: true,
                      ),
                      const SizedBox(height: 8),
                      _InspectorRow(
                        label: 'Chip PIN Tries Left',
                        value: '${hw['pinTries'] ?? 5} / 5',
                        mono: true,
                      ),
                    ] else
                      Text(
                        'Card responded cleanly (telemetry P1=0x03 unavailable on legacy v1 applet).',
                        style: T.text(12, color: T.inkSub),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Btn(
                variant: BtnVariant.primary,
                width: double.infinity,
                onTap: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _formatWindow(CardWalletRecord record, int nowEpoch) {
  if (!record.status.isActiveForPos) return 'Disarmed (Idle)';
  final diff = record.activeUntilEpoch - nowEpoch;
  if (diff <= 0) return 'Expired (${-diff}s ago)';
  final mins = diff ~/ 60;
  final secs = diff % 60;
  return 'Live · ${mins}m ${secs.toString().padLeft(2, '0')}s left';
}

class _InspectorRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final bool mono;
  final VoidCallback? onCopy;

  const _InspectorRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.mono = false,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final textWidget = Text(
      value,
      textAlign: TextAlign.right,
      style: mono
          ? T.mono(12, color: valueColor, w: T.w600)
          : T.text(12, color: valueColor, w: T.w600),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(label, style: T.text(12, color: T.inkSub)),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: onCopy == null
              ? textWidget
              : GestureDetector(
                  onTap: onCopy,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(child: textWidget),
                      const SizedBox(width: 6),
                      const Icon(LucideIcons.copy, size: 13, color: T.teal),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
