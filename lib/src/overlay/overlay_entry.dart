import 'package:flutter/material.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

/// Content of the overlay isolate (`flutter_overlay_window`): the floating
/// guide shown over the system USSD dialog during manual entry.
///
/// `flutter_overlay_window` resolves the `overlayMain` entrypoint in the
/// app's **root library** only, so each consuming app must wire it in its
/// own `main.dart`:
///
/// ```dart
/// @pragma('vm:entry-point')
/// void overlayMain() => runGuideOverlay();
/// ```
///
/// The plugin starts this second engine as soon as it attaches: the widget
/// must stay light and render cleanly without data (before the first
/// [FlutterOverlayWindow.shareData]).
@pragma('vm:entry-point')
void runGuideOverlay() {
  runApp(const _UssdGuideOverlayApp());
}

class _UssdGuideOverlayApp extends StatefulWidget {
  const _UssdGuideOverlayApp();

  @override
  State<_UssdGuideOverlayApp> createState() => _UssdGuideOverlayAppState();
}

class _UssdGuideOverlayAppState extends State<_UssdGuideOverlayApp> {
  String _title = 'USSD guide';
  List<String> _steps = const [];

  @override
  void initState() {
    super.initState();
    FlutterOverlayWindow.overlayListener.listen((message) {
      if (message is! Map) return;
      setState(() {
        _title = message['title']?.toString() ?? _title;
        _steps = [
          for (final step in (message['steps'] as List<dynamic>? ?? const []))
            step.toString(),
        ];
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Material(
        color: Colors.transparent,
        // No SafeArea: the overlay window is already positioned below the
        // status bar ([UssdGuide.show], startPosition), and an inset applied
        // inside the small band would push the card out of the visible area.
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: DecoratedBox(
            // Opaque white card, rounded corners, light shadow to stand out
            // from the USSD dialog.
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD5DBDF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 6, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _title,
                            style: const TextStyle(
                              color: Color(0xFF10222B),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      // Close cross at the top-right of the card.
                      const IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Close',
                        icon: Icon(Icons.close,
                            color: Color(0xFF5B6B73), size: 20),
                        onPressed: FlutterOverlayWindow.closeOverlay,
                      ),
                    ],
                  ),
                  // The overlay window has a fixed height fitted to the
                  // content: the list scrolls if a large font overflows it,
                  // rather than rendering an overflow error.
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final step in _steps)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, right: 8),
                              child: Text(
                                step,
                                style: const TextStyle(
                                  color: Color(0xFF2C3E48),
                                  fontSize: 13,
                                  height: 1.25,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
