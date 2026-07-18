import 'native/ussd_native.dart';

/// An active SIM card, as reported by the platform's SubscriptionManager.
class SimInfo {
  const SimInfo({
    required this.subscriptionId,
    required this.slotIndex,
    required this.displayName,
    required this.carrierName,
  });

  final int subscriptionId;
  final int slotIndex;
  final String displayName;
  final String carrierName;
}

/// Thrown when a USSD request is started while another is still in flight.
class UssdBusyException implements Exception {
  @override
  String toString() => 'A USSD request is already in progress.';
}

/// Operator-agnostic dial core: send a single-shot USSD request, open the
/// system dialer as fallback, list SIM cards.
///
/// Designed to be subclassed in tests (override [sendSingleRequest] to
/// replay a canned response).
class UssdDialer {
  bool _requestActive = false;

  bool get sessionActive => _requestActive;

  /// Requires the phone-state permission (READ_PHONE_STATE).
  Future<List<SimInfo>> getSimCards() async {
    final cards = await UssdNative.getSimCards();
    return cards
        .map((sim) => SimInfo(
              subscriptionId: (sim['subscriptionId'] as num?)?.toInt() ?? -1,
              slotIndex: (sim['slotIndex'] as num?)?.toInt() ?? 0,
              displayName: sim['displayName']?.toString() ?? 'SIM',
              carrierName: sim['carrierName']?.toString() ?? '',
            ))
        .toList();
  }

  /// Single-response USSD request (TelephonyManager) — usable without an
  /// Activity or accessibility service, including from background isolates.
  ///
  /// USSD requests cannot run concurrently: one request at a time, otherwise
  /// [UssdBusyException]. Note: the API fails (with no text) if the operator
  /// answers with an interactive menu instead of closing the session — the
  /// codes sent must therefore be terminal (e.g. `*166*CODE#`).
  Future<String?> sendSingleRequest(
    String code, {
    required int subscriptionId,
  }) async {
    if (_requestActive) throw UssdBusyException();
    _requestActive = true;
    try {
      return await UssdNative.sendUssdRequest(
        ussdCode: code,
        subscriptionId: subscriptionId,
      );
    } finally {
      _requestActive = false;
    }
  }

  /// Dials [code] through the phone app: the system USSD dialog opens and
  /// the user continues the interactive session by hand. Used as fallback
  /// when the single-shot request fails — no response is captured.
  Future<void> dialUssd(String code) => UssdNative.dialUssd(code);
}
