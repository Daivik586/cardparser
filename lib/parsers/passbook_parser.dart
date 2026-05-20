import '../models/bank_details.dart';

/// Parses raw OCR text from a bank passbook or document.
/// All parsing is manual — no parsing libraries used.
class PassbookParser {
  /// Main entry point. Parses raw OCR text into structured BankDetails.
  static BankDetails parsePassbook(String rawText) {
    final String normalized = _normalizeOcrText(rawText);

    final String? ifscCode = _extractIfsc(normalized);
    final String? accountNumber = _extractAccountNumber(normalized, ifscCode);
    final String? accountHolderName = _extractAccountHolderName(rawText);

    return BankDetails(
      accountHolderName: accountHolderName,
      accountNumber: accountNumber,
      ifscCode: ifscCode,
    );
  }

  // ─── OCR Normalization ───────────────────────────────────────────────────────

  static String _normalizeOcrText(String text) {
    return text
        .replaceAll('O', '0')
        .replaceAll('o', '0')
        .replaceAll('I', '1')
        .replaceAll('l', '1');
  }

  // ─── IFSC Extraction ─────────────────────────────────────────────────────────

  /// IFSC format: 4 uppercase letters + '0' + 6 alphanumeric characters
  /// Example: SBIN0001234, HDFC0004321
  static String? _extractIfsc(String text) {
    // Use original text (uppercase) for IFSC — don't use normalized (0-heavy) version
    final ifscPattern = RegExp(r'\b([A-Z]{4}0[A-Z0-9]{6})\b');
    final match = ifscPattern.firstMatch(text.toUpperCase());
    if (match != null) return match.group(1);

    // Try with keyword hint
    final keywordPattern = RegExp(
      r'(?:IFSC|IFS CODE|IFSC CODE)[^\w]*([A-Z]{4}0[A-Z0-9]{6})',
      caseSensitive: false,
    );
    final km = keywordPattern.firstMatch(text.toUpperCase());
    if (km != null) return km.group(1);

    return null;
  }

  // ─── Account Number Extraction ───────────────────────────────────────────────

  /// Account numbers in India are typically 9–18 digits.
  /// Strategy: find all digit sequences in range, exclude IFSC digits,
  /// prefer sequences near keywords, pick longest valid one.
  static String? _extractAccountNumber(String text, String? ifscCode) {
    // First try: look for keyword-prefixed account number
    final keywordPattern = RegExp(
      r'(?:A/?C|ACCOUNT|ACC\.?|A/C)[^\d]*(\d{9,18})',
      caseSensitive: false,
    );
    final km = keywordPattern.firstMatch(text);
    if (km != null) return km.group(1);

    // Second try: collect all digit sequences of 9-18 digits
    final allMatches = RegExp(r'\b(\d{9,18})\b').allMatches(text);
    final candidates = <String>[];

    for (final m in allMatches) {
      final num = m.group(1)!;
      // Exclude if it looks like a phone number (starts with 6-9 and is exactly 10 digits)
      if (num.length == 10 && RegExp(r'^[6-9]').hasMatch(num)) continue;
      // Exclude digits that are part of IFSC code
      if (ifscCode != null && ifscCode.contains(num)) continue;
      candidates.add(num);
    }

    if (candidates.isEmpty) return null;

    // Prefer the longest candidate (account numbers tend to be longer)
    candidates.sort((a, b) => b.length.compareTo(a.length));
    return candidates.first;
  }

  // ─── Account Holder Name Extraction ──────────────────────────────────────────

  /// Extracts the account holder's name from passbook text.
  /// Strategy: look for NAME keyword, then look for all-caps name lines.
  static String? _extractAccountHolderName(String rawText) {
    // Strategy 1: NAME: <value> pattern
    final nameKeyword = RegExp(
      r'(?:NAME|ACCOUNT\s+HOLDER|A/C\s+HOLDER)[^\w]*([A-Za-z][A-Za-z\s\.]{3,40})',
      caseSensitive: false,
    );
    final km = nameKeyword.firstMatch(rawText);
    if (km != null) {
      final name = km.group(1)!.trim();
      if (name.length >= 4) return _toTitleCase(name);
    }

    // Strategy 2: Look for all-caps name lines (common in printed passbooks)
    final lines = rawText.split('\n');
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.length < 4 || trimmed.length > 50) continue;
      if (RegExp(r'^\d').hasMatch(trimmed)) continue;
      if (_isBankLabel(trimmed)) continue;

      // All-caps words, possibly with spaces and dots
      if (RegExp(r'^[A-Z][A-Z\s\.]{3,}$').hasMatch(trimmed)) {
        // Must have at least 2 "words" (first + last name)
        final words = trimmed.trim().split(RegExp(r'\s+'));
        if (words.length >= 2) {
          return _toTitleCase(trimmed);
        }
      }
    }

    // Strategy 3: MR/MRS/DR prefix
    final titlePattern = RegExp(
      r'\b(MR\.?|MRS\.?|MS\.?|DR\.?)\s+([A-Z][A-Z\s\.]{3,30})\b',
    );
    final tm = titlePattern.firstMatch(rawText.toUpperCase());
    if (tm != null) {
      return _toTitleCase('${tm.group(1)} ${tm.group(2)}');
    }

    return null;
  }

  static bool _isBankLabel(String line) {
    const labels = [
      'BANK', 'BRANCH', 'PASSBOOK', 'SAVINGS', 'CURRENT',
      'ACCOUNT', 'BALANCE', 'DEPOSIT', 'STATEMENT', 'IFSC',
      'DATE', 'TRANSACTION', 'DEBIT', 'CREDIT', 'PARTICULARS',
    ];
    final upper = line.toUpperCase();
    return labels.any((l) => upper.contains(l));
  }

  static String _toTitleCase(String text) {
    return text
        .toLowerCase()
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }
}
