import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_models.dart';

const _summaryJson = '''
{
  "balance": "34800.00",
  "total_earned": "25000.00",
  "total_withdrawn": "10000.00",
  "total_donated": "5000.00",
  "default_incentive": "wallet",
  "transactions": [
    {
      "id": 2,
      "type": "donation",
      "status": "success",
      "amount": "5000.00",
      "description": "Donasi saldo",
      "reference": "",
      "destination": "",
      "created_at": "2026-12-09T19:58:07.129754+07:00"
    },
    {
      "id": 1,
      "type": "withdrawal",
      "status": "pending",
      "amount": "10000.00",
      "description": "Penarikan saldo",
      "reference": "",
      "destination": "BNI ••••7890",
      "created_at": "2026-12-09T19:58:07.125942+07:00"
    }
  ],
  "last_withdrawal": {
    "id": 1,
    "amount": "10000.00",
    "transfer_fee": "0.00",
    "service_fee": "200.00",
    "total_deduction": "10200.00",
    "destination_type": "bank",
    "destination_name": "BNI",
    "account_number": "1234567890",
    "account_holder": "Test User",
    "status": "processing",
    "created_at": "2026-12-09T19:58:07.126309+07:00"
  }
}
''';

void main() {
  test('parses the live backend wallet summary payload', () {
    final summary = WalletSummary.fromJson(
      jsonDecode(_summaryJson) as Map<String, dynamic>,
    );

    expect(summary.balance, 34800);
    expect(summary.totalEarned, 25000);
    expect(summary.totalWithdrawn, 10000);
    expect(summary.totalDonated, 5000);
    expect(summary.defaultIncentive, 'wallet');
    expect(summary.transactions, hasLength(2));

    final donation = summary.transactions.first;
    expect(donation.id, 2);
    expect(donation.type, 'donation');
    expect(donation.status, 'success');
    expect(donation.amount, 5000);
    expect(donation.isCredit, isFalse);
    expect(donation.createdAt.year, 2026);

    final withdrawal = summary.transactions.last;
    expect(withdrawal.type, 'withdrawal');
    expect(withdrawal.status, 'pending');
    expect(withdrawal.destination, 'BNI ••••7890');

    final lastWithdrawal = summary.lastWithdrawal;
    expect(lastWithdrawal, isNotNull);
    expect(lastWithdrawal!.id, 1);
    expect(lastWithdrawal.amount, 10000);
    expect(lastWithdrawal.totalDeduction, 10200);
    expect(lastWithdrawal.destinationType, 'bank');
    expect(lastWithdrawal.destinationName, 'BNI');
    expect(lastWithdrawal.accountNumber, '1234567890');
    expect(lastWithdrawal.accountHolder, 'Test User');
    expect(lastWithdrawal.status, 'processing');
  });

  test('fee breakdown matches the backend schedule', () {
    final breakdown = WalletFeeConfig.calculate(
      destinationType: 'bank',
      destinationName: 'BNI',
      amount: 10000,
    );

    expect(breakdown.transferFee, 0);
    expect(breakdown.serviceFee, 200);
    expect(breakdown.totalDeduction, 10200);

    final bca = WalletFeeConfig.calculate(
      destinationType: 'bank',
      destinationName: 'BCA',
      amount: 10000,
    );
    expect(bca.transferFee, 2500);
    expect(bca.serviceFee, 200);
    expect(bca.totalDeduction, 12700);

    final ewallet = WalletFeeConfig.calculate(
      destinationType: 'ewallet',
      destinationName: 'DANA',
      amount: 10000,
    );
    expect(ewallet.transferFee, 500);
    expect(ewallet.totalDeduction, 10700);
  });
}
