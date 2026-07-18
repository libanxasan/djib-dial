/// A declarative USSD interaction: entry code + menu selections, compiled
/// into a single terminal code.
///
/// `TelephonyManager.sendUssdRequest` only returns text for a terminal
/// (session-closing) response, so menus are never navigated live. A menu
/// path is data — `*164#` + `['2', '3']` + confirm `'1'` becomes
/// `*164*2*3*1#`, sent in one shot.
class UssdRequest {
  const UssdRequest({
    required this.entryCode,
    this.steps = const [],
    this.confirm,
    this.directCodeOverride,
    this.paginationMarker = '*',
  });

  /// A pre-composed terminal code, used as-is (no steps).
  const UssdRequest.code(String terminalCode)
      : entryCode = terminalCode,
        steps = const [],
        confirm = null,
        directCodeOverride = terminalCode,
        paginationMarker = '*';

  /// Code that opens the operator's menu (e.g. `*164#`).
  final String entryCode;

  /// Menu selections sent after the entry code (e.g. `['2', '3']`).
  final List<String> steps;

  /// Option sent on the final confirmation screen (usually `'1'`).
  final String? confirm;

  /// Full terminal code that wins over the composed one, for when the code
  /// derived from [steps] does not match the operator's real numbering.
  final String? directCodeOverride;

  /// Marker used in [steps] for "next page" entries of interactive menus.
  /// They are stripped from the composed code: pagination has no equivalent
  /// in a single-shot terminal code.
  final String paginationMarker;

  /// Terminal code derived from [entryCode] + [steps] + [confirm]
  /// (e.g. `*164*2*3*1#`). [directCodeOverride] wins when set.
  String get terminalCode {
    final override = directCodeOverride;
    if (override != null && override.isNotEmpty) return override;
    final base = entryCode.endsWith('#')
        ? entryCode.substring(0, entryCode.length - 1)
        : entryCode;
    final options = [
      ...steps.where((o) => o != paginationMarker),
      if (confirm != null) confirm!,
    ];
    if (options.isEmpty) return '$base#';
    return '$base*${options.join('*')}#';
  }
}
