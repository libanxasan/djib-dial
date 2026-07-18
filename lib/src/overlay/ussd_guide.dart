import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

/// Floating guide shown over the system USSD dialog during manual entry
/// (fallback when the single-shot request fails). Wraps
/// `flutter_overlay_window`.
///
/// The content (white card + close cross) is rendered by the overlay
/// isolate ([runGuideOverlay]), which the app wires into its own
/// `overlayMain` entrypoint in `main.dart`.
class UssdGuide {
  UssdGuide._();

  /// Auto-close: a manual entry never takes more than a few minutes, the
  /// guide must not linger on screen afterwards.
  static const autoCloseAfter = Duration(minutes: 2);

  static Timer? _autoClose;

  /// Window height (dp — the plugin converts to pixels) fitted to the
  /// content: header + one line per step. Never full-screen: a full-height
  /// overlay window would swallow every touch on the screen and freeze the
  /// device (lesson learned from system_alert_window).
  @visibleForTesting
  static int windowHeightDp(int stepCount) =>
      (110 + 26 * stepCount).clamp(140, 260);

  static Future<bool> isPermitted() async {
    try {
      return await FlutterOverlayWindow.isPermissionGranted();
    } catch (e) {
      debugPrint('Unable to check the overlay permission: $e');
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await FlutterOverlayWindow.requestPermission() ?? false;
    } catch (e) {
      debugPrint('Unable to request the overlay permission: $e');
      return false;
    }
  }

  /// Shows the guide at the top of the screen (the USSD dialog occupies the
  /// center/bottom) then pushes the content to it. No-op if the permission
  /// is missing — the caller dials the code regardless.
  ///
  /// Caution inherited from the system_alert_window freeze: explicit height
  /// (a band, never full-screen) and [OverlayFlag.defaultFlag]
  /// (FLAG_NOT_FOCUSABLE: the window never takes keyboard focus; only
  /// touches inside the band reach it — the close cross stays clickable,
  /// the rest of the screen responds normally).
  ///
  /// Plugin 0.5.x quirks (verified in its sources, the window would
  /// otherwise be invisible):
  /// - at creation, `height` is applied in raw **physical pixels** (only
  ///   resize/move convert dp) → dp→px conversion here;
  /// - without `startPosition`, the service shifts the window up by the
  ///   status-bar height re-converted dp→px (double conversion): the band
  ///   leaves the screen through the top → explicit position below the
  ///   status bar.
  static Future<void> show({
    required String title,
    required List<String> steps,
  }) async {
    try {
      if (await FlutterOverlayWindow.isActive()) {
        await FlutterOverlayWindow.closeOverlay();
      }
      final devicePixelRatio =
          PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 2.0;
      final heightPx =
          (windowHeightDp(steps.length) * devicePixelRatio).ceil();
      await FlutterOverlayWindow.showOverlay(
        height: heightPx,
        width: WindowSize.matchParent,
        alignment: OverlayAlignment.topCenter,
        flag: OverlayFlag.defaultFlag,
        enableDrag: true,
        positionGravity: PositionGravity.none,
        overlayTitle: title,
        overlayContent: steps.join(' · '),
        visibility: NotificationVisibility.visibilityPublic,
        // y in dp (converted by moveOverlay): below the status bar.
        startPosition: const OverlayPosition(0, 36),
      );
      final payload = {'title': title, 'steps': steps};
      await FlutterOverlayWindow.shareData(payload);
      // Deferred resend in case the overlay isolate was not yet listening
      // at the first send (idempotent on the overlay side).
      unawaited(Future<void>.delayed(const Duration(milliseconds: 500))
          .then((_) => FlutterOverlayWindow.shareData(payload)));
      _autoClose?.cancel();
      _autoClose = Timer(autoCloseAfter, close);
    } catch (e) {
      // The guide is a comfort: its failure must never block manual dialing.
      debugPrint('Unable to show the floating guide: $e');
    }
  }

  static Future<void> close() async {
    _autoClose?.cancel();
    _autoClose = null;
    try {
      await FlutterOverlayWindow.closeOverlay();
    } catch (e) {
      debugPrint('Unable to close the floating guide: $e');
    }
  }
}
