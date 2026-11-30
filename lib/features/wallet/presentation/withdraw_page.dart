import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class WithdrawPage extends StatefulWidget {
  const WithdrawPage({super.key});

  @override
  State<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends State<WithdrawPage> {
  static const String _baseUrl = 'http://10.0.2.2:8000';
  static const _banks = ['BCA', 'BNI', 'BRI', 'Mandiri', 'BSI', 'SeaBank'];
  static const _ewallets = ['GoPay', 'OVO', 'DANA', 'ShopeePay'];

  final _formKey = GlobalKey<FormState>();
  final _accountNumberCtrl = TextEditingController();
  final _accountHolderCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  String _destType = 'bank';
  String _destName = 'BCA';
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _accountNumberCtrl.dispose();
    _accountHolderCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  List<String> get _currentDestinations =>
      _destType == 'ewallet' ? _ewallets : _banks;

  int get _transferFee {
    if (_destType == 'ewallet') {
      return _destName == 'DANA' ? 500 : 1000;
    }
    return _destName == 'BNI' ? 0 : 2500;
  }

  int get _amountInt => int.tryParse(_amountCtrl.text.trim()) ?? 0;
  int get _serviceFee => (_amountInt * 0.02).round();
  int get _totalDeduction => _amountInt + _transferFee + _serviceFee;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/wallet/api/withdraw/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'destination_type': _destType,
          'destination_name': _destName,
          'account_number': _accountNumberCtrl.text.trim(),
          'account_holder': _accountHolderCtrl.text.trim(),
          'amount': _amountCtrl.text.trim(),
        }),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['ok'] == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permintaan penarikan berhasil diajukan.'),
          ),
        );
        context.pop();
      } else {
        setState(() {
          _error =
              body['error']?.toString() ??
              body['errors']?.toString() ??
              'Gagal mengajukan penarikan.';
          _submitting = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Terjadi kesalahan jaringan: $e';
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageBody(
      children: [
        const PageHeader(
          title: 'Tarik saldo',
          description:
              'Formulir penarikan saldo ke rekening bank atau dompet digital.',
        ),
        AppCard(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: AppSpacing.md),
                ],
                DropdownButtonFormField<String>(
                  value: _destType,
                  decoration: const InputDecoration(labelText: 'Jenis tujuan'),
                  items: const [
                    DropdownMenuItem(
                      value: 'bank',
                      child: Text('Rekening Bank'),
                    ),
                    DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _destType = v;
                      _destName = _currentDestinations.first;
                    });
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  value: _destName,
                  decoration: const InputDecoration(
                    labelText: 'Bank / E-Wallet',
                  ),
                  items: _currentDestinations
                      .map(
                        (name) =>
                            DropdownMenuItem(value: name, child: Text(name)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _destName = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _accountNumberCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nomor rekening / HP',
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.length < 8) return 'Minimal 8 digit.';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _accountHolderCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama pemilik akun',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Wajib diisi.' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Nominal penarikan (Rp)',
                    hintText: 'Minimal 10000',
                  ),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim()) ?? 0;
                    if (n < 10000) return 'Minimal penarikan Rp10.000.';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Biaya transfer: Rp$_transferFee'),
                Text('Biaya layanan (2%): Rp$_serviceFee'),
                Text(
                  'Total terpotong: Rp$_totalDeduction',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'Mengirim...' : 'Ajukan penarikan'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
