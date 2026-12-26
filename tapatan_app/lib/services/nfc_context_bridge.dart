import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Notifies Android's [TapatanNfcContext] whenever the Dart layer enters or
/// exits an in-app NFC scanning session so [CardTapPopupActivity] never
/// coexists with in-app card scans.
class NfcContextBridge {
  static const MethodChannel _channel =
      MethodChannel('com.sare.secure_nfc_pay/nfc_context');

  static int _gen = 0;

  /// Marks an in-app NFC scan as active and returns a monotonic generation id.
  static Future<int> beginScan() async {
    final gen = ++_gen;
    try {
      await _channel.invokeMethod<dynamic>('setInAppScanActive', true);
    } on MissingPluginException {
      // Ignored in tests, iOS, or unsupported hosts.
    } catch (_) {}
    return gen;
  }

  /// Marks the active in-app NFC scan ended if [gen] still matches the latest
  /// [beginScan] invocation.
  static Future<void> endScan([int? gen]) async {
    if (gen != null && gen != _gen) return;
    try {
      await _channel.invokeMethod<dynamic>('setInAppScanActive', false);
    } on MissingPluginException {
      // Ignored in tests, iOS, or unsupported hosts.
    } catch (_) {}
  }

  @visibleForTesting
  static void resetForTest() {
    _gen = 0;
  }
}
