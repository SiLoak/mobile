enum SubmissionStatus {
  pending,
  verified,
  canceled,
  unknown;

  factory SubmissionStatus.parse(Object? value) {
    final normalized = value?.toString().trim().toLowerCase().replaceAll(
      '-',
      '_',
    );
    switch (normalized) {
      case 'verified':
      case 'completed':
      case 'complete':
      case 'approved':
        return SubmissionStatus.verified;
      case 'canceled':
      case 'cancelled':
      case 'batal':
      case 'dibatalkan':
        return SubmissionStatus.canceled;
      case 'pending':
      case 'waiting':
      case 'menunggu':
        return SubmissionStatus.pending;
      default:
        return SubmissionStatus.unknown;
    }
  }

  bool get isPending => this == SubmissionStatus.pending;

  String get label {
    switch (this) {
      case SubmissionStatus.pending:
        return 'Menunggu';
      case SubmissionStatus.verified:
        return 'Terverifikasi';
      case SubmissionStatus.canceled:
        return 'Dibatalkan';
      case SubmissionStatus.unknown:
        return 'Status belum dikenal';
    }
  }

  String get apiValue {
    switch (this) {
      case SubmissionStatus.pending:
        return 'pending';
      case SubmissionStatus.verified:
        return 'verified';
      case SubmissionStatus.canceled:
        return 'canceled';
      case SubmissionStatus.unknown:
        return 'unknown';
    }
  }
}
