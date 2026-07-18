# djib-dial — Package Creation Plan

> **Status:** implemented — the package described here now lives in this repository (see the
> [README](README.md) for usage). This file remains the blueprint and design record for
> `djib_dial` as a reusable Flutter plugin. The source app `ussd_dj` is **not** modified by
> this plan.

## 1. Purpose & goals

`djib_dial` extracts the **operator-agnostic USSD dialing core** that was built and hardened
inside the `ussd_dj` app (Djibouti Telecom bundle manager) into a standalone, reusable Flutter
plugin.

The goal is that a future app can drive USSD interactions declaratively — **supply the USSD
code + steps, get the operator's response back** — without re-implementing native dialing,
code composition, response classification, or the assisted-manual fallback UX.

```dart
final result = await session.run(
  const UssdRequest(entryCode: '*164#', steps: ['2', '3'], confirm: '1'),
  subscriptionId: 0,
);
// result.terminalCode == '*164*2*3*1#'   result.rawResponse == '<operator text>'
// result.outcome      == success|failure|unknown
```

Each consuming app keeps its **own operator-specific data** (USSD codes, plan catalog, prompt
regexes, balance parsing, storage, localized strings). The package ships **mechanism, not
content**.

### Non-goals

- No operator-specific prompt/balance parsing (no `parseBundleBalance`, `parseCreditBalance`,
  French date extraction, plan matching).
- No OCR / screenshot ingestion, no storage (Hive), no notifications, no state management.
- No localized UI content — the app supplies all user-facing strings and guide text.
- No iOS USSD automation (impossible on iOS; see §6).

## 2. The one constraint that shapes the whole design

`TelephonyManager.sendUssdRequest` returns text **only for a terminal (session-closing)
response**. If the operator replies with an **interactive menu**, the API fails with no text.
`ussd_dj` therefore does **not** navigate menus at runtime. Instead:

- A menu path is stored as data (`menuPath` + `confirmOption`) and **compiled into a single
  terminal code** — `*164#` + `['2','3']` + confirm `'1'` → `*164*2*3*1#` — sent in one shot.
- Where single-shot can't work (interactive menus like `*165#`, refusals, timeouts), it falls
  back to opening the **system dialer** with a **floating guide overlay** listing the digits
  the user should type by hand.

**Therefore, in `djib_dial`, "steps" means menu selections compiled into one terminal code —
not a live send-read-send loop.** Consumers must not expect interactive menu automation. This
is a deliberate design choice (the earlier accessibility-service approach via `ussd_launcher`
was removed).

## 3. Architecture & module layout

Self-contained Flutter **plugin** (Android-only platform), absorbing the native Kotlin that
currently lives in `ussd_dj/packages/ussd_native`.

```
djib_dial/
  pubspec.yaml                 # name: djib_dial; flutter.plugin.platforms: android
  lib/
    djib_dial.dart             # barrel: exports the public API (§4)
    src/
      ussd_dialer.dart         # UssdDialer, SimInfo, UssdBusyException
      ussd_request.dart        # UssdRequest + terminalCode composer
      ussd_session.dart        # UssdSession, UssdResult, UssdProgress, FlowStep(+Status), UssdOutcome
      classifier.dart          # UssdResponseClassifier, PatternClassifier
      text_utils.dart          # normalizeUssdText, parseFlexibleNumber
      native/
        ussd_native.dart       # MethodChannel facade (from packages/ussd_native/lib)
      overlay/
        ussd_guide.dart        # UssdGuide (wraps flutter_overlay_window)
        overlay_entry.dart     # runGuideOverlay() — overlay-isolate UI
        manual_fallback.dart   # launchManualUssd + guideStepsFromPath helper
  android/                     # Kotlin plugin, namespace com.libanxasan.djib_dial
  test/                        # ported generic tests (composer, session, classifier, text-utils)
  example/                     # minimal usage app (optional)
  README.md
```

**Modules (all shipped; grouped for clarity):**

- **Dial core** (always required): `UssdDialer` + native plugin. Send single request, dial
  fallback, SIM listing.
- **Engine**: `UssdRequest` (steps→code), `UssdSession` (run + classify → `UssdResult`),
  classifier framework.
- **Overlay**: `UssdGuide`, `launchManualUssd`, `runGuideOverlay` (depends on
  `flutter_overlay_window`).
- **Text utils**: `normalizeUssdText`, `parseFlexibleNumber`.

## 4. Public API reference

### Dial engine (generic — from `ussd_dj/lib/core/ussd/ussd_service.dart`)

