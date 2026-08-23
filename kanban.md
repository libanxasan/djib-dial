# Weekly Engineering Kanban Report — djib-dial

**Repo (deep review this cycle):** `libanxasan/djib-dial` · **Report date:** 2026-08-23 · **Report branch:** `Claude/Kanban-report-2026-08-23`
**Reviewed head:** `main` @ `521f81f` ("Merge #1 — PACKAGE_PLAN.md") · last `main` activity **2026-07-18**
**Also reviewed (line by line):** open PR #2 `claude/djib-dial-plan-impl-g6jfki` @ `2028cdd` (+1556/−6, 23 files, `mergeable_state: clean`, **not** a draft) — the entire package implementation.

**Selection rule applied:** *Oldest-modified project without a Kanban report.* Every one of the 18 portfolio repos now has a report either merged on `main` or sitting in an open PR, so the rule falls through to its second clause — **oldest existing Kanban report**. Latest report per repo: **djib-dial 08-03** ← oldest · BoutiSign 08-04 · kyoto 08-05 · shax_game 08-06 · airness 08-07 · djibVPN 08-08 · PointS 08-09 · pHarmaDjib 08-11 · red-sea-news 08-11 · clipaid 08-12 · djibouti-motors 08-13 · myDrive 08-17 · ussd_dj 08-18 · automotivate 08-19 · PointS_portal 08-20 · Airness_next 08-21 · drivio 08-22 (last run's pick) · pHarmaDjib_Next (main 07-12, superseded by open PR #11 08-10). **djib-dial selected**, and it differs from last run's pick.

**Verification status of this report:** No Flutter/Dart toolchain exists in the review environment (`flutter: command not found`; `/opt` carries Node, Ruby, Gradle, Maven only). **No build, `flutter analyze`, or `flutter test` was executed.** Every claim below is derived from reading source, the Flutter SDK sources (fetched to settle an API question), and the GitHub API. Where a claim needs a toolchain to confirm, it is labelled **[unverified]**.

---

## Executive Summary

- **Active projects:** 18 repos in the portfolio. **djib-dial** is the only one deep-reviewed this cycle; the others appear for portfolio context only.
- **Overall portfolio status:** Not assessed portfolio-wide (single-project deep dive by design). For djib-dial specifically: **stalled, not progressing.**
- **Completed this week:** **Nothing.** Zero commits, zero pushes, zero reviews, zero comments across the entire repo in the 20 days since the 2026-08-03 report. PR #2's `updated_at` is still `2026-07-18T09:30:33Z` — byte-for-byte identical to when it was opened **36 days ago**. The three "next actions" the last report ranked 1/2/3 (merge PR #2, add CI, decide adoption) were all carried over untouched.
- **Work currently in progress:** Nothing is in flight. PR #2 is complete and idle; PR #3 is last cycle's report.
- **Main blockers:** (1) **A correctness bug in PR #2 that permanently disables the dialer after any USSD timeout** — found this cycle, detailed below, and it changes the "just merge it" advice from the last report; (2) **still zero CI** (`actions_list` → `total_count: 0`) so the "38 tests green" claim in the commit message remains unverified after five weeks; (3) **still no consumer and no `example/`**, so `DjibDialPlugin.kt` and the whole overlay module have never been compiled by anything, let alone run on a device.
- **Highest-risk item:** `UssdDialer._requestActive` leaks on timeout (`lib/src/ussd_dialer.dart:58-67` × `lib/src/ussd_session.dart:121-133`). One USSD timeout — the exact failure mode the 90-second timeout exists to handle — leaves the instance permanently "busy". Every retry afterwards throws `UssdBusyException`, which `UssdSession` swallows into a generic `noResponse: true`. The user sees USSD silently fail forever until the app restarts.
- **Next release target:** None exists. `publish_to: none`, no tags, no `CHANGELOG.md`, no `LICENSE`. The realistic next milestone is unchanged from last cycle: *PR #2 fixed and merged + one real consumer*.
- **Key decision required:** **Does djib-dial have a future?** It has now sat with zero activity for 36 days and has no consumer, not even its own source app `ussd_dj`, whose migration `PACKAGE_PLAN.md` §9 explicitly declares out of scope. Either commit a consumer this cycle or park the repo — a third week of "should merge soon" is the worst of the three options.
- **Recommended focus for next week:** Fix the timeout leak and the `dart:io` web-build break on the PR #2 branch (both are small, localized diffs), add the two-line CI workflow, merge, then build the `example/` app so the Kotlin half compiles for the first time.

---

## Portfolio Kanban Snapshot

Counts reflect **djib-dial only** — the project reviewed this cycle. Other repos are un-triaged here; see their own Kanban reports/PRs.

| Status | Count | Notes |
|---|---|---|
| Inbox | 2 | Adoption decision (ussd_dj vs. example app vs. park); packaging polish (LICENSE, CHANGELOG, version mismatch) |
| Ready | 2 | CI workflow (`flutter analyze` + `flutter test`); `example/` app scaffold |
| In Progress | 0 | Nothing in flight — the repo has been static for 36 days |
| Review / Testing | 1 | PR #2 — needs a fix pass then a maintainer review, not a blind merge |
| Blocked | 3 | Merge blocked on the timeout-leak fix; device validation blocked on no consumer; Gradle-9 compatibility blocked on an untested build |
| Done | 1 | Plugin implementation authored and pushed (2026-07-18) — unchanged since |
| Parked | 0 | — |

---

## Project Status

### 1. djib-dial (`djib_dial`)

**Current state:**

`main` holds two documents and nothing else: `PACKAGE_PLAN.md` (372 lines of architecture + extraction map) and a `README.md` describing an API that does not exist on that branch. Every line of executable code lives in **open PR #2**.

The implementation is a small, cleanly factored Android-only Flutter plugin. Its whole design turns on one platform fact, documented and honoured consistently: `TelephonyManager.sendUssdRequest` returns text *only* for a session-closing response, so the package never navigates a live menu. A menu path is data — `*164#` + `['2','3']` + confirm `'1'` compiles to `*164*2*3*1#` and is sent once. When nothing usable comes back (`UssdResult.noResponse`), the app is expected to fall back to the system dialer with a floating guide overlay.

Fidelity to the plan is genuinely high — the file layout in `lib/src/` matches `PACKAGE_PLAN.md` §3 name for name, and every public symbol in §4 exists with the specified signature. What has changed since last cycle is not the code (unchanged) but what a closer read of it turns up: **three defects, one of them release-blocking**, that the previous review did not surface and that make "merge it as-is" the wrong call.

**Completed:**

- `PACKAGE_PLAN.md` merged to `main` via PR #1 (2026-07-18).
- **PR #2 — full implementation** (2026-07-18, 23 files, one commit, untouched since):
  - **Dial core** — `UssdDialer`: `sendSingleRequest`, `dialUssd`, `getSimCards`, `UssdBusyException`; `sendSingleRequest` is overridable so tests subclass rather than mock.
  - **Native plugin** — `DjibDialPlugin.kt` (155 lines): `TelephonyManager.createForSubscriptionId` scoped to the caller's SIM (correct on dual-SIM), a main-looper `UssdResponseCallback`, `ACTION_CALL` dial with `#` URL-encoded, `SubscriptionManager.activeSubscriptionInfoList`, all seven documented error codes preserved, and a `replied` flag guarding against a double `MethodChannel` reply.
  - **Request composer** — `UssdRequest.terminalCode` with `directCodeOverride` precedence and configurable pagination-marker stripping.
  - **Session runner** — `UssdSession.run` / `.runStreamed`; timeout, platform exception and empty-string all collapse to `outcome: failure, noResponse: true`.
  - **Classification** — `UssdOutcome` + `PatternClassifier`, failure-first priority, pluggable normalizer, patterns run over normalized text.
  - **Text utilities** — `normalizeUssdText` (nav-line pattern and diacritic map both overridable — this answers `PACKAGE_PLAN.md` §10's open question in the right direction) and `parseFlexibleNumber` for EU number formats.
  - **Overlay** — `UssdGuide` + `runGuideOverlay` + `launchManualUssd` + `guideStepsFromPath`, carrying hard-won `flutter_overlay_window` 0.5.x workarounds as comments (never full-screen or the device freezes; explicit `startPosition` to counter the plugin's dp→px double conversion; `FLAG_NOT_FOCUSABLE`; 2-minute auto-close).
  - **38 unit tests** across 5 files, all against fakes — **[unverified]**, no toolchain here and no CI anywhere.
- One API concern raised and **cleared** during this review: `UssdGuide.show` calls `PlatformDispatcher.instance` while importing only `package:flutter/foundation.dart`. Checked against the Flutter SDK sources — `foundation.dart` exports `src/foundation/binding.dart`, which carries `export 'dart:ui' show PlatformDispatcher, SingletonFlutterWindow, clampDouble;`. The import is correct. Not a defect.

**In progress:**

Nothing. PR #2 has had no commit, review, comment or check run since it was opened.

**Missing / left to be done:**

- **The timeout-leak fix** (see Blocked, item 1) — small and localized, but it gates the merge.
- **The `dart:io` web-build break** (see Blocked, item 2).
- **The Gradle/AGP packaging fix** in `android/build.gradle` (see Blocked, item 3).
- **CI** — no `.github/` directory at all. Zero workflows, on any branch, ever.
- **A consumer** — no `example/`, and no repo in the portfolio depends on `djib_dial`. The Kotlin plugin has never been assembled: a Flutter plugin package with no `example/` is never built by `flutter test`, which runs Dart only.
- **Device / instrumentation testing** — zero test files under `android/`; the overlay's version-specific workarounds are asserted by comment, never re-verified in this repackaged form.
- **Input validation on `UssdRequest`** — voucher-style requests take raw user input as a step (`steps: [voucher]`) with no sanitisation.
- **Packaging** — no `LICENSE`, no `CHANGELOG.md`; `pubspec.yaml` says `version: 0.1.0` while `android/build.gradle` says `version = "1.0.0"`.
- **Test coverage for the two documented public behaviours that have none:** `UssdBusyException` (never asserted anywhere) and `UssdNative._ensureAndroid`'s `UnsupportedError`.

**Blocked:**

1. **Merge is blocked on a real correctness bug — the busy-flag leak.** `UssdDialer.sendSingleRequest` (`lib/src/ussd_dialer.dart:54-68`) sets `_requestActive = true` and clears it in a `finally`. `UssdSession` applies the timeout *outside* that call: `dialer.sendSingleRequest(...).timeout(timeout)` (`lib/src/ussd_session.dart:121-123`). `Future.timeout` does not cancel the underlying future — it completes a *derived* future and leaves the original pending. So when the native callback never fires (network drop, modem hang — precisely what the 90-second timeout is for), the `finally` never runs and `_requestActive` stays `true` for the life of the object. Every subsequent call throws `UssdBusyException`, which `UssdSession.start`'s bare `catch (_)` (`ussd_session.dart:124`) converts into another `noResponse: true` — so the app cannot even tell the two failures apart. Net user-visible effect: **after one USSD timeout, USSD is dead until the app is restarted, and every retry fails instantly with a misleading "no response".** The test suite misses it because `SilentUssdDialer` models the timeout correctly but each test constructs a fresh dialer, so the leaked state is never observed on a second call.
2. **Web compilation is blocked by an unreachable guard.** `lib/src/native/ussd_native.dart:1` imports `dart:io` to reach `Platform.isAndroid`. `dart:io` does not exist on web, so a consuming app that also targets web fails to *compile* — the `kIsWeb` check on line 17 can never run to produce the intended friendly `UnsupportedError`. The fix is one line: drop the `dart:io` import and use `defaultTargetPlatform != TargetPlatform.android`, already available from the `package:flutter/foundation.dart` import on line 3.
3. **Consumer builds may be blocked by the plugin's Gradle setup.** `android/build.gradle` uses the legacy template: its own `buildscript {}` block pins `com.android.tools.build:gradle:8.6.0` and `kotlin-gradle-plugin:2.1.0` onto the consuming app's classpath, and `rootProject.allprojects { repositories { … } }` reaches across into the app's root project — cross-project configuration that Gradle 8 deprecates under isolated projects. An app already on AGP 9 / Gradle 9 (djibVPN in this same portfolio was reported on Gradle 9.5.1) would end up with two AGP versions on one classpath. **[unverified]** — no Android build was run. Should be settled by the `example/` app the moment it exists.
4. **Device validation is blocked on there being nothing to validate in** (unchanged from last cycle).

**Codebase observations:**

- **Architecture:** Ports-and-adapters, correctly sized for a plugin this small — `ussd_dialer` (native boundary), `ussd_request` (pure compiler), `ussd_session` (orchestration), `classifier` (strategy), `text_utils` (pure functions), `overlay/*` (isolated UI). Each seam is independently testable and the tests exploit that.
- **File and folder structure:** Matches `PACKAGE_PLAN.md` §3 exactly. Barrel `lib/djib_dial.dart` exports all seven `src/` libraries — including the overlay, which the plan calls a "module". There is no way to depend on the dial core without also pulling `flutter_overlay_window` and its `SYSTEM_ALERT_WINDOW` implications.
- **State management:** N/A (plugin). `runStreamed` uses a plain `StreamController` with manual step tracking — right call for the scope, but see the aliasing note under Testability.
- **Routing and navigation:** N/A.
- **UI consistency:** One surface (`overlay_entry.dart`), self-contained, no design-system dependency — appropriate for a floating system overlay. It renders correctly with no data, which matters because the plugin starts the overlay isolate before the first `shareData`.
- **Persistence:** None by design; the package is stateless. Consistent with "mechanism, not content."
- **Domain model quality:** `UssdRequest`, `UssdResult`, `UssdOutcome` are small immutable value types with good names. `UssdRequest.code()` is a well-judged escape hatch. The weak spot is `FlowStep`, which is mutable with public settable fields and is shared by reference across every emitted `UssdProgress`.
- **Service layer quality:** The `UssdDialer` (public, subclassable) / `UssdNative` (internal channel facade) split is exactly right — `FakeUssdDialer` plugs in with no mocking framework. Its one flaw is that `UssdDialer` owns the busy flag while `UssdSession` owns the timeout, and the leak in Blocked-1 lives precisely in that split responsibility.
- **Error handling:** Deliberate on the native side — every failure path maps to a named code, and `replied` guards a double reply. Deliberate at the platform boundary — `_ensureAndroid` converts a mismatch into a clear `UnsupportedError` rather than a raw `MissingPluginException` (though see Blocked-2). Weakest in `UssdSession.start`, where a bare `catch (_)` flattens timeout, permission denial, interactive-menu rejection *and* the leaked `UssdBusyException` into one indistinguishable `noResponse: true`. `UssdBusyException` is a documented part of the public API that no caller using `UssdSession` can ever observe.
- **Testability:** The strongest part of the codebase — 38 tests, each on one seam, no mocking framework. Two gaps worth naming: (a) the native and overlay layers have zero coverage of any kind, expected for a `MethodChannel` handler but it is the part most likely to break silently; (b) `runStreamed` emits the *same* `List<FlowStep>` instance, holding the *same* mutable `FlowStep` objects, in every event — a `StreamBuilder` is unaffected since only the latest event matters, but any consumer that buffers events (the tests' own `.toList()` included) sees rewritten history. The tests pass only because they assert on `events.last`.
- **Build or dependency issues:** `flutter_overlay_window: ^0.5.0` is the only runtime dependency and is a caret range over the one package the code documents needing version-specific workarounds for — a minor bump can silently break the overlay. Plus the AGP/Gradle concern in Blocked-3, and the `0.1.0` / `1.0.0` version mismatch.
- **Performance risks:** None material. Request/response only, no polling, no background work. The 500 ms deferred `shareData` re-send in `UssdGuide.show:95-96` is `unawaited` with no `catchError`, so a rejection there surfaces as an unhandled async error.
- **Security or data integrity concerns:** No secrets, no network calls beyond OS telephony. One real gap: **`UssdRequest.terminalCode` performs no validation or escaping.** For a voucher recharge the app passes user input straight through as a step; a value containing `#` composes a code that terminates early — `steps: ['12#34']` on `*166#` yields `*166*12#34#`, and `sendSingleRequest` forwards it raw to the modem (only `dialUssd` URL-encodes `#`). The wrong code reaches the operator. A digits-only assertion on steps and confirm would close it.
- **Background-safety claim vs. reality:** The PR body advertises "works from background isolates (e.g. Workmanager)". Two things undercut it. The busy guard is per-`UssdDialer`-instance, and a background isolate has its own heap and its own instance — so two concurrent requests both pass the guard and collide at the modem, with no guard on the Kotlin side either. And `dialUssd` calls `startActivity` on the *application* context with `FLAG_ACTIVITY_NEW_TASK`; Android 10+ blocks background activity starts, which fails **silently** — no exception, so the plugin returns `result.success(null)` and the Dart side believes it dialed. `launchManualUssd`'s "never call this from the background" is a doc comment with nothing enforcing it.

**Next actions (priority order):**

1. Fix the busy-flag leak: move the timeout inside `UssdDialer.sendSingleRequest` so the `finally` always runs, or reset `_requestActive` on the timeout path. Add a regression test that times out once, then asserts a second call is *not* rejected.
2. Fix the web break: drop `import 'dart:io'` from `ussd_native.dart`, switch to `defaultTargetPlatform`.
3. Let `UssdBusyException` and permission errors through `UssdSession` as distinguishable outcomes instead of a blanket `noResponse: true`.
4. Add `.github/workflows/ci.yml` running `flutter analyze` + `flutter test` on push and PR. Five weeks of "38 tests pass" being an unverified commit-message claim is long enough.
5. Validate `steps`/`confirm` in `UssdRequest` (digits only) so user-supplied voucher input cannot produce a malformed code.
6. Merge PR #2 once 1–5 land.
7. Scaffold `example/` — it is the only way the Kotlin plugin and the Gradle setup ever get compiled, and it settles Blocked-3.
8. Reconcile `0.1.0` vs `1.0.0`; add `LICENSE` and `CHANGELOG.md`.

**Risk:** **Medium** (raised from the previous cycle's Low-Medium). Two things moved it: a reachable correctness bug that bricks the dialer after the single most likely real-world failure, and 36 days of zero activity on a repo whose entire value sits in an unmerged branch. The code quality is still high — the risk is that it is high-quality code nobody is running, guarding a bug nobody has hit because nobody has hit anything.

**Release readiness:** **Not ready.** For a library, "releasable" means "safe to depend on": that needs CI, a compiled Android half, and no known state-corrupting bug. None of the three holds. This is a downgrade from last cycle's "internally testable at best" — the timeout leak means even internal testing would hit it.

---

## Cross-Project Priorities

> Scope note: only `djib-dial` was audited in depth this cycle. Items below are ranked by the standing priority ladder (production-breaking → build failures → release blockers → broken flows → data risk → …).

1. **Fix the `_requestActive` leak before merging PR #2**
   Project: djib-dial
   Reason: `Future.timeout` does not cancel the underlying future, so the busy flag never clears when the native callback goes silent — the exact case the timeout exists for.
   Impact: One USSD timeout permanently disables the dialer for the process lifetime; every retry fails instantly and reports a misleading "no response". Any app adopting this package inherits the bug on day one.
   Recommended action: Move the timeout into `UssdDialer.sendSingleRequest` so the `finally` always runs; add a timeout-then-retry regression test; then merge.

2. **Add CI (`flutter analyze` + `flutter test`)**
   Project: djib-dial
   Reason: `actions_list` → `total_count: 0`. No workflow has ever run on any branch. The "38 tests, all green" claim is a commit-message assertion five weeks old.
   Impact: There is no mechanism that would catch the bug in item 1, or any regression after it. Every quality statement about this repo — including parts of this report — carries an "unverified" asterisk that CI would remove permanently.
   Recommended action: One workflow file, `subosito/flutter-action` + `flutter analyze` + `flutter test`, on push and pull_request. Under 20 lines.

3. **Fix the `dart:io` import so the package can compile for web-targeting apps**
   Project: djib-dial
   Reason: `ussd_native.dart:1` imports `dart:io`, which does not exist on web; the `kIsWeb` guard on line 17 is unreachable because compilation fails first.
   Impact: Any consuming app that also builds for web fails to compile, with a confusing SDK-level error instead of the intended `UnsupportedError`. This silently narrows the package's addressable consumers to Android-only apps.
   Recommended action: Delete the `dart:io` import; test `kIsWeb || defaultTargetPlatform != TargetPlatform.android` using the already-imported `foundation.dart`.

---

## Blockers Requiring Decision

**Blocker 1 — Does djib-dial have a consumer, or should it be parked?**

- **Project:** djib-dial
- **Decision required:** Commit to an adoption path, or park the repo explicitly.
- **Options:**
  1. **Migrate `ussd_dj` to consume `djib_dial`** — the package was extracted from it; the migration would exercise every line on real hardware immediately. `PACKAGE_PLAN.md` §9 declares it out of scope, so this reverses a stated decision. Largest effort, largest payoff.
  2. **Build the `example/` app only** — a few hours; compiles the Kotlin half for the first time, settles the Gradle-9 question, and enables a device smoke test of the overlay. Does not produce a real consumer.
  3. **Merge and park** — land PR #2 (after the fixes), mark the repo dormant, revisit when an app actually needs it. Honest about the current state; stops the weekly "should merge soon" cycle.
- **Recommended option:** **2, then 3.** Build `example/`, get one device smoke test on the overlay and the native channel, merge, and mark the repo dormant until a real consumer appears. Option 1 is the right long-term answer but should not be started while `ussd_dj` has its own open backlog (five open PRs, its own Kanban PR #11).
- **Impact if delayed:** A fourth consecutive cycle reporting on a package that nothing uses and nobody has touched. The code decays against Flutter and AGP releases while providing zero value.
- **Owner:** Repo owner (`libanxasan`).
- **Deadline:** 2026-08-30 — one cycle. If unresolved by the next report, default to option 3 and park it.

**Blocker 2 — Should the overlay be an optional module or a hard dependency?**

- **Project:** djib-dial
- **Decision required:** Whether `flutter_overlay_window` stays a mandatory dependency of every consumer.
- **Options:** (a) keep as-is — simplest, but every consumer inherits the dependency, its `SYSTEM_ALERT_WINDOW` manifest requirements and its `OverlayService` registration even if it never shows a guide; (b) split into a second package `djib_dial_overlay`; (c) keep one package but remove the overlay from the barrel export so it is opt-in by import path.
- **Recommended option:** **(c)** for now — near-zero effort, keeps one repo, and stops apps that only want the dial core from inheriting overlay obligations. Revisit (b) if a second consumer appears.
- **Impact if delayed:** Low, but it gets harder to change once a consumer exists — this is cheapest to decide *before* the first adoption.
- **Owner:** Repo owner.
- **Deadline:** Before the first consumer merges.

**Blocker 3 — Is Gradle 9 / AGP 9 a target?**

- **Project:** djib-dial
- **Decision required:** Whether the plugin must configure cleanly in an app on AGP 9 / Gradle 9.
- **Options:** (a) modernise `android/build.gradle` to the current plugin template (`plugins {}` block, no `buildscript` classpath pins, no `rootProject.allprojects`); (b) leave it and declare AGP 8.x as the supported range in the README.
- **Recommended option:** **(a)** — djibVPN in this same portfolio is already on Gradle 9.5.1, so an AGP 9 consumer is a near-term reality, and the fix is a small rewrite of a 41-line file.
- **Impact if delayed:** The first AGP 9 consumer hits a classpath conflict at integration time — the worst moment to discover a packaging problem.
- **Owner:** Repo owner.
- **Deadline:** Alongside the `example/` app, which is what would surface it.

---

## Technical Debt and Refactor Candidates

### Critical

- **Project:** djib-dial · **Area:** `lib/src/ussd_dialer.dart:54-68` × `lib/src/ussd_session.dart:121-123`
  **Problem:** The busy flag is owned by the dialer but the timeout is applied by the session, outside the `try/finally`. `Future.timeout` does not cancel the underlying future, so a silent native callback leaves `_requestActive == true` permanently.
  **Recommended fix:** Give `UssdDialer.sendSingleRequest` its own timeout parameter and apply it inside the `try`, so the `finally` always runs. Add a regression test: time out once, assert the next call proceeds.
  **Priority:** P0 — blocks merge.

- **Project:** djib-dial · **Area:** `lib/src/native/ussd_native.dart:1`
  **Problem:** `import 'dart:io'` breaks compilation for any web-targeting consumer and makes the `kIsWeb` guard unreachable.
  **Recommended fix:** Remove the import; use `defaultTargetPlatform` from the already-imported `foundation.dart`.
  **Priority:** P0 — one-line fix, blocks a whole class of consumer.

- **Project:** djib-dial · **Area:** repo root — no `.github/`
  **Problem:** No CI of any kind. Nothing verifies analyze/test on any branch.
  **Recommended fix:** Add `.github/workflows/ci.yml`.
  **Priority:** P0.

### Important

- **Project:** djib-dial · **Area:** `lib/src/ussd_session.dart:124` (`catch (_)`)
  **Problem:** Timeout, permission denial, interactive-menu rejection and the leaked `UssdBusyException` all collapse into one `noResponse: true`. `UssdBusyException` is public API that no `UssdSession` caller can ever observe.
  **Recommended fix:** Catch `TimeoutException`, `UssdBusyException` and `PlatformException` separately; surface the distinction on `UssdResult` (a `failureKind` field, or rethrow busy).
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `lib/src/ussd_request.dart:45-57`
  **Problem:** No validation on `steps`/`confirm`. User-supplied voucher input containing `#` or `*` composes a malformed code that is sent raw to the modem by `sendSingleRequest`.
  **Recommended fix:** Assert digits-only on each step and on `confirm` in the constructor, or sanitise in `terminalCode`.
  **Priority:** P1 — data integrity, user-facing.

- **Project:** djib-dial · **Area:** `lib/src/ussd_session.dart:86-97` (`UssdProgress.steps`)
  **Problem:** Every emitted event shares one `List<FlowStep>` holding the same mutable `FlowStep` objects, so buffered event history is rewritten in place.
  **Recommended fix:** Emit an immutable snapshot per event (copy the list and the step values); make `FlowStep` immutable with `copyWith`.
  **Priority:** P1 — the tests only pass because they assert on `.last`.

- **Project:** djib-dial · **Area:** `android/build.gradle`
  **Problem:** Legacy template — `buildscript` classpath pins AGP 8.6.0 / Kotlin 2.1.0 onto the consumer's classpath, and `rootProject.allprojects { repositories { … } }` performs cross-project configuration. **[unverified]** against a real AGP 9 build.
  **Recommended fix:** Migrate to the current Flutter plugin template; verify via the `example/` app.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `DjibDialPlugin.kt:49-66` (`dialUssd`) + `lib/src/overlay/manual_fallback.dart`
  **Problem:** `startActivity` on the application context is blocked without an exception when the app is backgrounded (Android 10+); the plugin reports success and the Dart side believes it dialed. "Never call from the background" is a doc comment with nothing enforcing it.
  **Recommended fix:** Implement `ActivityAware`, use the attached activity, and return a named error when no activity is bound.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `lib/djib_dial.dart:17-19` (barrel exports the overlay)
  **Problem:** Every consumer inherits `flutter_overlay_window` and its manifest obligations, including apps that only want the dial core. See Blocker 2.
  **Recommended fix:** Remove the overlay from the barrel; make it an explicit import path.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** test suite
  **Problem:** No coverage for `UssdBusyException` or `_ensureAndroid`'s `UnsupportedError` — both documented public behaviours. Zero coverage of any kind under `android/`.
  **Recommended fix:** Add the two Dart tests now; add a Kotlin unit test once `example/` exists.
  **Priority:** P1.

### Optional

- **Project:** djib-dial · **Area:** `pubspec.yaml:7` vs `android/build.gradle:2`
  **Problem:** `0.1.0` vs `1.0.0`. Harmless while `publish_to: none`, misleading the moment anything pins a version.
  **Recommended fix:** Align on `0.1.0`.
  **Priority:** P2.

- **Project:** djib-dial · **Area:** `lib/src/overlay/ussd_guide.dart:95-96`
  **Problem:** The deferred 500 ms `shareData` re-send is `unawaited` with no `catchError`, and is not cancelled by `close()` — a rejection becomes an unhandled async error.
  **Recommended fix:** Add `.catchError`, and cancel it in `close()`.
  **Priority:** P2.

- **Project:** djib-dial · **Area:** `lib/src/overlay/overlay_entry.dart:104`
  **Problem:** The close cross calls `FlutterOverlayWindow.closeOverlay` directly, bypassing `UssdGuide.close()`, so the static auto-close timer keeps running until it fires harmlessly.
  **Recommended fix:** Route the close through a `shareData` message the app side handles, or accept it and document it.
  **Priority:** P2.

- **Project:** djib-dial · **Area:** repo root
  **Problem:** No `LICENSE`, no `CHANGELOG.md`.
  **Recommended fix:** Add both if reuse beyond this org is ever intended.
  **Priority:** P2.

---

## Missing Screens, Views, and User Flows

djib-dial is a library, not an application — it has exactly one user-facing surface (the floating guide card) and no screens, routes, settings, onboarding or dashboards. The table below reads "missing surface" in the sense that applies to a package: the developer-facing entry points and states a consumer needs.

| Project | Missing screen / flow | Current state | Required work | Priority |
|---|---|---|---|---|
| djib-dial | `example/` app | Does not exist. Listed as optional in `PACKAGE_PLAN.md` §3, never built. The only thing that would ever compile `DjibDialPlugin.kt`. | Scaffold a one-screen Flutter app: SIM picker, code entry, run, show `UssdResult`, trigger the manual fallback. | **High** |
| djib-dial | Guide overlay — empty state | Handled. Renders title + zero steps cleanly before the first `shareData`, which matters because the plugin starts the overlay isolate on attach. | None. | — |
| djib-dial | Guide overlay — loading state | Absent, and correctly so — the card appears only once content is pushed. | None. | — |
| djib-dial | Guide overlay — error state | Absent. `UssdGuide.show` swallows every failure to `debugPrint` by design ("the guide is a comfort"). The consumer gets no signal that the guide failed to appear. | Return a `bool` from `show()` so the app can decide whether to surface a hint. | Low |
| djib-dial | Overlay permission request flow | `isPermitted()` / `requestPermission()` exist but no flow composes them — `launchManualUssd` checks `isPermitted()` and silently skips the guide if denied, never prompting. | Document the intended sequence in the README, or add an opt-in `requestIfMissing` flag. | Medium |
| djib-dial | Failure-reason surface on `UssdResult` | Missing. All failures collapse to `noResponse: true`, so a consumer cannot build distinct error states for timeout vs. permission-denied vs. busy. | Add a `failureKind` enum (see Important debt). | **High** |
| djib-dial | SIM selection guidance | `getSimCards()` returns the list; nothing documents the dual-SIM flow a consumer must build, and `SimInfo` falls back to `subscriptionId: -1`, which silently targets the default subscription. | README section + a documented sentinel or a nullable id. | Medium |

---

## Data, Persistence, and Sync Review

### djib-dial

**Current persistence state:**

None, by design — and this is correct. The package is stateless: no Hive, no `shared_preferences`, no database, no files, no network beyond the OS telephony APIs. `PACKAGE_PLAN.md` §5 explicitly leaves storage, balance snapshots and OCR ingestion in the consuming app. The only entities that exist are in-memory value types: `UssdRequest`, `UssdResult`, `UssdProgress`, `FlowStep`, `SimInfo`, `UssdOutcome`.

**Issues found:**

- **In-memory state that outlives its request.** `UssdDialer._requestActive` is the package's only mutable persistent-ish state, and it leaks (Critical debt item 1). "No persistence" made this easy to miss: the one piece of state that does exist is the one that breaks.
- **Static mutable state in `UssdGuide`** (`_autoClose`) is process-global. Two `UssdGuide` users in one process share it. Fine today because the API is static throughout, but it is untestable and unmockable.
- **No input sanitisation on the one path that carries user data.** Voucher codes flow `user → UssdRequest.steps → terminalCode → modem` with no validation (Important debt item 2). This is the package's only data-integrity exposure and it is on the highest-value path — recharge.
- **Shared mutable `FlowStep` across stream events** is an aliasing bug in the one place the package hands a collection to a consumer.

**Recommended changes:**

1. Fix the busy-flag lifecycle so no state survives a failed request.
2. Validate `steps`/`confirm` as digits before composing.
3. Emit immutable snapshots from `runStreamed`.
4. Keep the package stateless otherwise — resist any pressure to add caching or last-response storage; that belongs in the consumer, exactly as the plan says.

**Risk level:** **Medium** — low by architecture, medium in practice because the small amount of state that exists is where the defects are.

---

## UI and Design Implementation Review

### djib-dial

**UI status:**

One surface only: the floating guide card in `lib/src/overlay/overlay_entry.dart` (141 lines), rendered in the `flutter_overlay_window` isolate. It is a white rounded card with a title row, a close cross and a scrollable list of step lines, on a transparent `Material`. Hard-coded colours (`0xFF10222B` title, `0xFF2C3E48` steps, `0xFFD5DBDF` border) rather than a theme — the right call for a system overlay that must be legible over an arbitrary operator dialog, and consistent with "the package ships no localized content".

**Problems found:**

- **No dark-mode handling.** The card is unconditionally white with dark text. On a device in dark mode, over a dark system USSD dialog, it will read as a bright slab. Deliberate for contrast, but undocumented as a choice.
- **Accessibility:** font sizes are fixed (14 / 13) and do not scale with the platform text scale. The code comments acknowledge this — the height clamp `(110 + 26 * stepCount).clamp(140, 260)` exists so a large font *scrolls* rather than overflowing. That avoids a render error but means a user with large text sees a cramped scrolling band. The close `IconButton` has a `tooltip: 'Close'` but the step list has no semantics.
- **Hard-coded English fallback string** `'USSD guide'` (`overlay_entry.dart:32`) is the one piece of user-facing text the package ships, contradicting "all user-facing strings are app-supplied". It only shows before the first `shareData` arrives, so it is momentary, but it is still a shipped string.
- **Visual hierarchy** is sound: title bold at 14, steps regular at 13 with `height: 1.25`, 8 px outer / 14-8-6-12 inner padding. The close affordance is top-right where expected.
- **Responsive layout:** width is `matchParent`, height is a computed band. The dp→px conversion at `ussd_guide.dart:74-77` uses `PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 2.0` — the `2.0` fallback would mis-size the window on a device where `implicitView` is null. Rare, but the failure is a visibly wrong-sized overlay.
- **Text overflow:** the step `Text` widgets have no `maxLines`/`overflow`; a long app-supplied label wraps, growing the column inside a fixed-height band, which the `SingleChildScrollView` then absorbs. Acceptable, but a long label silently becomes scroll-only content the user may not realise is there.
- **Component reuse:** N/A at this size — one widget, no design system, appropriate.
- **Navigation clarity:** N/A.

**Recommended fixes:**

1. Make the fallback title app-supplied (constructor parameter or empty string) so no shipped string remains.
2. Clamp text scaling explicitly (`MediaQuery.withClampedTextScaling`) so the band stays legible rather than scroll-only.
3. Add `Semantics` labels to the step list.
4. Log or assert when `implicitView` is null instead of silently assuming `2.0`.
5. Decide and document the light-only choice, or add a dark variant.

**Priority:** **Low.** None of this blocks anything, and the module cannot be validated at all until a device can run it. Revisit after the `example/` app exists.

---

## Build, Dependencies, and Environment Review

| Project | Build status | Issue | Severity | Recommended fix |
|---|---|---|---|---|
| djib-dial (Dart, `main`) | **N/A** | `main` contains no code — only `PACKAGE_PLAN.md` and `README.md`. There is nothing to build. | — | Merge PR #2 (after fixes). |
| djib-dial (Dart, PR #2) | **Unverified** | No Flutter toolchain in the review environment and zero CI in the repo. The "38 tests green on Flutter 3.32.5" claim has been an unverified commit-message assertion for 36 days. | **High** | Add `.github/workflows/ci.yml` — `flutter analyze` + `flutter test` on push/PR. |
| djib-dial (Android/Kotlin) | **Never built** | A plugin package with no `example/` is never assembled by any command — `flutter test` runs Dart only. `DjibDialPlugin.kt` has not been compiled by anything, ever. | **High** | Scaffold `example/`; it is the only thing that compiles the Android half. |
| djib-dial (web-targeting consumer) | **Would fail** | `ussd_native.dart:1` imports `dart:io`, absent on web. Compilation fails before the `kIsWeb` guard can produce the intended `UnsupportedError`. | **High** | Drop the import; use `defaultTargetPlatform`. |
| djib-dial (Gradle) | **Unverified** | `android/build.gradle` pins AGP 8.6.0 / Kotlin 2.1.0 via its own `buildscript` classpath and calls `rootProject.allprojects { repositories { … } }`. An AGP 9 consumer would carry two AGP versions; the cross-project block is deprecated under Gradle 8 isolated projects. **[unverified]** | **Medium** | Migrate to the current plugin template; verify through `example/`. |
| djib-dial (dependencies) | OK | Single runtime dependency `flutter_overlay_window: ^0.5.0` — a caret range over the one package whose version-specific bugs the code works around by hand. `flutter_lints: ^4.0.0` dev-only. | **Medium** | Pin tighter (`>=0.5.0 <0.6.0`) until the overlay has a device smoke test. |
| djib-dial (SDK constraints) | OK | `sdk: >=3.4.0 <4.0.0`, `flutter: >=3.22.0`, `compileSdk 35`, `minSdk 21`, Java 11. Current and conservative — safer than djibVPN's bleeding-edge toolchain in this same portfolio. Whether `flutter_overlay_window` 0.5.x accepts `minSdk 21` is **[unverified]**. | Low | Confirm via `example/`. |
| djib-dial (versioning) | Inconsistent | `pubspec.yaml` `0.1.0` vs `android/build.gradle` `1.0.0`. | Low | Align on `0.1.0`. |

---

## Weekly Completion Summary

| Project | Completed item | Type | Impact |
|---|---|---|---|
| djib-dial | *(nothing)* | — | **No commits, pushes, reviews, comments or check runs landed in the 20 days since the 2026-08-03 report.** PR #2's `updated_at` is still `2026-07-18T09:30:33Z`. |
| djib-dial | Deep code audit (this report) | Documentation / risk | Surfaced three defects the previous review missed — one release-blocking (busy-flag leak), one build-breaking for web consumers (`dart:io`), one data-integrity (unvalidated `UssdRequest` steps) — and cleared one false alarm (the `PlatformDispatcher` import is correct). Materially changes the standing recommendation from "merge PR #2 as-is" to "fix, then merge". |

Two consecutive cycles have now produced a report and nothing else. That is the single most important fact on this board.

---

## Current Work in Progress

| Project | Item | Status | Next action | Risk |
|---|---|---|---|---|
| djib-dial | PR #2 — full `djib_dial` implementation | Open, not draft, `mergeable_state: clean`, 0 reviews, 0 comments, 0 check runs. **Unchanged for 36 days.** | Apply the three fixes (timeout leak, `dart:io`, step validation), then merge. | **High** — the entire value of the repo is in this branch, and it now carries a known correctness bug. |
| djib-dial | PR #3 — Kanban report 2026-08-03 | Open, unmerged | Merge or close; superseded by this report. | Low |
| djib-dial | CI workflow | Not started | Add `.github/workflows/ci.yml`. | Medium — every quality claim about this repo stays unverifiable without it. |
| djib-dial | `example/` app | Not started | Scaffold one screen; it is the gate on all Android-side verification. | Medium |

---

## Carryover Items

| Project | Item | Reason for carryover | New target |
|---|---|---|---|
| djib-dial | Merge PR #2 | Ranked #1 last cycle ("no reason for a clean, tested, non-draft PR to sit idle"). Nobody acted. It now *also* needs three code fixes first — the delay turned a zero-effort merge into a small work item. | 2026-08-30 |
| djib-dial | Add CI (`flutter analyze` + `flutter test`) | Ranked #2 last cycle. Not started. `actions_list` still returns `total_count: 0`. | 2026-08-30 |
| djib-dial | Decide the adoption path | Ranked #3 last cycle, framed as the key decision. No decision recorded. This is now the second consecutive cycle asking the same question. | 2026-08-30 — default to "park" if unanswered |
| djib-dial | `example/` app | Called optional in `PACKAGE_PLAN.md` §3 (2026-07-18), flagged as necessary on 2026-08-03. Still absent, and it is the only route to compiling the Kotlin. | 2026-09-06 |
| djib-dial | Reconcile `0.1.0` / `1.0.0` | Listed last cycle as action #4. One-line change, not made. | Bundle with the merge |
| djib-dial | `LICENSE` + `CHANGELOG.md` | Listed last cycle as action #5, conditional on broader reuse. Still conditional, still absent. | Deferred until adoption is decided |

Every carryover has the same root cause: no owner has picked the repo up. None of them are blocked by anything technical — they are blocked by the decision in Blocker 1.

---

## Planned Focus for Next Week

### djib-dial

- **Focus item:** Fix the three defects on the PR #2 branch, add CI, merge.
- **Reason:** The busy-flag leak makes the package unsafe to adopt; the `dart:io` import silently excludes web-targeting consumers; unvalidated steps can send a malformed code to the operator on the recharge path. All three are small, localized diffs on a branch that is otherwise ready.
- **Expected outcome:** `main` holds working code for the first time; CI green and visible; the "38 tests pass" claim becomes a verified fact rather than a five-week-old assertion.
- **Risk:** Low. The fixes are contained (one `try` block, one import, one constructor assertion) and each is directly testable with the existing fake-dialer pattern.
- **Definition of done:** PR #2 merged to `main`; `.github/workflows/ci.yml` green on `main`; a new regression test proves a second `sendSingleRequest` succeeds after a timeout; `flutter analyze` clean in CI.

- **Focus item (second, if time allows):** Scaffold `example/`.
- **Reason:** It is the only mechanism that compiles `DjibDialPlugin.kt` and the Gradle config, and the only route to a device smoke test of the overlay workarounds.
- **Expected outcome:** The Android half builds for the first time; Blocker 3 (Gradle 9) is answered with evidence instead of a `[unverified]` tag.
- **Risk:** Medium — this is where a previously unbuilt Kotlin/Gradle setup will produce its first errors. Budget for them rather than treating the example as a formality.
- **Definition of done:** `flutter build apk --debug` succeeds from `example/`; one manual run on a device or emulator confirms the guide overlay renders as a band and does not swallow touches.

### Portfolio

- **Focus item:** Nothing scheduled — this cycle is a single-project deep dive by design.
- **Reason:** The selection rule allocates one deep review per run; the other 17 repos carry their own reports.
- **Expected outcome:** N/A.
- **Risk:** Low — but note that every repo in the portfolio now has a Kanban report, which means future runs will always fall through to "oldest report" and re-review repos on roughly an 18-cycle rotation. If any repo is genuinely dormant, parking it explicitly would keep the rotation focused on live work.
- **Definition of done:** N/A.

---

## Recommended Kanban Updates

### Move to Done

- **Project:** djib-dial · **Item:** Weekly code audit (2026-08-23) · **Reason:** Delivered; three new defects identified with file/line references, one prior concern cleared.

*(No engineering item moves to Done this cycle. Nothing shipped.)*

### Move to In Progress

- **Project:** djib-dial · **Item:** Fix `_requestActive` timeout leak · **Reason:** P0, blocks the merge, fully specified with a reproduction path and a regression test to write.
- **Project:** djib-dial · **Item:** Remove the `dart:io` import from `ussd_native.dart` · **Reason:** P0 one-line fix; unblocks web-targeting consumers.
- **Project:** djib-dial · **Item:** Add `.github/workflows/ci.yml` · **Reason:** Carried over twice; under 20 lines; makes every future quality claim verifiable.

### Move to Blocked

- **Project:** djib-dial · **Item:** Merge PR #2 · **Blocker:** The busy-flag leak (Critical debt item 1). This is a **change from last cycle**, which recommended merging as-is — the bug was not known then.
- **Project:** djib-dial · **Item:** Android/Gradle verification · **Blocker:** No `example/` app, so nothing compiles the Kotlin or exercises the Gradle config.
- **Project:** djib-dial · **Item:** Overlay device validation · **Blocker:** No consumer and no example — unchanged from last cycle.

### Move to Ready

- **Project:** djib-dial · **Item:** Scaffold `example/` app · **Reason:** No dependency blocks it; it is the gate on three other items.
- **Project:** djib-dial · **Item:** Validate `steps`/`confirm` in `UssdRequest` · **Reason:** Self-contained constructor assertion plus a test.
- **Project:** djib-dial · **Item:** Reconcile `0.1.0` / `1.0.0`; add `LICENSE` + `CHANGELOG.md` · **Reason:** Trivial; bundle with the merge.

### Move to Parked

- **Project:** djib-dial · **Item:** `ussd_dj` migration to consume `djib_dial` · **Reason:** Explicitly out of scope per `PACKAGE_PLAN.md` §9, and `ussd_dj` has its own open backlog (five open PRs plus its own Kanban PR #11). Park until djib-dial is merged, CI-green and device-smoke-tested.
- **Project:** djib-dial · **Item:** Split the overlay into a separate package · **Reason:** Blocker 2 recommends the cheaper option (c) — drop it from the barrel export. Revisit the split only if a second consumer appears.

---

## Final Recommendations

**The most important thing to fix first:** The `_requestActive` leak in `lib/src/ussd_dialer.dart:54-68`. `Future.timeout` does not cancel the future it wraps, so when the native USSD callback never fires — the precise scenario the 90-second timeout exists to handle — the busy flag is never cleared and the `UssdDialer` is dead for the rest of the process. Every retry throws `UssdBusyException`, which `UssdSession`'s bare `catch (_)` turns into an indistinguishable "no response". Move the timeout inside the `try/finally` and add a timeout-then-retry regression test. This one change is the difference between a package that is safe to adopt and one that isn't.

**Steps to get the project closer to release:**

1. Fix the three defects on the PR #2 branch — timeout leak, `dart:io` import, unvalidated `UssdRequest` steps.
2. Add `.github/workflows/ci.yml` (`flutter analyze` + `flutter test`) and confirm it goes green on the branch *before* merging, so the merge is the first verified thing in this repo's history.
3. Merge PR #2. `main` then holds working code for the first time in the repo's life.
4. Scaffold `example/` — the only route to compiling `DjibDialPlugin.kt` and the Gradle config, and the only way to answer the AGP 9 question with evidence.
5. Run one device smoke test of the overlay: confirm the band renders below the status bar, that it does not swallow touches, and that the close cross works.
6. Reconcile the version mismatch and add `LICENSE` + `CHANGELOG.md`.
7. Only then decide adoption — with a merged, CI-verified, device-smoke-tested package in hand, that conversation is about value rather than about readiness.

**The item carrying the highest risk:** Not any single line of code — it is that the repo has had **zero activity for 36 days** while all of its value sits on an unmerged branch. Code that nobody builds and nobody runs decays quietly against Flutter, AGP and `flutter_overlay_window` releases. The timeout leak is a good illustration: it has been sitting in a "clean, well-tested, ready to merge" branch for five weeks precisely because no CI, no consumer and no reviewer ever exercised the path.

**The decision most urgently required:** Blocker 1 — *does djib-dial have a consumer, or should it be parked?* This is the second consecutive cycle asking. The recommendation is option 2-then-3: build `example/`, get one device smoke test, merge, and mark the repo dormant until a real consumer needs it. If this cycle passes without an answer, the next report should default to parking it rather than asking a third time.

**Recommended focus for the next 7 days:** Three fixes, one CI file, one merge. That is a half-day of focused work and it converts djib-dial from "high-quality code nobody has ever run" into "a merged, verified package waiting for a consumer". If the `example/` app also lands, the Android half compiles for the first time and the repo moves from *Not ready* to genuinely *Internally testable*.
