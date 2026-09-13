# Weekly Engineering Kanban Report — djib-dial

**Repo (deep review this cycle):** `libanxasan/djib-dial` · **Report date:** 2026-09-13 · **Report branch:** `Claude/Kanban-report-2026-09-13`
**Reviewed head:** `main` @ `521f81f` ("Merge #1 — PACKAGE_PLAN.md") · last `main` activity **2026-07-18**
**Also reviewed (line by line):** open PR #2 `claude/djib-dial-plan-impl-g6jfki` @ `2028cdd` (+1556/−6, 23 files, not a draft) — the entire package implementation.
**Cross-repo check this cycle:** `libanxasan/ussd_dj` @ `fa7f56a` — the origin app the package was extracted from. This turned up the most important finding in the report.

**Selection rule applied:** *Oldest-modified project without a Kanban report.* All 18 portfolio repos have a report on `main` or in an open PR, so the rule falls through to its second clause — **oldest existing Kanban report**. Latest report per repo: **djib-dial 08-23** ← oldest · BoutiSign 08-24 · kyoto 08-25 · shax_game 08-26 · airness 08-27 · djibVPN 08-28 · PointS 08-29 · pHarmaDjib_Next 08-30 · red-sea-news 09-01 · clipaid 09-02 · djibouti-motors 09-03 · myDrive 09-04 · pHarmaDjib 09-05 · ussd_dj 09-06 · automotivate 09-07 · PointS_portal 09-08 · Airness_next 09-09 · drivio 09-10 (last run's pick). **djib-dial selected**, and it differs from last run's pick.

**Verification status:** No Flutter/Dart toolchain exists in the review environment (`flutter`/`dart` not on PATH; `/opt` carries Node, Ruby, Gradle, Maven only). **No build, `flutter analyze`, or `flutter test` was executed.** Every claim is derived from reading source, cross-reading `ussd_dj`, and the GitHub API. Claims needing a toolchain are labelled **[unverified]**.

---

## Executive Summary

- **Active projects:** 18 repos in the portfolio. **djib-dial** is the only one deep-reviewed this cycle; the others appear for portfolio context.
- **Overall portfolio status:** Not assessed portfolio-wide (single-project deep dive by design). For djib-dial: **still stalled — 57 days with zero code activity.**
- **Completed this week:** **Nothing.** Zero commits, zero pushes, zero reviews, zero comments repo-wide in the 21 days since the 2026-08-23 report. PR #2's `updated_at` is still `2026-07-18T09:30:33Z` — byte-for-byte identical to the day it was opened **57 days ago**. All three "next actions" the last two reports ranked 1/2/3 carried over untouched again. `actions_list` still returns `total_count: 0` — no CI has ever run on this repo.
- **Work currently in progress:** Nothing in flight. PR #2 is complete and idle. PR #3 (08-03 report) and PR #4 (08-23 report) are both still open and unmerged — **the reports themselves are now a queue of unmerged PRs**, which is its own small signal.
- **Main blockers:** (1) The **`_requestActive` timeout leak**, which this cycle was confirmed to be **not a package-only bug but a live defect in the shipping `ussd_dj` app**; (2) still zero CI, so the 39-test suite remains unverified after eight weeks; (3) still no consumer and no `example/`, so `DjibDialPlugin.kt` and the whole overlay module have never been compiled by anything.
- **Highest-risk item:** **The `_requestActive` leak, which is already in production.** `djib_dial`'s `UssdDialer` (`lib/src/ussd_dialer.dart:54-68`) is a near-verbatim copy of `ussd_dj`'s `UssdService` (`lib/core/ussd/ussd_service.dart:50-65`), and both are called through an outer `.timeout(...)` that does **not** cancel the inner platform-channel future. One USSD timeout leaves the dialer permanently "busy" for the process lifetime. This is live today in `ussd_dj` at `purchase_flow.dart:104` and `recharge_flow.dart:109`.
- **Next release target:** None exists. `publish_to: none`, no tags, no `CHANGELOG.md`, no `LICENSE`. Realistic next milestone unchanged: *PR #2 fixed and merged + one real consumer*.
- **Key decision required:** **Fix-forward or fold back?** Either (a) fix the three defects in PR #2, merge, and migrate `ussd_dj` onto the package — which also fixes the production bug — or (b) fix the leak directly in `ussd_dj` and park `djib-dial`. What must stop is option (c), the status quo: a third consecutive cycle of "should merge soon" while the same bug ships to users.
- **Recommended focus for next week:** Fix the leak in **both** repos (it is a ~10-line change in each), add the two-line CI workflow, fix the `dart:io` web break, merge PR #2, then build the `example/` app so the Kotlin half compiles for the first time.

---

## Portfolio Kanban Snapshot

Counts reflect **djib-dial only** — the project reviewed this cycle. Other repos are un-triaged here; see their own Kanban reports/PRs.

| Status | Count | Notes |
|---|---|---|
| Inbox | 3 | Adoption decision (ussd_dj vs. example app vs. park); packaging polish (LICENSE, CHANGELOG, version mismatch); three stale report PRs to merge or close |
| Ready | 2 | CI workflow (`flutter analyze` + `flutter test`); `example/` app scaffold |
| In Progress | 0 | Nothing in flight — the repo has been static for 57 days |
| Review / Testing | 1 | PR #2 — needs a fix pass then a maintainer review, not a blind merge |
| Blocked | 4 | Merge blocked on the leak fix; device validation blocked on no consumer; Gradle-9 compatibility blocked on an untested build; web builds blocked on the `dart:io` import |
| Done | 1 | Plugin implementation authored and pushed (2026-07-18) — unchanged since |
| Parked | 0 | — |

---

## Project Status

### 1. djib-dial (`djib_dial`)

**Current state:**

`main` holds two documents and nothing else: `PACKAGE_PLAN.md` (372 lines of architecture + extraction map) and a `README.md` describing an API that does not exist on that branch. Every line of executable code lives in **open PR #2**.

The implementation is a small, cleanly factored Android-only Flutter plugin. Its whole design turns on one platform fact, documented and honoured consistently: `TelephonyManager.sendUssdRequest` returns text *only* for a session-closing response, so the package never navigates a live menu. A menu path is data — `*164#` + `['2','3']` + confirm `'1'` compiles to `*164*2*3*1#` and is sent once. When nothing usable comes back (`UssdResult.noResponse`), the app falls back to the system dialer with a floating guide overlay.

Fidelity to the plan is genuinely high: the layout in `lib/src/` matches `PACKAGE_PLAN.md` §3 name for name, and every public symbol in §4 exists with the specified signature. The code is well-commented, the hard-won platform workarounds are recorded with their rationale, and the separation of "mechanism, not content" is held consistently — the package ships zero operator regexes.

What changed this cycle is not the code (untouched) but **where the known bug lives**. Cross-reading `ussd_dj` establishes that `UssdDialer` is a copy of `UssdService` including the leak, and that `ussd_dj`'s two flow classes apply the same non-cancelling `.timeout(...)` around it. The defect is therefore not a pre-release blemish on an unmerged PR; it is shipping to users of `ussd_dj` today. That reframes the priority order for the whole cycle.

**Completed:**

- `PACKAGE_PLAN.md` merged to `main` via PR #1 (2026-07-18).
- **PR #2 — full implementation** (2026-07-18, 23 files, one commit, untouched since):
  - **Dial core** — `UssdDialer`: `sendSingleRequest`, `dialUssd`, `getSimCards`, `UssdBusyException`; `sendSingleRequest` is overridable so tests subclass rather than mock.
  - **Native plugin** — `DjibDialPlugin.kt` (155 lines): `TelephonyManager.createForSubscriptionId` scoped to the caller's SIM (correct on dual-SIM), a main-looper `UssdResponseCallback`, `ACTION_CALL` dial with `#` URL-encoded via `Uri.encode`, `SubscriptionManager.activeSubscriptionInfoList`, all documented error codes preserved, and a `replied` flag guarding against a double `MethodChannel` reply.
  - **Request composer** — `UssdRequest.terminalCode` with `directCodeOverride` precedence and configurable pagination-marker stripping (`lib/src/ussd_request.dart:45-57`).
  - **Session runner** — `UssdSession.run` / `.runStreamed`; timeout, platform exception and empty-string all collapse to `outcome: failure, noResponse: true`.
  - **Classification** — `UssdOutcome` + `PatternClassifier`, failure-first priority, pluggable normalizer, patterns run over normalized text.
  - **Text utilities** — `normalizeUssdText` (nav-line pattern and diacritic map both overridable — this answers `PACKAGE_PLAN.md` §10's open question in the right direction) and `parseFlexibleNumber` for EU number formats. The diacritic/plain tables were verified character-by-character this cycle: both are exactly 30 runes and map 1:1, and the uppercase half is load-bearing (the fold runs *before* `.toLowerCase()`, so dropping it would leave `É` unfolded).
  - **Overlay** — `UssdGuide` + `runGuideOverlay` + `launchManualUssd` + `guideStepsFromPath`, carrying `flutter_overlay_window` 0.5.x workarounds as comments (never full-screen or the device freezes; explicit `startPosition` to counter the plugin's dp→px double conversion; `FLAG_NOT_FOCUSABLE`; 2-minute auto-close).
  - **39 `test()` cases** across 5 files, all against fakes — **[unverified]**, no toolchain here and no CI anywhere.
- **Divergence risk re-checked and found LOW this cycle** (this corrects a natural assumption). `ussd_dj` merged PR #8 on 2026-09-09, which touches `lib/core/utils/ussd_parsers.dart` and `lib/core/overlay/ussd_guide_overlay.dart` — both files `PACKAGE_PLAN.md` §5 marks for extraction. But the *commit* dates in that branch are 2026-07-05, i.e. **before** the 07-18 extraction, and the work is OCR/voucher-scanning, not USSD-core. `ussd_dj`'s USSD core has itself had no commit since 2026-07-05. The two codebases have **not** drifted apart yet. The window to converge is still open — but it is open because *both* sides are frozen, not because anyone is maintaining alignment.
- One API concern raised in an earlier cycle and **still clear**: `UssdGuide.show` uses `PlatformDispatcher.instance` while importing only `package:flutter/foundation.dart`; `foundation.dart` re-exports `PlatformDispatcher` from `dart:ui` via `src/foundation/binding.dart`. Not a defect.

**In progress:**

Nothing. PR #2 has had no commit, review, comment or check run in 57 days.

**Missing / left to be done:**

- **The timeout-leak fix, in both repos** (Blocked #1) — small and localized, but it gates the merge *and* it is a production bug.
- **A try/catch around response classification** (Blocked #2) — new this cycle.
- **The `dart:io` web-build break** (Blocked #3).
- **The Gradle/AGP packaging fix** in `android/build.gradle` (Blocked #4).
- **CI** — no `.github/` directory on any branch, ever. Zero workflow runs.
- **A consumer** — no `example/`, and no repo in the portfolio depends on `djib_dial`. A Flutter plugin package with no `example/` is never built by `flutter test`, which runs Dart only, so **the Kotlin plugin has never been assembled by anything**.
- **Device / instrumentation testing** — zero test files under `android/`; the overlay's version-specific workarounds are asserted by comment, never re-verified in this repackaged form.
- **Packaging** — no `LICENSE`, no `CHANGELOG.md`, no `repository:` in `pubspec.yaml`, and a version mismatch between `pubspec.yaml` (`0.1.0`) and `android/build.gradle` (`1.0.0`).

**Blocked:**

1. **`_requestActive` leaks on timeout — and it is live in production.**
   `UssdDialer.sendSingleRequest` (`lib/src/ussd_dialer.dart:54-68`) sets `_requestActive = true`, awaits the platform channel, and clears the flag in a `finally`. The `finally` only runs when the *inner* future settles. `UssdSession.start` (`lib/src/ussd_session.dart:121-123`) wraps the call in `.timeout(timeout)`, and `Future.timeout` does **not** cancel the future it wraps — it produces a second future that errors early while the original keeps waiting. On the native side, `DjibDialPlugin.sendUssdRequest` has no timeout of its own: if `UssdResponseCallback` never fires (no signal, network swallow), `result.success`/`result.error` is never called and the Dart future **never completes**. `_requestActive` stays `true` for the process lifetime.
   The failure is then silent: every subsequent call throws `UssdBusyException`, which `ussd_session.dart:124`'s bare `catch (_)` collapses into a generic `noResponse: true`. The user sees USSD fail forever, with the app suggesting manual fallback each time, until the process restarts.
   **New this cycle:** the identical pattern is in the shipping app — `ussd_dj/lib/core/ussd/ussd_service.dart:50-65` with `.timeout(timeout)` applied at `purchase_flow.dart:104` and `recharge_flow.dart:109`. Timeout is the exact scenario the 90-second timeout exists to handle, so this is a reachable, user-visible production defect, not a theoretical one.
   **Fix:** clear the flag when *either* future settles — have `sendSingleRequest` own the timeout instead of the caller, or set `_requestActive = false` from a `.whenComplete()` registered on the inner future plus a timeout path. Then port the same fix to `ussd_dj`.

2. **A throwing classifier hangs `UssdSession.run()` forever.** *(new this cycle)*
   `ussd_session.dart:150` calls `classifier?.classify(response)` **outside** the `try` at line 120-133. `start()` is an `async` function assigned to `controller.onListen` (line 155) and its future is never awaited, so if `classify` throws, the error escapes as an unhandled async error, `finish()` never runs, `controller.close()` never runs, and `runStreamed(...).last` at line 76 never completes. `run()` hangs, with no timeout above it. Because the package deliberately ships **no** operator patterns, the classifier is *always* app-supplied — a bad regex or a custom `UssdResponseClassifier` with a null-deref is exactly the kind of caller code that will hit this. **Fix:** move the classify call inside the `try`, and wrap the `start()` invocation so any escaping error terminates the stream with `noResponse: true`.

3. **`import 'dart:io'` breaks any web build of a consuming app.**
   `lib/src/native/ussd_native.dart:1` imports `dart:io`, and line 17 then checks `kIsWeb || !Platform.isAndroid` to throw a friendly `UnsupportedError`. The check is unreachable on web: `dart:io` does not exist there, so the *compile* fails before the runtime guard can be helpful. Any consumer with a web target cannot build, and the error they get points into the package rather than at their own code. **Fix:** drop `dart:io` and use `defaultTargetPlatform != TargetPlatform.android` from `foundation.dart`, which is already imported.

4. **`android/build.gradle` will not survive a Gradle 9 / isolated-projects consumer.**
   Lines 4-13 pin `com.android.tools.build:gradle:8.6.0` and `kotlin-gradle-plugin:2.1.0` in the *plugin's own* buildscript, which can collide with a consuming app that resolves a different AGP/Kotlin. Lines 15-20 then mutate `rootProject.allprojects { repositories { ... } }` from a subproject — cross-project configuration that is deprecated under Gradle 8 and an error under Gradle 9 / isolated projects. **[unverified]** — no consuming app exists to build it against, which is precisely the problem. **Fix:** move to the `plugins { }` DSL used by the current Flutter plugin template and delete the `rootProject.allprojects` block.

**Codebase observations:**

- **Architecture.** Genuinely good. Four clean layers — native facade (`UssdNative`) → dial core (`UssdDialer`) → session/composition (`UssdSession`, `UssdRequest`) → optional overlay — with the classifier injected as an interface. The "mechanism, not content" boundary is held without exception. The single `library` export file (`lib/djib_dial.dart`) exposes exactly the public surface `PACKAGE_PLAN.md` §4 specifies.
- **File and folder structure.** Matches the plan name for name. `lib/src/overlay/` correctly isolates the only part that drags in a third-party plugin.
- **State management.** Deliberately minimal, which is right for a package — but **the one piece of mutable state it does own, `_requestActive`, is the one thing that is broken**, and it is a bare `bool` on an instance with no reset path. A dialer that can wedge itself permanently should at minimum expose a way to clear the flag.
- **Routing and navigation.** N/A (package, no routes).
- **UI consistency.** Only one widget tree exists — the overlay card in `overlay_entry.dart`. It is self-consistent, uses hard-coded hex colors rather than a theme (correct here: it runs in a separate overlay isolate with no app theme available), sizes itself to a bounded band, and degrades to a scroll rather than an overflow error when the font is large. `IconButton(onPressed: FlutterOverlayWindow.closeOverlay)` is a static tear-off inside a `const` constructor — valid, and neat.
- **Persistence logic.** None, by design (`PACKAGE_PLAN.md` non-goals). Correct call: the origin app keeps Hive.
- **Domain model quality.** `UssdRequest` / `UssdResult` / `UssdOutcome` are small, immutable and well-named. `noResponse` earns its place — distinguishing "the operator refused you" from "we never heard back" is exactly the distinction the fallback UX needs, and the doc comment says so.
- **Service layer quality.** Strong apart from the leak. `DjibDialPlugin.kt` is careful: subscription-scoped `TelephonyManager`, main-looper handler, double-reply guard, distinct error codes per failure mode. Its one real gap is symmetric with the Dart side — **no native-side timeout**, so a silent network wedges the whole chain.
- **Error handling.** Mixed. The Kotlin side is precise (seven distinct error codes). The Dart side is lossy: `ussd_session.dart:124`'s `catch (_)` flattens `TimeoutException`, `PlatformException("PERMISSION_DENIED")` and `UssdBusyException` into one indistinguishable `noResponse: true`. A permission denial and a network timeout deserve different UX, and the caller currently cannot tell them apart. The overlay's swallow-and-`debugPrint` policy is the right call there (the guide is a comfort, never a blocker) and is documented as such.
- **Testability.** The subclass-over-mock approach is good ergonomics and is documented in the README for consumers. **But the test doubles override the wrong seam.** `SilentUssdDialer` (`test/ussd_session_test.dart:30-38`) and `FakeUssdDialer` (`:9-27`) both override `sendSingleRequest` *wholesale* — the exact method that owns `_requestActive`. So the busy-guard, the `try`/`finally`, and the leak are executed by **no test in the suite**, including the one named "timeout without operator response" (`:115`). 39 green tests would still be 39 green tests with the bug present. The fix is to make the fakes override `UssdNative`-level behaviour (or inject a sendable function) so the guard stays under test.
- **Build or dependency issues.** See Blocked #4. Also `flutter_overlay_window: ^0.5.0` (`pubspec.yaml:21`) is a caret range while `ussd_guide.dart:57-65` deliberately compensates for *bugs* in 0.5.x (height applied in raw pixels at creation; status-bar double conversion). A patch release that fixes either one silently inverts the workaround and puts the guide off-screen. Pin to the tested version.
- **Performance risks.** Negligible — no hot paths, no large allocations, one 2-minute timer.
- **Security or data integrity concerns.** No secrets, no storage, no network beyond the telephony stack. Worth noting for consumers: the plugin's manifest merges `CALL_PHONE` and `READ_PHONE_STATE` into **every** consuming app (`android/src/main/AndroidManifest.xml:4-5`), even one that only ever calls `getSimCards`. Both are genuinely required by `TelephonyManager.sendUssdRequest`, so this is correct — but it is a Play Console sensitive-permission conversation the README should warn about, not just a merge note. The manifest comment correctly states the plugin never requests them at runtime.
- **Minor findings.** `text_utils.dart:63-66` documents an "ambiguous separator … treated as decimals unless the integer part is empty" rule that **the code does not implement** — there is no such branch, so `'1,250'` (English thousands) parses to `1.25`. Low impact for French-formatted operators, but the comment should match the code. `overlay_entry.dart:38-47` never cancels the `overlayListener` subscription and calls `setState` without a `mounted` guard. `UssdRequest.code('')` yields `terminalCode == '#'` rather than rejecting the empty input.

**Next actions:**

1. Fix the `_requestActive` leak in `djib_dial` **and port it to `ussd_dj`** — production bug first.
2. Rework `FakeUssdDialer`/`SilentUssdDialer` to stub below `sendSingleRequest`, and add a regression test that asserts `sessionActive == false` after a timeout.
3. Wrap classification and `start()` so a throwing classifier fails the session instead of hanging it.
4. Add `.github/workflows/ci.yml`: `flutter analyze` + `flutter test` on push/PR. Two lines of real content, and it retires "unverified" from every future report.
5. Replace `dart:io` with `defaultTargetPlatform`.
6. Modernise `android/build.gradle` (plugins DSL, drop `rootProject.allprojects`).
7. Pin `flutter_overlay_window` to the exact tested 0.5.x.
8. Merge PR #2.
9. Add `example/` so the Kotlin half compiles, then smoke-test the overlay on a device.
10. Packaging tidy: `LICENSE`, `CHANGELOG.md`, `repository:`, and one version number.
11. Close or merge the stale report PRs #3 and #4.

**Risk:** **High.**
Not because the code is weak — it is above average for its size — but because of the combination: a confirmed defect that is **already in production in `ussd_dj`**, a test suite structurally unable to catch it, zero CI to catch anything else, a native half that has never been compiled, and 57 days of no owner attention. Any one of those is manageable; together they mean the repo's stated quality signal (39 passing tests) is not evidence of anything.

**Release readiness:** **Internally testable** — and only on the Dart side. The Dart layer can be exercised by its unit tests; the Kotlin plugin and the overlay have never been built or run. It cannot advance past this grade until an `example/` app exists.

---

## Cross-Project Priorities

1. **Fix the `_requestActive` timeout leak in `ussd_dj` (production) and `djib_dial` (package)**
   **Project:** ussd_dj (primary), djib-dial (secondary)
   **Reason:** `Future.timeout` does not cancel the inner platform-channel future, and the Kotlin side has no timeout of its own, so a USSD timeout wedges the dialer permanently. Live at `ussd_dj/lib/core/ussd/ussd_service.dart:50-65` via `purchase_flow.dart:104` and `recharge_flow.dart:109`.
   **Impact:** Broken core user flow. After one timeout, every purchase and recharge attempt fails for the rest of the process lifetime, reported to the user as a generic "no response" — the app appears simply broken until restarted.
   **Recommended action:** Move timeout ownership into `sendSingleRequest` (or clear the flag via `whenComplete` on the inner future), add a regression test that asserts the dialer is free after a timeout, ship to `ussd_dj` first.

2. **Add CI to djib-dial**
   **Project:** djib-dial
   **Reason:** `actions_list` → `total_count: 0`. The "39 tests pass" claim has been unverified for eight weeks; no report can confirm the build.
   **Impact:** Every quality statement about this repo is currently an assertion. A merge today would be a blind merge.
   **Recommended action:** `.github/workflows/ci.yml` running `flutter analyze` and `flutter test` on push and PR. Gate PR #2 on it.

3. **Fix the classifier-hangs-the-session bug**
   **Project:** djib-dial
   **Reason:** `ussd_session.dart:150` classifies outside the `try`; `start()`'s error is unawaited, so the stream never closes and `run()` never returns.
   **Impact:** A consumer with one bad regex gets a permanently pending future and a spinner that never stops — with no stack trace pointing at their classifier.
   **Recommended action:** Move `classify` inside the `try` and terminate the stream on any escaping error from `start()`.

4. **Build an `example/` app**
   **Project:** djib-dial
   **Reason:** No consumer exists, so `DjibDialPlugin.kt` and the overlay module have never been compiled or run.
   **Impact:** The entire native half of the package is unverified. Gradle, manifest merge, overlay entrypoint wiring and the dp/px workarounds are all untested assertions.
   **Recommended action:** Scaffold `example/` with a one-button screen that sends a code and shows the result; run it on a device.

5. **Decide djib-dial's future**
   **Project:** djib-dial / ussd_dj
   **Reason:** Three cycles of zero activity. The origin app has not adopted the package and `PACKAGE_PLAN.md` §9 puts that migration out of scope.
   **Impact:** Continued drift toward a dead repo that nonetheless holds the canonical version of code shipping in a live app.
   **Recommended action:** Commit to migrating `ussd_dj` onto `djib_dial` this cycle, or park the repo explicitly and fix the leak only in `ussd_dj`.

---

## Blockers Requiring Decision

**Blocker 1 — the leak fix goes where?**
- **Project:** djib-dial / ussd_dj
- **Decision required:** Fix `ussd_dj` directly, fix `djib_dial` and migrate the app onto it, or fix both independently.
- **Options:** (a) Patch `ussd_dj` only — fastest to users, leaves the package stale. (b) Fix `djib_dial`, merge PR #2, migrate `ussd_dj` — slowest, but retires the duplication permanently. (c) Fix both independently — ships fast *and* keeps the package honest, at the cost of two copies of the same fix.
- **Recommended option:** **(c) now, (b) next.** Ship the `ussd_dj` patch this week because it is a production bug, apply the same fix to PR #2, and schedule the migration as a separate, non-urgent piece of work.
- **Impact if delayed:** `ussd_dj` users keep hitting a dialer that stops working after any USSD timeout.
- **Owner:** Repo owner (libanxasan). **Deadline:** 2026-09-20.

**Blocker 2 — does djib-dial have a consumer, or is it parked?**
- **Project:** djib-dial
- **Decision required:** Commit a consumer, or park the repo.
- **Options:** (a) Migrate `ussd_dj` onto the package. (b) Ship `example/` only and keep the package speculative. (c) Park it: archive the branch, keep `PACKAGE_PLAN.md` as a design record.
- **Recommended option:** **(b) as the minimum bar, (a) as the goal.** `example/` is a few hours and unblocks all native verification; the full migration can follow once CI is green.
- **Impact if delayed:** A fourth cycle of "should merge soon". Note that divergence risk is still **low** — `ussd_dj`'s USSD core has not changed since 2026-07-05 — so the migration is cheaper today than it will ever be again.
- **Owner:** Repo owner. **Deadline:** 2026-09-27.

**Blocker 3 — Gradle/AGP strategy for the plugin**
- **Project:** djib-dial
- **Decision required:** Keep the legacy `buildscript` + `apply plugin` template, or move to the current `plugins { }` DSL.
- **Options:** (a) Keep as-is — works with today's Flutter app templates, breaks under Gradle 9 / isolated projects. (b) Move to the plugins DSL and drop `rootProject.allprojects`. (c) Defer until `example/` exists and can actually prove it.
- **Recommended option:** **(c) then (b).** Build `example/` first so the change is verifiable rather than speculative, then modernise.
- **Impact if delayed:** Consumers on newer Gradle cannot build the plugin, and the failure will surface as an opaque configuration error in *their* build.
- **Owner:** Repo owner. **Deadline:** With the `example/` milestone.

**Blocker 4 — web-target support**
- **Project:** djib-dial
- **Decision required:** Should the package be importable (if unusable) on web?
- **Options:** (a) Yes — drop `dart:io`, keep the runtime `UnsupportedError`. (b) No — document Android-only and let web consumers fail at compile time.
- **Recommended option:** **(a).** The code already *intends* this — `ussd_native.dart:17` checks `kIsWeb` — it just cannot deliver it while `dart:io` is imported. `defaultTargetPlatform` makes the existing intent work, for a one-line change.
- **Impact if delayed:** Any consumer with a web target is blocked outright.
- **Owner:** Repo owner. **Deadline:** With the PR #2 fix pass.

---

## Technical Debt and Refactor Candidates

### Critical

- **Project:** djib-dial + ussd_dj · **Area:** `UssdDialer.sendSingleRequest` / `UssdService.sendSingleRequest`
  **Problem:** `_requestActive` is cleared in a `finally` on the inner future, but callers apply `.timeout(...)` to the outer future, which does not cancel the inner one. With no native-side timeout, the flag can leak permanently.
  **Recommended fix:** Own the timeout inside the dial method; clear the flag on both the success and timeout paths. Add a native-side watchdog in `DjibDialPlugin.sendUssdRequest` that replies with a `USSD_TIMEOUT` error if the callback has not fired.
  **Priority:** P0.

- **Project:** djib-dial · **Area:** `test/ussd_session_test.dart` test doubles
  **Problem:** Both fakes override `sendSingleRequest` wholesale, so the busy-guard and its `try`/`finally` are executed by no test. The suite cannot detect the P0 bug above.
  **Recommended fix:** Stub at the `UssdNative` seam (or inject a send function into `UssdDialer`) so the guard stays under test; add a regression test asserting `sessionActive == false` after a timeout.
  **Priority:** P0.

- **Project:** djib-dial · **Area:** CI
  **Problem:** No `.github/` on any branch; zero workflow runs in repo history.
  **Recommended fix:** `flutter analyze` + `flutter test` on push and PR.
  **Priority:** P0.

- **Project:** djib-dial · **Area:** `UssdSession.runStreamed` error containment
  **Problem:** `classify` is called outside the `try`, and `start()`'s future is unawaited on `onListen`, so a throwing classifier leaves the controller open forever and `run()` never completes.
  **Recommended fix:** Move classification inside the `try`; attach a `catchError` to the `start()` invocation that calls `finish(...)` with `noResponse: true`.
  **Priority:** P1.

### Important

- **Project:** djib-dial · **Area:** `lib/src/native/ussd_native.dart:1`
  **Problem:** `import 'dart:io'` breaks web compilation and makes the `kIsWeb` guard at line 17 unreachable.
  **Recommended fix:** Use `defaultTargetPlatform` from the already-imported `foundation.dart`.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `android/build.gradle:4-20`
  **Problem:** Pins AGP/Kotlin in the plugin's own buildscript and mutates `rootProject.allprojects` from a subproject — deprecated on Gradle 8, an error on Gradle 9 / isolated projects.
  **Recommended fix:** Current Flutter plugin template: `plugins { }` DSL, no cross-project repository configuration.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `pubspec.yaml:21` vs `lib/src/overlay/ussd_guide.dart:57-65`
  **Problem:** Caret range `^0.5.0` on `flutter_overlay_window` while the code compensates for specific bugs in 0.5.x. A patch release fixing them inverts the workaround.
  **Recommended fix:** Pin the exact tested version; add a comment tying the pin to the workaround.
  **Priority:** P1.

- **Project:** djib-dial · **Area:** `lib/src/ussd_session.dart:124`
  **Problem:** Bare `catch (_)` flattens timeout, permission-denied, busy and platform failures into one `noResponse: true`, so consumers cannot give the user an accurate message.
  **Recommended fix:** Carry a `failureKind` enum on `UssdResult`; keep `noResponse` as the derived convenience flag.
  **Priority:** P2.

- **Project:** djib-dial · **Area:** `example/`
  **Problem:** No consumer, so the Kotlin plugin and overlay are never compiled.
  **Recommended fix:** Minimal example app; add it to the CI job so the Android half builds on every push.
  **Priority:** P1.

### Optional

- **Project:** djib-dial · **Area:** `lib/src/text_utils.dart:63-66` — comment documents an integer-part-empty branch the code does not implement; `'1,250'` parses to `1.25`. Align comment and code. **Priority:** P3.
- **Project:** djib-dial · **Area:** `lib/src/overlay/overlay_entry.dart:38-47` — `overlayListener` subscription never cancelled; `setState` without a `mounted` guard. **Priority:** P3.
- **Project:** djib-dial · **Area:** `lib/src/ussd_request.dart:18-23` — `UssdRequest.code('')` produces `'#'`; assert non-empty. **Priority:** P3.
- **Project:** djib-dial · **Area:** Packaging — no `LICENSE`, no `CHANGELOG.md`, no `repository:`, and `pubspec.yaml` `0.1.0` vs `android/build.gradle` `1.0.0`. **Priority:** P3.
- **Project:** djib-dial · **Area:** README §3 — note the Play Console implications of `CALL_PHONE` merging into every consuming app. **Priority:** P3.

---

## Missing Screens, Views, and User Flows

`djib_dial` is a package, not an app: it ships exactly one widget tree (the overlay card). The table below covers the user-facing surfaces the package owns or forces onto consumers.

| Project | Missing screen / flow | Current state | Required work | Priority |
|---|---|---|---|---|
| djib-dial | `example/` demo app | Does not exist | One screen: pick SIM, enter code, send, show `UssdResult`; wire `overlayMain` | P1 |
| djib-dial | Overlay loading state | Renders header + empty list until the first `shareData` (`overlay_entry.dart:32-33`) | Show a "Preparing…" line so the first 500ms is not a blank card | P2 |
| djib-dial | Overlay error state | None — failures are `debugPrint`-ed and the guide silently never appears | Leave as-is (documented as deliberate: the guide must never block dialing), but surface a bool from `UssdGuide.show` so the app can decide | P3 |
| djib-dial | Permission-request flow | `launchManualUssd` only *checks* `isPermitted()`; never calls `requestPermission()` | Document the required call order in the README integration contract | P2 |
| djib-dial | Busy/wedged recovery | No way to clear `_requestActive` once leaked | Covered by the P0 fix; consider exposing an explicit reset | P0 |
| djib-dial | SIM-selection flow | `getSimCards()` exists; no reference UI | Include in `example/` | P3 |

Detail, edit, settings, dashboard, auth and onboarding screens are all correctly **out of scope** per `PACKAGE_PLAN.md` §1 non-goals — the package ships mechanism, the app ships screens.

---

## Data, Persistence, and Sync Review

### djib-dial

**Current persistence state:** None, deliberately. `PACKAGE_PLAN.md` explicitly excludes storage, and the code honours it — no Hive, no `shared_preferences`, no files, no network calls beyond the telephony stack. The only state that outlives a call is `UssdDialer._requestActive` (in-memory, per instance) and `UssdGuide._autoClose` (a static `Timer?`).

**Main entities:** `UssdRequest`, `UssdResult`, `UssdOutcome`, `FlowStep`, `UssdProgress`, `SimInfo` — all immutable value types except `FlowStep`, which is mutated in place as the session advances.

**Missing entities:** None. The model is complete for the package's scope.

**Issues found:**
- `_requestActive` is the package's only stateful invariant, has no reset path, and is the subject of the P0 bug.
- `FlowStep` is mutated in place while being handed out inside `UssdProgress` (`ussd_session.dart:96`), so every emitted event shares the same `List<FlowStep>` instances. A consumer that stores an earlier `UssdProgress` to diff against a later one sees both mutate together. Low severity for a UI that renders the latest event, but it will surprise anyone who keeps history.
- `UssdGuide._autoClose` is static, so two dialers in one process share one timer. Correct given only one overlay window can exist, but it is an implicit coupling.

**Recommended changes:** Fix the leak (P0); consider emitting immutable `FlowStep` snapshots per event.

**Migration concerns:** None (no schema). Migrating `ussd_dj` onto the package is a code migration, not a data one — its Hive boxes are untouched by this boundary.

**Sync requirements:** None.

**Offline behavior:** Inherent — USSD is a carrier-channel operation with no internet dependency. Worth noting the package handles the offline case *better* than most: the manual fallback works with no data connection at all.

**Backup or export needs:** None.

**Risk level:** **Low** for data integrity, **High** for the single in-memory flag, purely because of the leak.

---

## UI and Design Implementation Review

### djib-dial

**UI status:** One widget tree, in `lib/src/overlay/overlay_entry.dart` — a white card with a title, a close cross, and one line per step, rendered inside a separate overlay isolate. It is consistent, deliberately plain, and well-reasoned: hard-coded colors (no app theme is reachable from the overlay isolate), no `SafeArea` (the window is already positioned below the status bar, and an inset would push the card out of the band), `MainAxisSize.min` throughout, and a `SingleChildScrollView` so a large system font scrolls instead of throwing an overflow error.

**Problems found:**
- **Never rendered by anything.** No `example/`, no widget tests over `_UssdGuideOverlayApp`, no device run in this repo. Every claim in the paragraph above is read from source, not observed. **[unverified]**
- **Window height is computed, not measured.** `windowHeightDp` = `(110 + 26 × steps).clamp(140, 260)` (`ussd_guide.dart:27-28`) assumes ~26dp per line at the default text scale. At a large accessibility text scale the lines grow but the window does not, so content scrolls inside a fixed band — degraded, not broken, but not adaptive either.
- **Accessibility.** The close `IconButton` has a `tooltip: 'Close'`; the step lines have no semantics labels, and every user-facing string in the overlay comes from the app except that hard-coded `'Close'` and the `'USSD guide'` default title (`overlay_entry.dart:32`) — two untranslatable strings in an otherwise fully app-supplied surface. For a French-primary product this is a visible gap.
- **Text overflow.** Step lines have no `maxLines`/`overflow`; a long app-supplied label wraps freely inside a fixed-height band, consuming the space of later steps.
- **Visual hierarchy.** Good — 14px semibold title over 13px steps, adequate contrast (`#10222B` and `#2C3E48` on white).
- **Component reuse / theme usage.** N/A by necessity; no theme exists in the overlay isolate.

**Recommended fixes:** Build `example/` and look at it on a device (P1); make `'Close'` and the default title constructor parameters so apps can localise them (P2); add `maxLines: 2` + ellipsis to step lines (P3); scale `windowHeightDp` by `textScaleFactor` (P3).

**Priority:** P2 overall — the UI is not what is holding this package back, but none of it has ever been seen running.

---

## Build, Dependencies, and Environment Review

| Project | Build status | Issue | Severity | Recommended fix |
|---|---|---|---|---|
| djib-dial (`main`) | Docs only — nothing to build | No code on the default branch 57 days after the implementation was written | High | Merge PR #2 after the fix pass |
| djib-dial (PR #2, Dart) | **Unknown [unverified]** | No toolchain here, no CI anywhere, zero workflow runs in repo history | High | Add `.github/workflows/ci.yml` (`flutter analyze` + `flutter test`) |
| djib-dial (PR #2, Android) | **Never built by anything** | No `example/`; `flutter test` runs Dart only, so `DjibDialPlugin.kt` has never been compiled | High | Scaffold `example/` and build it in CI |
| djib-dial (PR #2, web) | **Will fail to compile** | `import 'dart:io'` at `ussd_native.dart:1` breaks any consumer with a web target | Medium | Use `defaultTargetPlatform` instead |
| djib-dial (Gradle) | **Unknown [unverified]** | `buildscript` pins AGP 8.6.0 / Kotlin 2.1.0; `rootProject.allprojects` mutation is a Gradle 9 / isolated-projects error | Medium | Move to `plugins { }` DSL; drop the `allprojects` block |
| djib-dial (deps) | N/A | `flutter_overlay_window: ^0.5.0` is a caret range while the code works around 0.5.x bugs | Medium | Pin the exact tested version |
| djib-dial (packaging) | N/A | `pubspec.yaml` `0.1.0` vs `android/build.gradle` `1.0.0`; no `LICENSE`, no `CHANGELOG.md`, no `repository:` | Low | Align versions; add the missing files |
| ussd_dj | Not built this cycle | Leak inherited by `djib_dial` originates here and is live | High | Port the leak fix; verify with its existing test suite |

**Environment note:** the review container has Node, Ruby, Gradle 8.14.3 and Maven but **no Flutter or Dart SDK**. Every build-status row above is unverifiable from here — which is exactly why item 2 of Cross-Project Priorities is "add CI" rather than "run the tests".

---

## Weekly Completion Summary

| Project | Completed item | Type | Impact |
|---|---|---|---|
| djib-dial | *(nothing)* | — | **Zero commits, pushes, reviews, comments or check runs repo-wide in the 21 days since the 2026-08-23 report.** |

The only new output this cycle is analysis: the leak was traced from the package into the shipping `ussd_dj` app, and two previously unreported defects (the test-double blind spot and the classifier hang) were identified.

---

## Current Work in Progress

| Project | Item | Status | Next action | Risk |
|---|---|---|---|---|
| djib-dial | PR #2 — plugin implementation | Open 57 days, unchanged since it was opened, no reviews, no checks | Fix pass (leak, classifier, `dart:io`), add CI, then merge | High |
| djib-dial | PR #3 — 2026-08-03 Kanban report | Open 41 days, unmerged | Merge or close | Low |
| djib-dial | PR #4 — 2026-08-23 Kanban report | Open 21 days, unmerged | Merge or close | Low |
| ussd_dj | `_requestActive` leak | **Not yet opened as work** | Open a fix PR — this is a production bug | High |

Nothing is genuinely in flight. Every row above is queued, not moving.

---

## Carryover Items

| Project | Item | Reason for carryover | New target |
|---|---|---|---|
| djib-dial | Merge PR #2 | Third consecutive carry. No maintainer action for 57 days; now additionally gated on three defects that must be fixed first | 2026-09-20 |
| djib-dial | Add CI | Third consecutive carry. Ranked #2 in both prior reports; never started | 2026-09-20 |
| djib-dial | Adoption decision (consumer or park) | Third consecutive carry. Unchanged: no consumer, `ussd_dj` migration out of scope per `PACKAGE_PLAN.md` §9 | 2026-09-27 |
| djib-dial | `example/` app | Second carry. Blocked behind the merge decision that never happened | 2026-09-27 |
| djib-dial | Packaging polish (LICENSE, CHANGELOG, version) | Second carry. Correctly deprioritised behind correctness work both times | 2026-10-04 |

The pattern is the point: the same three items have topped the list for three cycles. Nothing here is blocked on difficulty — items 1 and 2 are hours of work. They are blocked on ownership.

---

## Planned Focus for Next Week

### ussd_dj

- **Focus item:** Fix the `_requestActive` leak in `lib/core/ussd/ussd_service.dart` and its two callers.
- **Reason:** It is a live production bug: one USSD timeout disables purchase and recharge for the rest of the process lifetime.
- **Expected outcome:** A merged PR with a regression test asserting the service is free after a timeout.
- **Risk:** Low. The change is localized and the repo already has a test suite to run it against.
- **Definition of done:** `sessionActive == false` after a simulated timeout, asserted by a test; existing suite still green; merged to `main`.

### djib-dial

- **Focus item:** Fix pass on PR #2 — leak, classifier containment, `dart:io` — plus CI.
- **Reason:** These three defects are what stand between the PR and a defensible merge. CI is what makes any future report able to say "verified".
- **Expected outcome:** PR #2 updated, CI green on it, merged to `main`.
- **Risk:** Medium. The leak fix changes where timeout ownership lives, which touches the `UssdSession` contract; the test doubles must be reworked in the same pass or the regression test is meaningless.
- **Definition of done:** `flutter analyze` clean and `flutter test` green **in CI** (not asserted); regression tests for the leak and the throwing classifier both present and passing; PR #2 merged; `main` finally contains the package.

- **Focus item:** Scaffold `example/`.
- **Reason:** The Kotlin plugin has never been compiled. Nothing about the native half is verified until this exists.
- **Expected outcome:** An example app that builds in CI and runs on a device.
- **Risk:** Medium — this is where the Gradle/AGP issues will surface, and they may surface loudly.
- **Definition of done:** `flutter build apk` succeeds from `example/` in CI; the overlay has been seen on a real device at least once.

---

## Recommended Kanban Updates

**Move to Done**

- *(nothing)* — no item completed this cycle. Recording an empty Done column is the honest signal; three cycles with an empty Done column is the finding.

**Move to In Progress**

- **Project:** ussd_dj · **Item:** `_requestActive` timeout-leak fix · **Reason:** Confirmed production defect with a known fix; highest user impact in the portfolio this cycle.
- **Project:** djib-dial · **Item:** PR #2 fix pass (leak + classifier containment + `dart:io`) · **Reason:** The three defects gating the merge are all identified with concrete fixes.
- **Project:** djib-dial · **Item:** CI workflow · **Reason:** Trivially small, unblocks verification of everything else, ranked top-3 for three cycles running.

**Move to Blocked**

- **Project:** djib-dial · **Item:** Merge PR #2 · **Blocker:** Three unfixed defects plus no CI to verify the merge.
- **Project:** djib-dial · **Item:** Gradle/AGP modernisation · **Blocker:** No `example/` to build against, so any change would be unverifiable.
- **Project:** djib-dial · **Item:** Device validation of the overlay · **Blocker:** No consumer app exists.

**Move to Ready**

- **Project:** djib-dial · **Item:** `example/` app scaffold · **Reason:** No dependency on the merge; can start immediately and would de-risk the merge.
- **Project:** djib-dial · **Item:** Pin `flutter_overlay_window` to the exact tested version · **Reason:** One-line change, removes a silent-breakage path.
- **Project:** djib-dial · **Item:** Packaging tidy (LICENSE, CHANGELOG, `repository:`, single version number) · **Reason:** Independent of every other item.

**Move to Parked**

- *(nothing yet)* — but if the adoption decision (Blocker 2) is not made by **2026-09-27**, park the repo explicitly rather than carrying it a fifth cycle. Parking is a legitimate outcome; drifting is not.

---

## Final Recommendations

**The most important thing to fix first:** The `_requestActive` timeout leak — **in `ussd_dj` first, because it is shipping to users there today**, then in `djib_dial`. This is the finding that changes the cycle's priorities: it is no longer a blemish on an unmerged PR, it is a production bug in a live app, reachable by the exact failure mode (a USSD timeout) that the 90-second timeout was written to handle. `Future.timeout` does not cancel what it wraps, and neither side of the channel has a timeout that actually frees the guard.

**Steps to get the project closer to release:**
1. Fix the leak in `ussd_dj`, with a regression test. Ship it.
2. Apply the same fix to PR #2, and rework the test doubles so the guard is actually under test — a fix the suite cannot verify is a fix on trust.
3. Contain the classifier: move `classify` inside the `try` and terminate the stream on any error escaping `start()`.
4. Replace `dart:io` with `defaultTargetPlatform`.
5. Add `.github/workflows/ci.yml`. This is the smallest item on the list and the one that retires "[unverified]" from every future report.
6. Merge PR #2 — `main` has been documentation-only for 57 days.
7. Scaffold `example/`, compile the Kotlin half for the first time, and look at the overlay on a device.
8. Then, and only then, the Gradle modernisation and packaging polish.

**The item carrying the highest risk:** Not any single defect, but the **verification vacuum**. A repo with 39 tests, zero CI runs in its entire history, and a native half that has never been compiled has no trustworthy quality signal at all. The leak is proof: 39 green tests would have stayed green with a production-breaking bug in the code, because the fakes override the very method that holds the bug. Fix the leak and you fix one bug; add CI and an `example/` and you find the next one before a user does.

**The decision most urgently required:** Where the leak fix lands (Blocker 1). Recommended: **patch `ussd_dj` immediately** for the users, apply the identical fix to PR #2 to keep the package honest, and schedule the migration separately. Do not let the package's stalled merge hold up a production fix.

**Recommended focus for the next 7 days:** One production patch and one fix pass. Get the `ussd_dj` leak fix merged; get PR #2's three defects fixed with CI green over them; merge PR #2. That is realistically two days of work and it converts djib-dial from a stalled repo with an unverifiable claim into a merged package with a passing pipeline. If none of that happens by **2026-09-27**, take Blocker 2's option (c) and park the repo explicitly — a fourth cycle of "should merge soon" costs more in credibility than an honest park.