```dart
class SimInfo {
  final int subscriptionId, slotIndex;
  final String displayName, carrierName;
}

class UssdBusyException implements Exception {}   // only one request at a time

class UssdDialer {
  bool get sessionActive;
  Future<List<SimInfo>> getSimCards();                                  // needs READ_PHONE_STATE
  Future<String?> sendSingleRequest(String code, {required int subscriptionId}); // needs CALL_PHONE
  Future<void> dialUssd(String code);                                   // opens system dialer
}
```

`sendSingleRequest` throws `UssdBusyException` if a request is already in flight; returns the
operator's terminal text, `null` if none, or throws `PlatformException` (see §7). Designed to
be **subclassed for tests** (fake dialer) — see §8.

### Request composition (generic — from `PlanSpec.directCode` / `OperatorCatalog.rechargeDirectCode`)

```dart
class UssdRequest {
  const UssdRequest({
    required this.entryCode,          // '*164#'
    this.steps = const [],            // ['2','3'] menu selections
    this.confirm,                     // '1' final confirmation option
    this.directCodeOverride,          // full code wins if set
    this.paginationMarker = '*',      // stripped from steps (no equivalent in a composed code)
  });
  const UssdRequest.code(String terminalCode);   // pre-composed, no steps

  final String entryCode;
  final List<String> steps;
  final String? confirm;
  final String? directCodeOverride;
  final String paginationMarker;

  String get terminalCode;            // '*164*2*3*1#'
}
```

Composition rule (verbatim from the reviewed source):
`base(entryCode without '#') + '*' + [steps without paginationMarker, confirm].join('*') + '#'`.
`directCodeOverride` short-circuits and wins. For a voucher-style recharge, the app builds
`UssdRequest(entryCode: '*166#', steps: [voucher])` (no confirm) → `*166*<voucher>#`.

### Classification (generic vocabulary; app supplies patterns — from `ussd_prompts.dart`)

```dart
enum UssdOutcome { success, failure, unknown }

abstract class UssdResponseClassifier {
  UssdOutcome classify(String response);
}

class PatternClassifier implements UssdResponseClassifier {   // failure-first priority
  PatternClassifier({required List<RegExp> failure, required List<RegExp> success});
}
```

The package supplies the **structure** (the outcome vocabulary and the failure-first priority
ordering, run over `normalizeUssdText`). It ships **no operator regexes** — the app provides
its own success/failure patterns (Djibouti's live in `ussd_dj`'s `ussd_prompts.dart` /
`recharge_prompts.dart` and stay there).

### Result — "return the response"

```dart
class UssdResult {
  final String? rawResponse;   // operator text
  final UssdOutcome outcome;
  final bool noResponse;       // no usable text (interactive menu / timeout / network) → offer fallback
  final String terminalCode;   // what was actually dialed
}
```

`noResponse` mirrors `ussd_dj`'s `PurchaseProgress.noResponse`: it distinguishes "no usable
operator response, a manual fallback would help" from an explicit refusal (where a fallback is
pointless).

### Session runner (generic — unifies `purchase_flow.dart` + `recharge_flow.dart`)

```dart
class UssdSession {
  UssdSession({
    required UssdDialer dialer,
    UssdResponseClassifier? classifier,
    Duration timeout = const Duration(seconds: 90),
  });

  Future<UssdResult> run(UssdRequest request, {required int subscriptionId});
  Stream<UssdProgress> runStreamed(UssdRequest request, {required int subscriptionId});
}
```

`run` = compose `terminalCode` → `sendSingleRequest(...).timeout(timeout)` → classify → return
`UssdResult`. `runStreamed` emits `UssdProgress` (step statuses via `FlowStep`/`FlowStepStatus`)
for UI, matching the current flows' stream shape. `TimeoutException`, thrown platform errors,
and empty responses all yield `outcome: failure, noResponse: true`.

### Manual fallback overlay (module — from `manual_ussd_fallback.dart` + `ussd_guide_overlay.dart`)

```dart
Future<void> launchManualUssd({
  required UssdDialer dialer,
  required String code,
  required String title,
  required List<String> steps,
});

class UssdGuide {   // wraps flutter_overlay_window
  static Future<bool> isPermitted();
  static Future<bool> requestPermission();
  static Future<void> show({required String title, required List<String> steps});
  static Future<void> close();
}

@pragma('vm:entry-point')
void runGuideOverlay();   // the overlay-isolate UI; app wires it into its own overlayMain (§6)

/// Helper to turn a menu path into human-readable guide lines (digit + label).
List<String> guideStepsFromPath({
  required List<String> steps,
  String? confirm,
  String Function(int index, String option)? labelFor,   // app supplies labels/strings
});
```

