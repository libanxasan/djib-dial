# djib-dial

A reusable USSD dialing package for Djibouti (and beyond).

`djib_dial` is a Flutter plugin that lets an app drive USSD interactions declaratively —
**supply the USSD code + steps, get the operator's response back** — without re-implementing
native dialing, code composition, response classification, or the assisted-manual fallback UX.
It packages the operator-agnostic dialing core hardened inside the `ussd_dj` app; each
consuming app supplies its own codes, steps, and prompt patterns.

Android-only (USSD automation is not possible on iOS). The full architecture, extraction map,
and design rationale live in **[PACKAGE_PLAN.md](PACKAGE_PLAN.md)**.

## The core idea

`TelephonyManager.sendUssdRequest` only returns text for a **terminal** (session-closing)
response — interactive menus fail with no text. So `djib_dial` never navigates menus live:
a menu path is data, compiled into a single terminal code and sent in one shot.

```dart
final session = UssdSession(
  dialer: UssdDialer(),
  classifier: PatternClassifier(
    failure: [RegExp('insuffisant|invalide|erreur')],
    success: [RegExp('felicitations|activ|succes')],
  ),
);

final result = await session.run(
  const UssdRequest(entryCode: '*164#', steps: ['2', '3'], confirm: '1'),
  subscriptionId: 0,
);
// result.terminalCode == '*164*2*3*1#'   result.rawResponse == '<operator text>'
// result.outcome      == success|failure|unknown
```

When no usable response comes back (`result.noResponse` — interactive menu, network error,
timeout), fall back to the system dialer with a floating guide:

```dart
if (result.noResponse) {
  await launchManualUssd(
    dialer: session.dialer,
    code: '*164#',
    title: 'Purchase',
    steps: guideStepsFromPath(steps: ['2', '3'], confirm: '1', labelFor: myLabels),
  );
}
```

## Installing

```yaml
dependencies:
  djib_dial:
    git: https://github.com/libanxasan/djib-dial.git
```

## What the package ships (and what it doesn't)

The package is **mechanism, not content**:

- **Dial core** — `UssdDialer`: single-shot USSD request (`sendSingleRequest`), system-dialer
  fallback (`dialUssd`), SIM listing (`getSimCards`), one-request-at-a-time guard
  (`UssdBusyException`).
- **Engine** — `UssdRequest` (entry code + steps + confirm → `terminalCode`, with
  `directCodeOverride` and pagination-marker stripping), `UssdSession`
  (`run` / `runStreamed` → `UssdResult` with `outcome` and `noResponse`).
- **Classification** — `UssdOutcome` vocabulary, `UssdResponseClassifier`, and
  `PatternClassifier` with failure-first priority. **No operator regexes ship** — the app
  provides its own.
- **Overlay** — `UssdGuide`, `launchManualUssd`, `runGuideOverlay`, `guideStepsFromPath`
  (wraps `flutter_overlay_window`). All user-facing strings are app-supplied.
- **Text utils** — `normalizeUssdText` (French defaults, overridable nav-line pattern and
  diacritic fold) and `parseFlexibleNumber` (EU number formats).

Out of scope by design: operator-specific parsing (balances, dates, plan matching), OCR,
storage, notifications, state management, localized UI strings, and iOS support.

## App-integration contract

A consuming app must:

1. **Provide codes & steps** — map its own catalog/config to `UssdRequest`.
2. **Provide a classifier** — `PatternClassifier` with its operator's success/failure regexes,
   or a custom `UssdResponseClassifier`.
3. **Declare Android permissions** — `CALL_PHONE` and `READ_PHONE_STATE` merge in from the
   plugin manifest automatically; the overlay module additionally needs `SYSTEM_ALERT_WINDOW`
   (+ the `flutter_overlay_window` `OverlayService` registration per that plugin's docs).
4. **Request runtime permissions itself** (e.g. `permission_handler`) — the package assumes
   phone permission is already granted.
5. **Wire the overlay entrypoint** — `flutter_overlay_window` resolves `overlayMain` only in
   the app's root library, so add to your `main.dart`:
   ```dart
   @pragma('vm:entry-point')
   void overlayMain() => runGuideOverlay();
   ```
6. **Accept Android-only support** — `minSdk 21`; `sendSingleRequest` requires runtime
   API 26+; on other platforms the package throws a clear `UnsupportedError`.

## Testing your integration

Subclass the dialer and replay a canned response — no platform channel involved:

```dart
class FakeUssdDialer extends UssdDialer {
  @override
  Future<String?> sendSingleRequest(String code,
          {required int subscriptionId}) async =>
      'Félicitations, votre forfait a été activé.';
}
```

Run the package's own tests with `flutter test`.
