enum IncentivePreference {
  wallet,
  donation;

  factory IncentivePreference.parse(Object? value) {
    final normalized = value?.toString().trim().toLowerCase();
    switch (normalized) {
      case 'donation':
      case 'donate':
      case 'donated':
      case 'donasi':
        return IncentivePreference.donation;
      case 'wallet':
      case 'balance':
      case 'dompet':
      case 'saldo':
      default:
        return IncentivePreference.wallet;
    }
  }

  String get apiValue =>
      this == IncentivePreference.wallet ? 'wallet' : 'donation';

  String get label =>
      this == IncentivePreference.wallet ? 'Masuk ke dompet' : 'Donasikan';
}
