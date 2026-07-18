import 'text_utils.dart';

/// How an operator's terminal response reads.
enum UssdOutcome { success, failure, unknown }

/// Classifies an operator's terminal response. The package ships no
/// operator patterns — each app provides its own (via [PatternClassifier]
/// or a custom implementation).
abstract class UssdResponseClassifier {
  UssdOutcome classify(String response);
}

/// Regex-based classifier with failure-first priority: an explicit refusal
/// ("insufficient balance") beats an incidental success-looking word.
/// Patterns run against the normalized response ([normalizeUssdText] by
/// default — lowercase, diacritics folded, so write patterns accordingly).
class PatternClassifier implements UssdResponseClassifier {
  PatternClassifier({
    required this.failure,
    required this.success,
    String Function(String raw)? normalize,
  }) : _normalize = normalize ?? normalizeUssdText;

  final List<RegExp> failure;
  final List<RegExp> success;
  final String Function(String raw) _normalize;

  @override
  UssdOutcome classify(String response) {
    final text = _normalize(response);
    if (text.isEmpty) return UssdOutcome.unknown;
    if (failure.any((re) => re.hasMatch(text))) return UssdOutcome.failure;
    if (success.any((re) => re.hasMatch(text))) return UssdOutcome.success;
    return UssdOutcome.unknown;
  }
}
