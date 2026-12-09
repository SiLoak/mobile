import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:siloak_mobile/app/theme/app_colors.dart';
import 'package:siloak_mobile/features/wallet/data/wallet_api_client.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_formatters.dart';
import 'package:siloak_mobile/features/wallet/domain/wallet_models.dart';

class WithdrawPage extends StatefulWidget {
  const WithdrawPage({super.key});

  @override
  State<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends State<WithdrawPage> {
  final _api = WalletApiClient();
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _accountHolderController = TextEditingController();

  double _balance = 0;
  bool _isLoadingBalance = true;
  bool _isSubmitting = false;
  String? _loadError;

  String _destinationType = 'bank';
  String _destinationName = 'BCA';

  @override
  void initState() {
    super.initState();
    _amountController.addListener(() => setState(() {}));
    _loadBalance();
  }

  @override
  void dispose() {
    _api.close();
    _amountController.dispose();
    _accountNumberController.dispose();
    _accountHolderController.dispose();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    setState(() {
      _isLoadingBalance = true;
      _loadError = null;
    });

    try {
      final summary = await _api.fetchSummary();
      if (!mounted) return;
      setState(() {
        _balance = summary.balance;
        _isLoadingBalance = false;
      });
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _isLoadingBalance = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat saldo dompet.';
        _isLoadingBalance = false;
      });
    }
  }

  Map<String, int> get _currentFeeMap => _destinationType == 'ewallet'
      ? WalletFeeConfig.ewalletTransferFees
      : WalletFeeConfig.bankTransferFees;

  int get _parsedAmount =>
      int.tryParse(_amountController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
      0;

  WithdrawalFeeBreakdown get _feeBreakdown => WalletFeeConfig.calculate(
    destinationType: _destinationType,
    destinationName: _destinationName,
    amount: _parsedAmount.toDouble(),
  );

  void _changeDestinationType(String nextType) {
    if (_destinationType == nextType) return;
    final map = nextType == 'ewallet'
        ? WalletFeeConfig.ewalletTransferFees
        : WalletFeeConfig.bankTransferFees;
    setState(() {
      _destinationType = nextType;
      _destinationName = map.keys.first;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final breakdown = _feeBreakdown;
    if (breakdown.totalDeduction > _balance) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Saldo tidak cukup untuk nominal penarikan beserta biaya transfer dan layanan.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await _api.submitWithdrawal(
        destinationType: _destinationType,
        destinationName: _destinationName,
        accountNumber: _accountNumberController.text,
        accountHolder: _accountHolderController.text,
        amount: _parsedAmount,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Permintaan penarikan berhasil diajukan.'),
        ),
      );
      context.pop(true);
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gagal mengajukan penarikan saldo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingBalance) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadBalance,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final breakdown = _feeBreakdown;
    final isInsufficient =
        _parsedAmount > 0 && breakdown.totalDeduction > _balance;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Saldo tersedia',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    WalletFormatters.rupiah(_balance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tujuan penarikan',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _TypeTab(
                    label: 'Rekening bank',
                    icon: Icons.account_balance_outlined,
                    selected: _destinationType == 'bank',
                    onTap: () => _changeDestinationType('bank'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TypeTab(
                    label: 'E-wallet',
                    icon: Icons.phone_android_rounded,
                    selected: _destinationType == 'ewallet',
                    onTap: () => _changeDestinationType('ewallet'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              _destinationType == 'bank'
                  ? 'Rekening Tujuan'
                  : 'E-wallet Tujuan',
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _currentFeeMap.containsKey(_destinationName)
                  ? _destinationName
                  : _currentFeeMap.keys.first,
              isExpanded: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                    color: AppColors.blue,
                    width: 1.5,
                  ),
                ),
              ),
              items: _currentFeeMap.keys
                  .map(
                    (name) => DropdownMenuItem<String>(
                      value: name,
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textBody,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _destinationName = value);
              },
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _accountNumberController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(20),
              ],
              decoration: InputDecoration(
                labelText: _destinationType == 'ewallet'
                    ? 'Nomor HP e-wallet'
                    : 'Nomor rekening',
                hintText: _destinationType == 'ewallet'
                    ? '08xxxxxxxxxx (8–20 digit)'
                    : 'Minimal 8 digit, maksimal 20 digit',
              ),
              validator: (value) {
                final trimmed = (value ?? '').trim();
                if (trimmed.isEmpty) {
                  return 'Nomor tujuan wajib diisi.';
                }
                if (trimmed.length < 8 || trimmed.length > 20) {
                  return 'Nomor tujuan harus 8–20 digit.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _accountHolderController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama pemilik akun',
                hintText: 'Sesuai nama rekening / e-wallet',
              ),
              validator: (value) {
                if ((value ?? '').trim().length < 2) {
                  return 'Nama pemilik akun wajib diisi.';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nominal penarikan',
                prefixText: 'Rp ',
                hintText: 'Minimal 10000',
              ),
              validator: (value) {
                final amount = _parsedAmount;
                if (amount <= 0) {
                  return 'Masukkan nominal penarikan.';
                }
                if (amount < 10000) {
                  return 'Minimal penarikan adalah Rp 10.000.';
                }
                if (_feeBreakdown.totalDeduction > _balance) {
                  return 'Saldo tidak cukup termasuk biaya layanan & transfer.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isInsufficient
                    ? AppColors.dangerBackground
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isInsufficient
                      ? AppColors.dangerBorder
                      : AppColors.border,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rincian biaya',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _FeeRow(
                    label: 'Nominal diterima',
                    value: WalletFormatters.rupiah(breakdown.amount),
                  ),
                  const SizedBox(height: 6),
                  _FeeRow(
                    label: 'Biaya transfer ($_destinationName)',
                    value: WalletFormatters.rupiah(breakdown.transferFee),
                  ),
                  const SizedBox(height: 6),
                  _FeeRow(
                    label: 'Biaya layanan (2%)',
                    value: WalletFormatters.rupiah(breakdown.serviceFee),
                  ),
                  const Divider(height: 18),
                  _FeeRow(
                    label: 'Total dipotong dari saldo',
                    value: WalletFormatters.rupiah(breakdown.totalDeduction),
                    isBold: true,
                    valueColor: isInsufficient
                        ? AppColors.danger
                        : AppColors.navy,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.navy,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Ajukan penarikan',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeTab extends StatelessWidget {
  const _TypeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AppColors.container : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.blue : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppColors.navy : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.navy : AppColors.textBody,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeeRow extends StatelessWidget {
  const _FeeRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool isBold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            color: isBold ? AppColors.textPrimary : AppColors.textBody,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
