import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Minimal native phone access: single-response USSD request
/// (TelephonyManager, API 26+) and SIM card listing. Internal — apps use
/// [UssdDialer] instead of calling this facade directly.
class UssdNative {
  UssdNative._();

  static const MethodChannel _channel = MethodChannel('djib_dial');

  /// USSD automation only exists on Android; surface a clear error instead
  /// of the raw [MissingPluginException] a channel call would produce.
  static void _ensureAndroid() {
    if (kIsWeb || !Platform.isAndroid) {
      throw UnsupportedError(
        'djib_dial only supports Android: no other platform exposes a '
        'programmatic USSD API.',
      );
    }
  }

  /// Sends [ussdCode] and returns the operator's terminal response.
  ///
  /// Throws a [PlatformException] `USSD_FAILED` if the network answers with
  /// an interactive menu (no text is available in that case),
  /// `UNSUPPORTED_API` below Android 8, `PERMISSION_DENIED` without the
  /// phone permission.
  static Future<String?> sendUssdRequest({
    required String ussdCode,
    required int subscriptionId,
  }) {
    _ensureAndroid();
    return _channel.invokeMethod<String>('sendUssdRequest', {
      'ussdCode': ussdCode,
      'subscriptionId': subscriptionId,
    });
  }

  /// Dials [ussdCode] through the phone app: the *system* USSD dialog opens
  /// and the user continues the interactive session by hand. No response is
  /// captured by the app.
  static Future<void> dialUssd(String ussdCode) {
    _ensureAndroid();
    return _channel.invokeMethod<void>('dialUssd', {'ussdCode': ussdCode});
  }

  /// Active SIM cards: `subscriptionId`, `slotIndex`, `displayName`,
  /// `carrierName`.
  static Future<List<Map<String, dynamic>>> getSimCards() async {
    _ensureAndroid();
    final cards =
        await _channel.invokeListMethod<dynamic>('getSimCards') ?? const [];
    return cards
        .map((c) => Map<String, dynamic>.from(c as Map))
        .toList(growable: false);
  }
}
