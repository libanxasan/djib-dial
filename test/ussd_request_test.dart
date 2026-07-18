import 'package:djib_dial/djib_dial.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UssdRequest.terminalCode', () {
    test('derives the terminal code from entry + steps + confirm', () {
      const request = UssdRequest(
        entryCode: '*164#',
        steps: ['2', '3'],
        confirm: '1',
      );
      expect(request.terminalCode, '*164*2*3*1#');
    });

    test('pagination marker "*" is stripped from the steps', () {
      // Real combo plan: the description is paginated in an interactive
      // session, so the menu path carries a "*" next-page entry — it has no
      // equivalent in a composed code and must be ignored.
      const request = UssdRequest(
        entryCode: '*164#',
        steps: ['1', '2', '*'],
        confirm: '1',
      );
      expect(request.terminalCode, '*164*1*2*1#');
    });

    test('custom pagination marker', () {
      const request = UssdRequest(
        entryCode: '*164#',
        steps: ['1', '>', '2'],
        confirm: '1',
        paginationMarker: '>',
      );
      expect(request.terminalCode, '*164*1*2*1#');
    });

    test('directCodeOverride wins over the derived code', () {
      const request = UssdRequest(
        entryCode: '*164#',
        steps: ['1', '2'],
        confirm: '1',
        directCodeOverride: '*164*9*2*1#',
      );
      expect(request.terminalCode, '*164*9*2*1#');
    });

    test('voucher-style recharge: steps without confirm', () {
      const request =
          UssdRequest(entryCode: '*166#', steps: ['12345678901234']);
      expect(request.terminalCode, '*166*12345678901234#');
    });

    test('no steps and no confirm: entry code sent as-is', () {
      expect(const UssdRequest(entryCode: '*168#').terminalCode, '*168#');
      expect(const UssdRequest(entryCode: '*168').terminalCode, '*168#');
    });

    test('UssdRequest.code uses the pre-composed code untouched', () {
      expect(const UssdRequest.code('*164*2*3*1#').terminalCode,
          '*164*2*3*1#');
    });
  });
}
