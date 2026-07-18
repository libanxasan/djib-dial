import 'package:djib_dial/djib_dial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('window height fits the content, never full-screen', () {
    // An overlay window without an explicit height would be measured
    // full-screen by the plugin (FlutterView) and freeze the whole device
    // by swallowing every touch: the height must always stay a band.
    expect(UssdGuide.windowHeightDp(0), 140);
    expect(UssdGuide.windowHeightDp(2), 162);
    expect(UssdGuide.windowHeightDp(4), 214);
    expect(UssdGuide.windowHeightDp(50), 260,
        reason: 'capped even with an abnormally long guide');
  });

  test('guideStepsFromPath: bare digits without labelFor', () {
    expect(
      guideStepsFromPath(steps: ['2', '3'], confirm: '1'),
      ['2', '3', '1'],
    );
    expect(guideStepsFromPath(steps: ['2']), ['2']);
  });

  test('guideStepsFromPath: app-supplied labels', () {
    final lines = guideStepsFromPath(
      steps: ['2', '*'],
      confirm: '1',
      labelFor: (index, option) => switch (option) {
        '*' => 'next page',
        '1' when index == 2 => 'confirm',
        _ => 'option $index',
      },
    );
    expect(lines, ['2 : option 0', '* : next page', '1 : confirm']);
  });
}
