import '../models/card_details.dart';
import 'luhn_validator.dart';

/// Parses raw OCR text to extract credit/debit card information.
/// All parsing logic is implemented manually without any parsing libraries.
class CardParser {
  static CardDetails parseCard(String rawText) {
    // ── Pre-process: collapse ALL whitespace variants into single space ──────
    // This is the KEY fix: OCR often puts "VALID\nTHRU\n12/31" on separate
    // lines. Collapsing lets every regex work on a flat string.
    final String flat = rawText.replaceAll(RegExp(r'[\r\n\t]+'), ' ').trim();

    // ── Normalize OCR misreads (digits only copy) ────────────────────────────
    final String normalized = _normalizeOcrText(flat);

    // ── Extract fields ───────────────────────────────────────────────────────
    final String? cardNumber = _extractCardNumber(normalized, rawText);
    final String? expiryDate = _extractExpiry(normalized);
    // Name: use ORIGINAL raw text — normalization corrupts letters
    final String? cardHolderName = _extractCardHolderName(rawText);

    final String? masked = cardNumber != null ? _maskCardNumber(cardNumber) : null;
    final bool valid = cardNumber != null ? LuhnValidator.isValidCard(cardNumber) : false;
    final String network = cardNumber != null ? LuhnValidator.detectNetwork(cardNumber) : '';

    return CardDetails(
      cardNumber: cardNumber,
      maskedCardNumber: masked,
      expiryDate: expiryDate,
      cardHolderName: cardHolderName,
      isValid: valid,
      network: network,
    );
  }

  // ─── OCR Normalization ────────────────────────────────────────────────────

