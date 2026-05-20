class CardDetails {
  final String? cardNumber;
  final String? maskedCardNumber;
  final String? expiryDate;
  final String? cardHolderName;
  final bool isValid;
  final String network; // Visa, Mastercard, RuPay, Amex, Unknown

  CardDetails({
    this.cardNumber,
    this.maskedCardNumber,
    this.expiryDate,
    this.cardHolderName,
    this.isValid = false,
    this.network = '',
  });

  bool get hasData =>
      cardNumber != null || expiryDate != null || cardHolderName != null;

  @override
  String toString() {
    return 'CardDetails(network: $network, number: $maskedCardNumber, '
        'expiry: $expiryDate, name: $cardHolderName, isValid: $isValid)';
  }
}
