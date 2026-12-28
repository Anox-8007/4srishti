/// Turns a numbering pattern written for question 1 (such as "1.", "Q1",
/// "i)", "(a)", "१)" or "क)") into the label for question [n].
String formatNumber(String pattern, int n) {
  final p = pattern.trim();
  if (p.isEmpty || n < 1) return '$n.';

  // Western digits: "1.", "Q1", "(1)".
  final digit = RegExp(r'\d+').firstMatch(p);
  if (digit != null) return _swap(p, digit.start, digit.end, '$n');

  // Devanagari digits: "१)".
  final devDigit = RegExp('[०-९]+').firstMatch(p);
  if (devDigit != null) return _swap(p, devDigit.start, devDigit.end, _devanagariDigits(n));

  // Hindi letters: "क)", "(क)".
  final hindi = p.indexOf('क');
  if (hindi >= 0) return _swap(p, hindi, hindi + 1, _hindiLetter(n));

  // Roman numerals and Latin letters, standing alone: "i)", "(I)", "a.", "(A)".
  final alone = RegExp(r'(?<![A-Za-z])([iIaA])(?![A-Za-z])').firstMatch(p);
  if (alone != null) {
    final c = alone.group(1)!;
    final label = switch (c) {
      'i' => roman(n).toLowerCase(),
      'I' => roman(n),
      'a' => _latinLetter(n),
      _ => _latinLetter(n).toUpperCase(),
    };
    return _swap(p, alone.start, alone.end, label);
  }
  return '$n.';
}

String _swap(String p, int start, int end, String value) => p.substring(0, start) + value + p.substring(end);

String roman(int n) {
  const values = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
  const symbols = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
  final b = StringBuffer();
  var left = n;
  for (var i = 0; i < values.length; i++) {
    while (left >= values[i]) {
      b.write(symbols[i]);
      left -= values[i];
    }
  }
  return b.toString();
}

String _devanagariDigits(int n) => '$n'.split('').map((d) => String.fromCharCode(0x0966 + int.parse(d))).join();

// The order Hindi worksheets use for क), ख), ग)…
const _hindiLetters = [
  'क', 'ख', 'ग', 'घ', 'ङ', 'च', 'छ', 'ज', 'झ', 'ट', 'ठ', 'ड', 'ढ', 'त', 'थ', 'द', 'ध', 'न', //
  'प', 'फ', 'ब', 'भ', 'म', 'य', 'र', 'ल', 'व', 'श', 'स', 'ह',
];

String _hindiLetter(int n) => n <= _hindiLetters.length ? _hindiLetters[n - 1] : '$n';

String _latinLetter(int n) => n <= 26 ? String.fromCharCode(96 + n) : '$n';
