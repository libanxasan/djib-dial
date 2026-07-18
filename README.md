# djib-dial

A reusable USSD dialing package for Djibouti (and beyond).

`djib_dial` is a Flutter plugin that lets an app drive USSD interactions declaratively —
**supply the USSD code + steps, get the operator's response back** — without re-implementing
native dialing, code composition, response classification, or the assisted-manual fallback UX.
It packages the operator-agnostic dialing core hardened inside the `ussd_dj` app; each
consuming app supplies its own codes, steps, and prompt patterns.

```dart
final result = await session.run(
  const UssdRequest(entryCode: '*164#', steps: ['2', '3'], confirm: '1'),
  subscriptionId: 0,
);
// result.terminalCode == '*164*2*3*1#'   result.rawResponse == '<operator text>'
```

> **Status:** planning stage — no package code yet. See **[PACKAGE_PLAN.md](PACKAGE_PLAN.md)**
> for the full architecture, public API, extraction map, and app-integration contract.

Android-only (USSD automation is not possible on iOS).
