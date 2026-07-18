import 'dart:async';

import 'classifier.dart';
import 'ussd_dialer.dart';
import 'ussd_request.dart';

enum FlowStepStatus { pending, running, done, failed }

/// One UI-visible step of a session run ("Sending *164*2*3*1#", "Result").
class FlowStep {
  FlowStep(this.label);

  final String label;
  FlowStepStatus status = FlowStepStatus.pending;
  String? response;
}

/// Outcome of a [UssdSession] run.
class UssdResult {
  const UssdResult({
    required this.terminalCode,
    required this.outcome,
    this.rawResponse,
    this.noResponse = false,
  });

  /// The code that was actually dialed.
  final String terminalCode;

  /// The operator's terminal text, when one came back.
  final String? rawResponse;

  final UssdOutcome outcome;

  /// True when the failure happened without a usable operator response
  /// (interactive menu, network, timeout) — the case where an
  /// assisted-manual fallback makes sense, unlike an explicit refusal
  /// ("insufficient balance") where it would be pointless.
  final bool noResponse;
}

/// Progress event emitted by [UssdSession.runStreamed]; [result] is set on
/// the terminal event only.
class UssdProgress {
  const UssdProgress({required this.steps, this.result});

  final List<FlowStep> steps;
  final UssdResult? result;

  bool get isTerminal => result != null;
}

/// Runs a [UssdRequest] as a single-shot terminal code and classifies the
/// operator's response — no accessibility service, no overlay.
///
/// A missing response (interactive menu, network error, timeout, empty
/// text) yields `outcome: failure, noResponse: true`. Without a
/// [classifier], any received text is reported as [UssdOutcome.unknown].
class UssdSession {
  UssdSession({
    required this.dialer,
    this.classifier,
    this.timeout = const Duration(seconds: 90),
  });

  final UssdDialer dialer;
  final UssdResponseClassifier? classifier;
  final Duration timeout;

  /// Composes the terminal code, sends it, classifies the response.
  Future<UssdResult> run(
    UssdRequest request, {
    required int subscriptionId,
  }) async {
    final progress =
        await runStreamed(request, subscriptionId: subscriptionId).last;
    return progress.result!;
  }

  /// Like [run], but emits step-by-step [UssdProgress] for UI. The last
  /// event is terminal ([UssdProgress.result] set) and the stream closes.
  Stream<UssdProgress> runStreamed(
    UssdRequest request, {
    required int subscriptionId,
  }) {
    final controller = StreamController<UssdProgress>();
    final code = request.terminalCode;
    final steps = [
      FlowStep('Sending $code'),
      FlowStep('Result'),
    ];
    var finished = false;

    void emit({UssdResult? result}) {
      if (controller.isClosed) return;
      controller.add(UssdProgress(steps: steps, result: result));
    }

    void finish(UssdResult result) {
      if (finished) return;
      finished = true;
      if (result.outcome == UssdOutcome.success) {
        for (final step in steps) {
          step.status = FlowStepStatus.done;
        }
      } else {
        final pointer =
            steps.indexWhere((s) => s.status == FlowStepStatus.running);
        if (pointer >= 0) steps[pointer].status = FlowStepStatus.failed;
      }
      steps.last.response = result.rawResponse;
      emit(result: result);
      controller.close();
    }

    Future<void> start() async {
      steps[0].status = FlowStepStatus.running;
      emit();
      String? response;
      try {
        response = await dialer
            .sendSingleRequest(code, subscriptionId: subscriptionId)
            .timeout(timeout);
      } catch (_) {
        // TimeoutException or a platform error (interactive menu, network,
        // permission): no usable operator text either way.
        finish(UssdResult(
          terminalCode: code,
          outcome: UssdOutcome.failure,
          noResponse: true,
        ));
        return;
      }
      if (finished) return;
      if (response == null || response.trim().isEmpty) {
        finish(UssdResult(
          terminalCode: code,
          outcome: UssdOutcome.failure,
          noResponse: true,
        ));
        return;
      }
      steps[0]
        ..status = FlowStepStatus.done
        ..response = response;
      steps[1].status = FlowStepStatus.running;
      emit();
      finish(UssdResult(
        terminalCode: code,
        outcome: classifier?.classify(response) ?? UssdOutcome.unknown,
        rawResponse: response,
      ));
    }

    controller.onListen = start;
    return controller.stream;
  }
}
