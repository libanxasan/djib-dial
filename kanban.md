# Weekly Engineering Kanban Report — djib-dial

**Repo (deep review this cycle):** `libanxasan/djib-dial` · **Report date:** 2026-08-03 · **Report branch:** `Claude/Kanban-report-2026-08-03`
**Reviewed head:** `main` @ `521f81f` ("Merge #1 — PACKAGE_PLAN.md + README") · last `main` activity **2026-07-18**
**Also reviewed:** open PR #2 (`claude/djib-dial-plan-impl-g6jfki`, +1556/-6, 23 files, `mergeable_state: clean`) — the actual package implementation.

**Selection rule applied:** *Oldest-modified project with no Kanban report on `main` or in any open PR.* Reports already exist (merged on `main`) for `pHarmaDjib` (07-13), `pHarmaDjib_Next` (07-12), `Airness_next` (07-09), `airness` (07-10), `PointS` (07-11), `djibVPN` (07-08) and `myDrive` (07-18); open Kanban PRs already exist for `automotivate` (#12, 07-20), `djibouti-motors` (#100, 07-16), `ussd_dj` (#10, 07-19), `PointS_portal` (#5, 07-21), `red-sea-news` (#183, 07-15) and `drivio` (#3, 08-03, last run's pick). Among the repos with **no** report anywhere — `BoutiSign` (last push 07-29), `djib-dial` (**07-18**), `kyoto` (08-01), `shax_game` (07-31) — `djib-dial` is the oldest-modified → **selected this week**. It differs from last run's pick (`drivio`).

---

## Executive Summary

- **Active projects:** 17 repos in the portfolio. **djib-dial** is the only one deep-reviewed this cycle; the rest are listed for portfolio context only.
- **Overall portfolio status:** Not assessed portfolio-wide this week (single-project deep dive by design, per the standing selection rule).
- **Completed this week:** No new commits landed during the review window — `main` has been static since 2026-07-18. This week's deliverable is this audit; the substantive engineering work (the entire plugin) sits unmerged in draft-adjacent PR #2, authored the same day `main` was last touched.
- **Work currently in progress:** PR #2 — a complete, self-contained implementation of the `djib_dial` Flutter plugin (dial core, request composer, session runner, classifier, text utils, manual-fallback overlay, native Kotlin plugin, 38 unit tests). It is **not a draft**, has **zero merge conflicts**, and has sat open, untouched, for over two weeks.
- **Main blockers:** (1) **No CI** — zero GitHub Actions workflows in the repo, so "38 tests passing, `flutter analyze` clean" (claimed in the PR body/commit message) is **self-reported, not independently verified**; (2) **No consumer** — the package is not wired into any app (not even its own source app, `ussd_dj`), so none of this code has run inside a real Flutter engine, only under `flutter_test` with fake dialers; (3) the native Kotlin plugin and the overlay module (both platform-channel-dependent) have **zero device or instrumentation testing**.
- **Highest-risk item:** Merging or shipping the overlay module (`UssdGuide`/`flutter_overlay_window`) without a physical-device smoke test. The code contains detailed, hard-won workarounds for plugin-specific rendering bugs (dp/px conversion, position drift) that were presumably validated once in `ussd_dj` — but nothing here re-verifies they still hold in this repackaged form.
- **Next release target:** No release process exists (`publish_to: none`, no version tag, no CHANGELOG). Realistic next milestone is "PR #2 merged + adopted by one real app" — achievable in under a day of focused work once the CI and device-check gaps below are closed.
- **Key decision required:** Is `djib_dial` meant to be adopted by `ussd_dj` now, kept as a dormant extraction for a future app, or abandoned? The `PACKAGE_PLAN.md` explicitly marks `ussd_dj` migration "not part of this plan," which means the package currently has **no consumer and no path to one** unless someone makes that call.
- **Recommended focus for next week:** Merge PR #2 (it's clean and well-tested), add a minimal CI workflow (`flutter analyze` + `flutter test`), then decide and execute on adoption — either wire it into `ussd_dj` or build the `example/` app the plan already calls out as optional.

---

## Portfolio Kanban Snapshot

Counts below reflect **djib-dial only** (the reviewed project this cycle). Other repos are un-triaged here; see their own Kanban reports/PRs for detail.

| Status | Count | Notes |
|---|---|---|
| Inbox | 2 | CI workflow; adoption decision (ussd_dj vs. standalone vs. example app) |
| Ready | 1 | Merge PR #2 (clean, tested, no blockers) |
| In Progress | 0 | Nothing mid-flight beyond the stalled PR |
| Review / Testing | 2 | PR #2 needs a maintainer review pass; overlay module needs a physical-device check |
| Blocked | 1 | Real-world validation blocked on there being no consuming app / example |
| Done | 1 | Plugin implementation authored, self-tested, pushed (PR #2) |
| Parked | 0 | — |

---

## Project Status

### 1. djib-dial (`djib_dial`)

**Current state:**

`main` currently contains **only planning documents** — `PACKAGE_PLAN.md` (a thorough 260-line architecture/extraction spec) and a README that describes an API that doesn't exist yet in `main` ("Status: planning stage — no package code yet"). The actual code lives entirely in **open PR #2**, which implements the plan almost line-for-line: a small, well-factored Flutter plugin that lets a Flutter app declare a USSD interaction (`entryCode` + menu `steps` + `confirm`), compile it into a single terminal code, send it once via `TelephonyManager`, classify the operator's reply, and — if nothing usable comes back — fall back to opening the system dialer with a floating on-screen guide.

The design directly reflects one hard platform constraint, documented and honored consistently through the code: Android's `TelephonyManager.sendUssdRequest` only returns text for a **session-closing** response, so the package **never** navigates live menus — it only ever composes and sends one final code. That constraint shapes `UssdRequest.terminalCode`, the "no live menu navigation" callouts in the README/plan, and the `noResponse` flag on `UssdResult` that exists specifically to distinguish "no usable response, a manual fallback would help" from "explicit refusal, a fallback is pointless."

This is a **package with no consumer**. It was extracted from `ussd_dj` (a sibling app in this portfolio, reviewed separately — see its own Kanban report, PR #10) to be reusable, but the plan explicitly defers "refactor `ussd_dj` to consume `djib_dial`" as future, out-of-scope work. No other app in the portfolio references it either. As it stands, `djib_dial` is a complete, tested, but entirely unused library.

**Completed:**

- `PACKAGE_PLAN.md` — merged to `main` (PR #1): full architecture, public API surface, an explicit extraction map (`ussd_dj` source file → package file), the app-integration contract, and open questions for build time. Notably thorough for a planning document — this materially de-risked the implementation that followed.
- **PR #2 — the full plugin implementation** (authored the same day, 23 files, +1556/-6):
  - **Dial core** — `UssdDialer` (`lib/src/ussd_dialer.dart`): `sendSingleRequest`, `dialUssd`, `getSimCards`, one-at-a-time guard via `UssdBusyException`. Designed to be subclassed in tests (`sendSingleRequest` is overridable).
  - **Native plugin** — `DjibDialPlugin.kt`: ports `ussd_dj`'s native `TelephonyManager` / `SubscriptionManager` code under a renamed namespace (`com.libanxasan.djib_dial`) and channel (`djib_dial`), preserving all documented error codes (`USSD_FAILED`, `UNSUPPORTED_API`, `PERMISSION_DENIED`, `INVALID_ARGUMENT`, `DIAL_ERROR`, `USSD_ERROR`, `SIM_ERROR`) and guarding against a double `MethodChannel` reply.
  - **Request composer** — `UssdRequest.terminalCode`: entry code + steps + confirm → one terminal code, with `directCodeOverride` precedence and configurable pagination-marker stripping. Covered by 7 focused unit tests including the override and no-steps edge cases.
  - **Session runner** — `UssdSession.run` / `.runStreamed`: composes, sends (with timeout), classifies, and emits step-by-step `UssdProgress` for UI. Timeouts, platform exceptions, and empty responses all correctly collapse to `outcome: failure, noResponse: true` — this three-way branch is exercised by 9 session tests including a real `Duration`-based timeout test and a voucher-style (steps-without-confirm) case.
  - **Classification** — `UssdOutcome` + `PatternClassifier`, failure-first priority (an "activation" match inside an explicit refusal message correctly resolves to `failure`, tested explicitly), pluggable normalizer.
  - **Text utilities** — `normalizeUssdText` (diacritic fold + nav-line stripping, both overridable) and `parseFlexibleNumber` (handles French/EU `1 250,50` / `1.250,50` styles, plus stray trailing punctuation).
  - **Manual-fallback overlay** — `UssdGuide` + `runGuideOverlay` + `guideStepsFromPath`, wrapping `flutter_overlay_window` with real documented lessons (never full-screen — a full-height overlay swallows all touches and freezes the device; explicit `startPosition` to counter the plugin's own dp/px double-conversion bug; `FLAG_NOT_FOCUSABLE`; a 2-minute auto-close timer; a deferred re-send in case the overlay isolate wasn't listening yet).
  - **38 unit tests** across 5 test files, all against fakes (`FakeUssdDialer`, `SilentUssdDialer`) — no platform channel involved. Commit message claims a run of `flutter test`/`flutter analyze` on Flutter 3.32.5, all green — **unverified by this review** (no Flutter toolchain available, and no CI ran it either).

**In progress:**

- PR #2 itself — open, not draft, `mergeable_state: clean`, zero review comments, zero CI checks (`get_check_runs` returns 0). It has been sitting exactly as pushed since 2026-07-18 with no follow-up activity.

**Missing / left to be done:**

- **CI.** No `.github/workflows` exist at all (`total_count: 0` workflows). There is nothing enforcing that `flutter analyze`/`flutter test` actually pass on this repo, on any branch, ever.
- **A consumer.** No `example/` app (mentioned as optional in the plan, never built) and no app in the portfolio depends on `djib_dial` yet. Every line of platform-channel and overlay code has run precisely zero times against a real Android device or emulator.
- **Device/instrumentation testing** for `DjibDialPlugin.kt` (Kotlin, zero test files under `android/`) and for the overlay's documented dp/px workaround — both are asserted-correct by comment, not verified by this repo's own test suite.
- **Packaging polish**, if this is ever meant to be shared more broadly than a private git dependency: no `LICENSE`, no `CHANGELOG.md`, no `example/`, `version: 0.1.0` in `pubspec.yaml` vs. `version = "1.0.0"` in `android/build.gradle` (inconsistent, though harmless while `publish_to: none`).
- **Adoption of the retained decisions** in `PACKAGE_PLAN.md` §10 ("Open questions"): whether to expose `runStreamed` (already shipped, so this is answered), and whether to keep French-only `normalizeUssdText` defaults or broaden them (currently overridable, which is a reasonable v1 answer already implemented).

**Blocked:**

- **Real-world validation is blocked on there being nothing to validate it in.** Without an `example/` app or a migrated `ussd_dj`, the overlay's Android-version-specific quirks and the native plugin's SIM/USSD calls cannot be exercised outside unit tests with fakes.
- **Merge is not technically blocked** (`mergeable_state: clean`, no conflicts) — it is blocked only by inaction; nothing in the code or CI is stopping it.

**Codebase observations:**

- **Architecture:** Clean ports-and-adapters shape for a plugin this size — `ussd_dialer` (native boundary), `ussd_request` (pure data → code compiler), `ussd_session` (orchestration), `classifier` (pluggable strategy), `text_utils` (pure functions), `overlay/*` (isolated UI concern). Each module is independently testable, and the tests reflect that.
- **File/folder structure:** Matches `PACKAGE_PLAN.md`'s proposed layout exactly — planning-to-implementation fidelity is unusually high here.
- **State management:** N/A — this is a plugin, not an app. `UssdSession.runStreamed` uses a plain `StreamController` with manual step-status tracking; correct and simple for the scope.
- **Routing/navigation:** N/A (plugin).
- **UI consistency:** The one UI surface — the overlay guide card (`overlay_entry.dart`) — is small, self-contained, and matches the plan's description; no design-system dependency, appropriate for a floating system overlay.
- **Persistence:** None, by design — the package is stateless (no Hive/shared_preferences), consistent with "mechanism, not content."
- **Domain model quality:** `UssdRequest`, `UssdResult`, `UssdOutcome`, `FlowStep` are small, immutable, well-named value types. `UssdRequest.code()` (pre-composed constructor) is a nice escape hatch for operators whose numbering doesn't fit the compositional model.
- **Service layer quality:** `UssdDialer`/`UssdNative` split (public subclassable surface vs. internal channel facade) is exactly the shape you want for testability — confirmed by how easily `FakeUssdDialer`/`SilentUssdDialer` plug into the test suite without touching platform channels.
- **Error handling:** Deliberate and specific — `UssdNative._ensureAndroid()` converts a platform mismatch into a clear `UnsupportedError` instead of a raw `MissingPluginException`; the Kotlin side maps every failure path to a named error code; the session runner correctly collapses "timeout," "platform exception," and "empty string" into one `noResponse: true` signal rather than leaking three different failure shapes to callers.
- **Testability:** The strongest part of this codebase. 38 tests, each targeting one seam (composer, classifier priority, session outcome matrix, text normalization, overlay window-height clamping) with no mocking framework needed — plain subclassing. The gap is entirely on the **native/platform side**, which has zero coverage of any kind (expected for a Kotlin `MethodChannel` handler, but worth flagging since it's the part most likely to break silently).
- **Build/dependency issues:** `flutter_overlay_window: ^0.5.0` is the only runtime dependency, and it's the one place the plan itself documents needing careful, version-specific workarounds — a version bump there is the single most likely thing to silently break the overlay. AGP 8.6 / Kotlin 2.1 / compileSdk 35 / minSdk 21 are current and reasonable (contrast with `djibVPN`'s bleeding-edge AGP 9.2.1/Gradle 9.5.1 in this same portfolio — `djib-dial`'s toolchain choices are safer).
- **Performance risks:** None material — this is a request/response plugin with no polling loops or background work.
- **Security/data integrity:** No secrets, no network calls beyond the OS telephony/USSD APIs, no persisted data. The Kotlin plugin correctly scopes `TelephonyManager.createForSubscriptionId` to the caller-supplied SIM rather than always using the default, which matters on dual-SIM devices.

**Next actions (priority order):**

1. Merge PR #2 — it is clean, self-contained, and well-tested; there is no reason for a 2-week-old, conflict-free, non-draft PR to keep sitting idle.
2. Add a GitHub Actions workflow running `flutter analyze` + `flutter test` on push/PR — right now "38 tests passing" is a claim in a commit message, not a verified fact.
3. Decide adoption path (see Blockers Requiring Decision below) and act on it — either build the `example/` app or start the `ussd_dj` migration, so the platform-channel and overlay code gets exercised on a real device at least once.
4. Reconcile the `pubspec.yaml` (`0.1.0`) vs. `android/build.gradle` (`1.0.0`) version mismatch before anyone starts depending on a semantic version.
5. If broader reuse (beyond this org) is ever intended, add `LICENSE` and `CHANGELOG.md`.

**Risk:** **Low-Medium.** The code itself is small, clean, and unusually well-tested for its size — there is very little here that looks likely to be *wrong*. The risk is entirely process-level: no CI to catch a regression, no consumer to catch an integration bug, and a genuinely tricky overlay module whose correctness rests on comments describing bugs in a third-party plugin that have never been re-verified in this repackaged form.

**Release readiness:** **Not applicable / Internally testable at best.** There is no release process (`publish_to: none`, no tags, no CHANGELOG) and, more importantly, no app that ships it — "release readiness" for a library means "ready to be depended on," and that gate is CI + at least one real integration, neither of which exists yet.

---

## Cross-Project Priorities

> Scope note: only `djib-dial` was audited in depth this cycle; portfolio-wide prioritization is limited to what this review surfaced plus what is already on record in sibling repos' own Kanban PRs (`automotivate` #12, `djibouti-motors` #100, `ussd_dj` #10, `PointS_portal` #5, `red-sea-news` #183, `drivio` #3).

1. **Merge PR #2 — the entire `djib_dial` implementation is sitting outside `main`**
   Project: djib-dial
   Reason: `main` currently only has planning docs; all real code is in a clean, tested, non-draft PR that has been idle for two weeks.
   Impact: Zero risk to merge, real cost to keep deferring — the package cannot be adopted by anything while it isn't on `main`.
   Recommended action: Review and merge PR #2 this cycle.

2. **No CI anywhere in this repo**
   Project: djib-dial
   Reason: 0 GitHub Actions workflows; "tests pass" is currently only a claim in a commit message.
   Impact: A future change could silently break the composer, classifier, or session logic with nothing catching it before it reaches a consuming app.
   Recommended action: Add a minimal `flutter analyze && flutter test` workflow gating PRs.

3. **The package has no consumer — adoption path undecided**
   Project: djib-dial
   Reason: `PACKAGE_PLAN.md` explicitly defers `ussd_dj` migration as out of scope; no `example/` app was built either.
   Impact: The native plugin and overlay module (the two riskiest, least-tested parts) have never run against a real device; the extraction's value is entirely unrealized until something depends on it.
   Recommended action: Pick one — migrate `ussd_dj` to consume it, or stand up the `example/` app — and schedule it.

---

## Blockers Requiring Decision

- **Project:** djib-dial
  **Decision required:** What consumes `djib_dial`, and when?
  **Options:** (a) migrate `ussd_dj` to depend on it now, retiring its in-app `packages/ussd_native` + `lib/core/ussd/*`; (b) build the optional `example/` app first as a low-risk integration smoke test; (c) leave it as a dormant, unconsumed extraction for a hypothetical future app.
  **Recommended option:** (b) first — a small `example/` app is the fastest way to get the overlay and native plugin in front of a real device without touching `ussd_dj`'s production code — then (a) as a deliberate follow-up once the package has proven itself.
  **Impact if delayed:** The package accumulates bit-rot (dependency drift on `flutter_overlay_window`, Flutter/AGP version skew) without ever having been run for real, and the extraction effort (`ussd_dj` → `djib_dial`) yields no value.
  **Owner:** Project owner.
  **Deadline:** Before the next cycle's review, so it isn't still "planned, unconsumed" a month from now.

- **Project:** djib-dial
  **Decision required:** Is CI worth adding to a private, `publish_to: none`, single-maintainer plugin repo?
  **Options:** (a) add a lightweight GitHub Actions workflow now (cheap, catches regressions early); (b) skip CI and rely on manual `flutter test` runs before each merge.
  **Recommended option:** (a) — the cost is minutes of setup and the repo already has a real, meaningful test suite (38 tests) that deserves to run automatically.
  **Impact if delayed:** Any regression introduced by a future change (e.g. bumping `flutter_overlay_window`) ships silently until someone happens to run the tests by hand.
  **Owner:** Project owner.
  **Deadline:** Alongside merging PR #2.

---

## Technical Debt and Refactor Candidates

### Critical

- None. This is a small, young, well-tested codebase; nothing here rises to build-breaking or data-corrupting severity.

### Important

- **Project:** djib-dial | **Area:** CI/CD | **Problem:** No automated `flutter analyze`/`flutter test` gate — correctness claims in commit messages are unverified. | **Recommended fix:** Add a GitHub Actions workflow. | **Priority:** Important.
- **Project:** djib-dial | **Area:** Integration testing | **Problem:** Native Kotlin plugin and overlay module have zero device/instrumentation coverage; only Dart-level fakes are tested. | **Recommended fix:** Build the `example/` app from the plan and manually verify SIM listing, single-shot USSD send, and the overlay guide on at least one physical Android device. | **Priority:** Important.

### Optional

- **Project:** djib-dial | **Area:** Versioning | **Problem:** `pubspec.yaml` (`0.1.0`) and `android/build.gradle` (`1.0.0`) disagree on version. | **Recommended fix:** Pick one scheme and sync both files. | **Priority:** Optional.
- **Project:** djib-dial | **Area:** Packaging | **Problem:** No `LICENSE`, no `CHANGELOG.md` — fine for a private git dependency, a gap if ever shared more broadly. | **Recommended fix:** Add both if distribution scope ever expands beyond this org. | **Priority:** Optional.

---

## Missing Screens, Views, and User Flows

Not applicable in the traditional sense — `djib-dial` is a headless Flutter plugin with a single, minimal UI surface (the overlay guide card).

| Project | Missing screen / flow | Current state | Required work | Priority |
|---|---|---|---|---|
| djib-dial | `example/` demo app | Not built (called "optional" in the plan) | A minimal screen exercising `UssdSession.run` + the manual-fallback overlay | High |
| djib-dial | Overlay guide device verification | Code + unit tests exist; no device run performed | Manual smoke test on a physical Android device across a couple of OS versions | High |

---

## Data, Persistence, and Sync Review

### djib-dial

**Current persistence state:** None. The package is intentionally stateless — no Hive, no `shared_preferences`, no database. All "state" is either an in-memory `_requestActive` guard (`UssdDialer`) or ephemeral `StreamController` progress (`UssdSession`).

**Issues found:** None — this is correct for the package's stated scope ("mechanism, not content"; storage explicitly listed as a non-goal in `PACKAGE_PLAN.md` §1).

**Recommended changes:** None needed at this scope. If a future consumer needs to persist `UssdRequest`/`UssdResult` history, that belongs in the consuming app, not the package.

**Risk level:** None.

---

## UI and Design Implementation Review

### djib-dial

**UI status:** One UI surface: the floating overlay guide (`overlay_entry.dart`) — a small, opaque white card with a title, step list, and close button, rendered in a second Flutter engine via `flutter_overlay_window`. No design-system dependency (appropriate — this renders over arbitrary host apps, so a neutral, self-contained look is the right call).

**Problems found:**
- Colors are inline hex literals (`0xFF10222B`, `0xFFD5DBDF`, etc.) rather than named constants — minor, given there are only a handful and the file is short.
- The card has never been visually verified on a device; the height-clamping logic (`windowHeightDp`) is unit-tested for its *numbers*, but not for how it actually renders.

**Recommended fixes:** Low priority given the file's small size; worth a naming pass only if the overlay grows more visual states. The real priority is the device verification noted above, not the styling.

**Priority:** Low (styling), High (device verification — tracked above under Missing Screens/Blockers).

---

## Build, Dependencies, and Environment Review

| Project | Build status | Issue | Severity | Recommended fix |
|---|---|---|---|---|
| djib-dial | **Unverified** — no CI, no Flutter toolchain in this review environment | "38 tests passing, `flutter analyze` clean" is a commit-message claim, not an independently confirmed fact | Medium | Add CI; run `flutter test`/`flutter analyze` before every merge |
| djib-dial | Plugin structurally sound (AGP 8.6, Kotlin 2.1, compileSdk 35, minSdk 21 — all current, no bleeding-edge risk) | None found | — | — |
| djib-dial | Single runtime dependency (`flutter_overlay_window: ^0.5.0`) carries documented, version-specific workarounds | A minor-version bump could silently reintroduce the dp/px or full-screen-freeze bugs the code works around | Medium | Pin tightly or add a regression check before bumping |
| djib-dial | Version mismatch: `pubspec.yaml` 0.1.0 vs. `android/build.gradle` 1.0.0 | Harmless today (`publish_to: none`), confusing once anyone depends on a version | Low | Sync both to one scheme |

---

## Weekly Completion Summary

| Project | Completed item | Type | Impact |
|---|---|---|---|
| djib-dial | Code-level engineering audit (this report) | Documentation | Establishes baseline status and a concrete adoption decision point |

> No feature code moved to Done during the review window itself; the substantive work (the full plugin, PR #2) was authored on 2026-07-18 and has been idle since — it predates this cycle but remains unmerged.

---

## Current Work in Progress

| Project | Item | Status | Next action | Risk |
|---|---|---|---|---|
| djib-dial | PR #2 — full `djib_dial` plugin implementation | Open, clean, untouched for 2+ weeks | Review and merge | Low-Medium |

---

## Carryover Items

| Project | Item | Reason for carryover | New target |
|---|---|---|---|
| djib-dial | Merge PR #2 | No maintainer action taken since it was opened | Next cycle |
| djib-dial | CI workflow | Never started | Alongside PR #2 merge |
| djib-dial | Device verification / `example/` app | Never started; blocked on nothing but prioritization | Next cycle |

---

## Planned Focus for Next Week

### djib-dial

- **Focus item:** Merge PR #2 and add a CI workflow.
- **Reason:** The implementation is done and tested; the only thing standing between it and `main` is a review pass, and nothing currently guards against regressions once it lands.
- **Expected outcome:** `main` has the real `djib_dial` package, and future changes are gated by an automated `flutter analyze` + `flutter test` run.
- **Risk:** Low — the PR is conflict-free and self-contained.
- **Definition of done:** PR #2 merged to `main`; a `.github/workflows` file runs analyze+test on push/PR and is green.

- **Focus item:** Stand up the `example/` app and manually verify the overlay + native plugin on a physical Android device.
- **Reason:** This is the only untested surface in an otherwise well-tested codebase, and it's also the riskiest (platform-channel + third-party overlay plugin quirks).
- **Expected outcome:** Confirmed real-device behavior for `sendSingleRequest`, `getSimCards`, and the floating guide across at least one Android version.
- **Risk:** Medium — device-specific overlay behavior (the documented dp/px bug) may not reproduce exactly as written.
- **Definition of done:** A minimal example app runs `UssdSession.run` against a real SIM and shows the manual-fallback guide on request, on a physical device.

---

## Recommended Kanban Updates

### Move to Done
- **Project:** djib-dial | **Item:** `djib_dial` plugin implementation (dial core, engine, classifier, text utils, overlay, native plugin, 38 tests) | **Reason:** Code-complete and pushed in PR #2; reviewed in depth this cycle.

### Move to In Progress
- **Project:** djib-dial | **Item:** PR #2 review and merge | **Reason:** Now the top priority — nothing else can proceed while the package isn't on `main`.

### Move to Blocked
- **Project:** djib-dial | **Item:** Native plugin / overlay device verification | **Blocker:** No `example/` app and no consuming app exist yet to run it against real hardware.

### Move to Ready
- **Project:** djib-dial | **Item:** Add CI workflow (`flutter analyze` + `flutter test`) | **Reason:** Well-understood, no decision needed, cheap to add.

### Move to Parked
- **Project:** djib-dial | **Item:** `ussd_dj` migration to consume `djib_dial` | **Reason:** Explicitly out of scope per `PACKAGE_PLAN.md`; revisit only after the package has a proven, device-verified track record via the `example/` app.

---

## Final Recommendations

- **Most important thing to fix first:** Merge PR #2. It is clean, tested, and has been sitting idle for two weeks for no evident reason — there is no code-quality blocker here, only inaction.
- **Steps to get closer to release-worthy (i.e., safely depend-on-able):** (1) merge PR #2; (2) add a CI workflow so "tests pass" stops being a commit-message claim; (3) build the `example/` app and run it on a real device to validate the native plugin and overlay; (4) only then consider migrating `ussd_dj` or any other app onto it.
- **Highest-risk item:** The overlay module (`UssdGuide`) — its correctness depends on documented workarounds for a third-party plugin's rendering quirks that have never been re-verified in this repackaged form, on a real device.
- **Most urgently required decision:** What (if anything) is meant to consume `djib_dial`, and on what timeline — without an answer, this is a well-built package that will simply sit unused.
- **Recommended focus for the next 7 days:** Merge PR #2 → add CI → build the `example/` app and do one real-device pass. That converts a complete-but-unverified, unconsumed extraction into an actually trustworthy, reusable package.
