/// Normalizes internal APDU status words, exception strings, and developer errors
/// into calm, plain-English commercial copy.
String humanizeError(
  String raw, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  var text = raw.trim();
  if (text.isEmpty) return fallback;

  // Unwrap PlatformException(...) if present
  final platformMatch = RegExp(
    r'PlatformException\s*\([^,]*,\s*([^,)]+)',
    caseSensitive: false,
  ).firstMatch(text);
  if (platformMatch != null && (platformMatch.group(1) ?? '').trim().isNotEmpty) {
    text = platformMatch.group(1)!.trim();
  }

  // Strip technical wrappers and status suffixes
  text = text
      .replaceAll(
        RegExp(
          r'^(?:NFC\s+transfer\s+error|NFC\s+error|Capture\s+failed|PlatformException|Exception|Error)\s*:\s*',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\s*Re-scanning\s+in\s+\d+s\.*\s*$', caseSensitive: false), '')
      .replaceAll(RegExp(r'\bSW\s*=?\s*0x[0-9a-fA-F]+\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\b0x[0-9a-fA-F]{2,8}\b'), '')
      .replaceAll(RegExp(r'\b(?:APDU|AID|TCW2|EEPROM)\b[^.,;]*', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s*[·•|]+\s*SECURITY_STATUS_NOT_SATISFIED\b', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s*[·•|]+\s*$'), '')
      .replaceAll(RegExp(r'^\s*[·•|\-:]+\s*'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final lower = text.toLowerCase();
  final rawLower = raw.toLowerCase();

  if (rawLower.contains('unavailable') ||
      rawLower.contains('disabled') ||
      rawLower.contains('not supported') ||
      rawLower.contains('nfc is off')) {
    return 'NFC is turned off. Enable NFC in phone settings to continue.';
  }
  if (rawLower.contains('tag was lost') ||
      rawLower.contains('taglost') ||
      rawLower.contains('ioexception') ||
      rawLower.contains('transceive') ||
      rawLower.contains('timeout') ||
      rawLower.contains('timed out') ||
      rawLower.contains('moved too soon')) {
    return 'Card moved too soon. Hold it steady against the back of your phone.';
  }
  if (rawLower.contains('6982') ||
      rawLower.contains('security_status') ||
      rawLower.contains('unauthorized') ||
      rawLower.contains('mismatch') ||
      rawLower.contains('wrong card') ||
      rawLower.contains('different card')) {
    return 'This card does not match your account. Try your linked tap@tan card.';
  }
  if (rawLower.contains('6983') ||
      rawLower.contains('pin locked') ||
      rawLower.contains('temporarily locked') ||
      rawLower.contains('tries left: 0') ||
      rawLower.contains('locked')) {
    return 'Card is temporarily locked. Please verify your identity to unlock.';
  }
  if (rawLower.contains('63c') ||
      rawLower.contains('incorrect pin') ||
      rawLower.contains('wrong pin') ||
      rawLower.contains('invalid pin')) {
    return 'Incorrect PIN. Please try again.';
  }
  if (rawLower.contains('insufficient') ||
      rawLower.contains('exceeds balance') ||
      rawLower.contains('not enough balance')) {
    return 'Insufficient wallet balance for this transfer.';
  }
  if (rawLower.contains('no pending') ||
      rawLower.contains('no voucher') ||
      rawLower.contains('empty voucher') ||
      rawLower.contains('no offline transfer')) {
    return 'No pending transfer found on this card.';
  }
  if (rawLower.contains('already exists')) {
    return 'An account with this email already exists. Try signing in.';
  }
  if (rawLower.contains('camera')) {
    return 'Camera is unavailable. Check camera permissions and try again.';
  }
  if (rawLower.contains('jcop4') &&
      (rawLower.contains('failed') || rawLower.contains('could not'))) {
    return 'Could not read your card. Hold it flat against the back of your phone.';
  }

  final looksTechnical = text.isEmpty ||
      text.length > 95 ||
      text.contains('Instance of') ||
      text.contains('StackTrace') ||
      RegExp(r'[\[\]{}<>]').hasMatch(text);
  if (looksTechnical) return fallback;

  return text[0].toUpperCase() + text.substring(1);
}
