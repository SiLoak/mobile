import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:siloak_mobile/app/theme/app_spacing.dart';
import 'package:siloak_mobile/core/widgets/app_card.dart';
import 'package:siloak_mobile/core/widgets/page_body.dart';

class DonatePage extends StatefulWidget {
  const DonatePage({super.key});

  @override
  State<DonatePage> createState() => _DonatePageState();
}

class _DonatePageState extends State<DonatePage> {
  static const String _baseUrl = 'http://10.0.2.2:8000';
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/wallet/api/donate/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'amount': _amountCtrl.text.trim(),
          'message': _messageCtrl.text.trim(),
        }),
      );
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['ok'] == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Terima kasih! Donasi berhasil dicatat.'),
          ),
        );
        context.pop();
      } else {
        setState(() {
          _error =
              body['error']?.toString() ??
              body['errors']?.toString() ??
              'Gagal memproses donasi.';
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
          title: 'Donasikan insentif',
          description:
              'Formulir donasi saldo insentif untuk program mitra SiLoak.',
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
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal donasi (Rp)',
                    hintText: 'Minimal 1000',
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    if (n == null || n < 1000)
                      return 'Nominal minimal Rp1.000.';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _messageCtrl,
                  maxLength: 180,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Pesan atau dukungan (opsional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(
                    _submitting ? 'Mengirim...' : 'Konfirmasi donasi',
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
