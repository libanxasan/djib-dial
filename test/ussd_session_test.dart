import 'dart:async';

import 'package:djib_dial/djib_dial.dart';
import 'package:flutter_test/flutter_test.dart';

/// Replays a single canned response in place of the plugin; `null` simulates
/// a missing response, an exception simulates an interactive menu on the
/// operator side (the TelephonyManager API then fails with no text).
class FakeUssdDialer extends UssdDialer {
  FakeUssdDialer({this.response, this.throwOnRequest = false});

  final String? response;
  final bool throwOnRequest;
  String? lastCode;
  int? lastSubscriptionId;

  @override
  Future<String?> sendSingleRequest(
    String code, {
    required int subscriptionId,
  }) async {
    lastCode = code;
    lastSubscriptionId = subscriptionId;
    if (throwOnRequest) throw Exception('USSD_RETURN_FAILURE');
    return response;
  }
}

/// Never answers (timeout case).
class SilentUssdDialer extends UssdDialer {
  @override
  Future<String?> sendSingleRequest(
    String code, {
    required int subscriptionId,
  }) {
    return Completer<String?>().future;
  }
}

PatternClassifier _classifier() => PatternClassifier(
      failure: [RegExp('insuffisant|invalide|erreur')],
      success: [RegExp('felicitations|activ|succes')],
    );

UssdSession _session(UssdDialer dialer) =>
    UssdSession(dialer: dialer, classifier: _classifier());

const _request = UssdRequest(entryCode: '*164#', steps: ['1', '2', '*'], confirm: '1');
const _success = 'Félicitations, votre forfait Median a été activé.';

void main() {
  group('UssdSession.run', () {
    test('success response: outcome success with the operator text', () async {
      final dialer = FakeUssdDialer(response: _success);

      final result =
          await _session(dialer).run(_request, subscriptionId: 2);

      expect(dialer.lastCode, '*164*1*2*1#');
      expect(dialer.lastSubscriptionId, 2);
      expect(result.terminalCode, '*164*1*2*1#');
      expect(result.outcome, UssdOutcome.success);
      expect(result.rawResponse, _success);
      expect(result.noResponse, isFalse,
          reason: 'a manual fallback makes no sense after success');
    });

    test('operator refusal: failure, no manual fallback', () async {
      final dialer =
          FakeUssdDialer(response: 'Solde insuffisant pour cette opération.');

      final result =
          await _session(dialer).run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.failure);
      expect(result.rawResponse, contains('insuffisant'));
      expect(result.noResponse, isFalse,
          reason: 'explicit operator refusal: a manual fallback '
              'would achieve nothing');
    });

    test('unrecognized response: outcome unknown', () async {
      final dialer = FakeUssdDialer(response: 'Votre demande est en cours.');

      final result =
          await _session(dialer).run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.unknown);
      expect(result.rawResponse, 'Votre demande est en cours.');
      expect(result.noResponse, isFalse);
    });

    test('request rejected (interactive menu, network): failure with '
        'fallback', () async {
      final dialer = FakeUssdDialer(throwOnRequest: true);

      final result =
          await _session(dialer).run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.failure);
      expect(result.rawResponse, isNull);
      expect(result.noResponse, isTrue);
    });

    test('empty response: failure with fallback', () async {
      final dialer = FakeUssdDialer(response: '  ');

      final result =
          await _session(dialer).run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.failure);
      expect(result.noResponse, isTrue);
    });

    test('timeout without operator response', () async {
      final session = UssdSession(
        dialer: SilentUssdDialer(),
        classifier: _classifier(),
        timeout: const Duration(milliseconds: 50),
      );

      final result = await session.run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.failure);
      expect(result.noResponse, isTrue);
    });

    test('no classifier: any received text is unknown', () async {
      final session = UssdSession(dialer: FakeUssdDialer(response: _success));

      final result = await session.run(_request, subscriptionId: 0);

      expect(result.outcome, UssdOutcome.unknown);
      expect(result.rawResponse, _success);
    });

    test('voucher recharge: composed code and classified response', () async {
      final dialer = FakeUssdDialer(
          response: 'Recharge effectuée avec succès. '
              'Votre compte a été crédité de 1000 FDJ.');
      final session = UssdSession(dialer: dialer, classifier: _classifier());

      final result = await session.run(
        const UssdRequest(entryCode: '*166#', steps: ['12345678901234']),
        subscriptionId: 1,
      );

      expect(dialer.lastCode, '*166*12345678901234#');
      expect(dialer.lastSubscriptionId, 1);
      expect(result.outcome, UssdOutcome.success);
    });
  });

  group('UssdSession.runStreamed', () {
    test('success: all steps completed on the terminal event', () async {
      final dialer = FakeUssdDialer(response: _success);

      final events = await _session(dialer)
          .runStreamed(_request, subscriptionId: 2)
          .toList();

      final terminal = events.last;
      expect(terminal.isTerminal, isTrue);
      expect(terminal.result!.outcome, UssdOutcome.success);
      expect(
        terminal.steps.every((s) => s.status == FlowStepStatus.done),
        isTrue,
      );
      expect(terminal.steps.last.response, _success);
    });

    test('non-terminal events precede the result', () async {
      final dialer = FakeUssdDialer(response: _success);

      final events = await _session(dialer)
          .runStreamed(_request, subscriptionId: 0)
          .toList();

      expect(events.length, greaterThan(1));
      expect(events.first.isTerminal, isFalse);
    });

    test('failure: the running step is marked failed', () async {
      final dialer = FakeUssdDialer(throwOnRequest: true);

      final events = await _session(dialer)
          .runStreamed(_request, subscriptionId: 0)
          .toList();

      final terminal = events.last;
      expect(terminal.result!.outcome, UssdOutcome.failure);
      expect(terminal.result!.noResponse, isTrue);
      expect(
        terminal.steps.any((s) => s.status == FlowStepStatus.failed),
        isTrue,
      );
    });
  });
}