  static String _normalizeOcrText(String text) {
    final buf = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      final prev = i > 0 ? text[i - 1] : '';
      final next = i < text.length - 1 ? text[i + 1] : '';
      final adjDigit = RegExp(r'\d');

      switch (ch) {
        case 'O':
        case 'o':
          buf.write('0');
          break;
        case 'I':
        case 'l':
          buf.write('1');
          break;
        case 'S':
          // Replace S→5 only when adjacent to a digit (avoids wrecking names)
          buf.write(adjDigit.hasMatch(prev) || adjDigit.hasMatch(next) ? '5' : ch);
          break;
        case 'B':
          buf.write(adjDigit.hasMatch(prev) || adjDigit.hasMatch(next) ? '8' : ch);
          break;
        default:
          buf.write(ch);
      }
    }
    return buf.toString();
  }

  // ─── Card Number Extraction ───────────────────────────────────────────────
  //
  // BUG FIXED: OCR sometimes returns only a partial group (e.g., "9984")
  // because the number was split or the regex picked up a sub-sequence.
  //
  // Strategy (in priority order):
  //  1. Line-by-line: find a line with exactly 4×4 groups separated by spaces
  //  2. Flat text: 4×4 with spaces/dashes
  //  3. Flat text: 16-digit run (no separator)
  //  4. Collect ALL \d{4} groups and join first 4
  //  5. Luhn scan of any 13-19 digit sequence
  //
  static String? _extractCardNumber(String normalizedFlat, String rawOriginal) {
    // ── Strategy 1: line-by-line (most reliable for well-scanned cards) ──
    for (final line in rawOriginal.split('\n')) {
      final norm = _normalizeOcrText(line);
      // Exactly 4 groups of 4 digits on this line
      final m = RegExp(r'(\d{4})\s+(\d{4})\s+(\d{4})\s+(\d{4})').firstMatch(norm);
      if (m != null) {
        final num = '${m.group(1)}${m.group(2)}${m.group(3)}${m.group(4)}';
        if (_isPlausibleCard(num)) return num;
      }
    }

    // ── Strategy 2: flat text with spaces or dashes ──────────────────────
    for (final pat in [
      RegExp(r'(\d{4})\s(\d{4})\s(\d{4})\s(\d{4})'),
      RegExp(r'(\d{4})-(\d{4})-(\d{4})-(\d{4})'),
      RegExp(r'(\d{4})[\s\-](\d{4})[\s\-](\d{4})[\s\-](\d{4})'),
    ]) {
      for (final m in pat.allMatches(normalizedFlat)) {
        final num = '${m.group(1)}${m.group(2)}${m.group(3)}${m.group(4)}';
        if (_isPlausibleCard(num)) return num;
      }
    }

    // ── Strategy 3: 16-digit compact run ─────────────────────────────────
    for (final m in RegExp(r'\b\d{16}\b').allMatches(normalizedFlat)) {
      if (_isPlausibleCard(m.group(0)!)) return m.group(0)!;
    }

    // ── Strategy 4: Amex 15-digit (4-6-5) ────────────────────────────────
    for (final m in RegExp(r'(\d{4})[\s\-](\d{6})[\s\-](\d{5})').allMatches(normalizedFlat)) {
      final num = '${m.group(1)}${m.group(2)}${m.group(3)}';
      if (_isPlausibleCard(num)) return num;
    }

    // ── Strategy 5: collect all \d{4} groups, join first 4 ───────────────
    // Handles OCR that puts each group on its own line.
    final all4 = RegExp(r'\d{4}').allMatches(normalizedFlat).map((m) => m.group(0)!).toList();
    if (all4.length >= 4) {
      // Try every window of 4 consecutive groups
      for (int i = 0; i <= all4.length - 4; i++) {
        final candidate = all4.sublist(i, i + 4).join('');
        if (_isPlausibleCard(candidate)) return candidate;
      }
    }

    // ── Strategy 6: Luhn scan of any 13-19 digit sequence ────────────────
    for (final m in RegExp(r'\d{13,19}').allMatches(normalizedFlat)) {
      if (LuhnValidator.isValidCard(m.group(0)!)) return m.group(0)!;
    }

    return null;
  }

  static bool _isPlausibleCard(String digits) {
    if (digits.length < 13 || digits.length > 19) return false;
    if (LuhnValidator.isValidCard(digits)) return true;
    return _hasKnownPrefix(digits);
  }

  static bool _hasKnownPrefix(String d) {
    if (d.startsWith('4')) return true; // Visa
    if (d.startsWith('34') || d.startsWith('37')) return true; // Amex
    final p2 = int.tryParse(d.substring(0, 2)) ?? 0;
    if (p2 >= 51 && p2 <= 55) return true; // Mastercard
    // RuPay / Discover
    if (d.startsWith('60') || d.startsWith('65') || d.startsWith('81') || d.startsWith('82')) return true;
    return false;
  }

  // ─── Expiry Extraction ────────────────────────────────────────────────────
  //
  // BUG 1 FIXED: old regex used `2\d` for year → 12/31 fails because
  //              year "31" starts with 3, not 2.  Fixed to `\d{2}`.
  //
  // BUG 2 FIXED: OCR puts "VALID\nTHRU\n12/31" on separate lines.
  //              The flat/collapsed string passed in already handles this.
  //
  static String? _extractExpiry(String flatText) {
    // ── Priority 1: VALID THRU / THRU keyword ────────────────────────────
    // Works because flatText has newlines collapsed to spaces.
    final thruPat = RegExp(
      r'(?:VALID\s+THRU|VALID\s+THROUGH|THRU|VALID\s+TO)\s*(\d{2})[\/\-](\d{2,4})',
      caseSensitive: false,
    );
    final t = thruPat.firstMatch(flatText);
    if (t != null) {
      String year = t.group(2)!;
      if (year.length == 4) year = year.substring(2);
      return '${t.group(1)}/$year';
    }

    // ── Priority 2: EXPIRES / EXP keyword ────────────────────────────────
    final expPat = RegExp(r'(?:EXPIRES?\s*:?\s*|EXP\s*:?\s*)(\d{2})[\/\-](\d{2,4})', caseSensitive: false);
    final e = expPat.firstMatch(flatText);
    if (e != null) {
      String year = e.group(2)!;
      if (year.length == 4) year = year.substring(2);
      return '${e.group(1)}/$year';
    }

    // ── Priority 3: MM/YY or MM/YYYY standalone ───────────────────────────
    // FIX: changed `2\d` → `\d{2}` so years like 31, 32 work correctly.
    final slashPat = RegExp(r'\b(0[1-9]|1[0-2])\/(\d{2}|\d{4})\b');
    for (final m in slashPat.allMatches(flatText)) {
      final month = int.parse(m.group(1)!);
      String year = m.group(2)!;
      if (year.length == 4) year = year.substring(2);
      final yr = int.parse(year);
      // Sanity: year must be current decade or next (20-40 range in YY)
      if (month >= 1 && month <= 12 && yr >= 20 && yr <= 40) {
        return '${m.group(1)}/$year';
      }
    }

    // ── Priority 4: MM-YY standalone ────────────────────────────────────
    final dashPat = RegExp(r'\b(0[1-9]|1[0-2])-(\d{2}|\d{4})\b');
    final d = dashPat.firstMatch(flatText);
    if (d != null) {
      String year = d.group(2)!;
      if (year.length == 4) year = year.substring(2);
      return '${d.group(1)}/$year';
    }

    return null;
  }

  // ─── Card Holder Name Extraction ──────────────────────────────────────────
  // Add this set of known card slogans/taglines to block
  static const _cardSlogans = {
    'SERVING THE NATION',
    'GOOD PEOPLE TO BANK WITH',
    'INTERNATIONAL DEBIT',
    'SHOPPING CARD',
    'FOR USE IN INDIA ONLY',
    'DEBIT AND PREPAID',
    'PLATINUM',
    'CLASSIC',
    'SIGNATURE',
    'WORLD',
  };
  static String? _extractCardHolderName(String rawText) {
    final lines = rawText.split('\n');
    final candidates = <_NameCandidate>[];

    for (int i = 0; i < lines.length; i++) {
      final trimmed = lines[i].trim();
      final upper = trimmed.toUpperCase();
      final cleaned = upper.replaceAll(RegExp(r'[^A-Z\s\.\-]'), '').replaceAll(RegExp(r'\s{2,}'), ' ').trim();

      if (cleaned.length < 4 || cleaned.length > 60) continue;

      final score = _scoreAsName(cleaned, rawText, i, lines);
      if (score > 0) {
        candidates.add(_NameCandidate(cleaned, score));
      }
    }

    if (candidates.isEmpty) return null;

    // Return highest scoring candidate
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return _toTitleCase(candidates.first.text);
  }

  static int _scoreAsName(String text, String fullText, int lineIndex, List<String> lines) {
    int score = 0;
    final words = text.split(RegExp(r'\s+'));

    // ❌ HARD DISQUALIFIERS — return 0 immediately
    if (words.length > 4) return 0; // slogans are long
    if (words.length < 2) return 0; // single words are labels
    if (RegExp(r'\d').hasMatch(text)) return 0; // no digits in names
    if (_isCardKeyword(text)) return 0;
    if (_isBankLabel(text)) return 0;

    // ❌ Slogan pattern: contains action/descriptive words
    if (_looksLikeSlogan(text)) return 0;

    // ❌ All words are too short (e.g. "TO BE OR")
    if (words.every((w) => w.length <= 2)) return 0;

    // ✅ POSITIVE SIGNALS — add to score

    // 2 words is ideal for a name (FIRSTNAME LASTNAME)
    if (words.length == 2) score += 30;
    if (words.length == 3) score += 15; // middle name possible

    // Words are capitalized properly for names
    if (words.every((w) => w.length >= 2 && w.length <= 20)) score += 20;

    // Longer individual words = more name-like (DAIVIKKUMA vs TO, BE)
    final avgWordLen = words.map((w) => w.length).reduce((a, b) => a + b) / words.length;
    if (avgWordLen >= 4) score += 20;
    if (avgWordLen >= 6) score += 10;

    // Name appears AFTER card number line (positional signal)
    for (int j = 0; j < lineIndex; j++) {
      if (RegExp(r'\d{4}[\s\-]\d{4}').hasMatch(lines[j]) || RegExp(r'\d{2}/\d{2}').hasMatch(lines[j])) {
        score += 25; // strong signal: name usually after card number/expiry
        break;
      }
    }

    // Name appears BEFORE expiry line (positional signal)
    for (int j = lineIndex + 1; j < lines.length; j++) {
      if (RegExp(r'\d{2}/\d{2}').hasMatch(lines[j])) {
        score += 15;
        break;
      }
    }

    // Has a title prefix (MR, MRS, DR etc.)
    if (RegExp(r'^(MR\.?\s|MRS\.?\s|MS\.?\s|DR\.?\s)').hasMatch(text)) score += 40;

    // Looks like an Indian name pattern (common suffixes/structures)
    if (_looksLikeIndianName(words)) score += 15;

    return score;
  }

  static bool _looksLikeSlogan(String text) {
    // ❌ Contains verb-like or descriptive words common in slogans
    final sloganWords = RegExp(
      r'\b(SERVING|NATION|GOOD|PEOPLE|BANK|WITH|YOUR|OUR|THE|AND|FOR|'
      r'USE|ONLY|INDIA|INTERNATIONAL|SHOPPING|DEBIT|CREDIT|PREPAID|'
      r'VALID|THRU|FROM|PLATINUM|CLASSIC|WORLD|GLOBAL|SECURE|SAFE|'
      r'TRUST|CARE|LIFE|SMART|DIGITAL|MONEY|BACK|REWARDS|PLUS|PRIME|'
      r'ELITE|SELECT|PREFERRED|PRIVILEGE|INFINITE|TITANIUM|SIGNATURE)\b',
    );

    final words = text.split(RegExp(r'\s+'));
    int sloganWordCount = 0;
    for (final word in words) {
      if (sloganWords.hasMatch(word)) sloganWordCount++;
    }

    // If more than 1 slogan word in the line → likely a slogan
    if (sloganWordCount >= 1 && words.length >= 3) return true;
    if (sloganWordCount >= 2) return true;

    return false;
  }

  static bool _looksLikeIndianName(List<String> words) {
    // Common Indian name suffixes and patterns
    final indianPatterns = RegExp(
      r'(KUMAR|PATEL|SHAH|SINGH|SHARMA|GUPTA|MEHTA|JOSHI|VERMA|NAIR|'
      r'REDDY|RAO|IYER|PILLAI|MENON|CHATTERJEE|MUKHERJEE|BANERJEE|'
      r'BHAI|BEN|LAL|RAM|BAI|DEVI|WALA|BHAI)$',
    );
    return words.any((w) => indianPatterns.hasMatch(w));
  }

  // static String? _extractCardHolderName(String rawText) {
  //   final lines = rawText.split('\n');
  //   for (final line in lines) {
  //     final trimmed = line.trim();
  //     if (trimmed.length < 4 || trimmed.length > 50) continue;
  //     if (RegExp(r'^\d').hasMatch(trimmed)) continue;
  //     if (_isCardKeyword(trimmed)) continue;
  //     if (_isBankLabel(trimmed)) continue;

  //     if (RegExp(r'^[A-Z][A-Z\s\.\-]{3,}$').hasMatch(trimmed) &&
  //         !trimmed.contains(RegExp(r'\d'))) {
  //       final words = trimmed.trim().split(RegExp(r'\s+'));
  //       if (words.length >= 2 && words.every((w) => w.length >= 2)) {
  //         return _toTitleCase(trimmed);
  //       }
  //     }
  //   }

  //   final titleMatch = RegExp(
  //     r'\b(MR\.?\s|MRS\.?\s|MS\.?\s|DR\.?\s)([A-Z][A-Z\s\.]{3,30})\b',
  //   ).firstMatch(rawText.toUpperCase());
  //   if (titleMatch != null) {
  //     return _toTitleCase(
  //         '${titleMatch.group(1)!.trim()} ${titleMatch.group(2)!.trim()}');
  //   }

  //   return null;
  // }

  static bool _isCardKeyword(String line) {
    const kw = [
      'VISA',
      'MASTERCARD',
      'RUPAY',
      'AMEX',
      'DISCOVER',
      'VALID',
      'THRU',
      'EXPIRES',
      'DEBIT',
      'CREDIT',
      'PREPAID',
      'BANK',
      'MEMBER',
      'SINCE',
      'INTERNATIONAL',
      'SHOPPING',
      'PLATINUM',
      'GOLD',
      'SILVER',
      'FROM',
      'INDIA',
      'USE',
    ];
    final upper = line.toUpperCase();
    return kw.any((k) => upper.contains(k));
  }

  static bool _isBankLabel(String line) {
    const labels = [
      'HDFC',
      'SBI',
      'ICICI',
      'AXIS',
      'UNION',
      'KOTAK',
      'BANK',
      'CARD',
      'DEBIT',
      'CREDIT',
      'PLATINUM',
      'MONEYBACK',
      'SIGNATURE',
      'INFINITE',
    ];
    final upper = line.toUpperCase();
    return labels.any((l) => upper.contains(l));
  }

  static String _maskCardNumber(String cardNumber) {
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return cardNumber;
    final last4 = digits.substring(digits.length - 4);
    return 'XXXX XXXX XXXX $last4';
  }

  static String _toTitleCase(String text) {
    return text.toLowerCase().split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
  }
}

// Helper class to hold candidates
class _NameCandidate {
  final String text;
  final int score;
  _NameCandidate(this.text, this.score);
}
