/// Luhn Algorithm implementation (manually implemented, no libraries)
/// Used to validate credit/debit card numbers.
///
/// Supports: Visa (4xxx), Mastercard (5xxx), RuPay (6xxx),
/// Amex (34xx/37xx), Discover (6011/65xx)
class LuhnValidator {
  /// Validates a card number using the Luhn algorithm.
  /// Accepts card number with or without spaces/dashes.
  /// Returns true if valid, false otherwise.
  static bool isValidCard(String cardNumber) {
    // Remove all non-digit characters (spaces, dashes, dots)
    final String digits = cardNumber.replaceAll(RegExp(r'\D'), '');

    // Card must be between 13 and 19 digits
    if (digits.length < 13 || digits.length > 19) return false;

    int sum = 0;
    bool alternate = false;

    // Traverse from rightmost digit to left
    for (int i = digits.length - 1; i >= 0; i--) {
      int n = int.parse(digits[i]);

      if (alternate) {
        n *= 2;
        // If doubling results in two digits, subtract 9
        if (n > 9) n -= 9;
      }

      sum += n;
      alternate = !alternate;
    }

    // Valid if sum is divisible by 10
    return sum % 10 == 0;
  }

  /// Detects the card network based on BIN (first digits).
  /// Covers Visa, Mastercard, RuPay, Amex, Discover.
  static String detectNetwork(String cardNumber) {
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return 'Unknown';

    // Visa: starts with 4
    if (digits.startsWith('4')) return 'Visa';

    // Mastercard: 51-55 or 2221-2720
    if (digits.length >= 2) {
      final prefix2 = int.tryParse(digits.substring(0, 2)) ?? 0;
      if (prefix2 >= 51 && prefix2 <= 55) return 'Mastercard';
    }
    if (digits.length >= 4) {
      final prefix4 = int.tryParse(digits.substring(0, 4)) ?? 0;
      if (prefix4 >= 2221 && prefix4 <= 2720) return 'Mastercard';
    }

    // American Express: 34 or 37
    if (digits.startsWith('34') || digits.startsWith('37')) return 'Amex';

    // RuPay: 60, 65, 81, 82, 508 (Indian domestic)
    if (digits.startsWith('60') ||
        digits.startsWith('65') ||
        digits.startsWith('81') ||
        digits.startsWith('82') ||
        digits.startsWith('508')) return 'RuPay';

    // Discover: 6011, 622126-622925, 644-649, 65
    if (digits.startsWith('6011') || digits.startsWith('65')) return 'Discover';

    return 'Unknown';
  }
}
