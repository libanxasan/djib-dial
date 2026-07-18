/// Declarative USSD dialing for Flutter (Android-only).
///
/// Supply the USSD code + steps, get the operator's response back:
///
/// ```dart
/// final result = await session.run(
///   const UssdRequest(entryCode: '*164#', steps: ['2', '3'], confirm: '1'),
///   subscriptionId: 0,
/// );
/// ```
///
/// The package ships mechanism, not content: each app provides its own
/// operator codes, steps, classifier patterns, and user-facing strings.
library;

export 'src/classifier.dart';
export 'src/overlay/manual_fallback.dart';
export 'src/overlay/overlay_entry.dart';
export 'src/overlay/ussd_guide.dart';
export 'src/text_utils.dart';
export 'src/ussd_dialer.dart';
export 'src/ussd_request.dart';
export 'src/ussd_session.dart';