The overlay shows a floating card of digits over the system USSD dialog. It is a **comfort
feature**: failures never block dialing. All user-facing text (titles, labels) is app-supplied
— the package keeps no localized content.

### Text utilities (generic — from `ussd_parsers.dart`)

```dart
String normalizeUssdText(String raw);    // lowercase, fold Latin diacritics, strip nav lines, collapse ws
double? parseFlexibleNumber(String raw); // "1 250,50" / "1.250,50" → 1250.50 (EU formats)
```

Note: `normalizeUssdText` currently strips **French** nav lines (`00: menu`, `0: retour`,
`suivant`) and folds French/Latin diacritics. In the package these defaults are kept but should
be **overridable** (e.g. an optional nav-line pattern / diacritic map argument) so non-French
operators can reuse it.

### Headline usage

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

if (result.noResponse) {
  await launchManualUssd(
    dialer: session.dialer,
    code: '*164#',
    title: 'Purchase',
    steps: guideStepsFromPath(steps: ['2', '3'], confirm: '1', labelFor: myLabels),
  );
}
```

## 5. Extraction map — package vs. app

### Moves into `djib_dial` (generic machinery)

| Source in `ussd_dj` | Becomes in `djib_dial` |
|---|---|
| `packages/ussd_native/**` (native `TelephonyManager.sendUssdRequest`, `ACTION_CALL` dial, `SubscriptionManager` SIM list; method channel `ussd_native`) | `android/` + `src/native/ussd_native.dart`; namespace renamed `com.libanxasan.ussd_native` → `com.libanxasan.djib_dial`; channel renamed `djib_dial` |
| `lib/core/ussd/ussd_service.dart` — `UssdService`, `SimInfo`, `UssdBusyException` | `UssdDialer` + `SimInfo` + `UssdBusyException` (strings de-localized to English) |
| `lib/core/models/operator_catalog.dart` — **only** `PlanSpec.directCode()` + `OperatorCatalog.rechargeDirectCode()` | `UssdRequest` + `terminalCode` (steps→code compiler only) |
| `lib/core/ussd/purchase_flow.dart` + `recharge_flow.dart` (near-identical twins) | one generic `UssdSession` + `UssdResult` / `UssdProgress` / `FlowStep` / `FlowStepStatus` |
| `lib/core/utils/ussd_prompts.dart` — `PromptKind` + failure-first priority | `UssdOutcome` + `PatternClassifier` (structure only; **regex content stays in app**) |
| `lib/core/utils/ussd_parsers.dart` — `normalizeUssdText`, `parseFlexibleNumber` | `text_utils.dart` (French defaults kept but overridable) |
| `lib/core/overlay/ussd_guide_overlay.dart`, `lib/overlay/overlay_entry.dart`, `lib/core/ussd/manual_ussd_fallback.dart` (`launchManualUssd` + generic guide-step builder) | overlay module: `UssdGuide`, `runGuideOverlay`, `launchManualUssd`, `guideStepsFromPath` |

### Stays in each app (operator/locale-specific)

- `assets/operator_spec.json` and the **rich** catalog metadata: price, currency,
  `PlanCategory {combo,data,tempo}`, data labels. Apps keep their own model and map it to
  `UssdRequest`.
- **Prompt regexes / classifier content**: `classifyPurchasePrompt`, `classifyRechargePrompt`.
- **Djibouti balance parsers**: `parseCreditBalance`, `parseBundleBalance`, `parseFdjAmount`,
  `extractFrenchDate`, `looksLikeBundleDetail`, `plan_matcher.dart`.
- `bundle_balance_fetcher.dart`, `bundle_ocr_ingest.dart`, screenshot OCR / share intent.
- Providers, background worker, notifications, Hive models (`BalanceSnapshot`, adapters), all
  French UI strings, `permission_handler` usage.

## 6. App-integration contract

A consuming app must:

1. **Provide codes & steps.** Map its own catalog/config to `UssdRequest`.
2. **Provide a classifier.** `PatternClassifier` with its operator's success/failure regexes,
   or a custom `UssdResponseClassifier`. The package ships none.
3. **Declare Android permissions** in its manifest:
   - Core: `CALL_PHONE`, `READ_PHONE_STATE`. (The plugin's own manifest declares the USSD ones
     so they merge into the app automatically; they are listed here for clarity.)
   - Overlay module: `SYSTEM_ALERT_WINDOW` (+ the `flutter_overlay_window` `OverlayService`
     registration per that plugin's docs), and `FOREGROUND_SERVICE_SPECIAL_USE` if run as a
     foreground service.
4. **Request runtime permissions itself** (e.g. `permission_handler`). The package assumes
   phone permission is already granted and stays permission-package-free.
5. **Wire the overlay entrypoint.** `flutter_overlay_window` resolves `overlayMain` only in the
   app's **root library**, so each app must add to its own `main.dart`:
   ```dart
   @pragma('vm:entry-point')
   void overlayMain() => runGuideOverlay();
   ```
6. **Accept Android-only support.** `minSdk 21`; `sendSingleRequest` requires runtime API 26+;
   iOS has no programmatic USSD API — the package should surface a clear "unsupported" error on
   iOS rather than a raw `MissingPluginException`.

## 7. Native plugin migration notes

- **Move** `ussd_dj/packages/ussd_native/android/**` into `djib_dial/android/**`.
- **Rename** the Kotlin namespace `com.libanxasan.ussd_native` → `com.libanxasan.djib_dial`
  (package dir, `namespace` in `build.gradle`, `AndroidManifest.xml`).
- **Rename** the method channel `ussd_native` → `djib_dial` in both Kotlin and the Dart facade.
- **Keep** the three native methods and behavior unchanged:
  - `sendUssdRequest(ussdCode, subscriptionId)` → `TelephonyManager.createForSubscriptionId(...)`
    + `sendUssdRequest(...)` with a main-looper `UssdResponseCallback`.
  - `dialUssd(ussdCode)` → `ACTION_CALL` intent on `tel:` with `#` URL-encoded.
  - `getSimCards()` → `SubscriptionManager.activeSubscriptionInfoList`.
- **Preserve error codes** surfaced as `PlatformException`: `USSD_FAILED`, `UNSUPPORTED_API`
  (SDK < 26), `PERMISSION_DENIED`, `INVALID_ARGUMENT`, `DIAL_ERROR`, `USSD_ERROR`, `SIM_ERROR`.
- **Toolchain** (from the current plugin): AGP 8.6, Kotlin 2.1, `compileSdk 35`, `minSdk 21`,
  Java 11. Plugin has no iOS folder by design.
- The plugin registers via `GeneratedPluginRegistrant`, so it also works inside a Workmanager
  **background isolate** (as `ussd_dj` relies on today).

## 8. Testing strategy

- Follow the existing, proven pattern: tests subclass the dialer and replay a canned response.
  `ussd_dj/test/ussd_service_test.dart` and `test/purchase_flow_test.dart` define a
  `FakeUssdService extends UssdService` overriding `sendSingleRequest`; the package mirrors this
  with `FakeUssdDialer extends UssdDialer`.
- **Port these generic tests** into `djib_dial/test/`:
  - `UssdRequest.terminalCode` composition, incl. `paginationMarker` stripping and
    `directCodeOverride` precedence (from `purchase_flow_test.dart`'s `PlanSpec.directCode` group
    — e.g. `*164#` + `['1','2','*']` + `'1'` → `*164*1*2*1#`).
  - `UssdSession.run`: success / refusal / unknown / timeout / empty → correct `UssdOutcome` and
    `noResponse` (from the `PurchaseFlow` / `RechargeFlow` test groups).
  - `PatternClassifier` priority (failure before success).
  - `normalizeUssdText` / `parseFlexibleNumber` (from `ussd_parsers_test.dart`).
  - `UssdGuide.windowHeightDp` clamp (from `ussd_guide_overlay_test.dart`).

## 9. Roadmap — far-future adoption (out of scope now)

1. Build `djib_dial` per this plan (native move + rename, engine, overlay, tests, example).
2. New apps depend on `djib_dial` (git or path dependency; `publish_to: none`, private) and
   supply their own codes/steps/classifier.
3. Optionally, later, refactor `ussd_dj` to consume `djib_dial` (replace `packages/ussd_native`
   + `lib/core/ussd/*` with the package, keeping its Djibouti catalog/parsers/OCR). **Not part
   of this plan** — `ussd_dj` is untouched for now.

## 10. Open questions / decisions to revisit at build time

- **`runStreamed` vs. `run` only** — do first consumers need per-step UI progress, or is a
  single `Future<UssdResult>` enough? (Ship `run`; add `runStreamed` if a UI needs it.)
- **`normalizeUssdText` configurability** — expose nav-line pattern + diacritic map as optional
  args, or ship French defaults only for v1?
- **Distribution** — git dependency vs. local path vs. (later) a private pub server.
- **Package/dependency naming** — confirm Dart package name `djib_dial` and the retained
  vendor namespace `com.libanxasan.djib_dial`.
