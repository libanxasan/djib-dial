import 'package:flutter/foundation.dart';

import '../ussd_dialer.dart';
import 'ussd_guide.dart';

/// Assisted-manual fallback: when a single-shot USSD request fails without
/// a usable operator response (interactive menu, network), dial the entry
/// [code] through the phone app — the *system* USSD dialog opens and the
/// user types the options by hand — with, if the overlay permission is
/// granted, a floating guide listing the digits to enter.
///
/// Never call this from the background or an automatic refresh: only after
/// an explicit user action.
Future<void> launchManualUssd({
  required UssdDialer dialer,
  required String code,
  required String title,
  required List<String> steps,
}) async {
  if (await UssdGuide.isPermitted()) {
    await UssdGuide.show(title: title, steps: steps);
  }
  try {
    await dialer.dialUssd(code);
  } catch (e) {
    // Dialing can be refused (phone permission revoked…); close the guide
    // so it does not linger orphaned.
    debugPrint('Manual dialing failed: $e');
    await UssdGuide.close();
  }
}

/// Turns a menu path into human-readable guide lines (digit + label) for
/// [launchManualUssd].
///
/// Without [labelFor] each line is the bare option ("2", then "1"). With
/// [labelFor] each line is `option : label`, the label coming from the app
/// (which owns all user-facing strings — category names, "next page" for
/// pagination markers, "confirm"…). [confirm], when set, is appended as the
/// last line and passed to [labelFor] with index `steps.length`.
List<String> guideStepsFromPath({
  required List<String> steps,
  String? confirm,
  String Function(int index, String option)? labelFor,
}) {
  final options = [...steps, if (confirm != null) confirm];
  return [
    for (var i = 0; i < options.length; i++)
      labelFor == null ? options[i] : '${options[i]} : ${labelFor(i, options[i])}',
  ];
}
