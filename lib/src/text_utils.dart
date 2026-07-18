/// Tolerant text utilities for USSD responses.
///
/// Defaults target French-speaking operators (Latin diacritics, French
/// navigation lines) but every locale-specific piece is overridable.
library;

/// Navigation lines found at the bottom of French operator screens
/// ("00: menu", "0: retour", "suivant"). Default pattern stripped by
/// [normalizeUssdText]; pass your own `navLinePattern` for other operators.
final RegExp frenchNavLinePattern = RegExp(
  r'^\s*(00\s*:\s*menu|0\s*:\s*retour|suivant)\s*$',
  caseSensitive: false,
  multiLine: true,
);

/// Default diacritic fold (French/Latin). [frenchDiacritics] maps 1:1 onto
/// [frenchPlainEquivalents].
const String frenchDiacritics = 'àâäéèêëîïôöùûüçÀÂÄÉÈÊËÎÏÔÖÙÛÜÇ';
const String frenchPlainEquivalents = 'aaaeeeeiioouuucAAAEEEEIIOOUUUC';

/// Lowercase, diacritics folded, whitespace normalized, navigation lines
/// removed — the canonical form classifier patterns run against.
///
/// [navLinePattern], [diacritics] and [plainEquivalents] default to the
/// French forms but can be swapped for another operator's conventions
/// ([diacritics] and [plainEquivalents] must have the same length).
String normalizeUssdText(
  String raw, {
  RegExp? navLinePattern,
  String diacritics = frenchDiacritics,
  String plainEquivalents = frenchPlainEquivalents,
}) {
  assert(
    diacritics.length == plainEquivalents.length,
    'diacritics and plainEquivalents must map 1:1',
  );
  final text = raw.replaceAll(navLinePattern ?? frenchNavLinePattern, ' ');
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final index = diacritics.indexOf(char);
    buffer.write(index >= 0 ? plainEquivalents[index] : char);
  }
  return buffer
      .toString()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// "6.57" → 6.57, "157,22" → 157.22, "1 250,50" → 1250.50, "1.250,50" → 1250.50.
double? parseFlexibleNumber(String fragment) {
  var s = fragment.replaceAll(RegExp(r'\s'), '');
  // Sentence-ending punctuation captured along with the number ("120.00.").
  s = s.replaceAll(RegExp(r'^[.,]+|[.,]+$'), '');
  if (s.isEmpty) return null;
  final lastDot = s.lastIndexOf('.');
  final lastComma = s.lastIndexOf(',');
  final sepIndex = lastDot > lastComma ? lastDot : lastComma;
  if (sepIndex >= 0) {
    final intPart = s.substring(0, sepIndex).replaceAll(RegExp(r'[.,]'), '');
    final decPart = s.substring(sepIndex + 1);
    // A separator followed by exactly 3 digits and no other separator is
    // ambiguous (thousands vs decimals); treated as decimals unless the
    // integer part is empty.
    s = decPart.isEmpty ? intPart : '$intPart.$decPart';
  }
  return double.tryParse(s);
}
