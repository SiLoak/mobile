class WalletSummary {
  const WalletSummary({
    required this.balance,
    required this.totalEarned,
    required this.totalWithdrawn,
    required this.totalDonated,
    required this.defaultIncentive,
    required this.transactions,
    this.lastWithdrawal,
  });

  final double balance;
  final double totalEarned;
  final double totalWithdrawn;
  final double totalDonated;
  final String defaultIncentive; // 'wallet' | 'donation'
  final List<WalletTransactionItem> transactions;
  final LastWithdrawalInfo? lastWithdrawal;

  factory WalletSummary.fromJson(Map<String, dynamic> json) {
    final rawTxs = json['transactions'] as List<dynamic>? ?? const [];
    final rawLastWd = json['last_withdrawal'];

    return WalletSummary(
      balance: _parseDouble(json['balance']),
      totalEarned: _parseDouble(json['total_earned']),
      totalWithdrawn: _parseDouble(json['total_withdrawn']),
      totalDonated: _parseDouble(json['total_donated']),
      defaultIncentive: (json['default_incentive'] as String?) ?? 'wallet',
      transactions: [
        for (final item in rawTxs)
          if (item is Map<String, dynamic>)
            WalletTransactionItem.fromJson(item),
      ],
      lastWithdrawal: rawLastWd is Map<String, dynamic>
          ? LastWithdrawalInfo.fromJson(rawLastWd)
          : null,
    );
  }

  WalletSummary copyWith({
    double? balance,
    double? totalEarned,
    double? totalWithdrawn,
    double? totalDonated,
    String? defaultIncentive,
    List<WalletTransactionItem>? transactions,
    LastWithdrawalInfo? lastWithdrawal,
  }) {
    return WalletSummary(
      balance: balance ?? this.balance,
      totalEarned: totalEarned ?? this.totalEarned,
      totalWithdrawn: totalWithdrawn ?? this.totalWithdrawn,
      totalDonated: totalDonated ?? this.totalDonated,
      defaultIncentive: defaultIncentive ?? this.defaultIncentive,
      transactions: transactions ?? this.transactions,
      lastWithdrawal: lastWithdrawal ?? this.lastWithdrawal,
    );
  }
}

class WalletTransactionItem {
  const WalletTransactionItem({
    required this.id,
    required this.type,
    required this.status,
    required this.amount,
    required this.description,
    required this.reference,
    required this.destination,
    required this.createdAt,
  });

  final int id;
  final String type; // 'earning' | 'withdrawal' | 'donation' | 'refund'
  final String status; // 'pending' | 'success' | 'failed'
  final double amount;
  final String description;
  final String reference;
  final String destination;
  final DateTime createdAt;

  bool get isCredit => type == 'earning' || type == 'refund';

  String get typeLabel {
    switch (type) {
      case 'earning':
        return 'Insentif setoran';
      case 'withdrawal':
        return 'Penarikan saldo';
      case 'donation':
        return 'Donasi insentif';
      case 'refund':
        return 'Pengembalian dana';
      default:
        return type;
    }
  }

  String get statusLabel {
    switch (status) {
      case 'pending':
        return 'Diproses';
      case 'success':
        return 'Berhasil';
      case 'failed':
        return 'Gagal';
      default:
        return status;
    }
  }

  factory WalletTransactionItem.fromJson(Map<String, dynamic> json) {
    return WalletTransactionItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: (json['type'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'success',
      amount: _parseDouble(json['amount']),
      description: (json['description'] as String?) ?? '',
      reference: (json['reference'] as String?) ?? '',
      destination: (json['destination'] as String?) ?? '',
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}

class LastWithdrawalInfo {
  const LastWithdrawalInfo({
    required this.id,
    required this.amount,
    required this.totalDeduction,
    required this.destinationType,
    required this.destinationName,
    required this.accountNumber,
    required this.accountHolder,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final double amount;
  final double totalDeduction;
  final String destinationType; // 'bank' | 'ewallet'
  final String destinationName;
  final String accountNumber;
  final String accountHolder;
  final String status; // 'processing' | 'success' | 'failed'
  final DateTime createdAt;

  String get maskedAccount {
    if (accountNumber.length <= 4) return accountNumber;
    final last4 = accountNumber.substring(accountNumber.length - 4);
    return '••••$last4';
  }

  String get statusLabel {
    switch (status) {
      case 'processing':
        return 'Diproses';
      case 'success':
        return 'Berhasil';
      case 'failed':
        return 'Gagal';
      default:
        return status;
    }
  }

  factory LastWithdrawalInfo.fromJson(Map<String, dynamic> json) {
    return LastWithdrawalInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      amount: _parseDouble(json['amount']),
      totalDeduction: _parseDouble(json['total_deduction']),
      destinationType: (json['destination_type'] as String?) ?? 'bank',
      destinationName: (json['destination_name'] as String?) ?? '',
      accountNumber: (json['account_number'] as String?) ?? '',
      accountHolder: (json['account_holder'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'processing',
      createdAt:
          DateTime.tryParse((json['created_at'] as String?) ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}

class WithdrawalFeeBreakdown {
  const WithdrawalFeeBreakdown({
    required this.amount,
    required this.transferFee,
    required this.serviceFee,
    required this.totalDeduction,
  });

  final double amount;
  final double transferFee;
  final double serviceFee;
  final double totalDeduction;
}

abstract final class WalletFeeConfig {
  static const double serviceFeeRate = 0.02;

  static const Map<String, int> bankTransferFees = {
    'BCA': 2500,
    'BNI': 0,
    'BRI': 2500,
    'Mandiri': 2500,
    'BSI': 2500,
    'SeaBank': 2500,
  };

  static const Map<String, int> ewalletTransferFees = {
    'GoPay': 1000,
    'OVO': 1000,
    'DANA': 500,
    'ShopeePay': 1000,
  };

  static WithdrawalFeeBreakdown calculate({
    required String destinationType,
    required String destinationName,
    required double amount,
  }) {
    final safeAmount = amount < 0 ? 0.0 : amount;
    final serviceFee = (safeAmount * serviceFeeRate).roundToDouble();
    final feesMap = destinationType == 'ewallet'
        ? ewalletTransferFees
        : bankTransferFees;
    final transferFee = (feesMap[destinationName] ?? 0).toDouble();
    final totalDeduction = safeAmount + transferFee + serviceFee;

    return WithdrawalFeeBreakdown(
      amount: safeAmount,
      transferFee: transferFee,
      serviceFee: serviceFee,
      totalDeduction: totalDeduction,
    );
  }
}

double _parseDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}
